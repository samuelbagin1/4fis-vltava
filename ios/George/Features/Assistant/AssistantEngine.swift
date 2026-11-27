import Foundation

// MARK: - Brain contract

/// Anything that can answer the user. Swap the local rules for a remote backend by returning another brain from AssistantConfig.
/// Brains only read the store and propose actions. Mutations happen in AssistantOperations after the user confirms.
@MainActor
protocol AssistantBrain {
    func reply(to text: String, store: BankStore) async -> AssistantReply
    /// Called when the user starts a new conversation. Drop any remembered context here.
    func reset()
}

extension AssistantBrain {
    func reset() {}
}

/// Picks the brain. The local rules are the default and work fully offline.
/// A remote backend is optional and off unless `GEORGE_ASSISTANT_URL` is set in the scheme environment
/// (or `remoteEndpoint` is set in code). No key or address ships with the app.
enum AssistantConfig {
    static var remoteEndpoint: URL? = nil

    @MainActor
    static func makeBrain() -> AssistantBrain {
        let local = LocalAssistantBrain()
        let env = ProcessInfo.processInfo.environment["GEORGE_ASSISTANT_URL"].flatMap(URL.init(string:))
        guard let url = env ?? remoteEndpoint else { return local }
        return RemoteAssistantBrain(endpoint: url, fallback: local)
    }

    static let defaultSuggestions = [
        "Kolik jsem utratila za jídlo tento měsíc?",
        "Pošli mámě 500 Kč",
        "Zablokuj kartu",
        "Jaký mám zůstatek?",
        "Poslední platby"
    ]
}

// MARK: - Local rule-based brain

/// Offline Czech intent engine. Lowercase and diacritics-insensitive keyword rules over the BankStore.
@MainActor
final class LocalAssistantBrain: AssistantBrain {
    private struct PaymentDraft {
        var contact: Contact?
        var amount: Decimal?
    }

    enum Intent {
        case help, greeting, thanks, cancel
        case blockCard, unblockCard, cardsOverview
        case payment, newPaymentForm
        case subscriptions, topCategory, largestExpense, income, spending, transactions
        case investments, balance
        case fit, contactBank, extra, profile, search
    }

    /// Slot filling for "Pošli mámě" -> "Kolik?" -> "500".
    private var draft: PaymentDraft?

    func reset() { draft = nil }

    func reply(to text: String, store: BankStore) async -> AssistantReply {
        let q = AssistantQuery(text)
        guard !q.tokens.isEmpty else { return help() }

        let intent = Self.keywordIntent(q)
        if let existing = draft {
            if intent == .cancel {
                draft = nil
                return AssistantReply(text: "Dobře, platbu nezadávám.")
            }
            if intent == nil || intent == .payment {
                return payment(q, store: store, draft: existing)
            }
        }
        draft = nil

        switch intent {
        case .help: return help()
        case .greeting: return AssistantReply(text: "Dobrý den, \(store.customer.firstName). Jak vám mohu pomoci?")
        case .thanks: return AssistantReply(text: "Rádo se stalo. Můžu ještě s něčím pomoci?")
        case .cancel: return AssistantReply(text: "Dobře. Pokud budete potřebovat, jsem tady.")
        case .blockCard: return blockCard(q, store: store)
        case .unblockCard: return unblockCard(q, store: store)
        case .cardsOverview: return cardsOverview(store: store)
        case .payment: return payment(q, store: store, draft: PaymentDraft())
        case .newPaymentForm: return newPaymentForm(store: store)
        case .subscriptions: return subscriptions(store: store)
        case .topCategory: return spending(q, store: store, forceBreakdown: true)
        case .largestExpense: return largestExpense(q, store: store)
        case .income: return income(q, store: store)
        case .spending: return spending(q, store: store, forceBreakdown: false)
        case .transactions: return transactions(q, store: store)
        case .investments: return investments(store: store)
        case .balance: return balance(q, store: store)
        case .fit: return navigation(.fit)
        case .contactBank: return contactBank()
        case .extra: return navigation(.extra)
        case .profile:
            return AssistantReply(text: "Nastavení, dokumenty a odhlášení najdete ve vašem profilu.",
                                  cards: [.actions([.init(title: "Otevřít profil", icon: "person.crop.circle", action: .sheet(.profil))])])
        case .search:
            return AssistantReply(text: "Otevřu vám vyhledávání v pohybech a produktech.",
                                  cards: [.actions([.init(title: "Hledat", icon: "magnifyingglass", action: .sheet(.search))])])
        case nil:
            // No keyword: a bare category ("doprava") or merchant ("Lidl") still means spending.
            if !Self.categories(in: q).isEmpty || Self.merchant(in: q, store: store) != nil {
                return spending(q, store: store, forceBreakdown: false)
            }
            return fallback()
        }
    }

