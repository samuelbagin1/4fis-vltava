import Foundation

/// One slice of the monthly breakdown (a spending category, or an income source).
struct PrehledBreakdownGroup: Identifiable, Hashable {
    var id: String
    var title: String
    var icon: String
    var accent: String
    var total: Decimal
    var transactions: [Transaction]
    var category: Category?
}

enum PrehledBreakdownMode: String, Hashable, CaseIterable {
    case spending, income

    var title: String { self == .spending ? "Výdaje" : "Příjmy" }
}

extension BankStore {
    /// Mock credit limit of the credit card product (not in the seed data).
    static let prehledCreditLimit: Decimal = 30_000

    /// Transactions of the main current account in the current calendar month.
    var prehledMonthTransactions: [Transaction] {
        let cal = Calendar.current
        return transactions.filter {
            $0.accountId == mainAccount.id && cal.isDate($0.date, equalTo: Date(), toGranularity: .month)
        }
    }

    /// Expenses grouped by category, or income grouped by sender. Largest first.
    func prehledBreakdown(_ mode: PrehledBreakdownMode) -> [PrehledBreakdownGroup] {
        let items = prehledMonthTransactions.filter { mode == .spending ? $0.amount < 0 : $0.amount > 0 }
        var groups: [String: PrehledBreakdownGroup] = [:]
        for t in items {
            let key = mode == .spending ? t.category.rawValue : t.title
            var g = groups[key] ?? PrehledBreakdownGroup(
                id: key,
                title: mode == .spending ? t.category.title : t.title,
                icon: t.category.icon,
                accent: mode == .spending ? t.category.accent : "lime",
                total: 0, transactions: [],
                category: mode == .spending ? t.category : nil)
            g.total += t.amount < 0 ? -t.amount : t.amount
            g.transactions.append(t)
            groups[key] = g
        }
        return groups.values.sorted { $0.total > $1.total }
    }

    /// Five newest transactions across the accounts shown on Přehled.
    func prehledRecent(_ limit: Int = 5) -> [Transaction] {
        Array(transactions.sorted { $0.date > $1.date }.prefix(limit))
    }

    /// Available credit on a credit product.
    func prehledAvailableCredit(_ account: Account) -> Decimal {
        let used = account.balance < 0 ? -account.balance : 0
        return Self.prehledCreditLimit - used
    }

    /// Performance in percent for the investment product, matched by product name.
    func prehledInvestmentChange(_ account: Account) -> Decimal? {
        investments.first { $0.name == account.product }?.change
    }

    // MARK: Terminal payment demo

    /// Basket the next simulated terminal payment will use. Rotates so every demo run looks different.
    var prehledNextTerminalBasket: PrehledTerminalBasket {
        let done = transactions.filter { $0.id.hasPrefix("tx-term-") }.count
        return PrehledTerminalBasket.all[done % PrehledTerminalBasket.all.count]
    }

    /// The card the demo pays with: first unblocked debit card, else any card.
    var prehledTerminalCard: PaymentCard? {
        cards.first { $0.kind == .debit && !$0.blocked } ?? cards.first { !$0.blocked }
    }

    /// Simulates tapping the card on a shop terminal: the terminal sends the line items with the payment,
    /// so the new card transaction arrives with its receipt. Lowers the card account balance. Returns the transaction.
    @discardableResult
    func prehledTerminalPayment() -> Transaction {
        let basket = prehledNextTerminalBasket
        let card = prehledTerminalCard
        let accountId = card?.accountId ?? mainAccount.id
        let receipt = Receipt(store: basket.store, branch: basket.branch,
                              receiptNumber: String(format: "%04d/%04d", Int.random(in: 100...999), Int.random(in: 1...9999)),
                              terminalId: basket.terminalId, cashier: basket.cashier, items: basket.items)
        let tx = Transaction(id: "tx-term-\(UUID().uuidString.prefix(8))", accountId: accountId, title: basket.store,
                             category: basket.category, amount: -receipt.total, currency: "CZK", date: Date(), kind: .card,
                             counterpartyAccount: nil, variableSymbol: nil, message: nil, note: nil, pending: true,
                             cardId: card?.id, receipt: receipt)
        transactions.insert(tx, at: 0)
        if let i = accounts.firstIndex(where: { $0.id == accountId }) { accounts[i].balance -= receipt.total }
        return tx
    }
}

/// Fake shop baskets for the terminal demo. Prices include VAT.
struct PrehledTerminalBasket {
    var store: String
    var branch: String
    var terminalId: String
    var cashier: String?
    var category: Category
    var items: [ReceiptItem]

    var total: Decimal { items.reduce(0) { $0 + $1.total } }

    static let all: [PrehledTerminalBasket] = [
        PrehledTerminalBasket(store: "Albert", branch: "Praha 2 – náměstí Míru 9", terminalId: "T-48877", cashier: "Pokladna 1",
                              category: .potraviny, items: [
            ReceiptItem(name: "Rohlík tukový", quantity: 6, unit: "ks", unitPrice: Decimal(string: "3.90")!, vatRate: 12),
            ReceiptItem(name: "Mléko polotučné 1 l", quantity: 1, unit: "ks", unitPrice: Decimal(string: "24.90")!, vatRate: 12),
            ReceiptItem(name: "Káva zrnková 250 g", quantity: 1, unit: "ks", unitPrice: Decimal(string: "129.90")!, vatRate: 12),
            ReceiptItem(name: "Croissant máslový", quantity: 2, unit: "ks", unitPrice: Decimal(string: "19.90")!, vatRate: 12),
            ReceiptItem(name: "Pomeranče", quantity: Decimal(string: "1.12")!, unit: "kg", unitPrice: Decimal(string: "44.90")!, vatRate: 12),
            ReceiptItem(name: "Coca-Cola 0,5 l", quantity: 1, unit: "ks", unitPrice: Decimal(string: "32.90")!, vatRate: 21),
        ]),
        PrehledTerminalBasket(store: "Costa Coffee", branch: "Praha 1 – Na Příkopě 15", terminalId: "T-10342", cashier: nil,
                              category: .restaurace, items: [
            ReceiptItem(name: "Cappuccino velké", quantity: 1, unit: "ks", unitPrice: 95, vatRate: 12),
            ReceiptItem(name: "Muffin borůvkový", quantity: 1, unit: "ks", unitPrice: 59, vatRate: 12),
        ]),
        PrehledTerminalBasket(store: "dm drogerie", branch: "Praha 1 – Václavské náměstí 48", terminalId: "T-61702", cashier: "Pokladna 2",
                              category: .zdravi, items: [
            ReceiptItem(name: "Sprchový gel 250 ml", quantity: 2, unit: "ks", unitPrice: Decimal(string: "49.90")!, vatRate: 21),
            ReceiptItem(name: "Krém na ruce 100 ml", quantity: 1, unit: "ks", unitPrice: Decimal(string: "79.90")!, vatRate: 21),
            ReceiptItem(name: "Papírové kapesníky 10 ks", quantity: 1, unit: "ks", unitPrice: Decimal(string: "34.90")!, vatRate: 21),
        ]),
    ]
}
