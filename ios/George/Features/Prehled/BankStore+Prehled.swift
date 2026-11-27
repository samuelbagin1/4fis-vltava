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
}
