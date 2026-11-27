import SwiftUI
import Observation

// Financial health (Finanční zdraví) computed from BankStore data.

enum FitStatus: Int, Hashable {
    case ok, warning, alert

    init(_ tip: Tip.Status) {
        switch tip {
        case .ok: self = .ok
        case .warning: self = .warning
        case .alert: self = .alert
        }
    }

    var color: Color {
        switch self {
        case .ok: return .gSuccess
        case .warning: return .gWarning
        case .alert: return .gError
        }
    }

    var weak: Color {
        switch self {
        case .ok: return .gSuccessWeak
        case .warning: return .gWarningWeak
        case .alert: return .gErrorWeak
        }
    }

    var symbol: String {
        switch self {
        case .ok: return "checkmark"
        case .warning, .alert: return "exclamationmark"
        }
    }

    var label: String {
        switch self {
        case .ok: return "V pořádku"
        case .warning: return "Pozor"
        case .alert: return "Doporučujeme řešit"
        }
    }

    var badge: GStatusBadge.Kind {
        switch self {
        case .ok: return .ok
        case .warning: return .warning
        case .alert: return .alert
        }
    }
}

enum FitArea: String, CaseIterable, Hashable, Identifiable {
    case rezerva, sporeni, pojisteni, penze, predplatne
    var id: String { rawValue }

    var title: String {
        switch self {
        case .rezerva: return "Rezerva"
        case .sporeni: return "Pravidelné spoření"
        case .pojisteni: return "Pojištění"
        case .penze: return "Penzijní spoření"
        case .predplatne: return "Předplatné"
        }
    }

    var icon: String {
        switch self {
        case .rezerva: return "shield.lefthalf.filled"
        case .sporeni: return "arrow.triangle.2.circlepath"
        case .pojisteni: return "umbrella.fill"
        case .penze: return "figure.walk"
        case .predplatne: return "play.rectangle.fill"
        }
    }
}

/// What a call to action does.
enum FitCTA: Hashable {
    case envelopes, newPayment, tab(AppTab), account(String), cards, finance, insuranceElsewhere(Bool)
}

struct FitAction: Hashable {
    var title: String
    var icon: String?
    var cta: FitCTA
}

struct FitFact: Hashable {
    var label: String
    var value: String
}

struct FitAreaResult: Identifiable {
    let area: FitArea
    let status: FitStatus
    let score: Double            // 0...20
    let summary: String          // one line in the list
    let explanation: String      // detail paragraph
    let facts: [FitFact]
    let primary: FitAction
    let secondary: FitAction?
    var transactionIds: [String] = []
    var id: String { area.rawValue }
}

struct FitReport {
    let areas: [FitAreaResult]

    var score: Int { Int(areas.reduce(0) { $0 + $1.score }.rounded()) }

    var verdict: String {
        switch score {
        case 85...: return "Vaše finance jsou ve skvělé kondici."
        case 70..<85: return "Jste v dobré kondici. Zbývá doladit pár věcí."
        case 50..<70: return "Základ máte. Zaměřte se na oranžové a červené body."
        default: return "Vaše finance potřebují trénink. Začněte rezervou."
        }
    }

    func area(_ a: FitArea) -> FitAreaResult? { areas.first { $0.area == a } }

    func count(_ status: FitStatus) -> Int { areas.filter { $0.status == status }.count }

    init(store: BankStore, prefs: FitPrefs) {
        areas = FitArea.allCases.map { FitReport.evaluate($0, store: store, prefs: prefs) }
    }

    private static func tip(_ store: BankStore, matching words: [String]) -> Tip? {
        store.tips.first { tip in words.contains { tip.title.localizedCaseInsensitiveContains($0) } }
    }

