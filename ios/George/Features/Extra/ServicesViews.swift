import SwiftUI

// Další služby: Dobití kreditu, Vstupenky, Dálniční známka, Pojištění cest. Every purchase is paid from the main account.

private enum FlowStep { case form, summary, pin, done }

// MARK: Dobití kreditu

struct TopUpFlow: View {
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var step = FlowStep.form
    @State private var op = "O2"
    @State private var number = ""
    @State private var amount = 300
    @State private var custom = ""
    @State private var useCustom = false
    @State private var showErrors = false

    private let operators = ["O2", "T-Mobile", "Vodafone"]
    private let amounts = [200, 300, 500, 1000]

    private var digits: String {
        let d = number.filter(\.isNumber)
        return d.count == 12 && d.hasPrefix("420") ? String(d.dropFirst(3)) : d
    }
    private var numberError: String? { digits.count == 9 ? nil : "Zadejte 9místné české číslo." }
    private var finalAmount: Int? { useCustom ? Int(custom.filter(\.isNumber)) : amount }
    private var amountError: String? {
        guard let a = finalAmount, a >= 100, a <= 5000 else { return "Částka musí být od 100 do 5 000 Kč." }
        return nil
    }
    private var prettyNumber: String {
        let d = Array(digits)
        guard d.count == 9 else { return number }
        return "+420 \(String(d[0..<3])) \(String(d[3..<6])) \(String(d[6..<9]))"
    }

    var body: some View {
        ExtraSheet(title: "Dobití kreditu", step: label, onBack: back) {
            switch step {
            case .form:
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    Text("Operátor").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    HStack(spacing: GSpacing.s) {
                        ForEach(operators, id: \.self) { o in ExtraChip(title: o, selected: op == o) { op = o } }
                    }
                    ExtraField(label: "Telefonní číslo", text: $number, placeholder: "777 123 456", keyboard: .phonePad,
                               error: showErrors ? numberError : nil)
                    Button { number = store.customer.phone } label: {
                        Label("Moje číslo \(store.customer.phone)", systemImage: "person.crop.circle")
                            .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                    }
                    Text("Částka").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: GSpacing.s)], spacing: GSpacing.s) {
                        ForEach(amounts, id: \.self) { a in
                            ExtraChip(title: ExtraFormat.kc(Double(a)), selected: !useCustom && amount == a) { useCustom = false; amount = a }
                        }
                        ExtraChip(title: "Jiná", selected: useCustom) { useCustom = true }
                    }
                    if useCustom {
                        ExtraField(label: "Vlastní částka", text: $custom, placeholder: "100 až 5 000", keyboard: .numberPad,
                                   suffix: "Kč", error: showErrors ? amountError : nil)
                    }
                }
            case .summary:
                ExtraDetailCard(title: "Shrnutí", details: [
                    ExtraDetail(label: "Operátor", value: op),
                    ExtraDetail(label: "Telefonní číslo", value: prettyNumber),
                    ExtraDetail(label: "Částka", value: ExtraFormat.kc(Double(finalAmount ?? 0))),
                    ExtraDetail(label: "Z účtu", value: store.mainAccount.name),
                ])
            case .pin:
                ExtraPinPad(title: "Potvrďte dobití") { pay() }
            case .done:
                ExtraSuccessView(title: "Kredit dobit",
                                 message: "\(ExtraFormat.kc(Double(finalAmount ?? 0))) jsme poslali na číslo \(prettyNumber). Kredit bude připsán během pár minut.")
            }
        } footer: {
            switch step {
            case .form:
                GPrimaryButton(title: "Pokračovat") {
                    showErrors = true
                    if numberError == nil && amountError == nil { withAnimation { step = .summary } }
                }
            case .summary: GPrimaryButton(title: "Zaplatit \(ExtraFormat.kc(Double(finalAmount ?? 0)))") { withAnimation { step = .pin } }
            case .pin: EmptyView()
            case .done: GPrimaryButton(title: "Hotovo") { dismiss() }
            }
        }
        .onAppear { if number.isEmpty { number = store.customer.phone } }
    }

    private var label: String? {
        switch step {
        case .form: "Krok 1 ze 3"
        case .summary: "Krok 2 ze 3"
        case .pin: "Krok 3 ze 3"
        case .done: nil
        }
    }
    private var back: (() -> Void)? {
        switch step {
        case .summary: { withAnimation { step = .form } }
        case .pin: { withAnimation { step = .summary } }
        default: nil
        }
    }

    private func pay() {
        let value = Decimal(finalAmount ?? 0)
        store.payService(name: "Dobití kreditu \(op)", amount: value, message: prettyNumber)
        ExtraStore.shared.add(ServicePurchase(id: UUID().uuidString, kind: .topUp, title: "Dobití kreditu \(op)", subtitle: prettyNumber,
                                              amount: value, date: Date(), validFrom: nil, validTo: nil, code: ExtraFormat.reference("DK")))
        withAnimation { step = .done }
    }
}