    // MARK: Intent rules (order matters)

    static func keywordIntent(_ q: AssistantQuery) -> Intent? {
        if q.has("pomoc", "napoved", "help") || q.contains("co umis") || q.contains("co dokazes") || q.contains("s cim mi") {
            return .help
        }
        if q.has("odblok", "odemkn", "aktivuj", "aktivovat") || q.has("zrus") && q.has("blok") { return .unblockCard }
        if q.tokens.count <= 3 && q.has("zrus", "storno", "nechci") || q.hasWord("ne", "nic", "zpet") && q.tokens.count <= 2 {
            return .cancel
        }
        if q.has("zablok", "blokov", "blokac", "zamkn", "ztratil", "ztracen", "ukradl", "odcizen") { return .blockCard }
        if q.hasWord("posli", "poslat", "poslete", "poslu", "posilam", "zaplat", "zaplatit", "zaplatte",
                     "preved", "prevest", "prevedte", "prevod", "vrat", "vratit") {
            return .payment
        }
        if q.contains("nova platba") || q.contains("novou platbu") || q.has("zadat", "zadej") && q.has("platb") || q.hasWord("qr") {
            return .newPaymentForm
        }
        if q.has("predplat", "subskrip", "subscript", "pravideln", "inkas") { return .subscriptions }
        if q.has("kategor") || q.contains("za co") && q.has("nejvic", "nejvice", "utrac") { return .topCategory }
        if q.has("nejvetsi", "nejdrazsi", "nejvyssi") || q.hasWord("nejvic", "nejvice") { return .largestExpense }
        if q.has("prijm", "prijem", "vyplat", "prislo", "prisly", "dostal", "vydelal") { return .income }
        if q.has("utrat", "utrac", "vydaj", "vydal", "stoji")
            || q.hasWord("minula", "minul", "minuli", "platim", "platila", "plati", "platil", "stala", "stal") {
            return .spending
        }
        if q.has("posledni", "transakc", "pohyb", "histori", "vypis") || q.hasWord("platby", "plateb") { return .transactions }
        if q.has("invest", "portfoli", "fond", "akci", "strategi") { return .investments }
        if q.has("kart") && !q.hasWord("kolik") { return .cardsOverview }
        if q.has("zustat", "stav", "penez", "balance", "majet", "ucet", "uctu", "ucte", "uctech", "sporic", "penzij")
            || q.contains("kolik mam") || q.contains("kolik je") {
            return .balance
        }
        if q.hasWord("fit") || q.contains("financni zdravi") { return .fit }
        if q.has("banker", "poradc", "pobock", "zavol", "volat", "telefon", "operator", "clovek", "cloveka", "spojit", "stiznost", "linka") {
            return .contactBank
        }
        if q.has("moneyback", "cashback", "odmen", "extra", "slev") { return .extra }
        if q.has("profil", "nastaven", "odhlas", "dokument", "smlouv") { return .profile }
        if q.has("hledat", "vyhledat", "hledej", "najdi") { return .search }
        if q.has("ahoj", "cau", "dobry", "zdravim", "hello", "nazdar") { return .greeting }
        if q.has("dekuj", "diky", "dik") { return .thanks }
        return nil
    }

