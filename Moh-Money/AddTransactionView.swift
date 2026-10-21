//
//  AddTransactionView.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import SwiftData

/// Content of a pop-up alert
struct Popup: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    /// Close the screen when OK is tapped
    let closes: Bool
}

struct AddTransactionView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @AppStorage("lowBalance") private var lowBalance = 0.0

    let kind: TxKind
    var preselected: Account? = nil

    @State private var amountText = ""
    @State private var title = ""
    @State private var party = ""
    @State private var category: Cat = .other
    @State private var account: Account?
    @State private var date = Date()
    @State private var errorText: String?
    @State private var popup: Popup?

    private var isExpense: Bool { kind == .expense }

    var body: some View {
        NavigationStack {
            Form {
                Section("Amount") {
                    TextField("0.00", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(isExpense ? Color(red: 0.85, green: 0.36, blue: 0.46)
                                                   : Color(red: 0.22, green: 0.62, blue: 0.54))
                }
                .glassRow()

                Section {
                    Picker(tr(isExpense ? "Pay from" : "Deposit to"), selection: $account) {
                        ForEach(accounts) { a in
                            Label(a.displayName + " (" + a.balance.money + ")", systemImage: a.icon)
                                .tag(Optional(a))
                        }
                    }
                    Picker("Category", selection: $category) {
                        ForEach(isExpense ? Cat.expense : Cat.income) { c in
                            Label(c.title, systemImage: c.icon).tag(c)
                        }
                    }
                    TextField(tr(isExpense ? "To whom / where" : "From whom"), text: $party)
                    TextField("Note (optional)", text: $title)
                    DatePicker("Date", selection: $date)
                }
                .glassRow()

                if let errorText {
                    Label(errorText, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color(red: 0.85, green: 0.36, blue: 0.46))
                        .glassRow()
                }
            }
            .calmScreen()
            .navigationTitle(tr(isExpense ? "New Expense" : "New Income"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .onAppear {
                account = preselected ?? accounts.first
                category = isExpense ? .food : .salary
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
        guard let value = parseAmount(amountText), value > 0 else {
            errorText = tr("Enter an amount greater than zero.")
            return
        }
        guard let account else {
            errorText = tr("Choose a place.")
            return
        }
        let v = (value * 100).rounded() / 100

        if isExpense && v > account.balance + 0.001 {
            errorText = nil
            popup = Popup(
                title: tr("Not enough money"),
                message: String(format: tr("Not enough money in %@. Available: %@"),
                                account.displayName, account.balance.money),
                closes: false)
            return
        }

        let after = ((account.balance - v) * 100).rounded() / 100

        let tx = MoneyTx(amount: v, isIncome: !isExpense, title: title,
                         party: party.trimmingCharacters(in: .whitespaces),
                         category: category.rawValue, date: date)
        context.insert(tx)
        tx.account = account

        if isExpense && lowBalance > 0 && after < lowBalance {
            popup = Popup(
                title: tr("Low balance"),
                message: String(format: tr("%@ is down to %@."), account.displayName, after.money),
                closes: true)
        } else {
            dismiss()
        }
    }
}