    private static func evaluate(_ area: FitArea, store: BankStore, prefs: FitPrefs) -> FitAreaResult {
        switch area {
        case .rezerva:
            let savings = store.accounts.filter { $0.kind == .savings }.reduce(Decimal(0)) { $0 + $1.balance }
            let avg = store.fitAverageSpending
            let months = avg > 0 ? savings.fitDouble / avg.fitDouble : 0
            let status: FitStatus = months >= 3 ? .ok : (months >= 1 ? .warning : .alert)
            let score = months >= 3 ? 14 + min((months - 3) / 3, 1) * 6 : months / 3 * 14
            let target = avg * 3
            return FitAreaResult(
                area: area, status: status, score: score,
                summary: "Vystačí vám na \(FitFormat.one(months)) měsíce výdajů",
                explanation: "Finanční rezerva vás podrží, když přijde nečekaný výdaj nebo výpadek příjmů. Doporučujeme mít odloženo na 3 až 6 měsíců běžných výdajů, ideálně na spořicím účtu, kde je máte kdykoliv k dispozici.",
                facts: [
                    FitFact(label: "Na spořicích účtech", value: FitFormat.kc(savings)),
                    FitFact(label: "Průměrné měsíční výdaje", value: FitFormat.kc(avg)),
                    FitFact(label: "Rezerva vystačí na", value: "\(FitFormat.one(months)) měsíce"),
                    FitFact(label: "Doporučená rezerva (3 měsíce)", value: FitFormat.kc(target))
                ],
                primary: FitAction(title: "Spořit do obálky Rezerva", icon: "envelope.fill", cta: .envelopes),
                secondary: FitAction(title: "Zobrazit moje výdaje", icon: nil, cta: .finance))

        case .sporeni:
            let saved = store.fitMonthlySaving
            let income = store.fitMonth(offset: 0).income
            let rate = income > 0 ? saved.fitDouble / income.fitDouble : 0
            let status: FitStatus = rate >= 0.10 ? .ok : (saved > 0 ? .warning : .alert)
            let summary = saved > 0
                ? "Tento měsíc jste odložili \(FitFormat.percent(rate * 100)) příjmů"
                : "Tento měsíc jste zatím nic neodložili"
            return FitAreaResult(
                area: area, status: status, score: min(rate / 0.10, 1) * 20,
                summary: summary,
                explanation: "Pravidelně odkládejte alespoň 10 % příjmů hned po výplatě. Nejjednodušší je nastavit si trvalý příkaz na spořicí účet nebo posílat peníze do spořicích obálek s konkrétním cílem.",
                facts: [
                    FitFact(label: "Příjmy tento měsíc", value: FitFormat.kc(income)),
                    FitFact(label: "Odloženo tento měsíc", value: FitFormat.kc(saved)),
                    FitFact(label: "Podíl z příjmů", value: FitFormat.percent(rate * 100)),
                    FitFact(label: "Doporučeno (10 %)", value: FitFormat.kc(income / 10))
                ],
                primary: FitAction(title: "Spořit do obálek", icon: "envelope.fill", cta: .envelopes),
                secondary: FitAction(title: "Poslat platbu na spořicí účet", icon: nil, cta: .newPayment))

        case .pojisteni:
            let tip = tip(store, matching: ["pojištění"])
            var status = tip.map { FitStatus($0.status) } ?? .warning
            if prefs.insuranceElsewhere { status = .ok }
            let score: Double = status == .ok ? 20 : (status == .warning ? 10 : 4)
            let summary = prefs.insuranceElsewhere
                ? "Pojištění máte sjednané jinde"
                : (tip?.text ?? "Zkontrolujte, zda máte pojištěný majetek a odpovědnost.")
            return FitAreaResult(
                area: area, status: status, score: score,
                summary: summary,
                explanation: "Pojištění domácnosti a odpovědnosti chrání před výdaji, na které by rezerva nestačila: vytopení sousedů, krádež nebo požár. Pro nájemníky stojí základní pojištění domácnosti a odpovědnosti obvykle jen desítky korun měsíčně.",
                facts: [
                    FitFact(label: "Pojištění domácnosti", value: prefs.insuranceElsewhere ? "Sjednáno jinde" : "Nesjednáno"),
                    FitFact(label: "Pojištění odpovědnosti", value: prefs.insuranceElsewhere ? "Sjednáno jinde" : "Nesjednáno"),
                    FitFact(label: "Měsíční nájem", value: FitFormat.kc(store.fitMonth(offset: 0).byCategory[.bydleni] ?? 0))
                ],
                primary: FitAction(title: "Vybrat pojištění v Extra", icon: "umbrella.fill", cta: .tab(.extra)),
                secondary: FitAction(title: prefs.insuranceElsewhere ? "Pojištění nemám" : "Pojištění mám jinde", icon: nil,
                                     cta: .insuranceElsewhere(!prefs.insuranceElsewhere)))

        case .penze:
            let pension = store.accounts.first { $0.kind == .pension }
            let tip = tip(store, matching: ["penzijní", "penze"])
            let status: FitStatus = pension == nil ? .alert : (tip.map { FitStatus($0.status) } ?? .ok)
            let contribution: Decimal = status == .ok ? 1_700 : 0
            let score: Double = status == .ok ? 20 : (status == .warning ? 10 : 0)
            var facts = [FitFact(label: "Naspořeno", value: pension.map { FitFormat.kc($0.balance) } ?? "Nemáte sjednáno")]
            if pension != nil {
                facts.append(FitFact(label: "Váš měsíční příspěvek", value: FitFormat.kc(contribution)))
                facts.append(FitFact(label: "Státní příspěvek měsíčně", value: FitFormat.kc(contribution >= 1_700 ? 340 : 0)))
                facts.append(FitFact(label: "Státní příspěvek za rok", value: FitFormat.kc(contribution >= 1_700 ? 4_080 : 0)))
            }
            return FitAreaResult(
                area: area, status: status, score: score,
                summary: tip?.text ?? (pension == nil ? "Zatím nemáte penzijní spoření." : "Penzijní spoření máte."),
                explanation: "Při měsíčním příspěvku alespoň 1 700 Kč vám stát přidá 340 Kč měsíčně, tedy maximální státní příspěvek. Příspěvky nad tuto částku si navíc můžete odečíst od základu daně.",
                facts: facts,
                primary: pension.map { FitAction(title: "Zobrazit penzijní spoření", icon: "figure.walk", cta: .account($0.id)) }
                    ?? FitAction(title: "Sjednat v Extra", icon: nil, cta: .tab(.extra)),
                secondary: nil)

        case .predplatne:
            let subs = store.fitTransactions(monthOffset: 0, category: .predplatne)
            let total = subs.reduce(Decimal(0)) { $0 - $1.amount }
            let d = total.fitDouble
            let status: FitStatus = d <= 300 ? .ok : (d <= 600 ? .warning : .alert)
            let score = d <= 300 ? 20 : max(0, 20 - min((d - 300) / 300, 1) * 10)
            let names = subs.map(\.title)
            return FitAreaResult(
                area: area, status: status, score: score,
                summary: "Za předplatné platíte \(FitFormat.kc(total)) měsíčně",
                explanation: "Předplatné se snadno nasčítá. Projděte si služby, které platíte, a zrušte ty, které nevyužíváte. Online platby kartou můžete kdykoliv omezit v nastavení karty.",
                facts: [
                    FitFact(label: "Předplatné tento měsíc", value: FitFormat.kc(total)),
                    FitFact(label: "Počet služeb", value: "\(Set(names).count)"),
                    FitFact(label: "Za rok to dělá", value: FitFormat.kc(total * 12))
                ],
                primary: FitAction(title: "Spravovat karty", icon: "creditcard.fill", cta: .cards),
                secondary: FitAction(title: "Zobrazit moje výdaje", icon: nil, cta: .finance),
                transactionIds: subs.map(\.id))
        }
    }
}

