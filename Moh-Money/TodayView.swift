//
//  TodayView.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import SwiftData

struct TodayView: View {
    @Query(sort: \MoneyTx.date, order: .reverse) private var all: [MoneyTx]
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @State private var sheet: TxKind?
    @State private var editTarget: MoneyTx?

    private var today: [MoneyTx] { all.filter { Calendar.current.isDateInToday($0.date) } }
    private var spent: Double { today.filter { !$0.isIncome && !$0.isTransfer }.reduce(0) { $0 + $1.amount } }
    private var earned: Double { today.filter { $0.isIncome && !$0.isTransfer }.reduce(0) { $0 + $1.amount } }
    private var remaining: Double { accounts.reduce(0) { $0 + $1.balance } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Left with me", systemImage: "banknote")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                        AmountText(value: remaining, key: "today-left")
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        HStack(spacing: 10) {
                            HeroChip(title: "Spent today", amount: spent, key: "today-spent", icon: "arrow.up.right")
                            HeroChip(title: "Earned today", amount: earned, key: "today-earned", icon: "arrow.down.left")
                        }
                    }
                    .padding(.vertical, 8)
                    .listRowBackground(calmGradient)
                }

                Section {
                    HStack(spacing: 12) {
                        actionButton("Add expense", "minus.circle.fill", expenseColors) { sheet = .expense }
                        actionButton("Add income", "plus.circle.fill", incomeColors) { sheet = .income }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("Left in each place") {
                    ForEach(accounts) { a in
                        HStack(spacing: 12) {
                            Image(systemName: a.icon)
                                .font(.subheadline)
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                                .background(softGradient(placeColors(a, in: accounts)),
                                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text(a.displayName)
                            Spacer()
                            AmountText(value: a.balance, key: a.privacyKey)
                                .font(.system(.body, design: .rounded).weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .glassRow()

                Section("Today's activity") {
                    if today.isEmpty {
                        Text("Nothing recorded today.").foregroundStyle(.secondary)
                    }
                    ForEach(today) { tx in
                        TxRow(tx: tx, showAccount: true)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if !tx.isTransfer { editTarget = tx }
                            }
                    }
                }
                .glassRow()
            }
            .calmScreen()
            .navigationTitle("Today")
            .sheet(item: $sheet) { AddTransactionView(kind: $0) }
            .sheet(item: $editTarget) { EditTransactionView(tx: $0) }
        }
    }

    private func actionButton(_ title: LocalizedStringKey, _ icon: String, _ colors: [Color],
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                Text(title).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(softGradient(colors),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
