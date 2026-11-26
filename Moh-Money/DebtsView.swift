//
//  DebtsView.swift
//  Moh-Money
//
//  Created by Mohammed on 26/11/2026.
//


import SwiftUI
import SwiftData

private func r2(_ x: Double) -> Double { (x * 100).rounded() / 100 }
private let roseColor = Color(red: 0.85, green: 0.36, blue: 0.46)
private let greenColor = Color(red: 0.22, green: 0.62, blue: 0.54)

extension Debt {
    var privacyKey: String { "debt-\(person)-\(Int(createdAt.timeIntervalSinceReferenceDate * 1000))" }
    var tint: [Color] { isBorrowed ? expenseColors : incomeColors }
    var initials: String {
        let letters = person.split(separator: " ").prefix(2).compactMap { $0.first }
        return String(letters).uppercased()
    }
    var isOverdue: Bool {
        guard !isSettled, let due = dueDate else { return false }
        return due < Calendar.current.startOfDay(for: .now)
    }
}

// MARK: - List of debts

struct DebtsView: View {
    @Query(sort: \Debt.createdAt, order: .reverse) private var debts: [Debt]
    @State private var filter = 0            // 0 all, 1 I owe, 2 owed to me
    @State private var showSettled = false
    @State private var showAdd = false

    private var active: [Debt] { debts.filter { !$0.isSettled } }
    private var iOwe: Double { active.filter { $0.isBorrowed }.reduce(0) { $0 + $1.remaining } }
    private var owedToMe: Double { active.filter { !$0.isBorrowed }.reduce(0) { $0 + $1.remaining } }

    private func pass(_ d: Debt) -> Bool {
        filter == 0 || (filter == 1 && d.isBorrowed) || (filter == 2 && !d.isBorrowed)
    }

    private var shownActive: [Debt] {
        active.filter(pass).sorted {
            ($0.isOverdue ? 0 : 1, -$0.createdAt.timeIntervalSince1970)
                < ($1.isOverdue ? 0 : 1, -$1.createdAt.timeIntervalSince1970)
        }
    }
    private var shownSettled: [Debt] { debts.filter { $0.isSettled }.filter(pass) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    hero
                    filterBar

                    if debts.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "person.2.fill")
                                .font(.system(size: 44))
                                .foregroundStyle(accentTeal)
                            Text("No debts yet").font(.headline)
                            Text("Tap + to record money you borrowed or lent.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 30)
                    } else {
                        ForEach(shownActive) { d in
                            NavigationLink { DebtDetailView(debt: d) } label: { card(d) }
                                .buttonStyle(.plain)
                        }

                        if !shownSettled.isEmpty {
                            Button {
                                withAnimation { showSettled.toggle() }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: showSettled ? "chevron.up" : "chevron.down")
                                        .font(.caption.weight(.bold))
                                    Text(showSettled ? tr("Hide settled")
                                         : String(format: tr("Show settled (%lld)"), shownSettled.count))
                                        .font(.footnote.weight(.semibold))
                                }
                                .foregroundStyle(accentTeal)
                                .padding(.horizontal, 16)
                                .frame(height: 34)
                                .background(.regularMaterial, in: Capsule())
                            }

