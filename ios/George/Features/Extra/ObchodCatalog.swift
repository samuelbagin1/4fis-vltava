import Foundation

// Obchod: the product catalog. Rates and prices are illustrative mock values.

struct ShopProduct: Identifiable, Hashable {
    enum Field: Hashable {
        case text(key: String, label: String, placeholder: String)
        case email(key: String, label: String)
        case phone(key: String, label: String)
        case amount(key: String, label: String, min: Int, max: Int, defaultValue: Int)
        case choice(key: String, label: String, options: [String])

        var key: String {
            switch self {
            case .text(let k, _, _), .email(let k, _), .phone(let k, _), .amount(let k, _, _, _, _), .choice(let k, _, _): return k
            }
        }
        var label: String {
            switch self {
            case .text(_, let l, _), .email(_, let l), .phone(_, let l), .amount(_, let l, _, _, _), .choice(_, let l, _): return l
            }
        }
    }

    enum Action: Hashable { case apply, travelQuickBuy }

    let id: String
    var name: String
    var icon: String
    var accent: String
    var claim: String
    var intro: String
    var benefits: [String]
    var params: [ExtraDetail]
    var fields: [Field]
    var action: Action = .apply
    /// Account kind the customer may already own (shows "Máte sjednáno").
    var ownedKind: Account.Kind? = nil
    var cta: String = "Sjednat online"
}

enum ShopCatalog {
    static let contactFields: [ShopProduct.Field] = [
        .text(key: "name", label: "Jméno a příjmení", placeholder: "Tereza Nováková"),
        .email(key: "email", label: "E-mail"),
        .phone(key: "phone", label: "Mobilní telefon"),
    ]

