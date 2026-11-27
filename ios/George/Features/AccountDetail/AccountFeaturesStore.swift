import Foundation
import Observation

struct StandingOrder: Identifiable, Hashable {
    var id = UUID().uuidString
    var accountId: String
    var name: String
    var counterparty: String
    var amount: Decimal
    var frequency: Frequency
    var nextDate: Date
    var variableSymbol: String
    var message: String
    var active = true

    enum Frequency: String, CaseIterable, Identifiable {
        case weekly, monthly, quarterly, yearly
        var id: String { rawValue }
        var title: String {
            switch self {
            case .weekly: return "Týdně"
            case .monthly: return "Měsíčně"
            case .quarterly: return "Čtvrtletně"
            case .yearly: return "Ročně"
            }
        }
    }
}

struct DirectDebitPermission: Identifiable, Hashable {
    var id = UUID().uuidString
    var accountId: String
    var kind: Kind
    var name: String
    var counterparty: String      // account for inkaso, "spojovací číslo" for SIPO
    var limit: Decimal?           // nil = bez limitu
    var enabled = true

    enum Kind: String, CaseIterable, Identifiable {
        case inkaso, sipo
        var id: String { rawValue }
        var title: String { self == .inkaso ? "Inkaso" : "SIPO" }
    }
}

struct RoundUpSettings: Hashable {
    var enabled = false
    var step: Decimal = 10
    var targetAccountId: String?
}

/// Feature state the shared BankStore does not hold: standing orders, direct debit permissions, round-ups, statement settings.
@Observable
final class AccountFeaturesStore {
    static let shared = AccountFeaturesStore()

    var standingOrders: [StandingOrder]
    var directDebits: [DirectDebitPermission]
    var roundUps: [String: RoundUpSettings] = ["acc-plus": RoundUpSettings(enabled: true, step: 10, targetAccountId: "acc-savings")]
    var statementFrequency: [String: String] = [:]
    var paperStatements: [String: Bool] = [:]

    init() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        func next(day: Int) -> Date {
            var comps = cal.dateComponents([.year, .month], from: today)
            comps.day = day
            let thisMonth = cal.date(from: comps) ?? today
            return thisMonth > today ? thisMonth : (cal.date(byAdding: .month, value: 1, to: thisMonth) ?? today)
        }
        standingOrders = [
            StandingOrder(accountId: "acc-plus", name: "Nájem Žižkov", counterparty: "2400123456/2010", amount: 9500,
                          frequency: .monthly, nextDate: next(day: 20), variableSymbol: "112026", message: "Nájem Žižkov"),
            StandingOrder(accountId: "acc-plus", name: "Spoření na dovolenou", counterparty: "2000145401/0800", amount: 2000,
                          frequency: .monthly, nextDate: next(day: 20), variableSymbol: "", message: "Spořicí obálka Dovolená"),
            StandingOrder(accountId: "acc-plus", name: "Kolej Jarov", counterparty: "19-1234560287/0100", amount: 3200,
                          frequency: .monthly, nextDate: next(day: 5), variableSymbol: "8812", message: "Kolej 12/2026", active: false),
        ]
        directDebits = [
            DirectDebitPermission(accountId: "acc-plus", kind: .inkaso, name: "O2 Czech Republic", counterparty: "1234500000/0300", limit: 1000),
            DirectDebitPermission(accountId: "acc-plus", kind: .inkaso, name: "Pražská energetika", counterparty: "1900000123/0100", limit: nil, enabled: false),
            DirectDebitPermission(accountId: "acc-plus", kind: .sipo, name: "SIPO Česká pošta", counterparty: "4412078351", limit: 2500),
        ]
    }

    func orders(for accountId: String) -> [StandingOrder] { standingOrders.filter { $0.accountId == accountId } }

    func save(_ order: StandingOrder) {
        if let i = standingOrders.firstIndex(where: { $0.id == order.id }) { standingOrders[i] = order }
        else { standingOrders.append(order) }
    }

    func delete(_ orderId: String) { standingOrders.removeAll { $0.id == orderId } }

    func debits(for accountId: String) -> [DirectDebitPermission] { directDebits.filter { $0.accountId == accountId } }

    func save(_ debit: DirectDebitPermission) {
        if let i = directDebits.firstIndex(where: { $0.id == debit.id }) { directDebits[i] = debit }
        else { directDebits.append(debit) }
    }

    func deleteDebit(_ id: String) { directDebits.removeAll { $0.id == id } }

    func roundUp(for accountId: String) -> RoundUpSettings { roundUps[accountId] ?? RoundUpSettings() }

    /// Money that round-ups put aside from this month's card payments.
    func roundUpTotal(for accountId: String, in transactions: [Transaction]) -> Decimal {
        let settings = roundUp(for: accountId)
        guard settings.enabled else { return 0 }
        let cal = Calendar.current
        return transactions
            .filter { $0.kind == .card && $0.amount < 0 && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(Decimal(0)) { $0 + Self.roundUp(-$1.amount, step: settings.step) }
    }

    static func roundUp(_ value: Decimal, step: Decimal) -> Decimal {
        guard step > 0 else { return 0 }
        var quotient = value / step
        var rounded = Decimal()
        NSDecimalRound(&rounded, &quotient, 0, .up)
        return rounded * step - value
    }
}
