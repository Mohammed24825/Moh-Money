//
//  BackupView.swift
//  Moh-Money
//
//  Created by Mohammed on 18/10/2026.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

// MARK: - File format

struct BackupFile: Codable {
    var version = 1
    var exportedAt = Date()
    var accounts: [A] = []
    var moneyTxs: [M] = []
    var savings: [S] = []
    var savingTxs: [ST] = []
    /// Optional, so backups made before debts existed still open
    var debts: [D]?
    var debtPayments: [DP]?

    struct A: Codable {
        var name: String
        var icon: String
        var isCash: Bool
        var createdAt: Date
    }
    struct M: Codable {
        var amount: Double
        var isIncome: Bool
        var title: String
        var party: String
        var category: String
        var date: Date
        var isTransfer: Bool
        var account: Int?
    }
    struct S: Codable {
        var name: String
        var icon: String
        var unit: String
        var rate: Double
        var createdAt: Date
    }
    struct ST: Codable {
        var quantity: Double
        var unitPrice: Double
        var isIn: Bool
        var kind: String
        var date: Date
        var note: String
        var saving: Int?
        var moneyTx: Int?
    }
    struct D: Codable {
        var person: String
        var isBorrowed: Bool
        var amount: Double
        var date: Date
        var dueDate: Date?
        var note: String
        var createdAt: Date
        var moneyTx: Int?
    }
    struct DP: Codable {
        var amount: Double
        var date: Date
        var note: String
        var debt: Int?
        var moneyTx: Int?
    }

