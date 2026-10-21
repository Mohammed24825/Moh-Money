//
//  EditTransactionView.swift
//  Moh-Money
//
//  Created by Mohammed on 20/10/2026.
//

import SwiftUI
import SwiftData

struct EditTransactionView: View {
    @Environment(\.dismiss) private var dismiss
    let tx: MoneyTx

    @State private var amountText = ""
    @State private var party = ""
    @State private var note = ""
    @State private var category: Cat = .other
    @State private var date = Date()
    @State private var errorText: String?

    private var cats: [Cat] { tx.isIncome ? Cat.income : Cat.expense }

    var body: some View {
        NavigationStack {
            Form {
                Section("Amount") {
                    TextField("0.00", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(tx.isIncome ? Color(red: 0.22, green: 0.62, blue: 0.54)
                                                     : Color(red: 0.85, green: 0.36, blue: 0.46))
                }
                .glassRow()

                Section {
                    Picker("Category", selection: $category) {
                        ForEach(cats) { c in
                            Label(c.title, systemImage: c.icon).tag(c)
                        }
                    }
                    TextField(tr(tx.isIncome ? "From whom" : "To whom / where"), text: $party)
                    TextField("Note (optional)", text: $note)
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
            .navigationTitle("Edit record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        amountText = tx.amount == tx.amount.rounded() ? String(Int(tx.amount)) : String(tx.amount)
        party = tx.party
        note = tx.title
        date = tx.date
        if let c = Cat(rawValue: tx.category), cats.contains(c) { category = c } else { category = .other }
    }

    private func save() {
        guard let typed = parseAmount(amountText), typed > 0 else {
            errorText = tr("Enter an amount greater than zero.")
            return
        }
        guard let account = tx.account else { return }
        let v = (typed * 100).rounded() / 100
        let current = account.balance

        if tx.isIncome {
            if current - tx.amount + v < -0.001 {
                errorText = String(format: tr("This change would make %@ go below zero."), account.displayName)
                return
            }
        } else if v > current + tx.amount + 0.001 {
            errorText = String(format: tr("Not enough money in %@. Available: %@"),
                               account.displayName, (current + tx.amount).money)
            return
        }

        tx.amount = v
        tx.party = party.trimmingCharacters(in: .whitespaces)
        tx.title = note.trimmingCharacters(in: .whitespaces)
        tx.category = category.rawValue
        tx.date = date
        dismiss()
    }
}
