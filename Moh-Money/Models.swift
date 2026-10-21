//
//  Models.swift
//  Moh-Money
//
//  Created by Mohammed on 17/10/2026.
//

import Foundation
import SwiftData

@Model
final class Account {
    var name: String
    var icon: String
    var isCash: Bool
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \MoneyTx.account)
    var transactions: [MoneyTx] = []

    init(name: String, icon: String, isCash: Bool = false) {
        self.name = name
        self.icon = icon
        self.isCash = isCash
        self.createdAt = Date()
    }

    /// Current money in this place
    var balance: Double {
        let total = transactions.reduce(0.0) { $0 + ($1.isIncome ? $1.amount : -$1.amount) }
        return (total * 100).rounded() / 100
    }

    var totalReceived: Double {
        transactions.filter { $0.isIncome }.reduce(0) { $0 + $1.amount }
    }

    var totalSent: Double {
        transactions.filter { !$0.isIncome }.reduce(0) { $0 + $1.amount }
    }
}

@Model
final class MoneyTx {
    var amount: Double
    var isIncome: Bool        // true = money in, false = money out
    var title: String         // note
    var party: String         // from whom / to whom
    var category: String
    var date: Date
    var isTransfer: Bool      // transfer between my own places
    var account: Account?

    init(amount: Double, isIncome: Bool, title: String, party: String,
         category: String, date: Date, isTransfer: Bool = false) {
        self.amount = amount
        self.isIncome = isIncome
        self.title = title
        self.party = party
        self.category = category
        self.date = date
        self.isTransfer = isTransfer
    }
}

// MARK: - Savings (gold, currencies, anything stored by quantity)

@Model
final class Saving {
    var name: String
    var icon: String
    var unit: String
    var rate: Double          // current price of one unit, in pounds
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \SavingTx.saving)
    var entries: [SavingTx] = []

    init(name: String, icon: String, unit: String) {
        self.name = name
        self.icon = icon
        self.unit = unit
        self.rate = 0
        self.createdAt = Date()
    }

    /// Quantity I own now
    var quantity: Double {
        let q = entries.reduce(0.0) { $0 + ($1.isIn ? $1.quantity : -$1.quantity) }
        return (q * 10000).rounded() / 10000
    }

    /// Estimated value in pounds
    var value: Double { ((quantity * rate) * 100).rounded() / 100 }
}

@Model
final class SavingTx {
    var quantity: Double
    var unitPrice: Double
    var isIn: Bool            // true = quantity added, false = quantity taken out
    var kind: String          // "add", "buy" or "sell"
    var date: Date
    var note: String
    var saving: Saving?
    var moneyTx: MoneyTx?     // the money record in a place (buy / sell only)

    init(quantity: Double, unitPrice: Double, isIn: Bool, kind: String, date: Date, note: String) {
        self.quantity = quantity
        self.unitPrice = unitPrice
        self.isIn = isIn
        self.kind = kind
        self.date = date
        self.note = note
    }

    var total: Double { ((quantity * unitPrice) * 100).rounded() / 100 }
}