    // MARK: Help and fallback

    private func help() -> AssistantReply {
        AssistantReply(
            text: """
            Umím vám pomoct s tímto:
            • zůstatky na účtech
            • výdaje a příjmy podle kategorií
            • poslední a největší platby
            • předplatná a pravidelné platby
            • zablokování a odblokování karty
            • platba známému kontaktu
            Zkuste třeba jednu z možností níže.
            """,
            suggestions: AssistantConfig.defaultSuggestions + ["Za co utrácím nejvíc?", "Moje předplatná"]
        )
    }

    private func fallback() -> AssistantReply {
        AssistantReply(text: "Tomu zatím nerozumím. Zkuste to prosím napsat jinak, nebo vyberte jednu z možností níže.",
                       suggestions: AssistantConfig.defaultSuggestions + ["Co umíš?"])
    }

    private func navigation(_ tab: AppTab) -> AssistantReply {
        switch tab {
        case .fit:
            return AssistantReply(text: "Přehled vašeho finančního zdraví a tipy najdete v sekci FIT.",
                                  cards: [.actions([.init(title: "Otevřít FIT", icon: "heart.text.square", action: .tab(.fit))])])
        case .extra:
            return AssistantReply(text: "Odměny Moneyback a další služby najdete v sekci Extra.",
                                  cards: [.actions([.init(title: "Otevřít Extra", icon: "square.grid.2x2", action: .tab(.extra))])])
        default:
            return AssistantReply(text: "Otevřu vám požadovanou sekci.", cards: [.actions([.init(title: "Otevřít", icon: "arrow.right", action: .tab(tab))])])
        }
    }

    private func contactBank() -> AssistantReply {
        AssistantReply(text: "Se svým bankéřem si můžete napsat v sekci Kontakty. Nebo nám zavolejte na 800 207 207, jsme tu nonstop.",
                       cards: [.actions([
                           .init(title: "Kontakty", icon: "bubble.left.and.bubble.right", action: .tab(.kontakty)),
                           .init(title: "Zavolat 800 207 207", icon: "phone.fill", action: .call("800207207"))
                       ])])
    }

    // MARK: Balance

    private func balance(_ q: AssistantQuery, store: BankStore) -> AssistantReply {
        let matched = Self.accounts(in: q, store: store)
        if matched.count == 1, let a = matched.first {
            let text: String
            switch a.kind {
            case .credit:
                text = "Na kreditní kartě máte vyčerpáno \(Money.format(-a.balance, currency: a.currency))."
            default:
                text = "\(a.name): \(Money.format(a.balance, currency: a.currency))."
            }
            return AssistantReply(text: text, cards: [.balances(accounts: [a], total: nil)],
                                  suggestions: ["Poslední platby", "Kolik jsem utratila tento měsíc?", "Moje investice"])
        }
        let liquid = store.accounts.filter { $0.kind == .current || $0.kind == .savings }
        let total = liquid.reduce(Decimal(0)) { $0 + $1.balance }
        return AssistantReply(
            text: "Na běžném a spořicím účtu máte dohromady \(Money.format(total)). Tady je přehled všech produktů.",
            cards: [.balances(accounts: store.accounts, total: total)],
            suggestions: ["Kolik mám na spořicím účtu?", "Poslední platby", "Pošli mámě 500 Kč"]
        )
    }

    /// Accounts the text refers to ("spořicí", "kreditní", "penzijní", "běžný", "investice"). Empty when none is named.
    static func accounts(in q: AssistantQuery, store: BankStore) -> [Account] {
        var kinds: [Account.Kind] = []
        if q.has("sporic", "sporak", "sporen") && !q.has("penzij") { kinds.append(.savings) }
        if q.has("kredit", "kreditk") { kinds.append(.credit) }
        if q.has("penzij", "duchod") { kinds.append(.pension) }
        if q.has("bezn", "plus", "hlavn") { kinds.append(.current) }
        if q.has("invest", "strategi") { kinds.append(.investment) }
        let named = store.accounts.filter { q.contains(AssistantText.normalize($0.name)) }
        let byKind = store.accounts.filter { kinds.contains($0.kind) }
        return Array(Set(named + byKind)).sorted { a, b in
            (store.accounts.firstIndex(of: a) ?? 0) < (store.accounts.firstIndex(of: b) ?? 0)
        }
    }

