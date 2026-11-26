//
//  AccountDetailView.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import SwiftData

/// Both sides of one transfer
struct PendingTransfer {
    let out: MoneyTx
    let into: MoneyTx
    let from: Account
    let to: Account
}

struct AccountDetailView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    let account: Account

    @State private var sheet: TxKind?
    @State private var alertMessage: String?
    @State private var pending: PendingTransfer?
    @State private var query = ""
    @State private var editTarget: MoneyTx?

    private func matches(_ t: MoneyTx, _ q: String) -> Bool {
        let fields = [t.title, tr(t.title), t.party, tr(t.party),
                      t.category, tr(t.category), String(t.amount), t.amount.money]
        return fields.contains { $0.lowercased().contains(q) }
    }

    private var groups: [(day: Date, items: [MoneyTx])] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let source = q.isEmpty ? account.transactions : account.transactions.filter { matches($0, q) }
        let sorted = source.sorted { $0.date > $1.date }
        let dict = Dictionary(grouping: sorted) { Calendar.current.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { (day: $0, items: dict[$0] ?? []) }
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Remaining")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                    AmountText(value: account.balance, key: account.privacyKey)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    HStack(spacing: 10) {
                        HeroChip(title: "Income", amount: account.totalReceived,
                                 key: account.privacyKey + "-in", icon: "arrow.down.left")
                        HeroChip(title: "Spent", amount: account.totalSent,
                                 key: account.privacyKey + "-out", icon: "arrow.up.right")
                    }
                }
                .padding(.vertical, 8)
                .listRowBackground(calmGradient)
            }

            if account.transactions.isEmpty {
                ContentUnavailableView("No transactions yet", systemImage: "tray")
                    .listRowBackground(Color.clear)
            } else if groups.isEmpty {
                ContentUnavailableView.search(text: query)
                    .listRowBackground(Color.clear)
            }

            ForEach(groups, id: \.day) { group in
                Section(group.day.shown(date: .complete)) {
                    ForEach(group.items) { tx in
                        TxRow(tx: tx)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if !tx.isTransfer { editTarget = tx }
                            }
                    }
                    .onDelete { offsets in
                        if let i = offsets.first { tryDelete(group.items[i]) }
                    }
                    .glassRow()
                }
            }
        }
        .calmScreen()
        .searchable(text: $query, prompt: Text("Search"))
        .navigationTitle(account.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { sheet = .income } label: { Label("Add money in", systemImage: "arrow.down.left") }
                    Button { sheet = .expense } label: { Label("Add money out", systemImage: "arrow.up.right") }
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
            }
        }
        .sheet(item: $sheet) { kind in
            AddTransactionView(kind: kind, preselected: account)
        }
        .sheet(item: $editTarget) { tx in
            EditTransactionView(tx: tx)
        }
        .alert("Can't delete", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(alertMessage ?? "") }
        .overlay { transferOverlay }
    }

    // MARK: - Delete rules

    private func tryDelete(_ tx: MoneyTx) {
        // Savings records must be deleted from the Savings page
        if tx.title == "Savings" {
            alertMessage = tr("This record belongs to savings. Delete it from the Savings page.")
            return
            
        }

        if tx.title == "Debt" {
            alertMessage = tr("This record belongs to a debt. Delete it from the Debts page.")
            return
        }

        // A real transfer: ask where the money should be
        if tx.isTransfer && tx.title == "Transfer", let p = findPair(tx) {
            withAnimation(.easeInOut(duration: 0.2)) { pending = p }
            return
        }

        // Everything else: normal rules
        if tx.isIncome && account.balance - tx.amount < -0.001 {
            alertMessage = String(format: tr("Deleting this income would make %@ go below zero."),
                                  account.displayName)
        } else {
            context.delete(tx)
        }
    }

    /// Finds the other half of a transfer
    private func findPair(_ tx: MoneyTx) -> PendingTransfer? {
        guard let mine = tx.account,
              let other = accounts.first(where: { $0.name == tx.party && $0 !== mine })
        else { return nil }

        let match = other.transactions.first {
            $0.isTransfer && $0.title == "Transfer"
            && $0.isIncome != tx.isIncome
            && abs($0.amount - tx.amount) < 0.001
            && $0.date == tx.date
            && $0.party == mine.name
        }
        guard let m = match else { return nil }

        let out = tx.isIncome ? m : tx
        let into = tx.isIncome ? tx : m
        guard let from = out.account, let to = into.account else { return nil }
        return PendingTransfer(out: out, into: into, from: from, to: to)
    }

    /// Undo the transfer: money goes back to the first place
    private func returnMoney(_ p: PendingTransfer) {
        if p.to.balance - p.out.amount < -0.001 {
            pending = nil
            alertMessage = String(format: tr("Not enough money in %@ to return this transfer. Available: %@"),
                                  p.to.displayName, p.to.balance.money)
            return
        }
        withAnimation {
            context.delete(p.out)
            context.delete(p.into)
            pending = nil
        }
    }

    /// Keep the money where it is now, but it is no longer a transfer
    private func keepMoney(_ p: PendingTransfer) {
        withAnimation {
            p.out.title = "Adjustment"
            p.into.title = "Adjustment"
            pending = nil
        }
    }

    // MARK: - Confirmation card

    @ViewBuilder
    private var transferOverlay: some View {
        if let p = pending {
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()
                    .onTapGesture { withAnimation { pending = nil } }

                Color.black.opacity(0.15)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                VStack(spacing: 16) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(softGradient(transferColors), in: Circle())

                    Text("Delete this transfer?")
                        .font(.title3.bold())

                    Text(String(format: tr("%@ was moved from %@ to %@. Where should the money be?"),
                                p.out.amount.money, p.from.displayName, p.to.displayName))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    VStack(spacing: 10) {
                        choiceButton(String(format: tr("Return to %@"), p.from.displayName),
                                     icon: "arrow.uturn.backward", colors: incomeColors) {
                            returnMoney(p)
                        }
                        choiceButton(String(format: tr("Keep in %@"), p.to.displayName),
                                     icon: "checkmark", colors: transferColors) {
                            keepMoney(p)
                        }
                        Button {
                            withAnimation { pending = nil }
                        } label: {
                            Text("Cancel")
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Color(.systemGray5),
                                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .padding(22)
                .frame(maxWidth: 340)
                .background(Color(.systemBackground),
                            in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .shadow(color: .black.opacity(0.25), radius: 24, y: 10)
                .padding(.horizontal, 24)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
            .transition(.opacity)
        }
    }

    private func choiceButton(_ title: String, icon: String, colors: [Color],
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(softGradient(colors),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}
