import Foundation
import Observation

// Investment state for the Investice tab. Seeded from BankStore.investments and the pension account,
// enriched with product details that only this tab needs. Trades move money in BankStore too.

struct InvestHolding: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let share: Double             // percent of the product
    let accent: String            // Color.gAccent name
}

struct RecurringPlan: Hashable {
    var amount: Decimal
    var day: Int                  // day of month, 1...28
    var accountId: String

    var nextDate: Date { InvestDates.next(day: day) }
}

struct InvestActivity: Identifiable, Hashable {
    enum Kind { case buy, sell, plan, bonus }
    let id: String
    var date: Date
    var title: String
    var amount: Decimal           // product view: positive = money into the product
    var kind: Kind
    var pending: Bool

    var icon: String {
        switch kind {
        case .buy: return "plus"
        case .sell: return "arrow.uturn.left"
        case .plan: return "repeat"
        case .bonus: return "gift.fill"
        }
    }
}

struct InvestPoint: Identifiable, Hashable {
    let date: Date
    let value: Double
    var id: Date { date }
}

enum InvestPeriod: String, CaseIterable, Identifiable {
    case m1 = "1M", m6 = "6M", r1 = "1R", r5 = "5R", all = "Vše"
    var id: String { rawValue }

    var days: Int {
        switch self {
        case .m1: return 30
        case .m6: return 182
        case .r1: return 365
        case .r5: return 1825
        case .all: return Int.max
        }
    }
}

enum RiskProfile: String {
    case konzervativni = "Konzervativní"
    case vyvazeny = "Vyvážený"
    case dynamicky = "Dynamický"

    var text: String {
        switch self {
        case .konzervativni: return "Dáváte přednost jistotě. Hodí se vám dluhopisové fondy a konzervativní strategie."
        case .vyvazeny: return "Snesete menší výkyvy kvůli vyššímu výnosu. Hodí se vám vyvážená strategie."
        case .dynamicky: return "Investujete dlouhodobě a poklesy vás nerozhodí. Hodí se vám akciové fondy."
        }
    }
}

struct InvestProduct: Identifiable {
    enum Kind: Int, CaseIterable {
        case strategie, fond, penze
        var sectionTitle: String {
            switch self {
            case .strategie: return "George Strategie"
            case .fond: return "Podílové fondy a ETF"
            case .penze: return "Penzijní spoření"
            }
        }
    }

    let id: String
    var name: String
    var kind: Kind
    var subtitle: String
    var accent: String
    var icon: String
    var number: String
    var value: Decimal
    var invested: Decimal
    var risk: Int
    var horizon: String
    var fee: String
    var dip: Bool
    var holdingsTitle: String
    var holdings: [InvestHolding]
    var plan: RecurringPlan?
    var history: [Double]         // one value per day, aligned to InvesticeStore.historyDays
    var activity: [InvestActivity]
    var investmentId: String?     // BankStore.investments id to keep in sync
    var accountId: String?        // BankStore.accounts id to keep in sync

    var gain: Decimal { value - invested }
    var gainPercent: Decimal { invested > 0 ? gain / invested * 100 : 0 }
    var canSell: Bool { kind != .penze && value > 0 }
    var buyTitle: String { kind == .penze ? "Mimořádný příspěvek" : "Investovat" }
    var planTitle: String { kind == .penze ? "Měsíční příspěvek" : "Pravidelná investice" }
}

@Observable
final class InvesticeStore {
    static let historyDays = 2190
    static let minAmount: Decimal = 100

    let bank: BankStore
    var products: [InvestProduct]
    var riskProfile: RiskProfile?
    var riskProfileDate: Date?

    init(bank: BankStore) {
        self.bank = bank
        self.products = InvesticeSeed.products(bank: bank)
        self.riskProfile = nil
    }

    // MARK: Registry (one investment store per BankStore)

    private static var registry: [ObjectIdentifier: InvesticeStore] = [:]

    static func shared(for bank: BankStore) -> InvesticeStore {
        let key = ObjectIdentifier(bank)
        if let existing = registry[key] { return existing }
        let created = InvesticeStore(bank: bank)
        registry[key] = created
        return created
    }

    // MARK: Queries

    func product(_ id: String) -> InvestProduct? { products.first { $0.id == id } }