    // MARK: Spending

    enum Period {
        case thisMonth, lastMonth, last7Days, today, yesterday

        var range: (Date, Date) {
            let cal = Calendar.current
            let now = Date()
            let startOfToday = cal.startOfDay(for: now)
            let startOfMonth = cal.dateInterval(of: .month, for: now)?.start ?? startOfToday
            switch self {
            case .thisMonth: return (startOfMonth, now)
            case .lastMonth:
                let start = cal.date(byAdding: .month, value: -1, to: startOfMonth) ?? startOfMonth
                return (start, startOfMonth)
            case .last7Days: return (cal.date(byAdding: .day, value: -7, to: now) ?? now, now)
            case .today: return (startOfToday, now)
            case .yesterday: return (cal.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday, startOfToday)
            }
        }

        /// "za listopad", "za posledních 7 dní", "dnes"
        var label: String {
            switch self {
            case .thisMonth: return "za \(Date().gMonthName)"
            case .lastMonth:
                let d = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
                return "za \(d.gMonthName)"
            case .last7Days: return "za posledních 7 dní"
            case .today: return "dnes"
            case .yesterday: return "včera"
            }
        }

        /// Appended to drill-down prompts so the period survives a tap.
        var promptSuffix: String {
            switch self {
            case .thisMonth: return ""
            case .lastMonth: return " minulý měsíc"
            case .last7Days: return " za poslední týden"
            case .today: return " dnes"
            case .yesterday: return " včera"
            }
        }

        static func from(_ q: AssistantQuery) -> Period {
            if q.hasWord("dnes", "dneska", "dnesni") { return .today }
            if q.hasWord("vcera", "vcerejsi") { return .yesterday }
            if q.has("tyden", "tydn") || q.hasWord("7") { return .last7Days }
            if q.hasWord("minuly", "minulem", "minulou", "minuleho", "predchozi", "lonsky") && q.has("mesic") { return .lastMonth }
            return .thisMonth
        }
    }

    private static let categoryKeywords: [Category: [String]] = [
        .potraviny: ["potravin", "jidl", "supermarket", "obchod", "albert", "lidl", "billa", "rohlik", "tesco", "kaufland"],
        .restaurace: ["restaura", "kavarn", "kafe", "kava", "obed", "jidl", "vecer", "jidlo venku", "menz", "wolt", "dovoz"],
        .doprava: ["doprav", "mhd", "taxi", "jizd", "litack", "tramvaj", "metro", "vlak", "benzin"],
        .predplatne: ["predplat"],
        .nakupy: ["nakup", "obleceni", "elektronik", "alza", "zasilk"],
        .bydleni: ["bydlen", "najem", "najm", "energi", "elektrin", "internet", "telefon", "mobil"],
        .zabava: ["zabav", "kino", "kultur", "vstupenk", "koncert", "cestovan", "dovolen"],
        .zdravi: ["zdravi", "lekar", "drogeri", "kosmetik", "krasa", "lekarn"],
        .ostatni: ["ostatni", "bankomat", "vyber", "hotovost"]
    ]

    static func categories(in q: AssistantQuery) -> Set<Category> {
        var found = Set<Category>()
        for (category, keys) in categoryKeywords where q.has(keys) || keys.contains(where: { $0.contains(" ") && q.contains($0) }) {
            found.insert(category)
        }
        return found
    }

