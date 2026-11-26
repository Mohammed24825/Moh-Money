//
//  Privacy.swift
//  Moh-Money
//
//  Created by Mohammed on 28/10/2026.
//

import SwiftUI
import Observation
import LocalAuthentication

/// Face ID, with the iPhone passcode as the fallback
enum Biometric {
    @MainActor
    static func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        // No Face ID and no passcode: nothing to ask
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return true }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            return false
        }
    }
}

/// Remembers which amounts are hidden. One default for everything, plus single amounts that differ.
/// Hiding is free. Showing asks for Face ID when "Require Face ID" is on.
@Observable
final class PrivacyStore {
    static let shared = PrivacyStore()

    /// Default for every amount: true = hidden
    private(set) var hideAll: Bool
    /// Amounts that differ from the default: key -> hidden?
    private(set) var overrides: [String: Bool]

    /// After a successful check, amounts can be shown freely until this time
    private var unlockedUntil = Date.distantPast

    private init() {
        let d = UserDefaults.standard
        hideAll = d.bool(forKey: "hideBalances")
        if let s = d.string(forKey: "amountOverrides"),
           let data = s.data(using: .utf8),
           let m = try? JSONDecoder().decode([String: Bool].self, from: data) {
            overrides = m
        } else {
            overrides = [:]
        }
    }

    // MARK: - Reading

    func isHidden(_ key: String) -> Bool { overrides[key] ?? hideAll }

    /// Everything hidden and nothing set one by one
    var allHidden: Bool { hideAll && overrides.isEmpty }

    private var requireFaceID: Bool {
        UserDefaults.standard.object(forKey: "requireFaceID") as? Bool ?? true
    }

    // MARK: - Showing needs a check, hiding does not

    private func runIfAllowed(_ action: @escaping () -> Void) {
        if !requireFaceID || Date() < unlockedUntil {
            action()
            return
        }
        Task { @MainActor in
            if await Biometric.authenticate(reason: tr("Show your amounts")) {
                self.unlockedUntil = Date().addingTimeInterval(30)
                action()
            }
        }
    }

    /// Hide or show one amount
    func toggle(_ key: String) {
        let willShow = isHidden(key)
        if willShow { runIfAllowed { self.applyToggle(key) } } else { applyToggle(key) }
    }

    /// Hide or show everything and forget the single choices
    func setAll(hidden: Bool) {
        if hidden { applySetAll(true) } else { runIfAllowed { self.applySetAll(false) } }
    }

    /// The eye icon: all hidden becomes all shown, anything else becomes all hidden
    func toggleAll() { setAll(hidden: !allHidden) }

    // MARK: - Changes

    private func applyToggle(_ key: String) {
        let now = !isHidden(key)
        if now == hideAll { overrides[key] = nil } else { overrides[key] = now }
        persist()
    }

    private func applySetAll(_ hidden: Bool) {
        hideAll = hidden
        overrides = [:]
        persist()
    }

    private func persist() {
        let d = UserDefaults.standard
        d.set(hideAll, forKey: "hideBalances")
        if let data = try? JSONEncoder().encode(overrides), let s = String(data: data, encoding: .utf8) {
            d.set(s, forKey: "amountOverrides")
        }
    }
}

/// An amount you can tap to hide or show on its own
struct AmountText: View {
    let value: Double
    let key: String
    var sign: String = ""

    var body: some View {
        Text(sign + value.moneyText(key: key))
            .contentShape(Rectangle())
            .highPriorityGesture(TapGesture().onEnded {
                withAnimation(.easeInOut(duration: 0.15)) { PrivacyStore.shared.toggle(key) }
            })
    }
}

// MARK: - Keys (one per place, saving or record)

extension Account {
    var privacyKey: String { "acc-\(name)-\(Int(createdAt.timeIntervalSinceReferenceDate * 1000))" }
}

extension MoneyTx {
    var privacyKey: String {
        "tx-\(account?.name ?? "")-\(Int(date.timeIntervalSinceReferenceDate))-\(amount)-\(isIncome)-\(category)-\(party)"
    }
}

extension Saving {
    var privacyKey: String { "sv-\(name)" }
}

extension SavingTx {
    var privacyKey: String { "sve-\(saving?.name ?? "")-\(Int(date.timeIntervalSinceReferenceDate))-\(quantity)-\(kind)" }
}
