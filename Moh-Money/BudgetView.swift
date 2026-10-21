//
//  BudgetView.swift
//  Moh-Money
//
//  Created by Mohammed on 20/10/2026.
//

import SwiftUI

/// Monthly limits per category, stored on the iPhone
enum Budgets {
    static func load() -> [String: Double] {
        guard let s = UserDefaults.standard.string(forKey: "budgets"),
              let d = s.data(using: .utf8),
              let m = try? JSONDecoder().decode([String: Double].self, from: d) else { return [:] }
        return m
    }

    static func save(_ m: [String: Double]) {
        if let d = try? JSONEncoder().encode(m), let s = String(data: d, encoding: .utf8) {
            UserDefaults.standard.set(s, forKey: "budgets")
        }
    }
}

struct BudgetView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var texts: [String: String] = [:]

    private func binding(_ c: Cat) -> Binding<String> {
        Binding(get: { texts[c.rawValue] ?? "" }, set: { texts[c.rawValue] = $0 })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Cat.expense) { c in
                        HStack {
                            Label(c.title, systemImage: c.icon)
                            Spacer()
                            TextField("0", text: binding(c))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 110)
                        }
                    }
                } footer: {
                    Text("Leave empty for no limit. Budgets reset every month.")
                }
                .glassRow()
            }
            .calmScreen()
            .navigationTitle("Budgets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .onAppear {
                for (k, v) in Budgets.load() {
                    texts[k] = v == v.rounded() ? String(Int(v)) : String(v)
                }
            }
        }
    }

    private func save() {
        var m: [String: Double] = [:]
        for c in Cat.expense {
            if let v = parseAmount(texts[c.rawValue] ?? ""), v > 0 { m[c.rawValue] = v }
        }
        Budgets.save(m)
        dismiss()
    }
}