    /// Merchant mentioned by name ("v Lidlu", "za Netflix"), matched against transaction titles.
    static func merchant(in q: AssistantQuery, store: BankStore) -> String? {
        let titles = Set(store.transactions(for: store.mainAccount.id).filter { $0.amount < 0 }.map(\.title))
        let ignored: Set<String> = ["listopad", "rijen", "prosinec", "najem", "prevod", "bankomat"]
        for title in titles.sorted() {
            let words = AssistantText.normalize(title).split(separator: " ").map(String.init).filter { $0.count >= 4 && !ignored.contains($0) }
            // Merchants keep 4-letter names whole ("lidl" matches "lidlu" but not "lidi").
            let stems = words.map { $0.count >= 5 ? String($0.dropLast()) : $0 }
            if stems.contains(where: { s in q.tokens.contains { $0.hasPrefix(s) } }) {
                return title
            }
        }
        return nil
    }

    private func spendingBase(_ period: Period, store: BankStore) -> [Transaction] {
        let (from, to) = period.range
        return store.transactions(for: store.mainAccount.id).filter { $0.amount < 0 && $0.date >= from && $0.date <= to }
    }

    private func spending(_ q: AssistantQuery, store: BankStore, forceBreakdown: Bool) -> AssistantReply {
        let period = Period.from(q)
        let base = spendingBase(period, store: store)
        let account = store.mainAccount.name

        if !forceBreakdown, let merchant = Self.merchant(in: q, store: store) {
            let items = base.filter { $0.title == merchant }
            let sum = items.reduce(Decimal(0)) { $0 - $1.amount }
            let text = items.isEmpty
                ? "\(merchant) \(period.label): žádné platby."
                : "\(merchant) \(period.label): \(Money.format(sum)) (\(items.count) \(AssistantText.plural(items.count, "platba", "platby", "plateb")))."
            return AssistantReply(text: text, cards: items.isEmpty ? [] : [.transactions(title: merchant, items: items)],
                                  suggestions: ["Kolik jsem utratila tento měsíc?", "Největší výdaj"])
        }

        let cats = Self.categories(in: q)
        if !forceBreakdown, !cats.isEmpty {
            let items = base.filter { cats.contains($0.category) }
            let sum = items.reduce(Decimal(0)) { $0 - $1.amount }
            let names = cats.map(\.title).sorted().joined(separator: ", ")
            let text = items.isEmpty
                ? "\(names) \(period.label): žádné výdaje."
                : "\(names) \(period.label): \(Money.format(sum)) (\(items.count) \(AssistantText.plural(items.count, "platba", "platby", "plateb")))."
            return AssistantReply(text: text, cards: items.isEmpty ? [] : [.transactions(title: names, items: items)],
                                  suggestions: ["Za co utrácím nejvíc?", "Výdaje minulý měsíc", "Poslední platby"])
        }

        guard !base.isEmpty else {
            return AssistantReply(text: "\(period.label.capitalizedFirst) nevidím na účtu \(account) žádné výdaje.",
                                  suggestions: ["Výdaje minulý měsíc", "Poslední platby"])
        }
        var sums: [Category: Decimal] = [:]
        for t in base { sums[t.category, default: 0] -= t.amount }
        let total = sums.values.reduce(0, +)
        let slices = sums.sorted { $0.value > $1.value }.map {
            AssistantSpendingSlice(category: $0.key, amount: $0.value, prompt: "Výdaje: \($0.key.title)\(period.promptSuffix)")
        }
        var text = "Výdaje \(period.label) (\(account)): \(Money.format(total))."
        if let top = slices.first {
            text += " Nejvíc jde na \(top.category.title.lowercased()) (\(Money.format(top.amount)))."
        }
        return AssistantReply(
            text: text,
            cards: [.spending(title: "Výdaje \(period.label)", total: total, slices: slices)],
            suggestions: ["Největší výdaj", "Moje předplatná", "Jaké mám příjmy?", "Výdaje minulý měsíc"]
        )
    }

    /// The category breakdown card alone, for other brains that want the same chart.
    func spendingCard(_ q: AssistantQuery, store: BankStore) -> AssistantCard? {
        spending(q, store: store, forceBreakdown: true).cards.first
    }