// MARK: Dálniční známka

struct VignetteFlow: View {
    enum Variant: String, CaseIterable, Identifiable {
        case annual = "Roční", month = "30denní", tenDays = "10denní"
        var id: String { rawValue }
        var price: Int { switch self { case .annual: 2440; case .month: 450; case .tenDays: 290 } }
        var days: Int { switch self { case .annual: 365; case .month: 30; case .tenDays: 10 } }
    }

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var step = FlowStep.form
    @State private var plate = ""
    @State private var country = "CZ"
    @State private var variant = Variant.annual
    @State private var start = Calendar.current.startOfDay(for: Date())
    @State private var showErrors = false
    @State private var code = ""

    private var cleanPlate: String { plate.uppercased().filter { $0.isLetter || $0.isNumber } }
    private var plateError: String? {
        let ok = (5...8).contains(cleanPlate.count) && cleanPlate.contains(where: \.isNumber)
        return ok ? nil : "Zadejte registrační značku (5 až 8 znaků, např. 1AB 2345)."
    }
    private var end: Date { Calendar.current.date(byAdding: .day, value: variant.days - 1, to: start) ?? start }

    var body: some View {
        ExtraSheet(title: "Dálniční známka", step: label, onBack: back) {
            switch step {
            case .form:
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: "road.lanes", accent: .gForest, size: 44)
                        Text("Elektronická známka pro osobní auta do 3,5 t. Nic nelepíte, kontrola probíhá podle SPZ.")
                            .font(.gCallout).foregroundStyle(Color.gTextSecondary)
                    }
                    ExtraField(label: "Registrační značka (SPZ)", text: $plate, placeholder: "1AB 2345",
                               error: showErrors ? plateError : nil, capitalization: .characters)
                    Text("Stát registrace").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    HStack(spacing: GSpacing.s) {
                        ForEach(["CZ", "SK", "D", "PL", "A"], id: \.self) { c in ExtraChip(title: c, selected: country == c) { country = c } }
                    }
                    Text("Typ známky").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    ForEach(Variant.allCases) { v in
                        ExtraOptionRow(title: v.rawValue, subtitle: "Platí \(v.days) dní", trailing: ExtraFormat.kc(Double(v.price)),
                                       selected: variant == v) { variant = v }
                    }
                    DatePicker("Platnost od", selection: $start,
                               in: Calendar.current.startOfDay(for: Date())...(Calendar.current.date(byAdding: .day, value: 90, to: Date()) ?? Date()),
                               displayedComponents: .date)
                        .font(.gBody).foregroundStyle(Color.gTextPrimary)
                        .environment(\.locale, Locale(identifier: "cs_CZ"))
                        .gCard(padding: GSpacing.m)
                    Text("Platí do \(end.gShort) včetně.").font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                }
            case .summary:
                ExtraDetailCard(title: "Shrnutí", details: summary)
            case .pin:
                ExtraPinPad(title: "Potvrďte nákup") { pay() }
            case .done:
                ExtraSuccessView(title: "Známka zakoupena",
                                 message: "Dálniční známka pro \(cleanPlate) je zaevidovaná. Doklad o koupi najdete v Extra v Mých nákupech.",
                                 details: summary + [ExtraDetail(label: "Číslo dokladu", value: code)])
            }
        } footer: {
            switch step {
            case .form:
                GPrimaryButton(title: "Pokračovat") {
                    showErrors = true
                    if plateError == nil { withAnimation { step = .summary } }
                }
            case .summary: GPrimaryButton(title: "Zaplatit \(ExtraFormat.kc(Double(variant.price)))") { withAnimation { step = .pin } }
            case .pin: EmptyView()
            case .done: GPrimaryButton(title: "Hotovo") { dismiss() }
            }
        }
    }

    private var summary: [ExtraDetail] {
        [ExtraDetail(label: "SPZ", value: "\(cleanPlate) (\(country))"),
         ExtraDetail(label: "Typ", value: "\(variant.rawValue), osobní do 3,5 t"),
         ExtraDetail(label: "Platnost", value: "\(start.gShort) až \(end.gShort)"),
         ExtraDetail(label: "Cena", value: ExtraFormat.kc(Double(variant.price)))]
    }

    private var label: String? {
        switch step {
        case .form: "Krok 1 ze 3"
        case .summary: "Krok 2 ze 3"
        case .pin: "Krok 3 ze 3"
        case .done: nil
        }
    }
    private var back: (() -> Void)? {
        switch step {
        case .summary: { withAnimation { step = .form } }
        case .pin: { withAnimation { step = .summary } }
        default: nil
        }
    }

    private func pay() {
        code = ExtraFormat.reference("DZ")
        let price = Decimal(variant.price)
        store.payService(name: "Dálniční známka \(variant.rawValue.lowercased())", amount: price, message: cleanPlate)
        ExtraStore.shared.add(ServicePurchase(id: UUID().uuidString, kind: .vignette, title: "Dálniční známka \(variant.rawValue.lowercased())",
                                              subtitle: cleanPlate, amount: price, date: Date(), validFrom: start, validTo: end, code: code))
        withAnimation { step = .done }
    }
}

