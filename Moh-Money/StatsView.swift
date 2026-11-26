//
//  StatsView.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import SwiftData
import Charts

struct NamedTotal: Identifiable {
    var id: String { name }
    let name: String
    let total: Double
}

struct DayTotal: Identifiable {
    var id: Date { date }
    let date: Date
    let total: Double
}

struct StatsView: View {
    @Query private var all: [MoneyTx]

    /// 7, 30, 90 days, or 0 = custom range
    @State private var mode = 30
    @State private var customStart = Calendar.current.date(byAdding: .day, value: -29, to: .now) ?? .now
    @State private var customEnd = Date()
    
    @AppStorage("budgets") private var budgetsJSON = ""
    @State private var showBudgets = false

    private var budgets: [String: Double] {
        _ = budgetsJSON
        return Budgets.load()
    }

    private var monthSpentByCategory: [String: Double] {
        let start = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
        var m: [String: Double] = [:]
        for t in all where !t.isTransfer && !t.isIncome && t.date >= start {
            m[t.category, default: 0] += t.amount
        }
        return m
    }

    private func budgetRow(_ c: Cat) -> some View {
        let limit = budgets[c.rawValue] ?? 0
        let spent = monthSpentByCategory[c.rawValue] ?? 0
        let ratio = limit > 0 ? spent / limit : 0
        let color: Color = ratio >= 1 ? Color(red: 0.85, green: 0.36, blue: 0.46)
            : (ratio >= 0.8 ? Color(red: 0.92, green: 0.52, blue: 0.32) : accentTeal)

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(c.title, systemImage: c.icon)
                Spacer()
                Text(spent.money + " / " + limit.money)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(.systemGray5))
                    Capsule().fill(color).frame(width: geo.size.width * min(ratio, 1))
                }
            }
            .frame(height: 8)
            if ratio >= 1 {
                Text("Over budget").font(.caption).foregroundStyle(color)
            } else if ratio >= 0.8 {
                Text("Almost at the limit").font(.caption).foregroundStyle(color)
            }
        }
        .padding(.vertical, 2)
    }

    private var cal: Calendar { Calendar.current }

    /// First day of the range (start of day)
    private var start: Date {
        if mode == 0 { return cal.startOfDay(for: customStart) }
        return cal.date(byAdding: .day, value: -(mode - 1), to: cal.startOfDay(for: .now)) ?? .now
    }

    /// Day after the last day of the range (exclusive end)
    private var endExclusive: Date {
        let lastDay = mode == 0 ? cal.startOfDay(for: customEnd) : cal.startOfDay(for: .now)
        return cal.date(byAdding: .day, value: 1, to: lastDay) ?? .now
    }

    /// Number of days in the range
    private var days: Int {
        max(1, cal.dateComponents([.day], from: start, to: endExclusive).day ?? 1)
    }

    private var inRange: [MoneyTx] {
        all.filter { !$0.isTransfer && $0.date >= start && $0.date < endExclusive }
    }
    private var expenses: [MoneyTx] { inRange.filter { !$0.isIncome } }
    private var incomes: [MoneyTx] { inRange.filter { $0.isIncome } }
    private var spent: Double { expenses.reduce(0) { $0 + $1.amount } }
    private var earned: Double { incomes.reduce(0) { $0 + $1.amount } }

    private var daily: [DayTotal] {
        (0..<days).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: start) else { return nil }
            let t = expenses.filter { cal.isDate($0.date, inSameDayAs: d) }.reduce(0) { $0 + $1.amount }
            return DayTotal(date: d, total: t)
        }
    }

    private func grouped(_ list: [MoneyTx], key: (MoneyTx) -> String) -> [NamedTotal] {
        Dictionary(grouping: list, by: key)
            .map { NamedTotal(name: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Period", selection: $mode) {
                        Text("7 days").tag(7)
                        Text("30 days").tag(30)
                        Text("90 days").tag(90)
                        Text("Custom").tag(0)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                if mode == 0 {
                    Section {
                        DatePicker("From", selection: $customStart,
                                   in: ...customEnd, displayedComponents: .date)
                        DatePicker("To", selection: $customEnd,
                                   in: customStart...Date(), displayedComponents: .date)
                    }
                    .glassRow()
                }

                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Net")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                        AmountText(value: earned - spent, key: "stats-net")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        HStack(spacing: 10) {
                            HeroChip(title: "Income", amount: earned, key: "stats-income", icon: "arrow.down.left")
                            HeroChip(title: "Spent", amount: spent, key: "stats-spent", icon: "arrow.up.right")
                        }
                    }
                    .padding(.vertical, 8)
                    .listRowBackground(calmGradient)
                }

                Section("Summary") {
                    row("Average per day", (spent / Double(days)).money, "gauge.medium", accentTeal)
                    if let big = expenses.max(by: { $0.amount < $1.amount }) {
                        row("Biggest expense", "\(big.amount.money) (\(tr(big.category)))",
                            "flame.fill", Color(red: 0.92, green: 0.52, blue: 0.32))
                    }
                }
                .glassRow()

                Section("Monthly budgets") {
                    let limited = Cat.expense.filter { (budgets[$0.rawValue] ?? 0) > 0 }
                    if limited.isEmpty {
                        Button { showBudgets = true } label: {
                            Label("Set budgets", systemImage: "target")
                        }
                    }
                    ForEach(limited) { c in budgetRow(c) }
                }
                .glassRow()

                if expenses.isEmpty {
                    ContentUnavailableView("No expenses in this period", systemImage: "chart.bar")
                        .listRowBackground(Color.clear)
                } else {
                    Section("Spending per day") {
                        Chart(daily) { item in
                            BarMark(x: .value("Day", item.date, unit: .day),
                                    y: .value("Spent", item.total))
                            .foregroundStyle(calmGradient)
                            .cornerRadius(4)
                        }
                        .frame(height: 180)
                    }
                    .glassRow()

                    Section("By category") {
                        let cats = grouped(expenses) { $0.category }
                        Chart(cats) { item in
                            SectorMark(angle: .value("Spent", item.total),
                                       innerRadius: .ratio(0.6), angularInset: 2)
                            .cornerRadius(5)
                            .foregroundStyle(by: .value("Category", tr(item.name)))
                        }
                        .chartForegroundStyleScale(range: chartColors)
                        .frame(height: 220)
                        ForEach(cats) { c in
                            HStack {
                                Label(tr(c.name), systemImage: Cat.icon(for: c.name))
                                Spacer()
                                Text(c.total.money).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .glassRow()

                    Section("Top recipients") {
                        let top = grouped(expenses.filter { !$0.party.isEmpty }) { $0.party }.prefix(5)
                        if top.isEmpty { Text("Add 'To whom' when you spend to see this.").foregroundStyle(.secondary) }
                        ForEach(Array(top)) { p in
                            HStack {
                                Label(p.name, systemImage: "person.fill")
                                Spacer()
                                Text(p.total.money).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .glassRow()

                    Section("Spending per place") {
                        ForEach(grouped(expenses) { $0.account?.name ?? "Unknown" }) { p in
                            HStack {
                                Label(tr(p.name), systemImage: "wallet.pass.fill")
                                Spacer()
                                Text(p.total.money).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .glassRow()
                }
            }
            .calmScreen()
            .navigationTitle("Statistics")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showBudgets = true } label: { Image(systemName: "target") }
                }
            }
            .sheet(isPresented: $showBudgets) { BudgetView() }
        }
    }

    private func row(_ title: LocalizedStringKey, _ value: String, _ icon: String, _ color: Color) -> some View {
        HStack {
            Label(title, systemImage: icon).foregroundStyle(color)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
    }
}

extension Cat {
    static func icon(for name: String) -> String {
        Cat(rawValue: name)?.icon ?? "tag.fill"
    }
}