    private func largestExpense(_ q: AssistantQuery, store: BankStore) -> AssistantReply {
        let period = Period.from(q)
        guard let top = spendingBase(period, store: store).min(by: { $0.amount < $1.amount }) else {
            return AssistantReply(text: "\(period.label.capitalizedFirst) nevidím žádné výdaje.")
        }
        return AssistantReply(
            text: "Největší výdaj \(period.label): \(top.title), \(Money.format(-top.amount)) (\(top.date.gDayTitle.lowercasedIfRelative)).",
            cards: [.transactions(title: "Největší výdaj", items: [top])],
            suggestions: ["Za co utrácím nejvíc?", "Kolik jsem utratila tento měsíc?"]
        )
    }

    private func income(_ q: AssistantQuery, store: BankStore) -> AssistantReply {
        let period = Period.from(q)
        let (from, to) = period.range
        let items = store.transactions(for: store.mainAccount.id).filter { $0.amount > 0 && $0.date >= from && $0.date <= to }
        let sum = items.reduce(Decimal(0)) { $0 + $1.amount }
        guard !items.isEmpty else {
            return AssistantReply(text: "Příjmy \(period.label): zatím žádné.", suggestions: ["Příjmy minulý měsíc", "Poslední platby"])
        }
        return AssistantReply(
            text: "Příjmy \(period.label) (\(store.mainAccount.name)): \(Money.format(sum, signed: true)).",
            cards: [.transactions(title: "Příjmy", items: items)],
            suggestions: ["Kolik jsem utratila tento měsíc?", "Kolik mám na účtech?"]
        )
    }

    private func subscriptions(store: BankStore) -> AssistantReply {
        let since = Calendar.current.date(byAdding: .day, value: -35, to: Date()) ?? Date()
        var latest: [String: Transaction] = [:]
        for t in store.transactions where t.amount < 0 && t.date >= since && (t.category == .predplatne || t.kind == .directDebit) {
            if latest[t.title] == nil { latest[t.title] = t }
        }
        let items = latest.values.sorted { $0.amount < $1.amount }
        guard !items.isEmpty else { return AssistantReply(text: "Žádná předplatná ani inkasa za poslední měsíc nevidím.") }
        let monthly = items.reduce(Decimal(0)) { $0 - $1.amount }
        return AssistantReply(
            text: "Pravidelně platíte za \(items.count) \(AssistantText.plural(items.count, "službu", "služby", "služeb")): \(Money.format(monthly)) měsíčně, to je zhruba \(Money.format(monthly * 12)) za rok.",
            cards: [.transactions(title: "Předplatná a inkasa", items: items)],
            suggestions: ["Kolik jsem utratila tento měsíc?", "Zablokuj kartu"]
        )
    }

    // MARK: Transactions

    private func transactions(_ q: AssistantQuery, store: BankStore) -> AssistantReply {
        let account = Self.accounts(in: q, store: store).first ?? store.mainAccount
        let n = min(max(AssistantText.count(in: q.raw) ?? 5, 1), 15)
        var items = store.transactions(for: account.id)
        if q.has("prichoz", "prijat") { items = items.filter(\.isIncoming) }
        if q.has("odchoz") { items = items.filter { !$0.isIncoming } }
        items = Array(items.prefix(n))
        guard !items.isEmpty else { return AssistantReply(text: "Na účtu \(account.name) zatím nejsou žádné pohyby.") }
        return AssistantReply(
            text: "Poslední pohyby na účtu \(account.name). Klepnutím na platbu zobrazíte detail.",
            cards: [.transactions(title: "\(account.name) · \(items.count) \(AssistantText.plural(items.count, "pohyb", "pohyby", "pohybů"))", items: items)],
            suggestions: ["Největší výdaj", "Posledních 10 plateb", "Kolik jsem utratila tento měsíc?"]
        )
    }