// MARK: Pojištění cest

struct TravelInsuranceFlow: View {
    enum Area: String, CaseIterable, Identifiable {
        case cz = "Česko", europe = "Evropa", world = "Celý svět"
        var id: String { rawValue }
        var factor: Double { switch self { case .cz: 0.6; case .europe: 1; case .world: 1.8 } }
    }
    enum Plan: String, CaseIterable, Identifiable {
        case basic = "Základ", optimum = "Optimum", exclusive = "Exclusive"
        var id: String { rawValue }
        var perDay: Double { switch self { case .basic: 25; case .optimum: 39; case .exclusive: 59 } }
        var cover: String {
            switch self {
            case .basic: "Léčebné výlohy 3 mil. Kč"
            case .optimum: "Léčebné výlohy 6 mil. Kč, zavazadla, odpovědnost"
            case .exclusive: "Léčebné výlohy 10 mil. Kč, storno zájezdu, zimní sporty"
            }
        }
    }

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var step = FlowStep.form
    @State private var area = Area.europe
    @State private var plan = Plan.optimum
    @State private var from = Calendar.current.startOfDay(for: Date())
    @State private var to = Calendar.current.date(byAdding: .day, value: 6, to: Calendar.current.startOfDay(for: Date())) ?? Date()
    @State private var persons = 1
    @State private var code = ""

    private var days: Int { max(1, (Calendar.current.dateComponents([.day], from: from, to: to).day ?? 0) + 1) }
    private var price: Double { (Double(days * persons) * plan.perDay * area.factor).rounded() }
    private var dateError: String? { to < from ? "Datum návratu musí být po datu odjezdu." : nil }

