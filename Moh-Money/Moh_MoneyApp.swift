//
//  Moh_MoneyApp.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import SwiftData
import UserNotifications

@main
struct MohMoneyApp: App {
    @AppStorage("appLanguage") private var appLanguage = "system"

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, AppLang.locale(appLanguage))
                .environment(\.layoutDirection, AppLang.direction(appLanguage))
        }
        .modelContainer(for: [Account.self, MoneyTx.self, Saving.self, SavingTx.self, Debt.self, DebtPayment.self])
    }
}
