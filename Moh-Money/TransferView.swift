//
//  TransferView.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import SwiftData

struct TransferView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @AppStorage("lowBalance") private var lowBalance = 0.0

    @State private var from: Account?
    @State private var to: Account?
    @State private var amountText = ""
    @State private var feeText = ""
    @State private var date = Date()
    @State private var errorText: String?
    @State private var popup: Popup?

    var body: some View {
        NavigationStack {
            Form {
                Section("Amount") {
                    TextField("0.00", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.32, green: 0.42, blue: 0.82))
                }
                .glassRow()

                Section {
                    Picker("From", selection: $from) {
                        ForEach(accounts) { a in
                            Label(a.displayName + " (" + a.balance.money + ")", systemImage: a.icon)
                                .tag(Optional(a))
                        }
                    }
                    Picker("To", selection: $to) {
                        ForEach(accounts) { a in
                            Label(a.displayName, systemImage: a.icon).tag(Optional(a))
                        }
                    }
                    DatePicker("Date", selection: $date)
                    HStack {
                        Text("Fee (optional)")
                        Spacer()
                        TextField("0", text: $feeText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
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
            .navigationTitle("Transfer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Transfer", action: save) }
            }
            .onAppear {
                from = accounts.first
                to = accounts.count > 1 ? accounts[1] : nil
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
        guard let from, let to else { errorText = tr("Choose both places."); return }
        guard from != to else { errorText = tr("Choose two different places."); return }

        let v = (value * 100).rounded() / 100
        let fee = max(0, ((parseAmount(feeText) ?? 0) * 100).rounded() / 100)

        guard v + fee <= from.balance + 0.001 else {
            errorText = nil
            popup = Popup(
                title: tr("Not enough money"),
                message: String(format: tr("Not enough money in %@. Available: %@"),
                                from.displayName, from.balance.money),
                closes: false)
            return
        }

        let after = ((from.balance - v - fee) * 100).rounded() / 100

        let out = MoneyTx(amount: v, isIncome: false, title: "Transfer", party: to.name,
                          category: "Transfer", date: date, isTransfer: true)
        let into = MoneyTx(amount: v, isIncome: true, title: "Transfer", party: from.name,
                           category: "Transfer", date: date, isTransfer: true)
        context.insert(out);  out.account = from
        context.insert(into); into.account = to

        if fee > 0 {
            let f = MoneyTx(amount: fee, isIncome: false, title: "", party: "",
                            category: "Fees", date: date)
            context.insert(f)
            f.account = from
        }

        if lowBalance > 0 && after < lowBalance {
            popup = Popup(
                title: tr("Low balance"),
                message: String(format: tr("%@ is down to %@."), from.displayName, after.money),
                closes: true)
        } else {
            dismiss()
        }
    }
}