    var body: some View {
        ExtraSheet(title: "Pojištění cest", step: label, onBack: back) {
            switch step {
            case .form:
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    Text("Kam jedete").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    HStack(spacing: GSpacing.s) {
                        ForEach(Area.allCases) { a in ExtraChip(title: a.rawValue, selected: area == a) { area = a } }
                    }
                    VStack(spacing: 0) {
                        DatePicker("Odjezd", selection: $from, in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date)
                            .padding(.vertical, GSpacing.s)
                        Divider().overlay(Color.gDivider)
                        DatePicker("Návrat", selection: $to, in: from..., displayedComponents: .date)
                            .padding(.vertical, GSpacing.s)
                        Divider().overlay(Color.gDivider)
                        Stepper("Počet osob: \(persons)", value: $persons, in: 1...6)
                            .padding(.vertical, GSpacing.s)
                    }
                    .font(.gBody).foregroundStyle(Color.gTextPrimary)
                    .environment(\.locale, Locale(identifier: "cs_CZ"))
                    .gCard(padding: GSpacing.m)
                    if let dateError { Text(dateError).font(.gSmall).foregroundStyle(Color.gError) }
                    Text("Varianta").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    ForEach(Plan.allCases) { p in
                        ExtraOptionRow(title: p.rawValue, subtitle: p.cover,
                                       trailing: ExtraFormat.kc(Double(days * persons) * p.perDay * area.factor),
                                       selected: plan == p) { plan = p }
                    }
                }
            case .summary:
                ExtraDetailCard(title: "Shrnutí", details: summary)
            case .pin:
                ExtraPinPad(title: "Potvrďte pojištění") { pay() }
            case .done:
                VStack(spacing: GSpacing.l) {
                    ExtraSuccessView(title: "Jste pojištěni",
                                     message: "Pojistku jsme poslali na \(store.customer.email). Kartičku s asistencí najdete v Mých nákupech.",
                                     details: summary + [ExtraDetail(label: "Číslo pojistky", value: code)])
                }
            }
        } footer: {
            switch step {
            case .form:
                GPrimaryButton(title: "Pokračovat za \(ExtraFormat.kc(price))", disabled: dateError != nil) { withAnimation { step = .summary } }
            case .summary: GPrimaryButton(title: "Zaplatit \(ExtraFormat.kc(price))") { withAnimation { step = .pin } }
            case .pin: EmptyView()
            case .done: GPrimaryButton(title: "Hotovo") { dismiss() }
            }
        }
    }

    private var summary: [ExtraDetail] {
        [ExtraDetail(label: "Území", value: area.rawValue),
         ExtraDetail(label: "Termín", value: "\(from.gShort) až \(to.gShort) (\(days) dní)"),
         ExtraDetail(label: "Pojištění", value: "\(persons) × \(store.customer.fullName.split(separator: " ").first.map(String.init) ?? "")\(persons > 1 ? " a další" : "")"),
         ExtraDetail(label: "Varianta", value: plan.rawValue),
         ExtraDetail(label: "Cena", value: ExtraFormat.kc(price))]
    }

    private var label: String? {
        switch step {
        case .form: "Krok 1 ze 3"
        case .summary: "Krok 2 ze 3"
        case .pin: "Krok 3 ze 3"
        case .done: nil
        }
    }
    private var back: (() -> Void)? {
        switch step {
        case .summary: { withAnimation { step = .form } }
        case .pin: { withAnimation { step = .summary } }
        default: nil
        }
    }

    private func pay() {
        code = ExtraFormat.reference("CP")
        let value = Decimal(price)
        store.payService(name: "Pojištění cest \(area.rawValue)", amount: value, message: code)
        ExtraStore.shared.add(ServicePurchase(id: UUID().uuidString, kind: .travel, title: "Pojištění cest, \(area.rawValue)",
                                              subtitle: "\(plan.rawValue) · \(persons) os.", amount: value, date: Date(),
                                              validFrom: from, validTo: to, code: code))
        withAnimation { step = .done }
    }
}

// MARK: Vstupenky

struct TicketEvent: Identifiable, Hashable {
    let id: String
    var title: String
    var venue: String
    var daysFromNow: Int
    var hour: Int
    var price: Int
    var icon: String
    var accent: String
    var genre: String

    var date: Date {
        let day = Calendar.current.date(byAdding: .day, value: daysFromNow, to: Calendar.current.startOfDay(for: Date())) ?? Date()
        return Calendar.current.date(byAdding: .hour, value: hour, to: day) ?? day
    }