                            if showSettled {
                                ForEach(shownSettled) { d in
                                    NavigationLink { DebtDetailView(debt: d) } label: { card(d) }
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 30)
            }
            .background { SoftBackground() }
            .navigationTitle(tr("Debts"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showAdd) { AddDebtView() }
        }
    }

    // MARK: Pieces

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Net", systemImage: "person.2.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))

            AmountText(value: owedToMe - iOwe, key: "debts-net")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            HStack(spacing: 10) {
                HeroChip(title: "I owe", amount: iOwe, key: "debts-owe", icon: "arrow.up.right")
                HeroChip(title: "Owed to me", amount: owedToMe, key: "debts-owed", icon: "arrow.down.left")
            }
            .padding(.top, 6)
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

    private var filterBar: some View {
        Picker("", selection: $filter) {
            Text("All").tag(0)
            Text("I owe").tag(1)
            Text("Owed to me").tag(2)
        }
        .pickerStyle(.segmented)
    }

    private func subtitle(_ d: Debt) -> String {
        var s = String(format: tr(d.isBorrowed ? "Borrowed on %@" : "Lent on %@"),
                       d.date.shown(date: .abbreviated))
        if d.isOverdue {
            s += "  ·  " + tr("Overdue")
        } else if !d.isSettled, let due = d.dueDate {
            s += "  ·  " + String(format: tr("Due %@"), due.shown(date: .abbreviated))
        }
        return s
    }

    private func card(_ d: Debt) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                Text(d.initials.isEmpty ? "?" : d.initials)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(softGradient(d.tint), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(d.person).font(.headline).lineLimit(1)
                    Text(subtitle(d))
                        .font(.caption)
                        .foregroundStyle(d.isOverdue ? roseColor : Color.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    if d.isSettled {
                        Label("Settled", systemImage: "checkmark.circle.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(greenColor)
                    } else {
                        AmountText(value: d.remaining, key: d.privacyKey)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(d.isBorrowed ? roseColor : greenColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    Text(String(format: tr("of %@"), d.amount.moneyText(key: d.privacyKey)))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if !d.isSettled {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color(.systemGray5))
                        Capsule()
                            .fill(softGradient(d.tint))
                            .frame(width: max(geo.size.width * d.progress, d.progress > 0 ? 6 : 0))
                    }
                }
                .frame(height: 6)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .opacity(d.isSettled ? 0.7 : 1)
    }
}

// MARK: - New debt

struct AddDebtView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @AppStorage("lowBalance") private var lowBalance = 0.0

    @State private var isBorrowed = true
    @State private var person = ""
    @State private var amountText = ""
    @State private var date = Date()
    @State private var hasDue = false
    @State private var due = Calendar.current.date(byAdding: .month, value: 1, to: .now) ?? .now
    @State private var note = ""
    @State private var moveMoney = true
    @State private var account: Account?
    @State private var errorText: String?
    @State private var popup: Popup?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("", selection: $isBorrowed) {
                        Text("I borrowed").tag(true)
                        Text("I lent").tag(false)
                    }
                    .pickerStyle(.segmented)
                }
                .glassRow()

                Section("Amount") {
                    TextField("0.00", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(isBorrowed ? roseColor : greenColor)
                }
                .glassRow()

                Section {
                    TextField("Person", text: $person)
                    DatePicker("Date", selection: $date)
                    Toggle("Due date", isOn: $hasDue).tint(accentTeal)
                    if hasDue {
                        DatePicker("Due date", selection: $due, displayedComponents: .date)
                    }
                    TextField("Note (optional)", text: $note)
                }
                .glassRow()

                Section {
                    Toggle("Move money in my places", isOn: $moveMoney).tint(accentTeal)
                    if moveMoney {
                        Picker("Place", selection: $account) {
                            ForEach(accounts) { a in
                                Label(a.displayName + " (" + a.balance.money + ")", systemImage: a.icon)
                                    .tag(Optional(a))
                            }
                        }
                    }
                } footer: {
                    Text("Borrowed money is added to the place. Lent money is taken from it. Turn this off to only keep a record.")
                }
                .glassRow()

                if let errorText {
                    Label(errorText, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(roseColor)
                        .glassRow()
                }
            }
            .calmScreen()
            .navigationTitle("New debt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .onAppear { account = accounts.first }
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
        let name = person.trimmingCharacters(in: .whitespaces)
        guard let typed = parseAmount(amountText), typed > 0 else {
            errorText = tr("Enter an amount greater than zero.")
            return
        }
        guard !name.isEmpty else {
            errorText = tr("Enter the person's name.")
            return
        }
        let v = r2(typed)

        var chosen: Account?
        if moveMoney {
            guard let a = account else { errorText = tr("Choose a place."); return }
            chosen = a
            if !isBorrowed && v > a.balance + 0.001 {          // lending takes money out
                errorText = nil
                popup = Popup(title: tr("Not enough money"),
                              message: String(format: tr("Not enough money in %@. Available: %@"),
                                              a.displayName, a.balance.money),
                              closes: false)
                return
            }
        }

        let debt = Debt(person: name, isBorrowed: isBorrowed, amount: v, date: date,
                        dueDate: hasDue ? due : nil,
                        note: note.trimmingCharacters(in: .whitespaces))
        context.insert(debt)

        var lowMessage: String?
        if let a = chosen {
            let tx = MoneyTx(amount: v, isIncome: isBorrowed, title: "Debt", party: name,
                             category: "Debt", date: date, isTransfer: true)
            context.insert(tx)
            tx.account = a
            debt.moneyTx = tx

            if !isBorrowed, lowBalance > 0 {
                let after = r2(a.balance)               // already includes the new record
                if after < lowBalance {
                    lowMessage = String(format: tr("%@ is down to %@."), a.displayName, after.money)
                }
            }
        }

        if let lowMessage {
            popup = Popup(title: tr("Low balance"), message: lowMessage, closes: true)
        } else {
            dismiss()
        }
    }
}

