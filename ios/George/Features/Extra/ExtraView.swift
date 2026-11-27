import SwiftUI

/// Extra tab: Moneyback, Obchod (product catalog), loan calculator, Další služby and your purchases.
struct ExtraView: View {
    @Environment(Router.self) private var router
    @State private var sheet: ServiceSheet?

    enum ServiceSheet: String, Identifiable {
        case topUp, vignette, travel
        var id: String { rawValue }
    }

    private var extra: ExtraStore { ExtraStore.shared }

    var body: some View {
        GScreen {
            GHeader(title: "Extra") {
                GHeaderIconButton(icon: "magnifyingglass") { router.sheet = .search }
                GHeaderIconButton(icon: "person.fill") { router.sheet = .profil }
            }
        } content: {
            GSectionHeader(title: "Analýza nákupů")
            ReceiptAnalysisEntryCard()

            GSectionHeader(title: "Moneyback")
            MoneybackSummaryCard()

            GSectionHeader(title: "Obchod")
            ObchodGrid()

            NavigationLink { LoanCalculatorView() } label: {
                HStack(spacing: GSpacing.m) {
                    GIconCircle(icon: "function", accent: .gCarrot, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Kalkulačka půjčky").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Text("Spočítejte si splátku a RPSN").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .gCard(padding: GSpacing.m)

            GSectionHeader(title: "Další služby")
            ExtraCard {
                serviceRow(icon: "iphone.radiowaves.left.and.right", accent: .gTeal, title: "Dobití kreditu",
                           subtitle: "O2, T-Mobile, Vodafone") { sheet = .topUp }
                Divider().overlay(Color.gDivider)
                NavigationLink { TicketsView() } label: {
                    serviceLabel(icon: "ticket.fill", accent: .gLila, title: "Vstupenky", subtitle: "Koncerty, divadlo, sport")
                }
                .buttonStyle(.plain)
                Divider().overlay(Color.gDivider)
                serviceRow(icon: "road.lanes", accent: .gForest, title: "Dálniční známka",
                           subtitle: "Elektronická známka podle SPZ") { sheet = .vignette }
                Divider().overlay(Color.gDivider)
                serviceRow(icon: "airplane", accent: .gIndigo, title: "Pojištění cest",
                           subtitle: "Sjednáte za minutu, platí ihned") { sheet = .travel }
            }

            if !extra.purchases.isEmpty {
                GSectionHeader(title: "Moje nákupy")
                ExtraCard {
                    ForEach(Array(extra.purchases.prefix(5).enumerated()), id: \.element.id) { index, p in
                        if index > 0 { Divider().overlay(Color.gDivider) }
                        NavigationLink { PurchaseDetailView(purchaseId: p.id) } label: { PurchaseRow(purchase: p) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $sheet) { s in
            switch s {
            case .topUp: TopUpFlow()
            case .vignette: VignetteFlow()
            case .travel: TravelInsuranceFlow()
            }
        }
    }

    private func serviceRow(icon: String, accent: Color, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { serviceLabel(icon: icon, accent: accent, title: title, subtitle: subtitle) }
            .buttonStyle(.plain)
    }

    private func serviceLabel(icon: String, accent: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: icon, accent: accent, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
        }
        .padding(.vertical, GSpacing.m)
        .contentShape(Rectangle())
    }
}

// MARK: - Analýza nákupů (built from the receipts card terminals send with the payment)

/// What a receipt item is, guessed from its name. Order matters: the first group with a matching keyword wins.
enum ReceiptGroup: String, CaseIterable, Identifiable {
    case pecivo, mlecne, ovoce, maso, trvanlive, napoje, alkohol, sladke, venku, drogerie, domacnost, sport, ostatni

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pecivo: return "Pečivo"
        case .mlecne: return "Mléčné výrobky a vejce"
        case .ovoce: return "Ovoce a zelenina"
        case .maso: return "Maso a uzeniny"
        case .trvanlive: return "Trvanlivé potraviny"
        case .napoje: return "Nealko nápoje"
        case .alkohol: return "Alkohol"
        case .sladke: return "Sladkosti a snacky"
        case .venku: return "Jídlo a káva venku"
        case .drogerie: return "Drogerie a hygiena"
        case .domacnost: return "Domácnost"
        case .sport: return "Sport a oblečení"
        case .ostatni: return "Ostatní"
        }
    }

    /// SF Symbol name
    var icon: String {
        switch self {
        case .pecivo: return "basket.fill"
        case .mlecne: return "drop.fill"
        case .ovoce: return "leaf.fill"
        case .maso: return "fork.knife"
        case .trvanlive: return "archivebox.fill"
        case .napoje: return "takeoutbag.and.cup.and.straw.fill"
        case .alkohol: return "wineglass.fill"
        case .sladke: return "birthday.cake.fill"
        case .venku: return "cup.and.saucer.fill"
        case .drogerie: return "sparkles"
        case .domacnost: return "house.fill"
        case .sport: return "figure.run"
        case .ostatni: return "ellipsis"
        }
    }

    /// Accent name for Color.gAccent
    var accent: String {
        switch self {
        case .pecivo: return "honey"
        case .mlecne: return "indigo"
        case .ovoce: return "lime"
        case .maso: return "rose"
        case .trvanlive: return "stone"
        case .napoje: return "teal"
        case .alkohol: return "carrot"
        case .sladke: return "lavender"
        case .venku: return "lila"
        case .drogerie: return "forest"
        case .domacnost: return "stone"
        case .sport: return "teal"
        case .ostatni: return "stone"
        }
    }

    /// Groceries bought to eat at home. Used for the food shares in the insights.
    var isFood: Bool {
        switch self {
        case .pecivo, .mlecne, .ovoce, .maso, .trvanlive, .napoje, .alkohol, .sladke: return true
        default: return false
        }
    }

    private var keywords: [String] {
        switch self {
        case .pecivo: return ["rohlík", "chléb", "chleb", "croissant", "bageta", "houska", "kobliha"]
        case .mlecne: return ["mléko", "jogurt", "eidam", "sýr", "máslo", "vejce", "tvaroh", "smetana"]
        case .ovoce: return ["banán", "jablk", "rajčat", "pomeranč", "okurk", "paprik", "brambor", "mrkev", "citron", "hrušk"]
        case .maso: return ["šunka", "kuřecí", "vepřov", "hovězí", "salám", "párk", "slanin"]
        case .trvanlive: return ["těstovin", "rýže", "olej", "mouka", "káva zrnková", "mletá káva", "konzerv"]
        case .napoje: return ["voda", "coca", "džus", "limonád", "čaj"]
        case .alkohol: return ["pilsner", "pivo", "víno", "rum", "vodka"]
        case .sladke: return ["sušenk", "čokolád", "muffin", "bonbon", "chips", "oplatk", "zmrzlin"]
        case .venku: return ["flat white", "cappuccino", "latte", "espresso", "svíčková", "polévka", "big mac", "cheeseburger", "menu"]
        case .drogerie: return ["zubní", "šampon", "vatové", "sprchový", "krém", "kapesník", "deodorant", "mýdlo"]
        case .domacnost: return ["prací", "aviváž", "jar ", "papír", "sáčk"]
        case .sport: return ["běžeck", "čelovk", "tričko", "ponožk", "láhev"]
        case .ostatni: return []
        }
    }

    static func of(_ itemName: String) -> ReceiptGroup {
        let name = itemName.lowercased()
        return allCases.first { group in group.keywords.contains { name.contains($0) } } ?? .ostatni
    }
}

enum ReceiptAnalysisPeriod: String, CaseIterable, Identifiable {
    case week, month, all

    var id: String { rawValue }
    var title: String {
        switch self {
        case .week: return "7 dní"
        case .month: return "30 dní"
        case .all: return "Vše"
        }
    }
    var days: Int? {
        switch self {
        case .week: return 7
        case .month: return 30
        case .all: return nil
        }
    }
}

/// Everything the analysis screen shows, computed from the card payments that came with a receipt.
struct ReceiptAnalysis {
    struct Line {
        var transaction: Transaction
        var receipt: Receipt
        var item: ReceiptItem
        var group: ReceiptGroup
    }

    struct GroupTotal: Identifiable {
        var group: ReceiptGroup
        var total: Decimal
        var share: Double             // 0...1 of all receipt spending
        var id: String { group.rawValue }
    }

    struct ItemStat: Identifiable {
        var name: String
        var group: ReceiptGroup
        var purchases: Int            // number of receipts the item is on
        var quantity: Decimal
        var unit: String
        var spent: Decimal
        var id: String { name }
    }

    /// Same item, different price in different shops (latest price per shop).
    struct PriceGap: Identifiable {
        var name: String
        var unit: String
        var cheapStore: String
        var cheapPrice: Decimal
        var dearStore: String
        var dearPrice: Decimal
        var saving: Decimal           // what you paid above the cheapest price in the period
        var id: String { name }
    }

    struct Insight: Identifiable {
        var id: String
        var icon: String
        var accent: String
        var title: String
        var text: String
    }

    /// Card payments with a receipt, newest first.
    let receipts: [Transaction]
    let lines: [Line]

    init(transactions: [Transaction], period: ReceiptAnalysisPeriod) {
        let cal = Calendar.current
        let since: Date? = period.days.flatMap { cal.date(byAdding: .day, value: -$0, to: cal.startOfDay(for: Date())) }
        receipts = transactions
            .filter { t in t.receipt != nil && (since.map { t.date >= $0 } ?? true) }
            .sorted { $0.date > $1.date }
        var lines: [Line] = []
        for t in receipts {
            guard let r = t.receipt else { continue }
            for item in r.items { lines.append(Line(transaction: t, receipt: r, item: item, group: .of(item.name))) }
        }
        self.lines = lines
    }

    // MARK: Totals

    var total: Decimal { lines.reduce(0) { $0 + $1.item.total } }
    var itemCount: Int { lines.count }
    var averageBasket: Decimal { receipts.isEmpty ? 0 : (total / Decimal(receipts.count)).rounded2 }
    var foodTotal: Decimal { lines.filter { $0.group.isFood }.reduce(0) { $0 + $1.item.total } }

    func total(of group: ReceiptGroup) -> Decimal {
        lines.filter { $0.group == group }.reduce(0) { $0 + $1.item.total }
    }

    /// Spending per group, largest first.
    var groups: [GroupTotal] {
        let all = total
        return ReceiptGroup.allCases.compactMap { g -> GroupTotal? in
            let sum = total(of: g)
            guard sum > 0 else { return nil }
            return GroupTotal(group: g, total: sum, share: Self.ratio(sum, all))
        }
        .sorted { $0.total > $1.total }
    }

    // MARK: Items

    var itemStats: [ItemStat] {
        Dictionary(grouping: lines, by: { $0.item.name }).map { name, ls in
            ItemStat(name: name, group: ls[0].group,
                     purchases: Set(ls.map { $0.transaction.id }).count,
                     quantity: ls.reduce(0) { $0 + $1.item.quantity }, unit: ls[0].item.unit,
                     spent: ls.reduce(0) { $0 + $1.item.total })
        }
    }

    func items(in group: ReceiptGroup) -> [ItemStat] {
        itemStats.filter { $0.group == group }.sorted { $0.spent > $1.spent }
    }

    /// Five items you spent the most on.
    var topBySpend: [ItemStat] { Array(itemStats.sorted { $0.spent > $1.spent }.prefix(5)) }

    /// Items that are on more than one receipt, most often first.
    var frequent: [ItemStat] {
        Array(itemStats.filter { $0.purchases > 1 }
            .sorted { $0.purchases != $1.purchases ? $0.purchases > $1.purchases : $0.spent > $1.spent }
            .prefix(5))
    }

    // MARK: Prices

    var priceGaps: [PriceGap] {
        Dictionary(grouping: lines, by: { $0.item.name }).compactMap { name, ls -> PriceGap? in
            var latest: [String: (date: Date, price: Decimal)] = [:]
            for l in ls where (latest[l.receipt.store]?.date ?? .distantPast) <= l.transaction.date {
                latest[l.receipt.store] = (l.transaction.date, l.item.unitPrice)
            }
            guard latest.count > 1,
                  let cheap = latest.min(by: { $0.value.price < $1.value.price }),
                  let dear = latest.max(by: { $0.value.price < $1.value.price }),
                  cheap.value.price < dear.value.price else { return nil }
            let saving = ls.reduce(Decimal(0)) { sum, l in
                let over = (l.item.unitPrice - cheap.value.price) * l.item.quantity
                return over > 0 ? sum + over : sum
            }
            return PriceGap(name: name, unit: ls[0].item.unit, cheapStore: cheap.key, cheapPrice: cheap.value.price,
                            dearStore: dear.key, dearPrice: dear.value.price, saving: saving.rounded2)
        }
        .sorted { $0.saving > $1.saving }
    }

    var potentialSaving: Decimal { priceGaps.reduce(0) { $0 + $1.saving } }

    // MARK: VAT

    var vat: [Receipt.VatLine] {
        var byRate: [Int: Receipt.VatLine] = [:]
        for r in receipts.compactMap({ $0.receipt }) {
            for v in r.vatSummary {
                var line = byRate[v.rate] ?? Receipt.VatLine(rate: v.rate, base: 0, vat: 0, total: 0)
                line.base += v.base
                line.vat += v.vat
                line.total += v.total
                byRate[v.rate] = line
            }
        }
        return byRate.values.sorted { $0.rate > $1.rate }
    }

    var vatTotal: Decimal { vat.reduce(0) { $0 + $1.vat } }

    // MARK: Insights

    /// Rough paper length of the receipts you did not print: about 10 cm of header and footer
    /// plus 0.8 cm per item line. An estimate, shown as "zhruba".
    var paperSavedCentimeters: Decimal {
        Decimal(receipts.count) * 10 + Decimal(itemCount) * Decimal(string: "0.8")!
    }

    /// "1,6 m" or "45 cm"
    static func paperLength(_ cm: Decimal) -> String {
        if cm >= 100 {
            let f = NumberFormatter()
            f.locale = Locale(identifier: "cs_CZ")
            f.numberStyle = .decimal
            f.maximumFractionDigits = 1
            return "\(f.string(from: (cm / 100) as NSDecimalNumber) ?? "\(cm / 100)") m"
        }
        return "\(NSDecimalNumber(decimal: cm.rounded2).intValue) cm"
    }

    var insights: [Insight] {
        var out: [Insight] = []
        if !receipts.isEmpty {
            out.append(Insight(id: "paper", icon: "leaf.fill", accent: "forest",
                               title: "Nevytiskli jste \(Self.plural(receipts.count, "účtenku", "účtenky", "účtenek"))",
                               text: "To je zhruba \(Self.paperLength(paperSavedCentimeters)) termopapíru, který skončil v George, a ne v koši."))
        }
        if let top = groups.first {
            out.append(Insight(id: "top", icon: top.group.icon, accent: top.group.accent,
                               title: "Nejvíc utrácíte: \(top.group.title)",
                               text: "\(Money.format(top.total)), tedy \(Self.percent(top.total, total)) % všech nákupů z účtenek."))
        }
        if let gap = priceGaps.first {
            out.append(Insight(id: "save", icon: "tag.fill", accent: "lime",
                               title: "Ušetřete až \(Money.format(potentialSaving))",
                               text: "\(gap.name): \(gap.cheapStore) \(Self.unitPrice(gap.cheapPrice, gap.unit)), \(gap.dearStore) \(Self.unitPrice(gap.dearPrice, gap.unit)). Stejné zboží kupujte tam, kde je levnější."))
        }
        let outside = lines.filter { $0.group == .venku }
        if !outside.isEmpty {
            let sum = outside.reduce(Decimal(0)) { $0 + $1.item.total }
            let visits = Set(outside.map { $0.transaction.id }).count
            out.append(Insight(id: "venku", icon: ReceiptGroup.venku.icon, accent: ReceiptGroup.venku.accent,
                               title: "Jídlo a káva venku",
                               text: "\(Money.format(sum)) za \(Self.plural(visits, "návštěvu", "návštěvy", "návštěv")). Průměrně \(Money.format((sum / Decimal(visits)).rounded2)) na jednu."))
        }
        let food = foodTotal
        let treats = total(of: .sladke) + total(of: .alkohol)
        if food > 0 && treats > 0 {
            out.append(Insight(id: "treats", icon: ReceiptGroup.sladke.icon, accent: ReceiptGroup.sladke.accent,
                               title: "Sladkosti a alkohol",
                               text: "\(Self.percent(treats, food)) % útraty za potraviny (\(Money.format(treats)))."))
        }
        if food > 0 {
            let fresh = Self.percent(total(of: .ovoce), food)
            out.append(Insight(id: "fresh", icon: ReceiptGroup.ovoce.icon, accent: ReceiptGroup.ovoce.accent,
                               title: "Ovoce a zelenina",
                               text: "Tvoří \(fresh) % vašich potravin." + (fresh < 15 ? " Zkuste do košíku přidat víc čerstvého." : " Jen tak dál.")))
        }
        if vatTotal > 0 {
            out.append(Insight(id: "vat", icon: "percent", accent: "stone",
                               title: "DPH ve vašich nákupech",
                               text: "Z \(Money.format(total)) šlo na DPH \(Money.format(vatTotal))."))
        }
        return out
    }

    // MARK: Formatting helpers

    static func ratio(_ part: Decimal, _ whole: Decimal) -> Double {
        whole == 0 ? 0 : NSDecimalNumber(decimal: part / whole).doubleValue
    }

    static func percent(_ part: Decimal, _ whole: Decimal) -> Int {
        Int((ratio(part, whole) * 100).rounded())
    }

    /// "1 účtenka", "3 účtenky", "8 účtenek"
    static func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        switch n {
        case 1: return "1 \(one)"
        case 2...4: return "\(n) \(few)"
        default: return "\(n) \(many)"
        }
    }

    /// "24,90 Kč/ks"
    static func unitPrice(_ price: Decimal, _ unit: String) -> String { "\(Money.format(price))/\(unit)" }

    private static let quantityFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 3
        return f
    }()

    /// "12 ks", "3,9 kg"
    static func quantity(_ q: Decimal, _ unit: String) -> String {
        "\(quantityFormatter.string(from: q as NSDecimalNumber) ?? "\(q)") \(unit)"
    }
}

// MARK: Views

/// Card at the top of Extra that opens the analysis.
struct ReceiptAnalysisEntryCard: View {
    @Environment(BankStore.self) private var store
    @AppStorage(ReceiptSettings.enabledKey) private var receiptsEnabled = true

    var body: some View {
        let analysis = ReceiptAnalysis(transactions: receiptsEnabled ? store.transactions : [], period: .month)
        NavigationLink { ReceiptAnalysisView() } label: {
            VStack(alignment: .leading, spacing: GSpacing.m) {
                HStack(spacing: GSpacing.m) {
                    GIconCircle(icon: "chart.pie.fill", accent: .gInteractive, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: GSpacing.s) {
                            Text("Co nakupujete").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                            GStatusBadge(text: "Nové", kind: .info)
                        }
                        Text(subtitle(analysis)).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: GSpacing.s)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                }
                ReceiptGroupStrip(groups: analysis.groups)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .gCard(padding: GSpacing.m)
    }

    private func subtitle(_ a: ReceiptAnalysis) -> String {
        if !receiptsEnabled { return "Účtenky z terminálu jsou vypnuté. Zapněte je a uvidíte rozbor nákupů." }
        guard let top = a.groups.first else { return "Zaplaťte kartou u terminálu a uvidíte rozbor každé položky" }
        return "\(ReceiptAnalysis.plural(a.receipts.count, "účtenka", "účtenky", "účtenek")) za 30 dní · nejvíc: \(top.group.title.lowercased())"
    }
}

/// One stacked bar, a colored piece per group.
struct ReceiptGroupStrip: View {
    var groups: [ReceiptAnalysis.GroupTotal]

    var body: some View {
        if groups.isEmpty {
            Capsule().fill(Color.gDivider).frame(height: 8)
        } else {
            GeometryReader { geo in
                let gaps = CGFloat(groups.count - 1) * 2
                HStack(spacing: 2) {
                    ForEach(groups) { g in
                        Color.gAccent(g.group.accent)
                            .frame(width: max(3, (geo.size.width - gaps) * g.share))
                    }
                }
            }
            .frame(height: 8)
            .clipShape(Capsule())
        }
    }
}

/// "Analýza nákupů": what you buy, where it is cheaper, what you buy often, VAT, all receipts.
struct ReceiptAnalysisView: View {
    @Environment(BankStore.self) private var store
    @State private var period: ReceiptAnalysisPeriod = .month
    @State private var expanded: ReceiptGroup?
    @State private var showConsent = false
    @AppStorage(ReceiptSettings.enabledKey) private var receiptsEnabled = true

    var body: some View {
        let a = ReceiptAnalysis(transactions: receiptsEnabled ? store.transactions : [], period: period)
        GScreen {
            header(a)
        } content: {
            if !receiptsEnabled {
                receiptsOffState
            } else if a.receipts.isEmpty {
                periodPicker
                emptyState
            } else {
                periodPicker
                groupsSection(a)
                if !a.insights.isEmpty { insightsSection(a) }
                if !a.priceGaps.isEmpty { pricesSection(a) }
                if !a.frequent.isEmpty { frequentSection(a) }
                topItemsSection(a)
                vatSection(a)
                receiptsSection(a)
            }
        }
        .navigationTitle("Analýza nákupů")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(Color.gBrand, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showConsent = true } label: { Image(systemName: "gearshape") }
                    .accessibilityLabel("Nastavení účtenek")
            }
        }
        .sheet(isPresented: $showConsent) { ReceiptConsentSheet() }
    }

    private var receiptsOffState: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: "doc.text.magnifyingglass", accent: .gInteractive)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Účtenky z terminálu jsou vypnuté").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text("Rozbor nákupů počítáme jen z účtenek, které jste si sami zapnuli.")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            GPillButton(title: "Zapnout účtenky", icon: "checkmark.shield") { showConsent = true }
        }
        .gCard()
    }

    // MARK: Header and period

    private func header(_ a: ReceiptAnalysis) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            Text("Utraceno podle účtenek").font(.gCaption).foregroundStyle(.white.opacity(0.85))
            GAmountText(value: a.total, size: 32, color: .white)
            Text("\(ReceiptAnalysis.plural(a.receipts.count, "účtenka", "účtenky", "účtenek")) · \(ReceiptAnalysis.plural(a.itemCount, "položka", "položky", "položek")) · průměrný nákup \(Money.format(a.averageBasket))")
                .font(.gCaption).foregroundStyle(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.m)
        .padding(.bottom, GSpacing.xxl + GRadius.card)
    }

    private var periodPicker: some View {
        HStack(spacing: GSpacing.s) {
            ForEach(ReceiptAnalysisPeriod.allCases) { p in
                let selected = p == period
                Button { withAnimation(.snappy) { period = p; expanded = nil } } label: {
                    Text(p.title)
                        .font(.gCaptionMedium)
                        .foregroundStyle(selected ? .white : Color.gTextPrimary)
                        .padding(.horizontal, GSpacing.m)
                        .frame(height: 34)
                        .background(selected ? Color.gInteractive : Color.gSurface, in: Capsule())
                }
                .buttonStyle(GPressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private var emptyState: some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: "doc.text", accent: .gTextSecondary)
            VStack(alignment: .leading, spacing: 2) {
                Text("Zatím žádné účtenky").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text("V tomto období jste nezaplatili kartou u terminálu, který posílá účtenky.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
        }
        .gCard()
    }

    // MARK: Na co utrácíte

    private func groupsSection(_ a: ReceiptAnalysis) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Na co utrácíte")
            VStack(spacing: GSpacing.m) {
                ReceiptGroupStrip(groups: a.groups)
                ForEach(a.groups) { g in
                    Button {
                        withAnimation(.snappy) { expanded = expanded == g.group ? nil : g.group }
                    } label: {
                        groupRow(g, isExpanded: expanded == g.group)
                    }
                    .buttonStyle(.plain)
                    if expanded == g.group {
                        VStack(spacing: GSpacing.s) {
                            ForEach(a.items(in: g.group)) { item in
                                HStack {
                                    Text(item.name).font(.gCaption).foregroundStyle(Color.gTextPrimary)
                                    Spacer()
                                    Text(ReceiptAnalysis.quantity(item.quantity, item.unit))
                                        .font(.gCaption).foregroundStyle(Color.gTextSecondary).monospacedDigit()
                                    Text(Money.format(item.spent))
                                        .font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary).monospacedDigit()
                                        .frame(minWidth: 86, alignment: .trailing)
                                }
                            }
                        }
                        .padding(.leading, 36 + GSpacing.m)
                        .transition(.opacity)
                    }
                }
            }
            .gCard()
        }
    }

    private func groupRow(_ g: ReceiptAnalysis.GroupTotal, isExpanded: Bool) -> some View {
        let accent = Color.gAccent(g.group.accent)
        return VStack(spacing: GSpacing.xs) {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: g.group.icon, accent: accent, size: 36)
                Text(g.group.title).font(.gBody).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                Spacer(minLength: GSpacing.s)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(Money.format(g.total)).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).monospacedDigit()
                    Text("\(Int((g.share * 100).rounded())) %").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                }
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.gBorder)
            }
            GeometryReader { geo in
                Capsule().fill(accent).frame(width: max(4, geo.size.width * g.share))
            }
            .frame(height: 6)
            .background(Capsule().fill(Color.gDivider))
            .padding(.leading, 36 + GSpacing.m)
        }
        .contentShape(Rectangle())
    }

    // MARK: Postřehy

    private func insightsSection(_ a: ReceiptAnalysis) -> some View {
        let insights = a.insights
        return VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Postřehy z vašich účtenek")
            VStack(spacing: GSpacing.m) {
                ForEach(insights) { i in
                    HStack(alignment: .top, spacing: GSpacing.m) {
                        GIconCircle(icon: i.icon, accent: Color.gAccent(i.accent), size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(i.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                            Text(i.text).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    if i.id != insights.last?.id { Divider().overlay(Color.gDivider) }
                }
            }
            .gCard()
        }
    }

    // MARK: Kde nakoupíte levněji

    private func pricesSection(_ a: ReceiptAnalysis) -> some View {
        let gaps = a.priceGaps
        return VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Kde nakoupíte levněji")
            VStack(alignment: .leading, spacing: GSpacing.m) {
                if a.potentialSaving > 0 {
                    Label("Mohli jste ušetřit \(Money.format(a.potentialSaving))", systemImage: "tag.fill")
                        .font(.gCaptionMedium).foregroundStyle(Color.gSuccess)
                        .padding(.horizontal, GSpacing.m).padding(.vertical, GSpacing.s)
                        .background(Color.gSuccessWeak, in: Capsule())
                }
                ForEach(gaps) { gap in
                    HStack(alignment: .top, spacing: GSpacing.m) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(gap.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                            priceLine(store: gap.cheapStore, price: gap.cheapPrice, unit: gap.unit, cheapest: true)
                            priceLine(store: gap.dearStore, price: gap.dearPrice, unit: gap.unit, cheapest: false)
                        }
                        Spacer(minLength: GSpacing.s)
                        if gap.saving > 0 {
                            GStatusBadge(text: "−\(Money.format(gap.saving))", kind: .ok)
                        }
                    }
                    if gap.id != gaps.last?.id { Divider().overlay(Color.gDivider) }
                }
            }
            .gCard()
        }
    }

    private func priceLine(store: String, price: Decimal, unit: String, cheapest: Bool) -> some View {
        HStack(spacing: GSpacing.s) {
            Circle().fill(cheapest ? Color.gSuccess : Color.gBorder).frame(width: 7, height: 7)
            Text(store).font(.gCaption).foregroundStyle(cheapest ? Color.gTextPrimary : Color.gTextSecondary)
            Text(ReceiptAnalysis.unitPrice(price, unit))
                .font(cheapest ? Font.gCaptionMedium : Font.gCaption)
                .foregroundStyle(cheapest ? Color.gSuccess : Color.gTextSecondary)
                .monospacedDigit()
        }
    }

    // MARK: Kupujete pravidelně / Nejvíc utraceno

    private func frequentSection(_ a: ReceiptAnalysis) -> some View {
        statsSection(title: "Kupujete pravidelně", items: a.frequent) { item in
            "\(item.purchases)× nakoupeno · celkem \(ReceiptAnalysis.quantity(item.quantity, item.unit))"
        }
    }

    private func topItemsSection(_ a: ReceiptAnalysis) -> some View {
        statsSection(title: "Nejvíc utraceno za", items: a.topBySpend) { item in
            item.group.title
        }
    }

    private func statsSection(title: String, items: [ReceiptAnalysis.ItemStat],
                              subtitle: @escaping (ReceiptAnalysis.ItemStat) -> String) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: title)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: item.group.icon, accent: Color.gAccent(item.group.accent), size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).font(.gBody).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                            Text(subtitle(item)).font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(1)
                        }
                        Spacer(minLength: GSpacing.s)
                        Text(Money.format(item.spent)).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).monospacedDigit()
                    }
                    .padding(.vertical, GSpacing.s)
                    if index < items.count - 1 { Divider().overlay(Color.gDivider).padding(.leading, 36 + GSpacing.m) }
                }
            }
            .gCard()
        }
    }

    // MARK: DPH and receipts

    private func vatSection(_ a: ReceiptAnalysis) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "DPH")
            VStack(spacing: 0) {
                ForEach(a.vat, id: \.rate) { line in
                    GInfoRow(label: "Sazba \(line.rate) % (základ \(Money.format(line.base)))", value: Money.format(line.vat))
                }
                Divider().overlay(Color.gDivider)
                HStack {
                    Text("Na DPH celkem").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Spacer()
                    Text(Money.format(a.vatTotal)).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).monospacedDigit()
                }
                .padding(.top, GSpacing.s)
            }
            .gCard()
        }
    }

    private func receiptsSection(_ a: ReceiptAnalysis) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Účtenky (\(a.receipts.count))")
            VStack(spacing: 0) {
                ForEach(Array(a.receipts.enumerated()), id: \.element.id) { index, t in
                    NavigationLink(value: Route.transaction(t.id)) {
                        GTransactionRow(transaction: t, subtitle: "\(t.date.gDayTitle) · \(ReceiptAnalysis.plural(t.receipt?.items.count ?? 0, "položka", "položky", "položek"))")
                    }
                    .buttonStyle(.plain)
                    if index < a.receipts.count - 1 { Divider().overlay(Color.gDivider).padding(.leading, GSize.avatar + GSpacing.m) }
                }
            }
            .gCard()
        }
    }
}
