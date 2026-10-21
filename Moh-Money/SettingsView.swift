//
//  SettingsView.swift
//  Moh-Money
//
//  Created by Mohammed on 21/10/2026.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("appLanguage") private var appLanguage = "system"
    @AppStorage("includeSavings") private var includeSavings = false
    @AppStorage("lowBalance") private var lowBalance = 0.0
    @AppStorage("hasSeenIntro") private var hasSeenIntro = true
    @AppStorage("lastBackup") private var lastBackup = 0.0
    @AppStorage("autoBackupOn") private var autoOn = false
    @AppStorage("autoBackupFolder") private var autoFolder = ""
    @AppStorage("autoBackupLast") private var autoLast = 0.0
    @AppStorage("autoBackupError") private var autoError = ""

    @State private var lowText = ""
    @State private var pendingLanguage: String?
    @State private var showRestartAlert = false
    @State private var showBackup = false
    @State private var showBudgets = false
    @State private var pickingFolder = false

    private var languageBinding: Binding<String> {
        Binding(
            get: { appLanguage },
            set: { newValue in
                guard newValue != appLanguage else { return }
                pendingLanguage = newValue
                showRestartAlert = true
            })
    }

    private var autoBinding: Binding<Bool> {
        Binding(
            get: { autoOn },
            set: { newValue in
                autoOn = newValue
                if newValue {
                    if AutoBackup.hasFolder { AutoBackup.run(context: context) }
                    else { pickingFolder = true }
                }
            })
    }

    private var lastBackupText: String {
        guard lastBackup > 0 else { return tr("No backup yet") }
        let d = Date(timeIntervalSince1970: lastBackup)
        return String(format: tr("Last backup: %@"), d.shown(date: .abbreviated, time: .shortened))
    }

    private var autoLastText: String {
        let d = Date(timeIntervalSince1970: autoLast)
        return String(format: tr("Last automatic backup: %@"), d.shown(date: .abbreviated, time: .shortened))
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        Form {
            Section("Language") {
                Picker(selection: languageBinding) {
                    Text("Automatic (iPhone)").tag("system")
                    Text(verbatim: "English").tag("en")
                    Text(verbatim: "العربية").tag("ar")
                } label: {
                    rowLabel("Language", "globe", transferColors)
                }
            }
            .glassRow()

            Section("Display") {
                Toggle(isOn: $includeSavings) {
                    rowLabel("Include savings in total", "star.circle.fill", placePalette[3])
                }
                .tint(accentTeal)
            }
            .glassRow()

            Section {
                HStack {
                    rowLabel("Low balance warning", "bell.badge.fill", expenseColors)
                    Spacer()
                    TextField("0", text: $lowText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
            } header: {
                Text("Alerts")
            } footer: {
                Text("Warn me when a place drops below this amount. Leave 0 to turn off.")
            }
            .glassRow()

            Section {
                Toggle(isOn: autoBinding) {
                    rowLabel("Back up every day", "icloud.and.arrow.up.fill", incomeColors)
                }
                .tint(accentTeal)

                Button { pickingFolder = true } label: {
                    HStack {
                        rowLabel("Backup folder", "folder.fill", placePalette[2])
                        Spacer()
                        Text(autoFolder.isEmpty ? tr("No folder chosen") : autoFolder)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .foregroundStyle(.primary)
                }

                Button {
                    AutoBackup.run(context: context)
                } label: {
                    rowLabel("Back up now", "arrow.clockwise.icloud.fill", transferColors)
                        .foregroundStyle(.primary)
                }
                .disabled(!AutoBackup.hasFolder)
            } header: {
                Text("Automatic backup")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(format: tr("The file %@ is replaced each time. It runs when you open or leave the app."),
                                AutoBackup.fileName))
                    if autoLast > 0 { Text(autoLastText) }
                    if !autoError.isEmpty {
                        Text(String(format: tr("Backup failed: %@"), autoError))
                            .foregroundStyle(Color(red: 0.85, green: 0.36, blue: 0.46))
                    }
                }
            }
            .glassRow()

            Section("Data") {
                Button { showBudgets = true } label: {
                    navRow("Monthly budgets", "target", placePalette[4])
                }
                Button { showBackup = true } label: {
                    navRow("Backup and restore", "externaldrive.fill.badge.icloud", incomeColors)
                }
            }
            .glassRow()

            Section {
                Button {
                    withAnimation { hasSeenIntro = false }
                } label: {
                    navRow("Show intro again", "sparkles", placePalette[5])
                }
            } header: {
                Text("Help")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(lastBackupText)
                    Text("\(tr("Version")) \(version)")
                }
            }
            .glassRow()
        }
        .calmScreen()
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showBackup) { BackupView() }
        .sheet(isPresented: $showBudgets) { BudgetView() }
        .fileImporter(isPresented: $pickingFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let url):
                do {
                    try AutoBackup.saveFolder(url)
                    autoOn = true
                    AutoBackup.run(context: context)
                } catch {
                    autoError = error.localizedDescription
                }
            case .failure:
                if !AutoBackup.hasFolder { autoOn = false }
            }
        }
        .alert(tr("Restart to change language"), isPresented: $showRestartAlert) {
            Button(tr("Close app"), role: .destructive) {
                if let code = pendingLanguage { changeLanguageAndQuit(to: code) }
            }
            Button(tr("Cancel"), role: .cancel) { pendingLanguage = nil }
        } message: {
            Text(tr("The app will close to apply the new language. Tap the notification to open it again."))
        }
        .onAppear {
            lowText = lowBalance > 0
                ? (lowBalance == lowBalance.rounded() ? String(Int(lowBalance)) : String(lowBalance))
                : ""
        }
        .onChange(of: lowText) { _, new in
            lowBalance = max(0, parseAmount(new) ?? 0)
        }
    }

    private func rowLabel(_ title: LocalizedStringKey, _ icon: String, _ colors: [Color]) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(softGradient(colors), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func navRow(_ title: LocalizedStringKey, _ icon: String, _ colors: [Color]) -> some View {
        HStack {
            rowLabel(title, icon, colors)
            Spacer()
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .foregroundStyle(.primary)
    }
}
