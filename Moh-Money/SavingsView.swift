//
//  SavingsView.swift
//  Moh-Money
//
//  Created by Mohammed on 18/10/2026.
//

import SwiftUI
import SwiftData

// MARK: - Helpers

extension Saving {
    var displayName: String { tr(name) }
    var unitText: String { tr(unit) }

    func qtyString(_ q: Double) -> String {
        q.formatted(.number.precision(.fractionLength(0...4)).locale(AppLang.locale)) + " " + unitText
    }
    var quantityString: String { qtyString(quantity) }
}

private func savingColors(_ s: Saving, in all: [Saving]) -> [Color] {
    let i = all.firstIndex(where: { $0 === s }) ?? 0
    return placePalette[i % placePalette.count]
}

private func r4(_ x: Double) -> Double { (x * 10000).rounded() / 10000 }
private func r2(_ x: Double) -> Double { (x * 100).rounded() / 100 }

// MARK: - Savings list

struct SavingsView: View {
    @Query(sort: \Saving.createdAt) private var savings: [Saving]
    @State private var showAdd = false

    private var total: Double { savings.reduce(0) { $0 + $1.value } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    hero

                    if savings.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "star.circle.fill")
                                .font(.system(size: 44))
                                .foregroundStyle(accentTeal)
                            Text("No savings yet").font(.headline)
                            Text("Tap + to add gold or a currency.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 30)
                    } else {
                        ForEach(savings) { s in
                            NavigationLink {
                                SavingDetailView(saving: s)
                            } label: {
                                card(s)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 30)
            }
            .background { SoftBackground() }
            .navigationTitle(tr("Savings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showAdd) { AddSavingView() }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Total savings value", systemImage: "star.circle.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))
            AmountText(value: total, key: "savings-total")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text("Rates are entered by you, so values are estimates.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(calmGradient)
        .overlay(alignment: .topTrailing) {
            Circle().fill(.white.opacity(0.10)).frame(width: 170, height: 170).offset(x: 55, y: -65)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Color(red: 0.25, green: 0.35, blue: 0.65).opacity(0.25), radius: 16, y: 8)
    }

    private func card(_ s: Saving) -> some View {
        HStack(spacing: 14) {
            Image(systemName: s.icon)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(softGradient(savingColors(s, in: savings)),
                            in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(s.displayName).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                Text(s.quantityString)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                AmountText(value: s.value, key: s.privacyKey + "-value")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

// MARK: - Add a saving

private struct SavingPreset {
    let name: String
    let icon: String
    let unit: String
}

private let savingPresets: [SavingPreset] = [
    SavingPreset(name: "Gold 21k", icon: "seal.fill", unit: "g"),
    SavingPreset(name: "Gold 24k", icon: "seal.fill", unit: "g"),
    SavingPreset(name: "Gold 18k", icon: "seal.fill", unit: "g"),
    SavingPreset(name: "US Dollar", icon: "dollarsign.circle.fill", unit: "USD"),
    SavingPreset(name: "Euro", icon: "eurosign.circle.fill", unit: "EUR"),
    SavingPreset(name: "Saudi Riyal", icon: "banknote.fill", unit: "SAR"),
    SavingPreset(name: "UAE Dirham", icon: "banknote.fill", unit: "AED")
]

struct AddSavingView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var existing: [Saving]

    /// -1 = custom
    @State private var choice = 0
    @State private var customName = ""
    @State private var customUnit = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Type") {
                    Picker("Type", selection: $choice) {
                        ForEach(savingPresets.indices, id: \.self) { i in
                            Label(tr(savingPresets[i].name), systemImage: savingPresets[i].icon).tag(i)
                        }
                        Label("Custom", systemImage: "star.circle.fill").tag(-1)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                .glassRow()

                if choice == -1 {
                    Section {
                        TextField("Name", text: $customName)
                        TextField("Unit", text: $customUnit)
                    }
                    .glassRow()
                }
            }
            .calmScreen()
            .navigationTitle("New saving")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
        }
    }

    private func save() {
        if choice >= 0 {
            let p = savingPresets[choice]
            guard !existing.contains(where: { $0.name == p.name }) else { dismiss(); return }
            context.insert(Saving(name: p.name, icon: p.icon, unit: p.unit))
        } else {
            let n = customName.trimmingCharacters(in: .whitespaces)
            let u = customUnit.trimmingCharacters(in: .whitespaces)
            guard !n.isEmpty, !u.isEmpty else { return }
            context.insert(Saving(name: n, icon: "star.circle.fill", unit: u))
        }
        dismiss()
    }
}

// MARK: - One saving

struct SavingDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let saving: Saving

    @State private var op: SavingOp?
    @State private var alertMessage: String?
    @State private var showPrice = false
    @State private var priceText = ""

    private var entries: [SavingTx] { saving.entries.sorted { $0.date > $1.date } }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text(saving.displayName)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                    Text(saving.quantityString)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    HStack(spacing: 10) {
                        HeroChip(title: "Estimated value", amount: saving.value, key: saving.privacyKey + "-value", icon: "equal.circle")
                        HeroChip(title: "Current price", amount: saving.rate, key: saving.privacyKey + "-rate", icon: "tag.fill")
                    }
                }
                .padding(.vertical, 8)
                .listRowBackground(calmGradient)
            }

            Section {
                HStack(spacing: 10) {
                    opButton("Register savings", "plus", incomeColors, .add)
                    opButton("Buy from my places", "arrow.down.left", transferColors, .buy)
                    opButton("Transfer to my places", "arrow.up.right", expenseColors, .sell)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section("History") {
                if entries.isEmpty {
                    Text("No records yet").foregroundStyle(.secondary)
                }
                ForEach(entries) { e in
                    entryRow(e)
                }
                .onDelete { offsets in
                    if let i = offsets.first { delete(entries[i]) }
                }
            }
            .glassRow()
        }
        .calmScreen()
        .navigationTitle(saving.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        priceText = saving.rate > 0 ? String(saving.rate) : ""
                        showPrice = true
                    } label: { Label("Update price", systemImage: "tag") }
                    Button(role: .destructive) { removeSaving() } label: {
                        Label("Remove saving", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(item: $op) { SavingOpView(saving: saving, op: $0) }
        .alert(tr("Update price"), isPresented: $showPrice) {
            TextField("0.00", text: $priceText).keyboardType(.decimalPad)
            Button(tr("Save")) {
                if let v = parseAmount(priceText), v >= 0 { saving.rate = r2(v) }
            }
            Button(tr("Cancel"), role: .cancel) {}
        } message: {
            Text(tr("Enter the new price for one unit."))
        }
        .alert("Can't delete", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(alertMessage ?? "") }
    }

    private func opButton(_ title: LocalizedStringKey, _ icon: String, _ colors: [Color],
                          _ value: SavingOp) -> some View {
        Button { op = value } label: {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(softGradient(colors), in: Circle())
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color(.secondarySystemGroupedBackground).opacity(0.9),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func entryRow(_ e: SavingTx) -> some View {
        let label: String = e.kind == "buy" ? "Bought" : (e.kind == "sell" ? "Transferred out" : "Registered")
        let colors = e.isIn ? incomeColors : expenseColors

        return HStack(spacing: 12) {
            Image(systemName: e.isIn ? "arrow.down.left" : "arrow.up.right")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(softGradient(colors), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(tr(label)).font(.headline)
                Text(String(format: tr("%@ at %@ each"), saving.qtyString(e.quantity), e.unitPrice.money))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let a = e.moneyTx?.account {
                    Text(a.displayName).font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text((e.isIn ? "+" : "-") + saving.qtyString(e.quantity))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(e.isIn ? Color(red: 0.22, green: 0.62, blue: 0.54)
                                            : Color(red: 0.85, green: 0.36, blue: 0.46))
                AmountText(value: e.total, key: e.privacyKey).font(.caption).foregroundStyle(.secondary)
                Text(e.date.shown(date: .abbreviated, time: .shortened))
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Delete rules

    private func delete(_ e: SavingTx) {
        if e.isIn && saving.quantity - e.quantity < -0.00001 {
            alertMessage = String(format: tr("This would make the quantity of %@ go below zero."),
                                  saving.displayName)
        } else if let m = e.moneyTx, m.isIncome, let a = m.account, a.balance - m.amount < -0.001 {
            alertMessage = String(format: tr("Deleting this income would make %@ go below zero."),
                                  a.displayName)
        } else {
            if let m = e.moneyTx { context.delete(m) }
            context.delete(e)
        }
    }

    private func removeSaving() {
        guard abs(saving.quantity) < 0.00001 else {
            alertMessage = tr("Only a saving with zero quantity can be removed.")
            return
        }
        // Keep the money records in the places, but free them from this saving
        for e in saving.entries {
            if let m = e.moneyTx { m.title = "Adjustment" }
        }
        context.delete(saving)
        dismiss()
    }
}

// MARK: - Register / buy / transfer

enum SavingOp: String, Identifiable {
    case add, buy, sell
    var id: String { rawValue }
}

struct SavingOpView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @AppStorage("lowBalance") private var lowBalance = 0.0

    let saving: Saving
    let op: SavingOp

    @State private var qtyText = ""
    @State private var priceText = ""
    @State private var account: Account?
    @State private var date = Date()
    @State private var note = ""
    @State private var errorText: String?
    @State private var popup: Popup?

    private var total: Double {
        r2((parseAmount(qtyText) ?? 0) * (parseAmount(priceText) ?? 0))
    }

    private var title: String {
        switch op {
        case .add:  return "Register savings"
        case .buy:  return "Buy from my places"
        case .sell: return "Transfer to my places"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Quantity")
                        Spacer()
                        TextField("0", text: $qtyText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                        Text(saving.unitText).foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Unit price")
                        Spacer()
                        TextField("0.00", text: $priceText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                    }
                    HStack {
                        Text("Total")
                        Spacer()
                        Text(total.money).font(.headline).foregroundStyle(accentTeal)
                    }
                }
                .glassRow()

                Section {
                    if op != .add {
                        Picker(tr(op == .buy ? "Pay from" : "Deposit to"), selection: $account) {
                            ForEach(accounts) { a in
                                Label(a.displayName + " (" + a.balance.money + ")", systemImage: a.icon)
                                    .tag(Optional(a))
                            }
                        }
                    }
                    DatePicker("Date", selection: $date)
                    if op == .add {
                        TextField("Note (optional)", text: $note)
                    }
                }
                .glassRow()

                if let errorText {
                    Label(errorText, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color(red: 0.85, green: 0.36, blue: 0.46))
                        .glassRow()
                }
            }
            .calmScreen()
            .navigationTitle(tr(title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .onAppear {
                account = accounts.first
                if saving.rate > 0 { priceText = String(saving.rate) }
            }
            .alert(popup?.title ?? "", isPresented: Binding(
                get: { popup != nil },
                set: { if !$0 { popup = nil } }),
                   presenting: popup) { p in
                Button("OK", role: .cancel) { if p.closes { dismiss() } }
            } message: { p in
                Text(p.message)
            }
        }
    }

    private func save() {
        guard let q = parseAmount(qtyText), q > 0 else {
            errorText = tr("Enter a quantity greater than zero.")
            return
        }
        let qty = r4(q)
        let typedPrice = parseAmount(priceText) ?? 0

        if op != .add && typedPrice <= 0 {
            errorText = tr("Enter a unit price greater than zero.")
            return
        }
        let price = typedPrice > 0 ? r2(typedPrice) : saving.rate
        let money = r2(qty * price)

        if op == .sell && qty > saving.quantity + 0.00001 {
            errorText = nil
            popup = Popup(
                title: tr("Not enough savings"),
                message: String(format: tr("Not enough %@ in this saving. Available: %@"),
                                saving.displayName, saving.quantityString),
                closes: false)
            return
        }
        if op != .add {
            guard let account else { errorText = tr("Choose a place."); return }
            if op == .buy && money > account.balance + 0.001 {
                errorText = nil
                popup = Popup(
                    title: tr("Not enough money"),
                    message: String(format: tr("Not enough money in %@. Available: %@"),
                                    account.displayName, account.balance.money),
                    closes: false)
                return
            }
        }

        // Balance left in the place after a purchase (for the low-balance warning)
        var lowMessage: String?
        if op == .buy, let account, lowBalance > 0 {
            let after = r2(account.balance - money)
            if after < lowBalance {
                lowMessage = String(format: tr("%@ is down to %@."), account.displayName, after.money)
            }
        }

        let entry = SavingTx(quantity: qty, unitPrice: price, isIn: op != .sell,
                             kind: op.rawValue, date: date,
                             note: note.trimmingCharacters(in: .whitespaces))
        context.insert(entry)
        entry.saving = saving

        if op != .add, let account {
            let tx = MoneyTx(amount: money, isIncome: op == .sell, title: "Savings",
                             party: saving.name, category: "Savings", date: date, isTransfer: true)
            context.insert(tx)
            tx.account = account
            entry.moneyTx = tx
        }

        if price > 0 { saving.rate = price }

        if let lowMessage {
            popup = Popup(title: tr("Low balance"), message: lowMessage, closes: true)
        } else {
            dismiss()
        }
    }
}