// MARK: - One debt

struct DebtDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let debt: Debt

    @State private var showPayment = false
    @State private var showEdit = false
    @State private var showDelete = false
    @State private var alertMessage: String?

    private var history: [DebtPayment] { debt.payments.sorted { $0.date > $1.date } }

    var body: some View {
        List {
            Section {
                heroContent
                    .padding(.vertical, 8)
                    .listRowBackground(calmGradient)
            }

            if !debt.isSettled {
                Section {
                    Button { showPayment = true } label: {
                        Label(debt.isBorrowed ? "I paid back" : "They paid me",
                              systemImage: debt.isBorrowed ? "arrow.up.right" : "arrow.down.left")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(softGradient(debt.isBorrowed ? expenseColors : incomeColors),
                                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }

            Section("History") {
                ForEach(history) { p in paymentRow(p) }
                    .onDelete { offsets in
                        if let i = offsets.first { deletePayment(history[i]) }
                    }
                loanRow
            }
            .glassRow()

            if debt.dueDate != nil || !debt.note.isEmpty {
                Section {
                    if let due = debt.dueDate {
                        HStack {
                            Label("Due date", systemImage: "calendar")
                            Spacer()
                            Text(due.shown(date: .complete))
                                .foregroundStyle(debt.isOverdue ? roseColor : Color.secondary)
                        }
                    }
                    if !debt.note.isEmpty {
                        Label(debt.note, systemImage: "note.text")
                    }
                }
                .glassRow()
            }
        }
        .calmScreen()
        .navigationTitle(debt.person)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showEdit = true } label: { Label("Edit details", systemImage: "pencil") }
                    Button(role: .destructive) { showDelete = true } label: { Label("Delete debt", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showPayment) { AddPaymentView(debt: debt) }
        .sheet(isPresented: $showEdit) { EditDebtView(debt: debt) }
        .alert(tr("Delete this debt?"), isPresented: $showDelete) {
            Button(tr("Delete"), role: .destructive) { deleteDebt() }
            Button(tr("Cancel"), role: .cancel) {}
        } message: {
            Text(tr("This removes the debt and its payments, and the money records linked to them."))
        }
        .alert("Can't delete", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(alertMessage ?? "") }
    }

    // MARK: Pieces

    private var heroContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(debt.isBorrowed ? "I borrowed from" : "I lent to")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))
            Text(debt.person)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)

            if debt.isSettled {
                Label("Settled", systemImage: "checkmark.circle.fill")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
            } else {
                AmountText(value: debt.remaining, key: debt.privacyKey)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(debt.isBorrowed ? "Left to repay" : "Left to collect")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.8))
            }

            HStack(spacing: 10) {
                HeroChip(title: "Total", amount: debt.amount, key: debt.privacyKey, icon: "equal.circle")
                HeroChip(title: LocalizedStringKey(debt.isBorrowed ? "Repaid" : "Collected"),
                         amount: debt.paid, key: debt.privacyKey, icon: "checkmark.circle")
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.25))
                    Capsule().fill(.white)
                        .frame(width: max(geo.size.width * debt.progress, debt.progress > 0 ? 6 : 0))
                }
            }
            .frame(height: 6)
        }
    }

    private func paymentRow(_ p: DebtPayment) -> some View {
        let colors = debt.isBorrowed ? expenseColors : incomeColors
        return HStack(spacing: 12) {
            Image(systemName: debt.isBorrowed ? "arrow.up.right" : "arrow.down.left")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(softGradient(colors), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(debt.isBorrowed ? "I paid back" : "They paid me").font(.headline)
                if let a = p.moneyTx?.account {
                    Text(a.displayName).font(.caption).foregroundStyle(.secondary)
                }
                if !p.note.isEmpty {
                    Text(p.note).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                AmountText(value: p.amount, key: debt.privacyKey,
                           sign: debt.isBorrowed ? "-" : "+")
                    .font(.headline)
                    .foregroundStyle(debt.isBorrowed ? roseColor : greenColor)
                Text(p.date.shown(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var loanRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "person.2.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(softGradient(transferColors), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(debt.isBorrowed ? "Borrowed" : "Lent").font(.headline)
                if let a = debt.moneyTx?.account {
                    Text(a.displayName).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                AmountText(value: debt.amount, key: debt.privacyKey,
                           sign: debt.isBorrowed ? "+" : "-")
                    .font(.headline)
                Text(debt.date.shown(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Delete rules

    /// The first place that would go below zero if these money records disappeared
    private func blockedAccount(removing txs: [MoneyTx]) -> Account? {
        var deltas: [ObjectIdentifier: (account: Account, delta: Double)] = [:]
        for t in txs {
            guard let a = t.account else { continue }
            let change = t.isIncome ? -t.amount : t.amount
            let key = ObjectIdentifier(a)
            deltas[key] = (a, (deltas[key]?.delta ?? 0) + change)
        }
        return deltas.values.first { $0.account.balance + $0.delta < -0.001 }?.account
    }

    private func deletePayment(_ p: DebtPayment) {
        if let m = p.moneyTx {
            if let blocked = blockedAccount(removing: [m]) {
                alertMessage = String(format: tr("Removing this would make %@ go below zero."), blocked.displayName)
                return
            }
            context.delete(m)
        }
        context.delete(p)
    }

    private func deleteDebt() {
        let txs = ([debt.moneyTx] + debt.payments.map { $0.moneyTx }).compactMap { $0 }
        if let blocked = blockedAccount(removing: txs) {
            alertMessage = String(format: tr("Removing this would make %@ go below zero."), blocked.displayName)
            return
        }
        let target = debt
        let context = self.context
        dismiss()
        // delete after the screen has closed, so it never shows a removed debt
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            for t in txs { context.delete(t) }
            context.delete(target)
        }
    }
}

// MARK: - New payment

struct AddPaymentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @AppStorage("lowBalance") private var lowBalance = 0.0
    let debt: Debt

    @State private var amountText = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var moveMoney = true
    @State private var account: Account?
    @State private var errorText: String?
    @State private var popup: Popup?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text(debt.isBorrowed ? "Left to repay" : "Left to collect")
                        Spacer()
                        Text(debt.remaining.money).fontWeight(.semibold)
                    }
                }
                .glassRow()

                Section("Amount") {
                    TextField("0.00", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(debt.isBorrowed ? roseColor : greenColor)
                    Button("Pay the rest") {
                        amountText = debt.remaining == debt.remaining.rounded()
                            ? String(Int(debt.remaining)) : String(debt.remaining)
                    }
                }
                .glassRow()

                Section {
                    DatePicker("Date", selection: $date)
                    TextField("Note (optional)", text: $note)
                }
                .glassRow()

                Section {
                    Toggle("Move money in my places", isOn: $moveMoney).tint(accentTeal)
                    if moveMoney {
                        Picker("Place", selection: $account) {
                            ForEach(accounts) { a in
                                Label(a.displayName + " (" + a.balance.money + ")", systemImage: a.icon)
                                    .tag(Optional(a))
                            }
                        }
                    }
                } footer: {
                    Text("Borrowed money is added to the place. Lent money is taken from it. Turn this off to only keep a record.")
                }
                .glassRow()

                if let errorText {
                    Label(errorText, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(roseColor)
                        .glassRow()
                }
            }
            .calmScreen()
            .navigationTitle("New payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .onAppear {
                account = debt.moneyTx?.account ?? accounts.first
                moveMoney = debt.moneyTx != nil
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
        guard let typed = parseAmount(amountText), typed > 0 else {
            errorText = tr("Enter an amount greater than zero.")
            return
        }
        let v = r2(typed)
        guard v <= debt.remaining + 0.001 else {
            errorText = String(format: tr("The amount is more than what is left (%@)."), debt.remaining.money)
            return
        }

        var chosen: Account?
        if moveMoney {
            guard let a = account else { errorText = tr("Choose a place."); return }
            chosen = a
            if debt.isBorrowed && v > a.balance + 0.001 {      // paying someone back takes money out
                errorText = nil
                popup = Popup(title: tr("Not enough money"),
                              message: String(format: tr("Not enough money in %@. Available: %@"),
                                              a.displayName, a.balance.money),
                              closes: false)
                return
            }
        }

        let payment = DebtPayment(amount: v, date: date, note: note.trimmingCharacters(in: .whitespaces))
        context.insert(payment)
        payment.debt = debt

        var lowMessage: String?
        if let a = chosen {
            let tx = MoneyTx(amount: v, isIncome: !debt.isBorrowed, title: "Debt", party: debt.person,
                             category: "Debt", date: date, isTransfer: true)
            context.insert(tx)
            tx.account = a
            payment.moneyTx = tx

            if debt.isBorrowed, lowBalance > 0 {
                let after = r2(a.balance)
                if after < lowBalance {
                    lowMessage = String(format: tr("%@ is down to %@."), a.displayName, after.money)
                }
            }
        }

        if let lowMessage {
            popup = Popup(title: tr("Low balance"), message: lowMessage, closes: true)
        } else {
            dismiss()
        }
    }
}

// MARK: - Edit details (person, due date, note)

struct EditDebtView: View {
    @Environment(\.dismiss) private var dismiss
    let debt: Debt

    @State private var person = ""
    @State private var hasDue = false
    @State private var due = Date()
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Person", text: $person)
                    Toggle("Due date", isOn: $hasDue).tint(accentTeal)
                    if hasDue {
                        DatePicker("Due date", selection: $due, displayedComponents: .date)
                    }
                    TextField("Note (optional)", text: $note)
                }
                .glassRow()
            }
            .calmScreen()
            .navigationTitle("Edit details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .onAppear {
                person = debt.person
                hasDue = debt.dueDate != nil
                due = debt.dueDate ?? (Calendar.current.date(byAdding: .month, value: 1, to: .now) ?? .now)
                note = debt.note
            }
        }
    }

    private func save() {
        let name = person.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        debt.person = name
        debt.dueDate = hasDue ? due : nil
        debt.note = note.trimmingCharacters(in: .whitespaces)
        // keep the money records in the places showing the same name
        debt.moneyTx?.party = name
        for p in debt.payments { p.moneyTx?.party = name }
        dismiss()
    }
}