// MARK: Monthly ledger

struct FitMonth {
    let start: Date
    let byCategory: [Category: Decimal]
    let income: Decimal
    let synthetic: Bool

    var spending: Decimal { byCategory.values.reduce(0, +) }

    var sorted: [FitCategoryAmount] {
        byCategory.filter { $0.value > 0 }.sorted { $0.value > $1.value }.map { FitCategoryAmount(category: $0.key, amount: $0.value) }
    }
}

struct FitCategoryAmount: Identifiable {
    let category: Category
    let amount: Decimal
    var id: Category { category }
}

extension BankStore {
    /// Account numbers of the customer's own products. Transfers between them are not spending.
    var fitOwnNumbers: Set<String> { Set(accounts.map(\.number)) }

    var fitSavingsAccount: Account? { accounts.first { $0.kind == .savings } }

    func fitIsInternal(_ t: Transaction) -> Bool {
        if let c = t.counterpartyAccount, fitOwnNumbers.contains(c) { return true }
        return false
    }

    func fitMonthStart(offset: Int) -> Date {
        let cal = Calendar.current
        let start = cal.dateInterval(of: .month, for: Date())?.start ?? Date()
        return cal.date(byAdding: .month, value: -offset, to: start) ?? start
    }

    /// Main account transactions in a month (0 = this month), without transfers between own accounts.
    func fitTransactions(monthOffset: Int, category: Category? = nil) -> [Transaction] {
        let cal = Calendar.current
        let start = fitMonthStart(offset: monthOffset)
        let main = mainAccount.id
        return transactions.filter {
            $0.accountId == main && $0.amount < 0 && !fitIsInternal($0)
                && cal.isDate($0.date, equalTo: start, toGranularity: .month)
                && (category == nil || $0.category == category)
        }
    }