    private func investments(store: BankStore) -> AssistantReply {
        let total = store.investments.reduce(Decimal(0)) { $0 + $1.value }
        let accounts = store.accounts.filter { $0.kind == .investment }
        return AssistantReply(
            text: "Vaše investice mají hodnotu \(Money.format(total)).",
            cards: [.investments(store.investments)]
                + (accounts.isEmpty ? [] : [.balances(accounts: accounts, total: nil)])
                + [.actions([.init(title: "Otevřít Investice", icon: "chart.line.uptrend.xyaxis", action: .tab(.investice))])],
            suggestions: ["Kolik mám na účtech?", "Kolik mám na spořicím účtu?"]
        )
    }

    // MARK: Cards

    static func card(in q: AssistantQuery, store: BankStore, preferBlocked: Bool) -> PaymentCard? {
        if let last4 = q.tokens.first(where: { $0.count == 4 && Int($0) != nil }), let c = store.cards.first(where: { $0.last4 == last4 }) {
            return c
        }
        if q.has("kredit") { return store.cards.first { $0.kind == .credit } }
        if q.has("virtual") { return store.cards.first { $0.kind == .virtual } }
        if q.has("debet", "debit", "hlavn", "bezn", "plastov") { return store.cards.first { $0.kind == .debit } }
        if preferBlocked, let blocked = store.cards.first(where: \.blocked) { return blocked }
        return store.cards.first { $0.kind == .debit && $0.accountId == store.mainAccount.id } ?? store.cards.first
    }

    private func cardLabel(_ c: PaymentCard) -> String { "\(c.name) •••• \(c.last4)" }

    private func blockCard(_ q: AssistantQuery, store: BankStore) -> AssistantReply {
        guard let card = Self.card(in: q, store: store, preferBlocked: false) else {
            return AssistantReply(text: "Nemáte žádnou kartu, kterou by šlo zablokovat.")
        }
        if card.blocked {
            return AssistantReply(text: "Karta \(cardLabel(card)) je už zablokovaná.",
                                  cards: [.cards(cardIds: [card.id])],
                                  suggestions: ["Odblokuj kartu \(card.last4)", "Moje karty"])
        }
        let others = store.cards.filter { $0.id != card.id && !$0.blocked }.map { "Zablokuj kartu \($0.last4)" }
        let confirmation = AssistantConfirmation(
            title: "Dočasně zablokovat kartu",
            rows: [
                .init(label: "Karta", value: cardLabel(card)),
                .init(label: "Účet", value: store.account(card.accountId)?.name ?? "")
            ],
            note: "Kartou nepůjde platit ani vybírat. Odblokovat ji můžete kdykoliv.",
            operation: .blockCard(cardId: card.id)
        )
        return AssistantReply(text: "Mám dočasně zablokovat kartu \(cardLabel(card))?",
                              cards: [.confirmation(confirmation)],
                              suggestions: others)
    }

    private func unblockCard(_ q: AssistantQuery, store: BankStore) -> AssistantReply {
        guard let card = Self.card(in: q, store: store, preferBlocked: true) else {
            return AssistantReply(text: "Nemáte žádnou kartu.")
        }
        guard card.blocked else {
            return AssistantReply(text: "Karta \(cardLabel(card)) je aktivní, není potřeba ji odblokovat.",
                                  cards: [.cards(cardIds: [card.id])])
        }
        let confirmation = AssistantConfirmation(
            title: "Odblokovat kartu",
            rows: [
                .init(label: "Karta", value: cardLabel(card)),
                .init(label: "Účet", value: store.account(card.accountId)?.name ?? "")
            ],
            note: "Kartou půjde znovu platit a vybírat.",
            operation: .unblockCard(cardId: card.id)
        )
        return AssistantReply(text: "Mám odblokovat kartu \(cardLabel(card))?", cards: [.confirmation(confirmation)])
    }

