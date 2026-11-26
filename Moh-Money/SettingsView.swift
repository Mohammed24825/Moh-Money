//
//  SettingsView.swift
//  Moh-Money
//
//  Created by Mohammed on 21/10/2026.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers
internal import Combine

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
    @AppStorage("renewalOn") private var renewalOn = false
    @AppStorage("requireFaceID") private var requireFaceID = true

    private let privacy = PrivacyStore.shared

    @State private var lowText = ""
    @State private var pendingLanguage: String?
    @State private var showRestartAlert = false
    @State private var showBackup = false
    @State private var showBudgets = false
    @State private var pickingFolder = false
    @State private var showDenied = false
    @State private var testSent = false
    @State private var now = Date()

    // MARK: - Bindings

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

    private var hideAllBinding: Binding<Bool> {
        Binding(get: { privacy.allHidden }, set: { privacy.setAll(hidden: $0) })
    }
    
    private var faceIDBinding: Binding<Bool> {
        Binding(
            get: { requireFaceID },
            set: { on in
                if on {
                    requireFaceID = true
                } else {
                    Task { @MainActor in
                        if await Biometric.authenticate(reason: tr("Turn off the Face ID check")) {
                            requireFaceID = false
                        }
                    }
                }
            })
    }

    private var renewalBinding: Binding<Bool> {
        Binding(
            get: { renewalOn },
            set: { on in
                if on {
                    Task {
                        let ok = await Renewal.requestAuthorization()
                        renewalOn = ok
                        showDenied = !ok
                        if ok { await Renewal.reschedule() }
                    }
                } else {
                    renewalOn = false
                    Task { await Renewal.reschedule() }
                }
            })
    }
    

    // MARK: - Text helpers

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

    private func timeLeft(until date: Date) -> String {
        let s = date.timeIntervalSince(now)
        if s <= 0 { return tr("Expired") }
        let f = DateComponentsFormatter()
        f.allowedUnits = [.day, .hour, .minute]
        f.unitsStyle = .full
        f.maximumUnitCount = 2
        var cal = Calendar.current
        cal.locale = AppLang.locale
        f.calendar = cal
        return f.string(from: s) ?? ""
    }

    // MARK: - Body

    var body: some View {
        let info = Renewal.info()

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
                Toggle(isOn: hideAllBinding) {
                    rowLabel("Hide all amounts", "eye.slash.fill", placePalette[4])
                }
                .tint(accentTeal)

                Toggle(isOn: faceIDBinding) {
                    rowLabel("Require Face ID to show amounts", "faceid", incomeColors)
                }
                .tint(accentTeal)

                if !privacy.overrides.isEmpty {
                    Text(String(format: tr("Amounts set one by one: %lld"), privacy.overrides.count))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Privacy")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Tap any amount to hide or show only that one. The eye on Wallets hides or shows everything.")
                    Text("Hiding needs nothing. To show an amount you use Face ID (or your passcode). After a successful check you can show amounts freely for 30 seconds.")
                }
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
                Toggle(isOn: renewalBinding) {
                    rowLabel("Remind me to reinstall", "arrow.triangle.2.circlepath", expenseColors)
                }
                .tint(accentTeal)

                infoRow("Installed from Xcode on",
                        info.installedOn.shown(date: .abbreviated, time: .shortened))

                VStack(alignment: .leading, spacing: 2) {
                    infoRow("Stops working on",
                            info.expiresOn.shown(date: .abbreviated, time: .shortened))
                    Text(tr(info.estimated ? "Estimated (7 days after install)" : "From the app's signing profile"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                infoRow("Time left", timeLeft(until: info.expiresOn),
                        color: info.expiresOn.timeIntervalSince(now) < 86400
                            ? Color(red: 0.85, green: 0.36, blue: 0.46) : nil)

                if renewalOn {
                    Button {
                        Task { await Renewal.sendTest(); testSent = true }
                    } label: {
                        rowLabel("Send a test reminder", "paperplane.fill", transferColors)
                            .foregroundStyle(.primary)
                    }
                }
            } header: {
                Text("App renewal")
            } footer: {
                Text("A free Apple ID app stops after 7 days. You get one reminder a day before, then one every hour during the last day and after it stops, until you run the app from Xcode again.")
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
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { now = $0 }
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
        .alert(tr("Notifications are off"), isPresented: $showDenied) {
            Button(tr("Open Settings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text(tr("Turn on notifications for this app in iPhone Settings."))
        }
        .alert(tr("Test reminder sent. It arrives in a few seconds."), isPresented: $testSent) {
            Button("OK", role: .cancel) {}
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

    // MARK: - Pieces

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

    private func infoRow(_ title: LocalizedStringKey, _ value: String, color: Color? = nil) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .font(.subheadline)
                .foregroundStyle(color ?? Color.secondary)
                .multilineTextAlignment(.trailing)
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