    var totalValue: Decimal { products.reduce(0) { $0 + $1.value } }
    var totalInvested: Decimal { products.reduce(0) { $0 + $1.invested } }
    var totalGain: Decimal { totalValue - totalInvested }
    var totalGainPercent: Decimal { totalInvested > 0 ? totalGain / totalInvested * 100 : 0 }
    var sourceAccount: Account { bank.mainAccount }
    var plans: [(InvestProduct, RecurringPlan)] { products.compactMap { p in p.plan.map { (p, $0) } } }

    /// Chart points for one product (or the whole portfolio when `productId` is nil).
    func points(for productId: String?, period: InvestPeriod) -> [InvestPoint] {
        let series: [Double]
        let live: Double
        if let productId, let p = product(productId) {
            series = p.history
            live = p.value.investDouble
        } else {
            var sum = [Double](repeating: 0, count: Self.historyDays + 1)
            for p in products { for i in sum.indices where i < p.history.count { sum[i] += p.history[i] } }
            series = sum
            live = totalValue.investDouble
        }
        guard !series.isEmpty else { return [] }
        let last = series.count - 1
        let firstNonZero = series.firstIndex { $0 > 0 } ?? 0
        let start = max(firstNonZero, period == .all ? 0 : max(0, last - period.days))
        let step = max(1, (last - start) / 90)
        var indices = Array(stride(from: start, through: last, by: step))
        if indices.last != last { indices.append(last) }
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return indices.map { i in
            InvestPoint(date: cal.date(byAdding: .day, value: i - last, to: today) ?? today,
                        value: i == last ? live : series[i])
        }
    }

    // MARK: Validation

    func buyError(_ amount: Decimal?) -> String? {
        guard let amount, amount > 0 else { return nil }
        if amount < Self.minAmount { return "Minimální částka je \(Money.format(Self.minAmount))." }
        if amount > sourceAccount.balance {
            return "Na účtu nemáte dostatek peněz. Dostupný zůstatek je \(Money.format(sourceAccount.balance))."
        }
        return nil
    }

    func sellError(_ amount: Decimal?, productId: String) -> String? {
        guard let amount, amount > 0, let p = product(productId) else { return nil }
        if amount > p.value { return "Prodat můžete nejvýše \(Money.format(p.value))." }
        if amount < Self.minAmount && amount != p.value { return "Minimální částka je \(Money.format(Self.minAmount))." }
        return nil
    }

    func planError(_ amount: Decimal?) -> String? {
        guard let amount, amount > 0 else { return nil }
        if amount < Self.minAmount { return "Minimální částka je \(Money.format(Self.minAmount))." }
        return nil
    }

    // MARK: Mutations

    /// One-off buy from the main account. Money leaves the account, the position grows.
    func buy(productId: String, amount: Decimal) {
        guard let i = products.firstIndex(where: { $0.id == productId }), buyError(amount) == nil else { return }
        let account = sourceAccount
        let p = products[i]
        let title = p.kind == .penze ? "Mimořádný příspěvek" : "Jednorázová investice"
        products[i].value += amount
        products[i].invested += amount
        products[i].activity.insert(InvestActivity(id: "ia-\(UUID().uuidString.prefix(8))", date: Date(), title: title,
                                                   amount: amount, kind: .buy, pending: true), at: 0)
        bankTransaction(accountId: account.id, product: p, amount: -amount, message: title)
        sync(products[i])
    }

    /// Sells part of a position. Money returns to the main account.
    func sell(productId: String, amount: Decimal) {
        guard let i = products.firstIndex(where: { $0.id == productId }), products[i].canSell,
              sellError(amount, productId: productId) == nil else { return }
        let account = sourceAccount
        let p = products[i]
        let ratio = p.value > 0 ? amount / p.value : 1
        products[i].invested = (p.invested - p.invested * ratio).investRounded(2)
        products[i].value = (p.value - amount).investRounded(2)
        products[i].activity.insert(InvestActivity(id: "ia-\(UUID().uuidString.prefix(8))", date: Date(), title: "Prodej",
                                                   amount: -amount, kind: .sell, pending: true), at: 0)
        bankTransaction(accountId: account.id, product: p, amount: amount, message: "Prodej investice")
        sync(products[i])
    }

