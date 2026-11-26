//
//  Helpers.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import UserNotifications

// MARK: - Theme (shared by every screen)

/// Calm main gradient (teal to indigo)
let calmGradient = LinearGradient(
    colors: [Color(red: 0.16, green: 0.58, blue: 0.62),
             Color(red: 0.30, green: 0.34, blue: 0.68)],
    startPoint: .topLeading, endPoint: .bottomTrailing)

let accentTeal = Color(red: 0.16, green: 0.58, blue: 0.62)

func softGradient(_ colors: [Color]) -> LinearGradient {
    LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// Soft colors, one pair per place
let placePalette: [[Color]] = [
    [Color(red: 0.25, green: 0.70, blue: 0.62), Color(red: 0.16, green: 0.52, blue: 0.58)],
    [Color(red: 0.93, green: 0.48, blue: 0.52), Color(red: 0.80, green: 0.34, blue: 0.48)],
    [Color(red: 0.42, green: 0.58, blue: 0.95), Color(red: 0.30, green: 0.40, blue: 0.80)],
    [Color(red: 0.98, green: 0.70, blue: 0.38), Color(red: 0.92, green: 0.52, blue: 0.32)],
    [Color(red: 0.68, green: 0.52, blue: 0.92), Color(red: 0.50, green: 0.36, blue: 0.80)],
    [Color(red: 0.36, green: 0.76, blue: 0.88), Color(red: 0.24, green: 0.56, blue: 0.78)]
]

let expenseColors = [Color(red: 0.95, green: 0.50, blue: 0.52), Color(red: 0.85, green: 0.36, blue: 0.46)]
let incomeColors = [Color(red: 0.35, green: 0.78, blue: 0.62), Color(red: 0.22, green: 0.62, blue: 0.54)]
let transferColors = [Color(red: 0.45, green: 0.60, blue: 0.95), Color(red: 0.32, green: 0.42, blue: 0.82)]

/// Colors for chart categories (8 expense categories)
let chartColors: [Color] = [
    Color(red: 0.25, green: 0.70, blue: 0.62), Color(red: 0.93, green: 0.48, blue: 0.52),
    Color(red: 0.42, green: 0.58, blue: 0.95), Color(red: 0.98, green: 0.70, blue: 0.38),
    Color(red: 0.68, green: 0.52, blue: 0.92), Color(red: 0.36, green: 0.76, blue: 0.88),
    Color(red: 0.55, green: 0.80, blue: 0.45), Color(red: 0.62, green: 0.62, blue: 0.70),
    Color(red: 0.90, green: 0.62, blue: 0.80)
]

func placeColors(_ account: Account, in all: [Account]) -> [Color] {
    let index = all.firstIndex(where: { $0 === account }) ?? 0
    return placePalette[index % placePalette.count]
}

/// Soft pastel background with color glows (no live blur, keyboard safe)
struct SoftBackground: View {
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)

            RadialGradient(
                colors: [Color(red: 0.25, green: 0.70, blue: 0.62).opacity(0.28), .clear],
                center: .topLeading, startRadius: 0, endRadius: 360)

            RadialGradient(
                colors: [Color(red: 0.50, green: 0.45, blue: 0.90).opacity(0.22), .clear],
                center: .trailing, startRadius: 0, endRadius: 380)

            RadialGradient(
                colors: [Color(red: 0.98, green: 0.70, blue: 0.45).opacity(0.16), .clear],
                center: .bottomLeading, startRadius: 0, endRadius: 320)
        }
        .ignoresSafeArea()
        .ignoresSafeArea(.keyboard)
    }
}

extension View {
    /// Soft background for List and Form screens
    func calmScreen() -> some View {
        scrollContentBackground(.hidden).background { SoftBackground() }
    }

    /// Soft translucent background for list rows
    func glassRow() -> some View {
        listRowBackground(Color(.secondarySystemGroupedBackground).opacity(0.9))
    }
}

/// Small frosted chip used inside gradient cards
struct HeroChip: View {
    let title: LocalizedStringKey
    var value: String? = nil
    var amount: Double? = nil
    var key: String? = nil
    let icon: String

    /// A plain text value
    init(title: LocalizedStringKey, value: String, icon: String) {
        self.title = title; self.value = value; self.icon = icon
    }

