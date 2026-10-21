//
//  IntroView.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI


// MARK: - Welcome pages (first launch only)

private struct IntroPage {
    let icon: String
    let title: LocalizedStringKey
    let text: LocalizedStringKey
}

struct OnboardingView: View {
    let onFinish: () -> Void
    @State private var page = 0
    @AppStorage("appLanguage") private var appLanguage = "system"

    private let pages: [IntroPage] = [
        IntroPage(icon: "wallet.pass.fill",
                  title: "All your money in one place",
                  text: "Pocket cash, Vodafone Cash, InstaPay and any place you add. See the total at a glance."),
        IntroPage(icon: "lock.shield.fill",
                  title: "Never below zero",
                  text: "You can't spend or transfer more than a place holds, so your balances always stay correct."),
        IntroPage(icon: "arrow.left.arrow.right.circle.fill",
                  title: "Every move recorded",
                  text: "See what came in, from whom, what went out and to whom, grouped by date."),
        IntroPage(icon: "chart.pie.fill",
                  title: "Know where it goes",
                  text: "Daily spending, categories and top recipients in clear charts."),
        IntroPage(icon: "iphone.gen3",
                  title: "Private and offline",
                  text: "Everything stays on your iPhone. Nothing is sent anywhere.")
    ]

    private var isLast: Bool { page == pages.count - 1 }

    var body: some View {
        ZStack {
            calmGradient.ignoresSafeArea()
            Circle()
                .fill(.white.opacity(0.07))
                .frame(width: 320, height: 320)
                .offset(x: 130, y: -280)

            VStack(spacing: 0) {
                HStack {
                    Menu {
                        Button { appLanguage = "en" } label: { Text(verbatim: "English") }
                        Button { appLanguage = "ar" } label: { Text(verbatim: "العربية") }
                    } label: {
                        Image(systemName: "globe")
                            .font(.title3)
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Button("Skip", action: onFinish)
                        .foregroundStyle(.white.opacity(0.9))
                        .opacity(isLast ? 0 : 1)
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)

                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { i in
                        pageView(pages[i]).tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .never))

                Button {
                    if isLast {
                        onFinish()
                    } else {
                        withAnimation { page += 1 }
                    }
                } label: {
                    Text(LocalizedStringKey(isLast ? "Get Started" : "Next"))
                        .font(.headline)
                        .foregroundStyle(Color(red: 0.22, green: 0.36, blue: 0.65))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }

    private func pageView(_ p: IntroPage) -> some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: p.icon)
                .font(.system(size: 72))
                .foregroundStyle(.white)
                .frame(width: 150, height: 150)
                .background(.white.opacity(0.15), in: Circle())
            Text(p.title)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(p.text)
                .font(.body)
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
            Spacer()
        }
    }
}