    func setPlan(productId: String, amount: Decimal, day: Int) {
        guard let i = products.firstIndex(where: { $0.id == productId }) else { return }
        products[i].plan = RecurringPlan(amount: amount, day: min(max(day, 1), 28), accountId: sourceAccount.id)
    }

    func removePlan(productId: String) {
        guard let i = products.firstIndex(where: { $0.id == productId }) else { return }
        products[i].plan = nil
    }

    func saveRiskProfile(_ profile: RiskProfile) {
        riskProfile = profile
        riskProfileDate = Date()
    }

    private func bankTransaction(accountId: String, product: InvestProduct, amount: Decimal, message: String) {
        let tx = Transaction(id: "tx-inv-\(UUID().uuidString.prefix(8))", accountId: accountId, title: product.name,
                             category: amount < 0 ? .ostatni : .prijmy, amount: amount, currency: "CZK", date: Date(),
                             kind: .transfer, counterpartyAccount: product.number, variableSymbol: nil,
                             message: message, note: nil, pending: true, cardId: nil)
        bank.transactions.insert(tx, at: 0)
        if let a = bank.accounts.firstIndex(where: { $0.id == accountId }) { bank.accounts[a].balance += amount }
    }

    /// Keeps Přehled (investments and product accounts) in line with this tab.
    private func sync(_ p: InvestProduct) {
        if let iid = p.investmentId, let i = bank.investments.firstIndex(where: { $0.id == iid }) {
            bank.investments[i].value = p.value
            bank.investments[i].change = p.gainPercent.investRounded(1)
        }
        if let aid = p.accountId, let i = bank.accounts.firstIndex(where: { $0.id == aid }) {
            bank.accounts[i].balance = p.value
        }
    }
}

extension BankStore {
    /// Investment state for the Investice tab, created on first use.
    var investice: InvesticeStore { InvesticeStore.shared(for: self) }
}

// MARK: Seed

private enum InvesticeSeed {
    struct Meta {
        var kind: InvestProduct.Kind
        var subtitle: String
        var icon: String
        var number: String
        var risk: Int
        var horizon: String
        var fee: String
        var dip: Bool
        var holdingsTitle: String
        var holdings: [InvestHolding]
        var plan: (Decimal, Int)?
        var openDaysAgo: Int
        var drift: Double
        var vol: Double
        var oneOff: [(Int, Decimal)]      // (monthsAgo, amount)
        var accountId: String?
    }

    static let meta: [String: Meta] = [
        "inv-1": Meta(kind: .strategie, subtitle: "Investiční strategie · Vyvážená", icon: "chart.pie.fill",
                      number: "INV-55120", risk: 4, horizon: "5 let", fee: "1,4 % ročně", dip: true,
                      holdingsTitle: "Rozložení podle tříd aktiv",
                      holdings: [.init(name: "Akcie", share: 48, accent: "indigo"),
                                 .init(name: "Dluhopisy", share: 38, accent: "teal"),
                                 .init(name: "Nemovitostní fondy", share: 6, accent: "carrot"),
                                 .init(name: "Hotovost", share: 8, accent: "honey")],
                      plan: (1500, 15), openDaysAgo: 1095, drift: 0.00025, vol: 0.0045,
                      oneOff: [(4, 3000)], accountId: "acc-invest"),
        "inv-2": Meta(kind: .fond, subtitle: "Podílový fond · Akciový", icon: "globe.europe.africa.fill",
                      number: "INV-55121", risk: 5, horizon: "7 let", fee: "1,9 % ročně", dip: false,
                      holdingsTitle: "Rozložení podle regionů",
                      holdings: [.init(name: "Severní Amerika", share: 63, accent: "indigo"),
                                 .init(name: "Evropa", share: 19, accent: "lila"),
                                 .init(name: "Rozvíjející se trhy", share: 8, accent: "forest"),
                                 .init(name: "Japonsko", share: 6, accent: "rose"),
                                 .init(name: "Ostatní", share: 4, accent: "stone")],
                      plan: nil, openDaysAgo: 1825, drift: 0.0004, vol: 0.009,
                      oneOff: [(2, 2000), (9, 3000), (20, 2500)], accountId: nil),
        "inv-3": Meta(kind: .fond, subtitle: "Burzovně obchodovaný fond (ETF)", icon: "building.columns.fill",
                      number: "INV-55122", risk: 4, horizon: "5 let", fee: "0,2 % ročně", dip: false,
                      holdingsTitle: "Rozložení podle odvětví",
                      holdings: [.init(name: "Technologie", share: 25, accent: "teal"),
                                 .init(name: "Finance", share: 15, accent: "indigo"),
                                 .init(name: "Zdravotnictví", share: 11, accent: "rose"),
                                 .init(name: "Průmysl", share: 11, accent: "carrot"),
                                 .init(name: "Spotřební zboží", share: 10, accent: "lime"),
                                 .init(name: "Ostatní", share: 28, accent: "stone")],
                      plan: nil, openDaysAgo: 540, drift: 0.0001, vol: 0.008,
                      oneOff: [(1, 1500), (6, 3000)], accountId: nil),
    ]

