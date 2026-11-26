//
//  RootView.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasSeenIntro") private var hasSeenIntro = false
    @AppStorage("appLanguage") private var appLanguage = "system"
    @State private var showSplash = true

    var body: some View {
        ZStack {
            if hasSeenIntro {
                TabView {
                    HomeView()
                        .tabItem { Label("Wallets", systemImage: "wallet.pass.fill") }
                    TodayView()
                        .tabItem { Label("Today", systemImage: "calendar") }
                    SavingsView()
                        .tabItem { Label("Savings", systemImage: "star.circle.fill") }
                    DebtsView()
                        .tabItem { Label("Debts", systemImage: "person.2.fill") }
                    StatsView()
                        .tabItem { Label("Stats", systemImage: "chart.pie.fill") }
                }
                .tint(accentTeal)
                .id(appLanguage)
                .transition(.opacity)
            } else {
                OnboardingView {
                    withAnimation(.easeInOut(duration: 0.4)) { hasSeenIntro = true }
                }
                .id(appLanguage)
                .transition(.opacity)
            }

            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .onAppear(perform: seedIfNeeded)
        .task {
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.easeOut(duration: 0.5)) { showSplash = false }
            AutoBackup.runIfDue(context: context)
            Renewal.recordLaunch()
            await Renewal.reschedule()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                AutoBackup.runIfDue(context: context)
                Task { await Renewal.reschedule() }
            case .background:
                if AutoBackup.isOn { AutoBackup.run(context: context) }
            default:
                break
            }
        }
    }

    /// Creates the 3 default places on first launch
    private func seedIfNeeded() {
        let count = (try? context.fetchCount(FetchDescriptor<Account>())) ?? 0
        guard count == 0 else { return }
        context.insert(Account(name: "Cash (Pocket)", icon: "banknote.fill", isCash: true))
        context.insert(Account(name: "Vodafone Cash", icon: "iphone.gen3", isCash: false))
        context.insert(Account(name: "InstaPay", icon: "creditcard.fill", isCash: false))
    }
}
