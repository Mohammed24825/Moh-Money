//
//  Moh_MoneyApp.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import SwiftData

@main
struct MohMoneyApp: App {
    @AppStorage("appLanguage") private var appLanguage = "system"

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, AppLang.locale(appLanguage))
                .environment(\.layoutDirection, AppLang.direction(appLanguage))
        }
        .modelContainer(for: [Account.self, MoneyTx.self, Saving.self, SavingTx.self])
    }
}