    static let pensionMeta = Meta(kind: .penze, subtitle: "Doplňkové penzijní spoření · Vyvážený fond", icon: "umbrella.fill",
                                  number: "PS-778812", risk: 3, horizon: "Do 60 let", fee: "0,8 % ročně", dip: false,
                                  holdingsTitle: "Rozložení podle tříd aktiv",
                                  holdings: [.init(name: "Dluhopisy", share: 62, accent: "teal"),
                                             .init(name: "Akcie", share: 28, accent: "indigo"),
                                             .init(name: "Hotovost", share: 10, accent: "honey")],
                                  plan: (1000, 5), openDaysAgo: 2190, drift: 0.00012, vol: 0.0022,
                                  oneOff: [], accountId: nil)

    static func products(bank: BankStore) -> [InvestProduct] {
        var out: [InvestProduct] = bank.investments.map { inv in
            let m = meta[inv.id] ?? Meta(kind: .fond, subtitle: "Podílový fond", icon: "chart.bar.fill",
                                         number: "INV-\(inv.id)", risk: 4, horizon: "5 let", fee: "1,5 % ročně", dip: false,
                                         holdingsTitle: "Rozložení podle tříd aktiv",
                                         holdings: [.init(name: "Akcie", share: 70, accent: "indigo"),
                                                    .init(name: "Dluhopisy", share: 30, accent: "teal")],
                                         plan: nil, openDaysAgo: 720, drift: 0.0002, vol: 0.006, oneOff: [], accountId: nil)
            return make(id: inv.id, name: inv.name, value: inv.value, change: inv.change, accent: inv.accent,
                        meta: m, investmentId: inv.id, accountId: m.accountId)
        }
        if let pension = bank.accounts.first(where: { $0.kind == .pension }) {
            out.append(make(id: pension.id, name: pension.name, value: pension.balance, change: 3.9, accent: pension.accent,
                            meta: pensionMeta, investmentId: nil, accountId: pension.id))
        }
        return out.sorted { $0.kind.rawValue < $1.kind.rawValue }
    }

    private static func make(id: String, name: String, value: Decimal, change: Decimal, accent: String, meta m: Meta,
                             investmentId: String?, accountId: String?) -> InvestProduct {
        let invested = (value / (1 + change / 100)).investRounded(2)
        let plan = m.plan.map { RecurringPlan(amount: $0.0, day: $0.1, accountId: "acc-plus") }
        return InvestProduct(id: id, name: name, kind: m.kind, subtitle: m.subtitle, accent: accent, icon: m.icon,
                             number: m.number, value: value, invested: invested, risk: m.risk, horizon: m.horizon,
                             fee: m.fee, dip: m.dip, holdingsTitle: m.holdingsTitle, holdings: m.holdings, plan: plan,
                             history: history(seed: id, value: value.investDouble, openDaysAgo: m.openDaysAgo,
                                              drift: m.drift, vol: m.vol),
                             activity: activity(id: id, kind: m.kind, plan: plan, oneOff: m.oneOff),
                             investmentId: investmentId, accountId: accountId)
    }