    /// An amount you can tap to hide or show on its own
    init(title: LocalizedStringKey, amount: Double, key: String, icon: String) {
        self.title = title; self.amount = amount; self.key = key; self.icon = icon
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(.white.opacity(0.22), in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.caption2).foregroundStyle(.white.opacity(0.75))
                Group {
                    if let amount, let key {
                        AmountText(value: amount, key: key)
                    } else {
                        Text(value ?? "")
                    }
                }
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Language

/// Language chosen inside the app: "system", "en" or "ar"
enum AppLang {
    static var code: String {
        UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
    }

    private static func resolved(_ code: String) -> String {
        if code != "system" { return code }
        return String((Locale.preferredLanguages.first ?? "en").prefix(2))
    }

    static func locale(_ code: String) -> Locale {
        code == "system" ? .autoupdatingCurrent : Locale(identifier: code)
    }

    static func direction(_ code: String) -> LayoutDirection {
        Locale.Language(identifier: resolved(code)).characterDirection == .rightToLeft
            ? .rightToLeft : .leftToRight
    }

    static var locale: Locale { locale(code) }
}

// MARK: - Translation (cached)

private final class BundleCache: @unchecked Sendable {
    private var bundles: [String: Bundle] = [:]
    private let lock = NSLock()

    func bundle(for code: String) -> Bundle {
        if code == "system" { return .main }
        lock.lock()
        defer { lock.unlock() }
        if let cached = bundles[code] { return cached }
        let bundle = Bundle.main.path(forResource: code, ofType: "lproj")
            .flatMap { Bundle(path: $0) } ?? .main
        bundles[code] = bundle
        return bundle
    }
}

private let bundleCache = BundleCache()

/// Translates a stored English key into the language chosen in the app
func tr(_ key: String) -> String {
    bundleCache.bundle(for: AppLang.code).localizedString(forKey: key, value: key, table: nil)
}

/// Translate a key into a specific language code ("en", "ar" or "system")
func tr(_ key: String, in code: String) -> String {
    bundleCache.bundle(for: code).localizedString(forKey: key, value: key, table: nil)
}

/// Saves the language, schedules a "tap to open" notification, then closes the app
func changeLanguageAndQuit(to code: String) {
    let defaults = UserDefaults.standard
    defaults.set(code, forKey: "appLanguage")
    if code == "system" {
        defaults.removeObject(forKey: "AppleLanguages")
    } else {
        defaults.set([code], forKey: "AppleLanguages")
    }
    defaults.synchronize()

    let title = tr("Moh-Money", in: code)
    let body = tr("Tap to open", in: code)

    let center = UNUserNotificationCenter.current()
    center.requestAuthorization(options: [.alert, .sound]) { _, _ in
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "reopen",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false))

        center.add(request) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { exit(0) }
        }
    }
}

// MARK: - Helpers

extension Account {
    var displayName: String { tr(name) }
}

extension Double {
    /// Money text. Follows the "hide all" choice only.
    var money: String { moneyText(hidden: PrivacyStore.shared.hideAll) }

    /// Money text for one amount with its own key
    func moneyText(key: String) -> String { moneyText(hidden: PrivacyStore.shared.isHidden(key)) }

    private func moneyText(hidden: Bool) -> String {
        if hidden { return "••••" }
        return formatted(.currency(code: "EGP")
            .precision(.fractionLength(0...2))
            .locale(AppLang.locale))
    }
}

extension Date {
    /// Date or time text in the chosen language
    func shown(date: Date.FormatStyle.DateStyle = .omitted,
               time: Date.FormatStyle.TimeStyle = .omitted) -> String {
        formatted(Date.FormatStyle(date: date, time: time).locale(AppLang.locale))
    }
}

enum TxKind: String, Identifiable {
    case income, expense
    var id: String { rawValue }
}

enum Cat: String, CaseIterable, Identifiable {
    case food = "Food"
    case transport = "Transport"
    case bills = "Bills"
    case shopping = "Shopping"
    case health = "Health"
    case fun = "Entertainment"
    case education = "Education"
    case other = "Other"
    case salary = "Salary"
    case business = "Business"
    case gift = "Gift"
    case fees = "Fees"

    var id: String { rawValue }
    var title: String { tr(rawValue) }

    var icon: String {
        switch self {
        case .food: return "fork.knife"
        case .transport: return "car.fill"
        case .bills: return "bolt.fill"
        case .shopping: return "bag.fill"
        case .health: return "cross.case.fill"
        case .fun: return "gamecontroller.fill"
        case .education: return "book.fill"
        case .other: return "tag.fill"
        case .salary: return "banknote.fill"
        case .business: return "briefcase.fill"
        case .gift: return "gift.fill"
        case .fees: return "percent"
        }
    }

    static let expense: [Cat] = [.food, .transport, .bills, .shopping, .health, .fun, .education, .fees, .other]
    static let income: [Cat] = [.salary, .business, .gift, .other]
}

struct TxRow: View {
    let tx: MoneyTx
    var showAccount = false

    private var colors: [Color] { tx.isIncome ? incomeColors : expenseColors }
    private var amountColor: Color { tx.isIncome ? Color(red: 0.22, green: 0.62, blue: 0.54)
                                                  : Color(red: 0.85, green: 0.36, blue: 0.46) }

    private var subtitle: String {
        var parts: [String] = []
        if !tx.party.isEmpty {
            let who = tx.isTransfer ? tr(tx.party) : tx.party
            parts.append(String(format: tr(tx.isIncome ? "From %@" : "To %@"), who))
        }
        if showAccount, let a = tx.account { parts.append(a.displayName) }
        return parts.isEmpty ? tr(tx.category) : parts.joined(separator: " - ")
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: tx.isIncome ? "arrow.down.left" : "arrow.up.right")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(softGradient(colors), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(tx.isTransfer ? tr(tx.title) : (tx.title.isEmpty ? tr(tx.category) : tx.title))
                    .font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                AmountText(value: tx.amount, key: tx.privacyKey, sign: tx.isIncome ? "+" : "-")
                    .font(.headline).foregroundStyle(amountColor)
                Text(tx.date.shown(time: .shortened))
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

/// Converts typed text to a number. Accepts English and Arabic digits and separators.
func parseAmount(_ text: String) -> Double? {
    let map: [Character: Character] = [
        "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4",
        "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9",
        "۰": "0", "۱": "1", "۲": "2", "۳": "3", "۴": "4",
        "۵": "5", "۶": "6", "۷": "7", "۸": "8", "۹": "9",
        "٫": ".", "،": ".", ",": "."
    ]
    let cleaned = String(text.map { map[$0] ?? $0 })
        .trimmingCharacters(in: .whitespaces)
    guard !cleaned.isEmpty else { return nil }
    return Double(cleaned)
}