    static let all: [TicketEvent] = [
        TicketEvent(id: "ev-1", title: "Vánoční koncert", venue: "Rudolfinum, Praha 1", daysFromNow: 12, hour: 19, price: 690, icon: "music.note", accent: "lila", genre: "Koncert"),
        TicketEvent(id: "ev-2", title: "Louskáček", venue: "Národní divadlo, Praha 1", daysFromNow: 18, hour: 19, price: 890, icon: "theatermasks.fill", accent: "rose", genre: "Balet"),
        TicketEvent(id: "ev-3", title: "HC Sparta Praha vs. HC Oceláři Třinec", venue: "O2 universum, Praha 9", daysFromNow: 4, hour: 17, price: 350, icon: "hockey.puck.fill", accent: "carrot", genre: "Sport"),
        TicketEvent(id: "ev-4", title: "Stand-up večer", venue: "Lucerna Music Bar, Praha 1", daysFromNow: 6, hour: 20, price: 320, icon: "mic.fill", accent: "honey", genre: "Humor"),
        TicketEvent(id: "ev-5", title: "Výstava: Světlo a čas", venue: "Veletržní palác, Praha 7", daysFromNow: 1, hour: 10, price: 220, icon: "photo.artframe", accent: "teal", genre: "Výstava"),
        TicketEvent(id: "ev-6", title: "Silvestrovská párty", venue: "Forum Karlín, Praha 8", daysFromNow: 34, hour: 21, price: 990, icon: "sparkles", accent: "indigo", genre: "Party"),
    ]
}

struct TicketsView: View {
    @State private var buying: TicketEvent?
    private var extra: ExtraStore { ExtraStore.shared }

    var body: some View {
        ExtraScreen(title: "Vstupenky", subtitle: "Kultura, sport a zábava v Praze.") {
            let mine = extra.purchases(of: .ticket)
            if !mine.isEmpty {
                GSectionHeader(title: "Moje vstupenky")
                ExtraCard {
                    ForEach(Array(mine.enumerated()), id: \.element.id) { index, p in
                        if index > 0 { Divider().overlay(Color.gDivider) }
                        NavigationLink { PurchaseDetailView(purchaseId: p.id) } label: {
                            GListRow(icon: "qrcode", title: p.title, subtitle: p.subtitle)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            GSectionHeader(title: "Doporučujeme")
            ForEach(TicketEvent.all) { event in
                HStack(spacing: GSpacing.m) {
                    GIconCircle(icon: event.icon, accent: .gAccent(event.accent), size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(2)
                        Text("\(event.date.gDayTitle), \(event.date.gTime) · \(event.venue)")
                            .font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(2)
                        Text("od \(ExtraFormat.kc(Double(event.price)))").font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary)
                    }
                    Spacer(minLength: 0)
                    GPillButton(title: "Koupit") { buying = event }
                }
                .gCard(padding: GSpacing.m)
            }
        }
        .sheet(item: $buying) { TicketPurchaseFlow(event: $0) }
    }
}

struct TicketPurchaseFlow: View {
    var event: TicketEvent
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var step = FlowStep.form
    @State private var count = 1
    @State private var zone = "Standard"
    @State private var purchaseId: String?

    private var unit: Int { zone == "VIP" ? event.price * 2 : event.price }
    private var total: Int { unit * count }

    var body: some View {
        ExtraSheet(title: "Vstupenky", step: nil, onBack: step == .pin ? { withAnimation { step = .form } } : nil) {
            switch step {
            case .form, .summary:
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: event.icon, accent: .gAccent(event.accent), size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                            Text("\(ExtraFormat.dateLong(event.date)), \(event.date.gTime)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            Text(event.venue).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        }
                    }
                    Text("Kategorie").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    ExtraOptionRow(title: "Standard", trailing: ExtraFormat.kc(Double(event.price)), selected: zone == "Standard") { zone = "Standard" }
                    ExtraOptionRow(title: "VIP", subtitle: "Nejlepší místa a šatna zdarma", trailing: ExtraFormat.kc(Double(event.price * 2)), selected: zone == "VIP") { zone = "VIP" }
                    Stepper("Počet vstupenek: \(count)", value: $count, in: 1...6)
                        .font(.gBody).foregroundStyle(Color.gTextPrimary)
                        .gCard(padding: GSpacing.m)
                    HStack {
                        Text("Celkem").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Spacer()
                        Text(ExtraFormat.kc(Double(total))).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    }
                    .padding(.horizontal, GSpacing.xs)
                }
            case .pin:
                ExtraPinPad(title: "Potvrďte nákup") { pay() }
            case .done:
                VStack(spacing: GSpacing.l) {
                    ExtraSuccessView(title: "Vstupenky jsou vaše",
                                     message: "Vstupenky najdete ve Vstupenkách v sekci Extra. Při vstupu ukažte QR kód.")
                    if let purchaseId, let p = ExtraStore.shared.purchases.first(where: { $0.id == purchaseId }),
                       let qr = ExtraQR.image(p.code) {
                        Image(uiImage: qr).interpolation(.none).resizable().scaledToFit()
                            .frame(width: 180, height: 180)
                            .padding(GSpacing.m)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: GRadius.large))
                        Text(p.code).font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
                    }
                }
            }
        } footer: {
            switch step {
            case .form, .summary: GPrimaryButton(title: "Zaplatit \(ExtraFormat.kc(Double(total)))") { withAnimation { step = .pin } }
            case .pin: EmptyView()
            case .done: GPrimaryButton(title: "Hotovo") { dismiss() }
            }
        }
    }

