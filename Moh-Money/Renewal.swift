//
//  Renewal.swift
//  Moh-Money
//
//  Created by Mohammed on 28/10/2026.
//

import SwiftUI
import UserNotifications

struct RenewalInfo {
    let installedOn: Date
    let expiresOn: Date
    /// true when the signing profile could not be read and the date is install + 7 days
    let estimated: Bool
}

/// Shows notifications even while the app is open (needed for the test reminder)
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

enum Renewal {
    static let prefix = "renew-"
    private static let defaults = UserDefaults.standard

    /// Any date before this is treated as "not set" (iOS stores 1 Jan 1970 on app files)
    private static let earliestValid = Date(timeIntervalSince1970: 1_577_836_800)   // 1 Jan 2020

    static var isOn: Bool { defaults.bool(forKey: "renewalOn") }

    // MARK: - Signing profile (read once per launch)

    private static let profile: (created: Date?, expires: Date?) = {
        guard let path = Bundle.main.path(forResource: "embedded", ofType: "mobileprovision"),
              let data = FileManager.default.contents(atPath: path),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8)),
              start.lowerBound < end.upperBound
        else { return (nil, nil) }
        let xml = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let obj = try? PropertyListSerialization.propertyList(from: xml, options: [], format: nil) as? [String: Any]
        else { return (nil, nil) }
        return (obj["CreationDate"] as? Date, obj["ExpirationDate"] as? Date)
    }()

    // MARK: - Detecting a new install

    /// The folder name iOS gives each installed copy of the app. It changes on every install.
    private static var installFolder: String {
        let parts = Bundle.main.bundleURL.pathComponents
        if let i = parts.firstIndex(of: "Application"), i + 1 < parts.count { return parts[i + 1] }
        return Bundle.main.bundlePath
    }

    /// Last-changed time of the app's executable (changes when the app is rebuilt)
    private static var executableStamp: Int {
        guard let url = Bundle.main.executableURL,
              let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        else { return 0 }
        return Int(date.timeIntervalSince1970)
    }

    private static var signature: String { "\(installFolder)|\(executableStamp)" }

    /// Saves the install date when this is a new install. Called on every launch.
    static func recordLaunch() {
        let saved = Date(timeIntervalSince1970: defaults.double(forKey: "installDate"))
        if defaults.string(forKey: "installSignature") != signature || saved < earliestValid {
            defaults.set(signature, forKey: "installSignature")
            defaults.set(Date().timeIntervalSince1970, forKey: "installDate")
        }
        defaults.set(Date().timeIntervalSince1970, forKey: "lastRun")
    }

    // MARK: - Dates shown in Settings

    static func info() -> RenewalInfo {
        var installed = Date(timeIntervalSince1970: defaults.double(forKey: "installDate"))
        if installed < earliestValid || installed > Date() { installed = Date() }

        if let expires = profile.expires, expires > earliestValid, expires > installed {
            return RenewalInfo(installedOn: installed, expiresOn: expires, estimated: false)
        }
        return RenewalInfo(installedOn: installed, expiresOn: installed.addingTimeInterval(7 * 86400), estimated: true)
    }

    // MARK: - Notifications

    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Removes the old reminders, then schedules new ones from the current stop date
    static func reschedule() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
        let delivered = await center.deliveredNotifications()
        center.removeDeliveredNotifications(withIdentifiers: delivered.map(\.request.identifier).filter { $0.hasPrefix(prefix) })

        guard isOn else { return }
        let expiry = info().expiresOn
        var plan: [(date: Date, title: String, body: String)] = []

        // 1. one day before it stops
        plan.append((expiry - 86400, tr("Reinstall tomorrow"),
                     tr("Stops in about 24 hours. Connect your iPhone and run the app from Xcode.")))
        // 2. every hour during the last day
        for h in stride(from: 23, through: 1, by: -1) {
            plan.append((expiry - Double(h) * 3600, tr("Reinstall now"),
                         String(format: tr("Hours left: %lld. Run the app from Xcode now."), h)))
        }
        // 3. every hour after it stops, until you run it again
        for k in 0..<36 {
            plan.append((expiry + Double(k) * 3600, tr("The app has stopped"),
                         tr("Run it from Xcode to use it again.")))
        }

        let now = Date().addingTimeInterval(5)
        for (i, item) in plan.enumerated() where item.date > now {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: item.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "\(prefix)\(i)", content: content, trigger: trigger))
        }
    }

    /// A reminder in 3 seconds, to check that notifications work
    static func sendTest() async {
        let content = UNMutableNotificationContent()
        content.title = tr("Test reminder")
        content.body = tr("This is how the reminders will look.")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "\(prefix)test", content: content, trigger: trigger))
    }
}