    /// Deterministic daily history: a seeded random walk times a contribution ramp, ending exactly at `value`.
    static func history(seed: String, value: Double, openDaysAgo: Int, drift: Double, vol: Double) -> [Double] {
        let days = InvesticeStore.historyDays
        var rng = SeededRandom(seed: seed)
        var out = [Double](repeating: 0, count: days + 1)
        let open = max(0, days - openDaysAgo)
        var walk: [Double] = []
        walk.reserveCapacity(days + 1 - open)
        var level = 0.0
        for _ in open...days {
            level += drift + vol * rng.gaussian()
            walk.append(level)
        }
        let last = walk.last ?? 0
        let span = Double(max(1, days - open))
        for (k, idx) in (open...days).enumerated() {
            let ramp = 0.3 + 0.7 * Double(k) / span
            out[idx] = value * ramp * exp(walk[k] - last)
        }
        return out
    }

    static func activity(id: String, kind: InvestProduct.Kind, plan: RecurringPlan?,
                         oneOff: [(Int, Decimal)]) -> [InvestActivity] {
        var items: [InvestActivity] = []
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        if let plan {
            var date = cal.date(byAdding: .month, value: -1, to: plan.nextDate) ?? today
            for n in 0..<6 {
                items.append(InvestActivity(id: "\(id)-p\(n)", date: date,
                                            title: kind == .penze ? "Příspěvek účastníka" : "Pravidelná investice",
                                            amount: plan.amount, kind: .plan, pending: false))
                if kind == .penze && n % 3 == 0 {
                    items.append(InvestActivity(id: "\(id)-b\(n)", date: date, title: "Státní příspěvek",
                                                amount: 340, kind: .bonus, pending: false))
                }
                date = cal.date(byAdding: .month, value: -1, to: date) ?? date
            }
        }
        for (n, entry) in oneOff.enumerated() {
            let date = cal.date(byAdding: .day, value: -(entry.0 * 30 + 3), to: today) ?? today
            items.append(InvestActivity(id: "\(id)-o\(n)", date: date, title: "Jednorázová investice",
                                        amount: entry.1, kind: .buy, pending: false))
        }
        return items.sorted { $0.date > $1.date }
    }
}

/// SplitMix64, seeded from the product id so every launch draws the same chart.
private struct SeededRandom {
    private var state: UInt64

    init(seed: String) {
        var h: UInt64 = 1469598103934665603
        for b in seed.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        state = h
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }

    mutating func gaussian() -> Double {
        let u1 = max(unit(), 1e-12), u2 = unit()
        return sqrt(-2 * log(u1)) * cos(2 * .pi * u2)
    }
}

// MARK: Helpers

enum InvestDates {
    /// Next date (after today) that falls on `day` of a month.
    static func next(day: Int) -> Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var comps = cal.dateComponents([.year, .month], from: today)
        comps.day = day
        let thisMonth = cal.date(from: comps) ?? today
        return thisMonth > today ? thisMonth : (cal.date(byAdding: .month, value: 1, to: thisMonth) ?? thisMonth)
    }
}

enum InvestFormat {
    private static let percent: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 1
        f.maximumFractionDigits = 1
        f.decimalSeparator = ","
        return f
    }()

    /// "+6,4 %", "−1,3 %"
    static func percent(_ value: Decimal, signed: Bool = true) -> String {
        let magnitude = value < 0 ? -value : value
        let sign = value < 0 ? "\u{2212}" : (signed && value > 0 ? "+" : "")
        let number = percent.string(from: magnitude as NSDecimalNumber) ?? "\(magnitude)"
        return "\(sign)\(number)\u{00A0}%"
    }

    /// Parses user input like "1 500", "1500,50" or "1500.5". Returns nil for anything else.
    static func parseAmount(_ text: String) -> Decimal? {
        let cleaned = text.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, cleaned.range(of: #"^\d{1,9}(\.\d{0,2})?$"#, options: .regularExpression) != nil
        else { return nil }
        return Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Plain input text for a Decimal: "1500" or "1500,5"
    static func inputText(_ value: Decimal) -> String {
        "\(value.investRounded(2))".replacingOccurrences(of: ".", with: ",")
    }
}

extension Decimal {
    var investDouble: Double { NSDecimalNumber(decimal: self).doubleValue }

    func investRounded(_ scale: Int) -> Decimal {
        var input = self
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, .plain)
        return result
    }
}
