//
//  HomeView.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var savings: [Saving]
    @AppStorage("placeSort") private var placeSort = "default"
    @AppStorage("includeSavings") private var includeSavings = false
    @AppStorage("lastBackup") private var lastBackup = 0.0

    private let privacy = PrivacyStore.shared

    @State private var showAddAccount = false
    @State private var showTransfer = false
    @State private var showBackup = false
    @State private var sheet: TxKind?
    @State private var alertMessage: String?
    @State private var isEditing = false
    @State private var accountToDelete: Account?

    private var total: Double {
        let places = accounts.reduce(0) { $0 + $1.balance }
        return includeSavings ? places + savings.reduce(0) { $0 + $1.value } : places
    }

    private var needsBackup: Bool {
        let hasData = accounts.contains { !$0.transactions.isEmpty }
        return hasData && Date().timeIntervalSince1970 - lastBackup > 7 * 86400
    }

    private var sortedAccounts: [Account] {
        switch placeSort {
        case "high": return accounts.sorted { $0.balance > $1.balance }
        case "low":  return accounts.sorted { $0.balance < $1.balance }
        default:     return accounts
        }
    }

    private var monthTx: [MoneyTx] {
        let start = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
        return accounts.flatMap { $0.transactions }.filter { !$0.isTransfer && $0.date >= start }
    }
    private var monthIncome: Double { monthTx.filter { $0.isIncome }.reduce(0) { $0 + $1.amount } }
    private var monthSpent: Double { monthTx.filter { !$0.isIncome }.reduce(0) { $0 + $1.amount } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if needsBackup { backupBanner }
                    heroCard
                    quickActions
                    placesSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 30)
            }
            .background { SoftBackground() }
            .navigationTitle(tr("Moh-Money"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape.fill").font(.title3)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        withAnimation { privacy.toggleAll() }
                    } label: {
                        Image(systemName: privacy.allHidden ? "eye.slash.fill" : "eye.fill").font(.title3)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAddAccount = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showAddAccount) { AddAccountView() }
            .sheet(isPresented: $showTransfer) { TransferView() }
            .sheet(isPresented: $showBackup) { BackupView() }
            .sheet(item: $sheet) { AddTransactionView(kind: $0) }
            .alert("Can't delete", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(alertMessage ?? "") }
        }
        .overlay { deleteOverlay }
    }

    // MARK: - Delete confirmation

    @ViewBuilder
    private var deleteOverlay: some View {
        if let a = accountToDelete {
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()
                    .onTapGesture { withAnimation { accountToDelete = nil } }

                Color.black.opacity(0.15)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                VStack(spacing: 16) {
                    Image(systemName: "trash.fill")
                        .font(.title2)
                        .foregroundStyle(.red)
                        .frame(width: 60, height: 60)
                        .background(Color.red.opacity(0.15), in: Circle())

                    Text("Delete this place?")
                        .font(.title3.bold())

                    Text(String(format: tr("Are you sure you want to delete %@? This can't be undone."),
                                a.displayName))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    VStack(spacing: 10) {
                        Button {
                            withAnimation {
                                context.delete(a)
                                accountToDelete = nil
                                if accounts.count <= 1 { isEditing = false }
                            }
                        } label: {
                            Text("Delete")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(softGradient(expenseColors),
                                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        Button {
                            withAnimation { accountToDelete = nil }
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
                .frame(maxWidth: 330)
                .background(Color(.systemBackground),
                            in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .shadow(color: .black.opacity(0.25), radius: 24, y: 10)
                .padding(.horizontal, 24)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
            .transition(.opacity)
        }
    }

    // MARK: - Pieces

    private var backupBanner: some View {
        Button { showBackup = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.icloud.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(softGradient(expenseColors), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Back up your data")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Your last backup is missing or older than 7 days. Tap to save a copy.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Total money I have", systemImage: "banknote")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))

            AmountText(value: total, key: "total")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Text("Across \(accounts.count) places")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.75))

            if includeSavings {
                Text("Includes savings")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.65))
            }

            HStack(spacing: 10) {
                HeroChip(title: "Income", amount: monthIncome, key: "month-income", icon: "arrow.down.left")
                HeroChip(title: "Spent", amount: monthSpent, key: "month-spent", icon: "arrow.up.right")
            }
            .padding(.top, 6)

            Text("This month")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.65))
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(calmGradient)
        .overlay(alignment: .topTrailing) {
            Circle()
                .fill(.white.opacity(0.10))
                .frame(width: 180, height: 180)
                .offset(x: 60, y: -70)
        }
        .overlay(alignment: .bottomLeading) {
            Circle()
                .fill(.white.opacity(0.06))
                .frame(width: 140, height: 140)
                .offset(x: -50, y: 60)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Color(red: 0.25, green: 0.35, blue: 0.65).opacity(0.25), radius: 16, y: 8)
    }

    private var quickActions: some View {
        HStack(spacing: 12) {
            actionButton("Add expense", "minus", expenseColors) { sheet = .expense }
            actionButton("Add income", "plus", incomeColors) { sheet = .income }
            actionButton("Transfer", "arrow.left.arrow.right", transferColors) { showTransfer = true }
        }
    }

    private func actionButton(_ title: LocalizedStringKey, _ icon: String, _ colors: [Color],
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(softGradient(colors), in: Circle())
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var placesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Text("My places")
                    .font(.title3.weight(.semibold))
                Spacer()

                Menu {
                    Picker(selection: $placeSort) {
                        Text("Default order").tag("default")
                        Text("Highest first").tag("high")
                        Text("Lowest first").tag("low")
                    } label: {
                        Label("Sort", systemImage: "arrow.up.arrow.down")
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.footnote.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(.regularMaterial, in: Circle())
                }

                Button {
                    withAnimation { isEditing.toggle() }
                } label: {
                    Text(isEditing ? "Done" : "Edit")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(.regularMaterial, in: Capsule())
                }
            }
            .padding(.horizontal, 4)

            VStack(spacing: 10) {
                ForEach(sortedAccounts) { account in
                    if isEditing {
                        placeRow(account)
                    } else {
                        NavigationLink {
                            AccountDetailView(account: account)
                        } label: {
                            placeRow(account)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                requestDelete(account)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .animation(.default, value: placeSort)
    }

    private func placeRow(_ account: Account) -> some View {
        HStack(spacing: 14) {
            if isEditing {
                Button {
                    requestDelete(account)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
            }

            Image(systemName: account.icon)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(softGradient(placeColors(account, in: accounts)),
                            in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(account.displayName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                AmountText(value: account.balance, key: account.privacyKey)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Spacer(minLength: 8)

            if !isEditing {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .contentShape(Rectangle())
    }

    // MARK: - Delete rules

    /// Checks the rules first, then shows the confirmation card
    private func requestDelete(_ a: Account) {
        if a.isCash {
            alertMessage = tr("Pocket cash can't be deleted.")
        } else if a.balance != 0 {
            alertMessage = String(format: tr("%@ still has %@. Transfer the money out first."),
                                  a.displayName, a.balance.money)
        } else {
            withAnimation(.easeInOut(duration: 0.2)) { accountToDelete = a }
        }
    }
}

struct AddAccountView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var icon = "building.columns.fill"

    private let icons = ["building.columns.fill", "creditcard.fill", "iphone.gen3",
                         "banknote.fill", "wallet.pass.fill", "lock.fill",
                         "briefcase.fill", "house.fill", "star.fill", "globe"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Bank Account", text: $name)
                }
                .glassRow()

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 16) {
                        ForEach(icons, id: \.self) { symbol in
                            Image(systemName: symbol)
                                .font(.title2)
                                .foregroundStyle(icon == symbol ? .white : .primary)
                                .frame(width: 48, height: 48)
                                .background {
                                    if icon == symbol {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(calmGradient)
                                    }
                                }
                                .onTapGesture { icon = symbol }
                        }
                    }
                    .padding(.vertical, 6)
                }
                .glassRow()
            }
            .calmScreen()
            .navigationTitle("New Place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = name.trimmingCharacters(in: .whitespaces)
                        guard !trimmed.isEmpty else { return }
                        context.insert(Account(name: trimmed, icon: icon))
                        dismiss()
                    }
                }
            }
        }
    }
}
