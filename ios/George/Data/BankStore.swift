import Foundation
import Observation
import SwiftUI

/// The single in-memory store. Loads MockData.json at launch. Every screen reads and mutates data through here.
@Observable
final class BankStore {
    var customer: Customer
    var accounts: [Account]
    var cards: [PaymentCard]
    var transactions: [Transaction]
    var investments: [Investment]
    var contacts: [Contact]
    var messages: [BankerMessage]
    var tips: [Tip]

    init() {
        let seed = Seed.load()
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        func date(_ daysAgo: Int, _ hour: Int) -> Date {
            let day = cal.date(byAdding: .day, value: -daysAgo, to: today) ?? today
            return cal.date(byAdding: .hour, value: hour, to: day) ?? day
        }
        customer = seed.customer
        accounts = seed.accounts
        cards = seed.cards
        investments = seed.investments
        contacts = seed.contacts
        tips = seed.tips
        transactions = seed.transactions.map { s in
            Transaction(id: s.id, accountId: s.accountId, title: s.title, category: s.category, amount: s.amount,
                        currency: s.currency, date: date(s.daysAgo, s.hour), kind: s.kind,
                        counterpartyAccount: s.counterpartyAccount, variableSymbol: s.variableSymbol,
                        message: s.message, note: s.note, pending: s.pending, cardId: s.cardId, receipt: s.receipt)
        }.sorted { $0.date > $1.date }
        messages = seed.messages.map { m in
            BankerMessage(id: m.id, from: m.from, text: m.text, date: date(m.daysAgo, m.hour), unread: m.unread)
        }
    }

    // MARK: Queries

    var mainAccount: Account { accounts.first { $0.kind == .current } ?? accounts[0] }

    func account(_ id: String) -> Account? { accounts.first { $0.id == id } }
    func card(_ id: String) -> PaymentCard? { cards.first { $0.id == id } }
    func transaction(_ id: String) -> Transaction? { transactions.first { $0.id == id } }

    func transactions(for accountId: String) -> [Transaction] {
        transactions.filter { $0.accountId == accountId }
    }

    func cards(for accountId: String) -> [PaymentCard] { cards.filter { $0.accountId == accountId } }

    /// Sum of outgoing (as positive number) / incoming in the current calendar month, current accounts only.
    var monthSpending: Decimal {
        thisMonth.filter { $0.amount < 0 }.reduce(0) { $0 - $1.amount }
    }
    var monthIncome: Decimal {
        thisMonth.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount }
    }
    var topCategory: (Category, Decimal)? {
        var sums: [Category: Decimal] = [:]
        for t in thisMonth where t.amount < 0 { sums[t.category, default: 0] -= t.amount }
        return sums.max { $0.value < $1.value }.map { ($0.key, $0.value) }
    }
    private var thisMonth: [Transaction] {
        let cal = Calendar.current
        return transactions.filter { $0.accountId == mainAccount.id && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
    }

    // MARK: Mutations

    /// Sends a domestic payment from `accountId`. Lowers the balance and inserts a pending transaction on top.
    @discardableResult
    func sendPayment(from accountId: String, to counterparty: String, name: String, amount: Decimal,
                     variableSymbol: String?, message: String?, note: String?) -> Transaction {
        let tx = Transaction(id: "tx-\(UUID().uuidString.prefix(8))", accountId: accountId,
                             title: name.isEmpty ? counterparty : name, category: .ostatni, amount: -amount,
                             currency: "CZK", date: Date(), kind: .transfer, counterpartyAccount: counterparty,
                             variableSymbol: variableSymbol, message: message, note: note, pending: true, cardId: nil)
        transactions.insert(tx, at: 0)
        if let i = accounts.firstIndex(where: { $0.id == accountId }) { accounts[i].balance -= amount }
        return tx
    }

    func setBlocked(_ blocked: Bool, cardId: String) {
        if let i = cards.firstIndex(where: { $0.id == cardId }) { cards[i].blocked = blocked }
    }

    func updateCard(_ card: PaymentCard) {
        if let i = cards.firstIndex(where: { $0.id == card.id }) { cards[i] = card }
    }

    func updateNote(_ note: String?, transactionId: String) {
        if let i = transactions.firstIndex(where: { $0.id == transactionId }) { transactions[i].note = note }
    }

    func markMessagesRead() {
        for i in messages.indices { messages[i].unread = false }
    }
}

// MARK: Seed file format (dates are relative: daysAgo + hour, so "Dnes" and "Včera" always make sense)

private struct Seed: Decodable {
    var customer: Customer
    var accounts: [Account]
    var cards: [PaymentCard]
    var transactions: [SeedTransaction]
    var investments: [Investment]
    var contacts: [Contact]
    var messages: [SeedMessage]
    var tips: [Tip]

    struct SeedTransaction: Decodable {
        var id: String, accountId: String, title: String, category: Category, amount: Decimal, currency: String
        var daysAgo: Int, hour: Int, kind: Transaction.Kind
        var counterpartyAccount: String?, variableSymbol: String?, message: String?, note: String?
        var pending: Bool, cardId: String?
        var receipt: Receipt?
    }
    struct SeedMessage: Decodable {
        var id: String, from: String, text: String, daysAgo: Int, hour: Int, unread: Bool
    }

    static func load() -> Seed {
        guard let url = Bundle.main.url(forResource: "MockData", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { fatalError("MockData.json missing from bundle") }
        do { return try JSONDecoder().decode(Seed.self, from: data) }
        catch { fatalError("MockData.json invalid: \(error)") }
    }
}