    /// Reads everything from the app into a backup
    static func make(from context: ModelContext) throws -> BackupFile {
        let accs = try context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.createdAt)]))
        let txs = try context.fetch(FetchDescriptor<MoneyTx>(sortBy: [SortDescriptor(\.date)]))
        let sav = try context.fetch(FetchDescriptor<Saving>(sortBy: [SortDescriptor(\.createdAt)]))
        let sTxs = try context.fetch(FetchDescriptor<SavingTx>(sortBy: [SortDescriptor(\.date)]))
        let dbts = try context.fetch(FetchDescriptor<Debt>(sortBy: [SortDescriptor(\.createdAt)]))
        let pays = try context.fetch(FetchDescriptor<DebtPayment>(sortBy: [SortDescriptor(\.date)]))

        let accIndex = Dictionary(uniqueKeysWithValues:
            accs.enumerated().map { ($0.element.persistentModelID, $0.offset) })
        let txIndex = Dictionary(uniqueKeysWithValues:
            txs.enumerated().map { ($0.element.persistentModelID, $0.offset) })
        let savIndex = Dictionary(uniqueKeysWithValues:
            sav.enumerated().map { ($0.element.persistentModelID, $0.offset) })
        let debtIndex = Dictionary(uniqueKeysWithValues:
            dbts.enumerated().map { ($0.element.persistentModelID, $0.offset) })

        var f = BackupFile()
        f.accounts = accs.map {
            A(name: $0.name, icon: $0.icon, isCash: $0.isCash, createdAt: $0.createdAt)
        }
        f.moneyTxs = txs.map {
            M(amount: $0.amount, isIncome: $0.isIncome, title: $0.title, party: $0.party,
              category: $0.category, date: $0.date, isTransfer: $0.isTransfer,
              account: $0.account.flatMap { accIndex[$0.persistentModelID] })
        }
        f.savings = sav.map {
            S(name: $0.name, icon: $0.icon, unit: $0.unit, rate: $0.rate, createdAt: $0.createdAt)
        }
        f.savingTxs = sTxs.map {
            ST(quantity: $0.quantity, unitPrice: $0.unitPrice, isIn: $0.isIn, kind: $0.kind,
               date: $0.date, note: $0.note,
               saving: $0.saving.flatMap { savIndex[$0.persistentModelID] },
               moneyTx: $0.moneyTx.flatMap { txIndex[$0.persistentModelID] })
        }
        f.debts = dbts.map {
            D(person: $0.person, isBorrowed: $0.isBorrowed, amount: $0.amount, date: $0.date,
              dueDate: $0.dueDate, note: $0.note, createdAt: $0.createdAt,
              moneyTx: $0.moneyTx.flatMap { txIndex[$0.persistentModelID] })
        }
        f.debtPayments = pays.map {
            DP(amount: $0.amount, date: $0.date, note: $0.note,
               debt: $0.debt.flatMap { debtIndex[$0.persistentModelID] },
               moneyTx: $0.moneyTx.flatMap { txIndex[$0.persistentModelID] })
        }
        return f
    }

    /// Deletes the current data and loads this backup
    func restore(into context: ModelContext) throws {
        for x in try context.fetch(FetchDescriptor<DebtPayment>()) { context.delete(x) }
        for x in try context.fetch(FetchDescriptor<Debt>()) { context.delete(x) }
        for x in try context.fetch(FetchDescriptor<SavingTx>()) { context.delete(x) }
        for x in try context.fetch(FetchDescriptor<Saving>()) { context.delete(x) }
        for x in try context.fetch(FetchDescriptor<MoneyTx>()) { context.delete(x) }
        for x in try context.fetch(FetchDescriptor<Account>()) { context.delete(x) }

        let accs: [Account] = accounts.map { a in
            let o = Account(name: a.name, icon: a.icon, isCash: a.isCash)
            o.createdAt = a.createdAt
            context.insert(o)
            return o
        }
        let txs: [MoneyTx] = moneyTxs.map { m in
            let o = MoneyTx(amount: m.amount, isIncome: m.isIncome, title: m.title, party: m.party,
                            category: m.category, date: m.date, isTransfer: m.isTransfer)
            context.insert(o)
            if let i = m.account, accs.indices.contains(i) { o.account = accs[i] }
            return o
        }
        let sav: [Saving] = savings.map { s in
            let o = Saving(name: s.name, icon: s.icon, unit: s.unit)
            o.rate = s.rate
            o.createdAt = s.createdAt
            context.insert(o)
            return o
        }
        for e in savingTxs {
            let o = SavingTx(quantity: e.quantity, unitPrice: e.unitPrice, isIn: e.isIn,
                             kind: e.kind, date: e.date, note: e.note)
            context.insert(o)
            if let i = e.saving, sav.indices.contains(i) { o.saving = sav[i] }
            if let i = e.moneyTx, txs.indices.contains(i) { o.moneyTx = txs[i] }
        }

        let dbts: [Debt] = (debts ?? []).map { d in
            let o = Debt(person: d.person, isBorrowed: d.isBorrowed, amount: d.amount, date: d.date,
                         dueDate: d.dueDate, note: d.note)
            o.createdAt = d.createdAt
            context.insert(o)
            if let i = d.moneyTx, txs.indices.contains(i) { o.moneyTx = txs[i] }
            return o
        }
        for p in debtPayments ?? [] {
            let o = DebtPayment(amount: p.amount, date: p.date, note: p.note)
            context.insert(o)
            if let i = p.debt, dbts.indices.contains(i) { o.debt = dbts[i] }
            if let i = p.moneyTx, txs.indices.contains(i) { o.moneyTx = txs[i] }
        }
        try context.save()
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Screen

struct BackupView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lastBackup") private var lastBackup = 0.0

    @State private var doc = BackupDocument(data: Data())
    @State private var exporting = false
    @State private var importing = false
    @State private var pendingBackup: BackupFile?
    @State private var message: String?
    @State private var csvURL: URL?

    private var lastText: String {
        guard lastBackup > 0 else { return tr("No backup yet") }
        let d = Date(timeIntervalSince1970: lastBackup)
        return String(format: tr("Last backup: %@"), d.shown(date: .abbreviated, time: .shortened))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        prepareExport()
                    } label: {
                        Label("Export backup", systemImage: "square.and.arrow.up")
                    }
                    .fileExporter(isPresented: $exporting, document: doc, contentType: .json,
                                  defaultFilename: "My-Money-Backup") { result in
                        if case .success = result {
                            lastBackup = Date().timeIntervalSince1970
                            message = tr("Backup saved.")
                        }
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Save a copy of all your data to Files or iCloud Drive.")
                        Text(lastText)
                    }
                }
                .glassRow()

                Section {
                    Button(role: .destructive) {
                        importing = true
                    } label: {
                        Label("Restore from backup", systemImage: "arrow.counterclockwise")
                    }
                    .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                        readPickedFile(result)
                    }
                } footer: {
                    Text("Choose a backup file. It will replace all current data.")
                }
                .glassRow()

                Section {
                    if let url = csvURL {
                        ShareLink(item: url) {
                            Label("Export to CSV", systemImage: "tablecells")
                        }
                    }
                } footer: {
                    Text("A spreadsheet of all records that opens in Excel or Numbers.")
                }
                .glassRow()
            }
            .calmScreen()
            .onAppear { csvURL = makeCSV() }
            .navigationTitle("Backup and restore")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .alert(tr("Replace all data?"), isPresented: Binding(
                get: { pendingBackup != nil },
                set: { if !$0 { pendingBackup = nil } })) {
                Button(tr("Restore"), role: .destructive) {
                    if let f = pendingBackup { runRestore(f) }
                    pendingBackup = nil
                }
                Button(tr("Cancel"), role: .cancel) { pendingBackup = nil }
            } message: {
                Text(tr("This will delete the current data and restore the backup. This can't be undone."))
            }
            .alert(message ?? "", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func makeCSV() -> URL? {
        guard let txs = try? context.fetch(FetchDescriptor<MoneyTx>(sortBy: [SortDescriptor(\.date)]))
        else { return nil }

        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd HH:mm"

        func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }

        var lines = ["Date,Place,Type,Category,Who,Note,Amount"]
        for t in txs {
            let type: String
            if t.isTransfer {
                switch t.title {
                case "Savings": type = "Savings"
                case "Debt": type = "Debt"
                case "Adjustment": type = "Adjustment"
                default: type = "Transfer"
                }
            } else {
                type = t.isIncome ? "Income" : "Expense"
            }
            let signed = t.isIncome ? t.amount : -t.amount
            lines.append([df.string(from: t.date), q(t.account?.name ?? ""), type,
                          q(t.category), q(t.party), q(t.title), String(signed)].joined(separator: ","))
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("My-Money-Records.csv")
        do {
            try ("\u{FEFF}" + lines.joined(separator: "\n")).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    private func prepareExport() {
        do {
            let file = try BackupFile.make(from: context)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            doc = BackupDocument(data: try encoder.encode(file))
            exporting = true
        } catch {
            message = error.localizedDescription
        }
    }

    private func readPickedFile(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }

        if let data = try? Data(contentsOf: url),
           let file = try? JSONDecoder().decode(BackupFile.self, from: data) {
            pendingBackup = file
        } else {
            message = tr("Could not read this file.")
        }
    }

    private func runRestore(_ file: BackupFile) {
        do {
            try file.restore(into: context)
            message = tr("Data restored.")
        } catch {
            message = error.localizedDescription
        }
    }
}