    static let all: [ShopProduct] = [
        ShopProduct(
            id: "savings", name: "Spořicí účet", icon: "banknote.fill", accent: "forest",
            claim: "Úrok až 3,5 % ročně",
            intro: "Odkládejte si peníze stranou a nechte je vydělávat. Peníze máte kdykoliv k dispozici.",
            benefits: ["Vedení účtu zdarma", "Peníze kdykoliv k dispozici bez výpovědní lhůty", "Spořicí obálky na konkrétní cíle", "Pojištění vkladů do 100 000 EUR"],
            params: [ExtraDetail(label: "Úroková sazba", value: "až 3,5 % p.a."), ExtraDetail(label: "Vedení účtu", value: "0 Kč"), ExtraDetail(label: "Minimální vklad", value: "bez omezení")],
            fields: [.amount(key: "monthly", label: "Kolik chcete měsíčně spořit", min: 100, max: 100_000, defaultValue: 2000),
                     .choice(key: "goal", label: "Na co spoříte", options: ["Rezerva", "Dovolená", "Bydlení", "Bez cíle"])] + contactFields,
            ownedKind: .savings, cta: "Založit spořicí účet"),
        ShopProduct(
            id: "credit", name: "Kreditní karta", icon: "creditcard.fill", accent: "indigo",
            claim: "Až 45 dní bez úroku",
            intro: "Plaťte teď a splaťte později. Když vyčerpanou částku vrátíte do konce bezúročného období, neplatíte žádný úrok.",
            benefits: ["Bezúročné období až 45 dní", "Cestovní pojištění ke kartě", "Apple Pay a Google Pay", "Splátky nákupů na pokračování"],
            params: [ExtraDetail(label: "Úvěrový limit", value: "10 000 až 300 000 Kč"), ExtraDetail(label: "Úroková sazba", value: "24,9 % p.a."), ExtraDetail(label: "Vedení karty", value: "0 Kč při útratě 5 000 Kč měsíčně")],
            fields: [.amount(key: "limit", label: "Požadovaný úvěrový limit", min: 10_000, max: 300_000, defaultValue: 30_000),
                     .amount(key: "income", label: "Čistý měsíční příjem", min: 1, max: 1_000_000, defaultValue: 18_000)] + contactFields,
            ownedKind: .credit, cta: "Chci kreditní kartu"),
        ShopProduct(
            id: "loan", name: "Půjčka", icon: "banknote", accent: "carrot",
            claim: "Peníze na účtu ještě dnes",
            intro: "Půjčka na cokoliv bez zajištění a ručitele. Sjednáte ji online za pár minut.",
            benefits: ["Bez poplatku za sjednání a vedení", "Mimořádné splátky zdarma", "Odklad splátky až 3× za dobu trvání", "Peníze na účtu do pár minut"],
            params: [ExtraDetail(label: "Výše půjčky", value: "20 000 až 1 000 000 Kč"), ExtraDetail(label: "Doba splácení", value: "1 až 10 let"), ExtraDetail(label: "Úroková sazba", value: "od 6,9 % p.a.")],
            fields: [.amount(key: "amount", label: "Kolik si chcete půjčit", min: 20_000, max: 1_000_000, defaultValue: 150_000),
                     .amount(key: "months", label: "Doba splácení v měsících", min: 12, max: 120, defaultValue: 60),
                     .choice(key: "purpose", label: "Účel půjčky", options: ["Bydlení", "Auto", "Vzdělání", "Cokoliv"]),
                     .amount(key: "income", label: "Čistý měsíční příjem", min: 1, max: 1_000_000, defaultValue: 18_000)] + contactFields,
            cta: "Chci půjčku"),
        ShopProduct(
            id: "mortgage", name: "Hypotéka", icon: "house.fill", accent: "stone",
            claim: "Vlastní bydlení s hypotékou",
            intro: "Pomůžeme vám s financováním bydlení od výběru nemovitosti až po podpis smlouvy.",
            benefits: ["Odhad nemovitosti zdarma", "Fixace na 1 až 10 let", "Mimořádná splátka až 25 % ročně", "Osobní hypoteční specialista"],
            params: [ExtraDetail(label: "Úroková sazba", value: "od 4,49 % p.a."), ExtraDetail(label: "Výše úvěru", value: "až 90 % ceny nemovitosti"), ExtraDetail(label: "Splatnost", value: "až 30 let")],
            fields: [.amount(key: "price", label: "Cena nemovitosti", min: 500_000, max: 50_000_000, defaultValue: 5_500_000),
                     .amount(key: "amount", label: "Výše hypotéky", min: 300_000, max: 40_000_000, defaultValue: 4_400_000),
                     .choice(key: "fix", label: "Fixace", options: ["3 roky", "5 let", "7 let", "10 let"])] + contactFields,
            cta: "Nezávazně poptat"),
        ShopProduct(
            id: "travel", name: "Pojištění cest", icon: "airplane", accent: "teal",
            claim: "Od 25 Kč na den",
            intro: "Cestovní pojištění sjednáte během minuty, i když už jste na letišti.",
            benefits: ["Léčebné výlohy až 10 mil. Kč", "Asistence nonstop v češtině", "Pojištění zavazadel a odpovědnosti", "Platí od okamžiku sjednání"],
            params: [ExtraDetail(label: "Cena", value: "od 25 Kč za den"), ExtraDetail(label: "Územní platnost", value: "Česko, Evropa, svět")],
            fields: [], action: .travelQuickBuy, cta: "Sjednat pojištění"),
        ShopProduct(
            id: "home", name: "Pojištění domácnosti", icon: "sofa.fill", accent: "rose",
            claim: "Ochrana bytu i věcí",
            intro: "Pojištění vybavení domácnosti a odpovědnosti v běžném životě. I pro podnájem a kolej.",
            benefits: ["Krytí krádeže, vody i požáru", "Odpovědnost v běžném životě", "Asistence při havárii nonstop", "Sleva 10 % při roční platbě"],
            params: [ExtraDetail(label: "Cena", value: "od 89 Kč měsíčně"), ExtraDetail(label: "Pojistná částka", value: "100 000 až 3 000 000 Kč")],
            fields: [.amount(key: "sum", label: "Hodnota vybavení", min: 50_000, max: 3_000_000, defaultValue: 200_000),
                     .choice(key: "type", label: "Typ bydlení", options: ["Byt", "Rodinný dům", "Kolej nebo podnájem"]),
                     .text(key: "address", label: "Adresa pojištěného bydlení", placeholder: "Ulice, číslo, PSČ, město")] + contactFields,
            cta: "Sjednat pojištění"),
        ShopProduct(
            id: "pension", name: "Penzijní spoření", icon: "figure.and.child.holdinghands", accent: "lila",
            claim: "Státní příspěvek až 340 Kč",
            intro: "Spořte na důchod a získejte státní příspěvek i daňovou úlevu.",
            benefits: ["Státní příspěvek až 340 Kč měsíčně", "Odečet od základu daně", "Příspěvek od zaměstnavatele", "Volba investiční strategie"],
            params: [ExtraDetail(label: "Minimální příspěvek", value: "100 Kč měsíčně"), ExtraDetail(label: "Pro max. příspěvek", value: "1 700 Kč měsíčně")],
            fields: [.amount(key: "monthly", label: "Měsíční příspěvek", min: 100, max: 50_000, defaultValue: 1_700),
                     .choice(key: "strategy", label: "Strategie", options: ["Konzervativní", "Vyvážená", "Dynamická"])] + contactFields,
            ownedKind: .pension, cta: "Sjednat penzijní spoření"),
        ShopProduct(
            id: "invest", name: "Investice", icon: "chart.line.uptrend.xyaxis", accent: "lavender",
            claim: "Investujte od 500 Kč",
            intro: "Pravidelné investování do podílových fondů. Vyberete si strategii a George se postará o zbytek.",
            benefits: ["Pravidelná investice od 500 Kč", "Hotové portfolio podle vašeho profilu", "Kdykoliv změníte částku nebo přestanete", "Přehled výnosů v George"],
            params: [ExtraDetail(label: "Minimální investice", value: "500 Kč"), ExtraDetail(label: "Doporučený horizont", value: "5 let a více")],
            fields: [.amount(key: "monthly", label: "Měsíční investice", min: 500, max: 200_000, defaultValue: 1_000),
                     .choice(key: "profile", label: "Investiční profil", options: ["Konzervativní", "Vyvážený", "Dynamický"])] + contactFields,
            ownedKind: .investment, cta: "Začít investovat"),
        ShopProduct(
            id: "building", name: "Stavební spoření", icon: "building.2.fill", accent: "honey",
            claim: "Státní podpora až 1 000 Kč",
            intro: "Spořte na bydlení se státní podporou a nárokem na výhodný úvěr.",
            benefits: ["Státní podpora až 1 000 Kč ročně", "Nárok na úvěr ze stavebního spoření", "Garantovaný úrok po celou dobu", "Vhodné i pro děti"],
            params: [ExtraDetail(label: "Úrok z vkladů", value: "2,0 % p.a."), ExtraDetail(label: "Pro max. podporu", value: "1 700 Kč měsíčně")],
            fields: [.amount(key: "target", label: "Cílová částka", min: 50_000, max: 2_000_000, defaultValue: 300_000),
                     .amount(key: "monthly", label: "Měsíční vklad", min: 300, max: 50_000, defaultValue: 1_700)] + contactFields,
            cta: "Sjednat stavební spoření"),
        ShopProduct(
            id: "kids", name: "Dětský účet", icon: "figure.2.and.child.holdinghands", accent: "lime",
            claim: "Účet a karta pro děti od 8 let",
            intro: "První účet pro vaše dítě. Vy máte přehled a nastavíte limity, dítě se učí hospodařit.",
            benefits: ["Vedení účtu i karty zdarma", "Vlastní George pro dítě", "Limity a přehled pro rodiče", "Kapesné trvalým příkazem"],
            params: [ExtraDetail(label: "Věk dítěte", value: "8 až 15 let"), ExtraDetail(label: "Vedení účtu", value: "0 Kč")],
            fields: [.text(key: "child", label: "Jméno a příjmení dítěte", placeholder: "Jméno dítěte"),
                     .text(key: "birth", label: "Datum narození dítěte", placeholder: "např. 12. 5. 2015"),
                     .amount(key: "pocket", label: "Měsíční kapesné", min: 50, max: 10_000, defaultValue: 500)] + contactFields,
            cta: "Založit dětský účet"),
    ]

    static func product(_ id: String) -> ShopProduct? { all.first { $0.id == id } }
}