    private func pay() {
        let value = Decimal(total)
        store.payService(name: "Vstupenky: \(event.title)", amount: value, message: "\(count)× \(zone)")
        let p = ServicePurchase(id: UUID().uuidString, kind: .ticket, title: event.title,
                                subtitle: "\(count)× \(zone) · \(event.date.gShort) \(event.date.gTime)",
                                amount: value, date: Date(), validFrom: event.date, validTo: event.date, code: ExtraFormat.reference("VST"))
        ExtraStore.shared.add(p)
        purchaseId = p.id
        withAnimation { step = .done }
    }
}

// MARK: Purchases

struct PurchaseRow: View {
    var purchase: ServicePurchase
    var body: some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: purchase.icon, accent: .gAccent(purchase.accent), size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(purchase.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                Text(purchase.validTo.map { "\(purchase.subtitle) · do \($0.gShort)" } ?? purchase.subtitle)
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(1)
            }
            Spacer(minLength: GSpacing.s)
            Text(Money.format(-purchase.amount)).font(.inter(15, .semibold)).foregroundStyle(Color.gTextPrimary)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
        }
        .padding(.vertical, GSpacing.m)
        .contentShape(Rectangle())
    }
}

struct PurchaseDetailView: View {
    var purchaseId: String

    var body: some View {
        if let p = ExtraStore.shared.purchases.first(where: { $0.id == purchaseId }) {
            ExtraScreen(title: p.title, subtitle: p.subtitle, color: .gAccent(p.accent)) {
                if p.kind == .ticket || p.kind == .travel, let qr = ExtraQR.image(p.code) {
                    VStack(spacing: GSpacing.s) {
                        Image(uiImage: qr).interpolation(.none).resizable().scaledToFit()
                            .frame(width: 200, height: 200)
                        Text(p.code).font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(GSpacing.l)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
                    .gCardShadow()
                }
                ExtraDetailCard(details: details(p))
                if p.kind == .travel {
                    ExtraCard {
                        GListRow(icon: "cross.case.fill", title: "Asistence v zahraničí", subtitle: "Volejte nonstop, číslo najdete v pojistce", showsChevron: false)
                    }
                }
            }
        }
    }

    private func details(_ p: ServicePurchase) -> [ExtraDetail] {
        var rows = [ExtraDetail(label: "Zaplaceno", value: Money.format(p.amount)),
                    ExtraDetail(label: "Datum nákupu", value: "\(p.date.gShort) \(p.date.gTime)"),
                    ExtraDetail(label: "Číslo dokladu", value: p.code)]
        if let from = p.validFrom, let to = p.validTo, p.kind != .ticket {
            rows.append(ExtraDetail(label: "Platnost", value: "\(from.gShort) až \(to.gShort)"))
            let active = Date() >= Calendar.current.startOfDay(for: from) && Date() <= (Calendar.current.date(byAdding: .day, value: 1, to: to) ?? to)
            rows.append(ExtraDetail(label: "Stav", value: active ? "Platná" : (Date() < from ? "Začne platit \(from.gShort)" : "Neplatná")))
        }
        return rows
    }
}