    private func cardsOverview(store: BankStore) -> AssistantReply {
        let blocked = store.cards.filter(\.blocked).count
        let text = blocked == 0
            ? "Máte \(store.cards.count) \(AssistantText.plural(store.cards.count, "kartu", "karty", "karet")), všechny jsou aktivní."
            : "Máte \(store.cards.count) \(AssistantText.plural(store.cards.count, "kartu", "karty", "karet")), zablokované: \(blocked)."
        return AssistantReply(text: text, cards: [.cards(cardIds: store.cards.map(\.id))],
                              suggestions: ["Zablokuj kartu", "Odblokuj kartu"])
    }

    // MARK: Payments

    static func contact(in q: AssistantQuery, contacts: [Contact]) -> Contact? {
        let ignored: Set<String> = ["mam", "nova", "novou", "nove", "novy", "posli", "platbu", "platba", "korun", "kc"]
        let userTokens = q.tokens.filter { !ignored.contains($0) && $0.count >= 3 }
        var best: (Contact, Int)?
        for c in contacts {
            let words = AssistantText.normalize(c.name).split(separator: " ").map(String.init).filter { $0.count >= 3 }
            let score = words.filter { w in userTokens.contains { $0.hasPrefix(AssistantText.stem(w)) } }.count
            if score > 0 && score > (best?.1 ?? 0) { best = (c, score) }
        }
        return best?.0
    }

    private func newPaymentForm(store: BankStore) -> AssistantReply {
        AssistantReply(text: "Otevřu vám formulář nové platby. Nebo mi napište komu a kolik, třeba „Pošli mámě 500 Kč“.",
                       cards: [.actions([.init(title: "Nová platba", icon: "arrow.up.right", action: .sheet(.newPayment(accountId: store.mainAccount.id)))])],
                       suggestions: ["Pošli mámě 500 Kč", "Poslední platby"])
    }

    private func payment(_ q: AssistantQuery, store: BankStore, draft existing: PaymentDraft) -> AssistantReply {
        var d = existing
        if let c = Self.contact(in: q, contacts: store.contacts) { d.contact = c }
        if let a = AssistantText.amount(in: q.raw), a > 0 { d.amount = a }

        guard let contact = d.contact else {
            draft = d
            return AssistantReply(
                text: "Komu chcete peníze poslat? Vyberte kontakt, nebo zadejte platbu ručně.",
                cards: [.actions([.init(title: "Zadat platbu ručně", icon: "square.and.pencil",
                                        action: .sheet(.newPayment(accountId: store.mainAccount.id)))])],
                suggestions: store.contacts.map(\.name)
            )
        }
        guard let amount = d.amount else {
            draft = d
            return AssistantReply(text: "Příjemce: \(contact.name). Kolik chcete poslat?",
                                  suggestions: ["200 Kč", "500 Kč", "1 000 Kč", "Zrušit"])
        }
        draft = nil

        let from = store.mainAccount
        guard amount <= from.balance else {
            return AssistantReply(
                text: "Na účtu \(from.name) máte \(Money.format(from.balance)), na platbu \(Money.format(amount)) to nestačí.",
                suggestions: ["Kolik mám na spořicím účtu?", "Pošli \(contact.name) 500 Kč"]
            )
        }
        let payment = AssistantPayment(fromAccountId: from.id, toAccount: contact.account, recipientName: contact.name, amount: amount, message: nil)
        let confirmation = AssistantConfirmation(
            title: "Nová platba",
            rows: [
                .init(label: "Příjemce", value: contact.name),
                .init(label: "Účet příjemce", value: contact.account),
                .init(label: "Z účtu", value: "\(from.name) · \(from.number)"),
                .init(label: "Splatnost", value: "Dnes")
            ],
            amount: amount,
            note: "Po potvrzení zadáte PIN.",
            operation: .payment(payment)
        )
        return AssistantReply(text: "Platba je připravená. Zkontrolujte ji prosím a potvrďte.", cards: [.confirmation(confirmation)])
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
    /// "Dnes" -> "dnes", "25. listopadu" stays.
    var lowercasedIfRelative: String { (self == "Dnes" || self == "Včera") ? lowercased() : self }
}
