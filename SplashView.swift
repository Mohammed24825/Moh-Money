//  SplashView.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import SwiftUI

struct SplashView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.16, green: 0.58, blue: 0.62),
                         Color(red: 0.30, green: 0.34, blue: 0.68)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "wallet.pass.fill")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 68, height: 68)
                    .foregroundStyle(.white)
                    .shadow(radius: 7)
                Text("Moh-Money")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
            }
        }
    }
}

#Preview {
    SplashView()
}
