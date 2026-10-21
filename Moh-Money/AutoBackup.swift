//
//  AutoBackup.swift
//  Moh-Money
//
//  Created by Mohammed on 21/10/2026.
//

import SwiftUI
import SwiftData

/// Saves a backup file into a folder chosen by the user, replacing the previous file
enum AutoBackup {
    static let fileName = "My-Money-Backup.json"
    private static let d = UserDefaults.standard

    static var isOn: Bool { d.bool(forKey: "autoBackupOn") }
    static var hasFolder: Bool { d.data(forKey: "autoBackupBookmark") != nil }

    /// Remembers the chosen folder
    static func saveFolder(_ url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let data = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        d.set(data, forKey: "autoBackupBookmark")
        d.set(url.lastPathComponent, forKey: "autoBackupFolder")
        d.removeObject(forKey: "autoBackupError")
    }

    /// Writes the backup now. Returns true on success.
    @discardableResult
    static func run(context: ModelContext) -> Bool {
        guard let data = d.data(forKey: "autoBackupBookmark") else {
            d.set(tr("Choose a folder first."), forKey: "autoBackupError")
            return false
        }
        do {
            var stale = false
            let folder = try URL(resolvingBookmarkData: data, options: [],
                                 relativeTo: nil, bookmarkDataIsStale: &stale)
            let access = folder.startAccessingSecurityScopedResource()
            defer { if access { folder.stopAccessingSecurityScopedResource() } }

            let file = try BackupFile.make(from: context)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let bytes = try encoder.encode(file)
            try bytes.write(to: folder.appendingPathComponent(fileName), options: .atomic)

            if stale,
               let fresh = try? folder.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
                d.set(fresh, forKey: "autoBackupBookmark")
            }

            let now = Date().timeIntervalSince1970
            d.set(now, forKey: "autoBackupLast")
            d.set(now, forKey: "lastBackup")
            d.removeObject(forKey: "autoBackupError")
            return true
        } catch {
            d.set(error.localizedDescription, forKey: "autoBackupError")
            return false
        }
    }

    /// Runs once per day (the first time the app is opened that day)
    static func runIfDue(context: ModelContext) {
        guard isOn, hasFolder else { return }
        let last = Date(timeIntervalSince1970: d.double(forKey: "autoBackupLast"))
        if !Calendar.current.isDateInToday(last) { run(context: context) }
    }
}