    /// Spending by category and income for a month. Months without any history use a stable estimate
    /// derived from a typical student budget, so charts always have six months.
    func fitMonth(offset: Int) -> FitMonth {
        let cal = Calendar.current
        let start = fitMonthStart(offset: offset)
        let main = mainAccount.id
        let inMonth = transactions.filter {
            $0.accountId == main && !fitIsInternal($0) && cal.isDate($0.date, equalTo: start, toGranularity: .month)
        }
        if offset == 0 || !inMonth.isEmpty {
            var sums: [Category: Decimal] = [:]
            var income: Decimal = 0
            for t in inMonth {
                if t.amount < 0 { sums[t.category, default: 0] -= t.amount } else { income += t.amount }
            }
            return FitMonth(start: start, byCategory: sums, income: income, synthetic: false)
        }
        let comps = cal.dateComponents([.year, .month], from: start)
        let seed = (comps.year ?? 2026) * 12 + (comps.month ?? 1)
        let baseline: [(Category, Double)] = [
            (.bydleni, 9_899), (.potraviny, 3_300), (.restaurace, 1_250), (.nakupy, 2_100), (.doprava, 714),
            (.predplatne, 428), (.zabava, 480), (.zdravi, 370), (.ostatni, 1_900)
        ]
        var sums: [Category: Decimal] = [:]
        for (i, item) in baseline.enumerated() {
            let fixed = item.0 == .bydleni || item.0 == .predplatne
            let factor = fixed ? 1 : 0.7 + fitNoise(seed, i) * 0.6
            sums[item.0] = Decimal((item.1 * factor).rounded())
        }
        let income = 3_000 + (15_500 + fitNoise(seed, 99) * 4_000).rounded()
        return FitMonth(start: start, byCategory: sums, income: Decimal(income), synthetic: true)
    }

    /// Average spending of the last three finished months.
    var fitAverageSpending: Decimal {
        let months = (1...3).map { fitMonth(offset: $0).spending }
        return (months.reduce(0, +) / 3).fitRounded
    }

    /// Net money moved to savings accounts this month (without interest).
    var fitMonthlySaving: Decimal {
        let cal = Calendar.current
        let ids = Set(accounts.filter { $0.kind == .savings }.map(\.id))
        return transactions.filter {
            ids.contains($0.accountId) && cal.isDate($0.date, equalTo: Date(), toGranularity: .month)
                && !$0.title.localizedCaseInsensitiveContains("úrok")
        }.reduce(0) { $0 + $1.amount }
    }

    /// Moves money between two own accounts. Books an outgoing and an incoming transaction.
    @discardableResult
    func fitTransfer(from fromId: String, to toId: String, amount: Decimal, title: String, message: String?) -> Bool {
        guard amount > 0,
              let fi = accounts.firstIndex(where: { $0.id == fromId }),
              let ti = accounts.firstIndex(where: { $0.id == toId }),
              accounts[fi].balance >= amount else { return false }
        let fromNumber = accounts[fi].number
        let toNumber = accounts[ti].number
        let tag = UUID().uuidString.prefix(8)
        let out = Transaction(id: "tx-fit-\(tag)-o", accountId: fromId, title: title, category: .ostatni, amount: -amount,
                              currency: "CZK", date: Date(), kind: .transfer, counterpartyAccount: toNumber,
                              variableSymbol: nil, message: message, note: nil, pending: false, cardId: nil)
        let inc = Transaction(id: "tx-fit-\(tag)-i", accountId: toId, title: title, category: .prijmy, amount: amount,
                              currency: "CZK", date: Date(), kind: .incoming, counterpartyAccount: fromNumber,
                              variableSymbol: nil, message: message, note: nil, pending: false, cardId: nil)
        transactions.insert(contentsOf: [out, inc], at: 0)
        accounts[fi].balance -= amount
        accounts[ti].balance += amount
        return true
    }
}

// MARK: Preferences (tips feedback, insurance answer)

@Observable
final class FitPrefs {
    static let shared = FitPrefs()

    private(set) var dismissedTips: Set<String>
    private(set) var usefulTips: Set<String>
    private(set) var insuranceElsewhere: Bool

    private let key = "fit.prefs.v1"

    private struct Stored: Codable {
        var dismissed: [String]
        var useful: [String]
        var insurance: Bool
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let s = try? JSONDecoder().decode(Stored.self, from: data) {
            dismissedTips = Set(s.dismissed)
            usefulTips = Set(s.useful)
            insuranceElsewhere = s.insurance
        } else {
            dismissedTips = []
            usefulTips = []
            insuranceElsewhere = false
        }
    }

    func dismiss(_ id: String) { dismissedTips.insert(id); save() }
    func restoreTips() { dismissedTips.removeAll(); save() }
    func toggleUseful(_ id: String) {
        if usefulTips.contains(id) { usefulTips.remove(id) } else { usefulTips.insert(id) }
        save()
    }
    func setInsuranceElsewhere(_ value: Bool) { insuranceElsewhere = value; save() }

    private func save() {
        let s = Stored(dismissed: Array(dismissedTips), useful: Array(usefulTips), insurance: insuranceElsewhere)
        if let data = try? JSONEncoder().encode(s) { UserDefaults.standard.set(data, forKey: key) }
    }
}
