import UIKit

/// Documents available under "Smlouvy a dokumenty".
enum ProfilDocument: Hashable, Identifiable {
    case smlouva
    case podminky
    case sazebnik
    case vypis(year: Int, month: Int)

    var id: String {
        switch self {
        case .smlouva: return "smlouva"
        case .podminky: return "podminky"
        case .sazebnik: return "sazebnik"
        case .vypis(let y, let m): return "vypis-\(y)-\(m)"
        }
    }

    var title: String {
        switch self {
        case .smlouva: return "Smlouva o účtu"
        case .podminky: return "Obchodní podmínky"
        case .sazebnik: return "Sazebník"
        case .vypis(let y, let m): return "Výpis z účtu \(ProfilDocument.monthName(m)) \(y)"
        }
    }

    var fileName: String {
        switch self {
        case .smlouva: return "Smlouva-o-uctu.pdf"
        case .podminky: return "Obchodni-podminky.pdf"
        case .sazebnik: return "Sazebnik.pdf"
        case .vypis(let y, let m): return String(format: "Vypis-%04d-%02d.pdf", y, m)
        }
    }

    var icon: String {
        switch self {
        case .smlouva: return "signature"
        case .podminky: return "text.book.closed.fill"
        case .sazebnik: return "list.bullet.rectangle.fill"
        case .vypis: return "doc.plaintext.fill"
        }
    }

    static func monthName(_ m: Int) -> String {
        let names = ["leden", "únor", "březen", "duben", "květen", "červen",
                     "červenec", "srpen", "září", "říjen", "listopad", "prosinec"]
        return names[max(0, min(11, m - 1))]
    }

    /// Completed months, newest first.
    static func recentStatements(count: Int = 4, now: Date = Date()) -> [ProfilDocument] {
        let cal = Calendar.current
        return (1...count).compactMap { offset in
            guard let d = cal.date(byAdding: .month, value: -offset, to: now) else { return nil }
            let c = cal.dateComponents([.year, .month], from: d)
            guard let y = c.year, let m = c.month else { return nil }
            return .vypis(year: y, month: m)
        }
    }
}

/// Renders our own multi-page A4 PDFs with original wording.
enum ProfilPDFRenderer {
    private enum Block {
        case title(String)
        case heading(String)
        case paragraph(String)
        case keyValue(String, String)
        case row([String], header: Bool)
        case spacer(CGFloat)
        case signature(String)
    }

    private static let page = CGRect(x: 0, y: 0, width: 595, height: 842)
    private static let margin: CGFloat = 48
    private static let headerHeight: CGFloat = 76
    private static let footerHeight: CGFloat = 54
    private static var contentWidth: CGFloat { page.width - margin * 2 }

    private static let brand = UIColor(red: 40 / 255, green: 112 / 255, blue: 237 / 255, alpha: 1)
    private static let navy = UIColor(red: 10 / 255, green: 40 / 255, blue: 92 / 255, alpha: 1)
    private static let grey = UIColor(red: 83 / 255, green: 112 / 255, blue: 144 / 255, alpha: 1)
    private static let line = UIColor(red: 228 / 255, green: 234 / 255, blue: 240 / 255, alpha: 1)

    private static func font(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "Inter-Bold"
        case .semibold: name = "Inter-SemiBold"
        case .medium: name = "Inter-Medium"
        default: name = "Inter-Regular"
        }
        return UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: weight)
    }

    static func render(_ doc: ProfilDocument, store: BankStore, profil: ProfilData) -> Data {
        let blocks = content(doc, store: store, profil: profil)
        let placed = layout(blocks)
        let pageCount = (placed.map(\.page).max() ?? 0) + 1
        let renderer = UIGraphicsPDFRenderer(bounds: page, format: {
            let f = UIGraphicsPDFRendererFormat()
            f.documentInfo = [kCGPDFContextTitle as String: doc.title, kCGPDFContextAuthor as String: "George demo"]
            return f
        }())
        return renderer.pdfData { ctx in
            for p in 0..<pageCount {
                ctx.beginPage()
                drawHeader(doc.title)
                drawFooter(page: p + 1, of: pageCount)
                for item in placed where item.page == p { draw(item.block, at: item.y, height: item.height) }
            }
        }
    }

    // MARK: Layout

    private struct Placed { var page: Int; var y: CGFloat; var height: CGFloat; var block: Block }

    private static func layout(_ blocks: [Block]) -> [Placed] {
        let top = headerHeight + 28
        let bottom = page.height - footerHeight - 12
        var result: [Placed] = []
        var pageIndex = 0
        var y = top
        for (i, block) in blocks.enumerated() {
            let h = height(of: block)
            // Keep headings with the next block.
            var needed = h
            if case .heading = block, i + 1 < blocks.count { needed += height(of: blocks[i + 1]) }
            if y + needed > bottom && y > top {
                pageIndex += 1
                y = top
                if case .spacer = block { continue }
            }
            result.append(Placed(page: pageIndex, y: y, height: h, block: block))
            y += h
        }
        return result
    }

    private static func attributes(_ block: Block) -> [NSAttributedString.Key: Any] {
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 3
        switch block {
        case .title: return [.font: font(22, .bold), .foregroundColor: navy, .paragraphStyle: para]
        case .heading: return [.font: font(13, .semibold), .foregroundColor: navy, .paragraphStyle: para]
        default: return [.font: font(10.5), .foregroundColor: navy, .paragraphStyle: para]
        }
    }

    private static func textHeight(_ text: String, width: CGFloat, attrs: [NSAttributedString.Key: Any]) -> CGFloat {
        ceil((text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                             options: [.usesLineFragmentOrigin, .usesFontLeading],
                                             attributes: attrs, context: nil).height)
    }

    private static func height(of block: Block) -> CGFloat {
        switch block {
        case .title(let t): return textHeight(t, width: contentWidth, attrs: attributes(block)) + 14
        case .heading(let t): return textHeight(t, width: contentWidth, attrs: attributes(block)) + 16
        case .paragraph(let t): return textHeight(t, width: contentWidth, attrs: attributes(block)) + 10
        case .keyValue(_, let v):
            return max(18, textHeight(v, width: contentWidth * 0.6, attrs: attributes(block))) + 4
        case .row(let cols, _):
            let w = contentWidth / CGFloat(max(1, cols.count))
            let h = cols.map { textHeight($0, width: w - 8, attrs: attributes(block)) }.max() ?? 14
            return h + 12
        case .spacer(let h): return h
        case .signature: return 70
        }
    }

    // MARK: Drawing

    private static func drawHeader(_ title: String) {
        brand.setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: page.width, height: headerHeight))
        let mark = CGRect(x: margin, y: 18, width: 40, height: 40)
        UIColor.white.setFill()
        UIBezierPath(roundedRect: mark, cornerRadius: 11).fill()
        let g = NSAttributedString(string: "G", attributes: [.font: font(24, .bold), .foregroundColor: brand])
        let gs = g.size()
        g.draw(at: CGPoint(x: mark.midX - gs.width / 2, y: mark.midY - gs.height / 2))
        NSAttributedString(string: "George", attributes: [.font: font(18, .bold), .foregroundColor: UIColor.white])
            .draw(at: CGPoint(x: mark.maxX + 12, y: 20))
        NSAttributedString(string: "Vaše banka v mobilu.", attributes: [.font: font(10), .foregroundColor: UIColor.white.withAlphaComponent(0.85)])
            .draw(at: CGPoint(x: mark.maxX + 12, y: 42))
        let t = NSAttributedString(string: title, attributes: [.font: font(10, .medium), .foregroundColor: UIColor.white])
        let ts = t.size()
        t.draw(at: CGPoint(x: page.width - margin - ts.width, y: (headerHeight - ts.height) / 2))
    }

    private static func drawFooter(page p: Int, of total: Int) {
        let y = page.height - footerHeight
        line.setFill()
        UIRectFill(CGRect(x: margin, y: y, width: contentWidth, height: 1))
        let note = NSAttributedString(string: "Ukázkový dokument z demo aplikace. Nemá právní účinky a nejde o dokument banky.",
                                      attributes: [.font: font(8), .foregroundColor: grey])
        note.draw(at: CGPoint(x: margin, y: y + 12))
        let num = NSAttributedString(string: "Strana \(p) z \(total)", attributes: [.font: font(8, .medium), .foregroundColor: grey])
        num.draw(at: CGPoint(x: page.width - margin - num.size().width, y: y + 12))
    }

    private static func draw(_ block: Block, at y: CGFloat, height h: CGFloat) {
        let attrs = attributes(block)
        switch block {
        case .title(let t), .heading(let t), .paragraph(let t):
            (t as NSString).draw(with: CGRect(x: margin, y: y, width: contentWidth, height: h),
                                 options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
        case .keyValue(let k, let v):
            (k as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: font(10.5), .foregroundColor: grey])
            (v as NSString).draw(with: CGRect(x: margin + contentWidth * 0.4, y: y, width: contentWidth * 0.6, height: h),
                                 options: [.usesLineFragmentOrigin], attributes: [.font: font(10.5, .medium), .foregroundColor: navy],
                                 context: nil)
        case .row(let cols, let header):
            let w = contentWidth / CGFloat(max(1, cols.count))
            if header {
                UIColor(red: 238 / 255, green: 244 / 255, blue: 254 / 255, alpha: 1).setFill()
                UIRectFill(CGRect(x: margin, y: y, width: contentWidth, height: h - 2))
            } else {
                line.setFill()
                UIRectFill(CGRect(x: margin, y: y + h - 1, width: contentWidth, height: 0.7))
            }
            for (i, c) in cols.enumerated() {
                let isLast = i == cols.count - 1
                let para = NSMutableParagraphStyle()
                para.alignment = isLast && cols.count > 1 ? .right : .left
                let a: [NSAttributedString.Key: Any] = [.font: font(header ? 9.5 : 10, header ? .semibold : .regular),
                                                        .foregroundColor: navy, .paragraphStyle: para]
                (c as NSString).draw(with: CGRect(x: margin + CGFloat(i) * w + 4, y: y + 6, width: w - 8, height: h),
                                     options: [.usesLineFragmentOrigin], attributes: a, context: nil)
            }
        case .spacer:
            break
        case .signature(let who):
            navy.setFill()
            UIRectFill(CGRect(x: margin, y: y + 40, width: 200, height: 0.8))
            UIRectFill(CGRect(x: margin + contentWidth - 200, y: y + 40, width: 200, height: 0.8))
            ("Za banku" as NSString).draw(at: CGPoint(x: margin, y: y + 46), withAttributes: [.font: font(9), .foregroundColor: grey])
            (who as NSString).draw(at: CGPoint(x: margin + contentWidth - 200, y: y + 46), withAttributes: [.font: font(9), .foregroundColor: grey])
        }
    }

    // MARK: Content

    private static func content(_ doc: ProfilDocument, store: BankStore, profil: ProfilData) -> [Block] {
        let c = store.customer
        let acc = store.mainAccount
        let today = Date().gShort
        let address = profil.address.replacingOccurrences(of: "\n", with: ", ")

        switch doc {
        case .smlouva:
            var b: [Block] = [
                .title("Smlouva o účtu \(acc.product)"),
                .paragraph("Číslo smlouvy \(profil.clientNumber.replacingOccurrences(of: " ", with: ""))-01 · vytvořeno \(today)"),
                .spacer(8),
                .heading("Smluvní strany"),
                .keyValue("Banka", "Provozovatel aplikace George (ukázka)"),
                .keyValue("Klient", c.fullName),
                .keyValue("Klientské číslo", profil.clientNumber),
                .keyValue("Adresa", address),
                .keyValue("E-mail", c.email),
                .keyValue("Telefon", c.phone),
                .spacer(8),
                .heading("Údaje o účtu"),
                .keyValue("Produkt", acc.product),
                .keyValue("Číslo účtu", acc.number),
                .keyValue("IBAN", acc.iban),
                .keyValue("Měna", acc.currency),
                .keyValue("Majitel", acc.owner),
                .spacer(8),
            ]
            let articles: [(String, String)] = [
                ("1. Předmět smlouvy", "Banka zřizuje a vede klientovi běžný účet v uvedené měně a poskytuje k němu platební služby, platební kartu a přístup do internetového a mobilního bankovnictví George. Klient se zavazuje dodržovat podmínky této smlouvy a obchodní podmínky, které jsou její součástí."),
                ("2. Vedení účtu", "Banka připisuje na účet přijaté platby a odepisuje z něj platby, které klient zadá, a to v rozsahu disponibilního zůstatku a nastavených limitů. Klient může s prostředky na účtu nakládat osobně, přes George nebo platební kartou."),
                ("3. Platební karty", "K účtu může být vydána jedna nebo více platebních karet. Klient chrání kartu i PIN před zneužitím a ztrátu nebo odcizení karty bez zbytečného odkladu oznámí. Kartu lze kdykoliv dočasně zablokovat přímo v aplikaci."),
                ("4. Elektronické bankovnictví", "Klient se do George přihlašuje svým PINem nebo biometrickým ověřením. Pokyny potvrzené v aplikaci mají stejnou platnost jako písemný podpis. Klient nikomu nesděluje své přihlašovací údaje a banku informuje o podezřelém přihlášení."),
                ("5. Ceny", "Za služby spojené s účtem účtuje banka ceny podle platného Sazebníku. O změně Sazebníku banka informuje klienta nejméně dva měsíce předem prostřednictvím George."),
                ("6. Výpisy", "Banka poskytuje klientovi měsíční výpis z účtu v elektronické podobě v sekci Smlouvy a dokumenty. Klient kontroluje správnost výpisu a případné nesrovnalosti oznámí bez zbytečného odkladu."),
                ("7. Doba trvání a ukončení", "Smlouva se uzavírá na dobu neurčitou. Klient ji může kdykoliv vypovědět bez udání důvodu, banka s výpovědní dobou dva měsíce. Po ukončení smlouvy banka vyplatí zůstatek účtu podle pokynu klienta."),
                ("8. Závěrečná ustanovení", "Smlouva nabývá platnosti a účinnosti dnem podpisu oběma stranami. Smlouva byla uzavřena elektronicky. Klient prohlašuje, že se se smlouvou a obchodními podmínkami seznámil a souhlasí s nimi."),
            ]
            for (h, p) in articles { b.append(.heading(h)); b.append(.paragraph(p)) }
            b.append(.spacer(16))
            b.append(.paragraph("Podepsáno elektronicky v aplikaci George dne \(today)."))
            b.append(.signature(c.fullName))
            return b

        case .podminky:
            var b: [Block] = [
                .title("Obchodní podmínky pro účty a platební služby"),
                .paragraph("Platné od 1. 1. 2026 · verze pro fyzické osoby"),
                .spacer(8),
            ]
            let sections: [(String, [String])] = [
                ("Úvodní ustanovení", [
                    "Tyto podmínky upravují vztah mezi bankou a klientem při vedení účtů, provádění plateb a používání George.",
                    "Pojmy psané s velkým počátečním písmenem mají význam uvedený v části Výklad pojmů.",
                ]),
                ("Výklad pojmů", [
                    "Disponibilní zůstatek je částka, se kterou může klient na účtu nakládat, včetně povoleného přečerpání.",
                    "Platební příkaz je pokyn klienta k provedení platby, zadaný v George, na pobočce nebo platební kartou.",
                    "Bezpečnostní prvky jsou PIN, biometrické údaje a další prostředky, kterými klient potvrzuje svou totožnost.",
                ]),
                ("Komunikace s bankou", [
                    "Banka komunikuje s klientem především prostřednictvím George, e-mailem nebo na telefonním čísle, které klient uvedl.",
                    "Klient udržuje své kontaktní údaje aktuální. Změnu může provést v aplikaci v sekci Osobní údaje.",
                    "Informační zprávy o pohybech na účtu si klient zapíná a vypíná sám v sekci Informační zprávy.",
                ]),
                ("Platby", [
                    "Banka provede platbu, pokud je platební příkaz úplný, srozumitelný a na účtu je dostatek prostředků.",
                    "Okamžité platby banka zpracovává nepřetržitě. Ostatní tuzemské platby zpracovává v pracovní dny.",
                    "Klient může platební příkaz s budoucím datem splatnosti zrušit nejpozději den před splatností.",
                    "Za správnost čísla účtu příjemce a dalších údajů odpovídá klient.",
                ]),
                ("Platební karty", [
                    "Karta je majetkem banky a je nepřenosná. Klient ji podepíše a používá jen v rozsahu platnosti a limitů.",
                    "Limity karty si klient nastavuje v George. Kartu lze dočasně zablokovat a znovu odblokovat.",
                    "Při ztrátě nebo odcizení karty klient kartu neprodleně zablokuje v aplikaci nebo na zákaznické lince.",
                ]),
                ("Bezpečnost", [
                    "Banka nikdy nežádá PIN ani přihlašovací údaje telefonem, e-mailem ani SMS zprávou.",
                    "Pokud vás někdo kontaktuje jménem banky, ověřte si v George, že volá opravdu banka.",
                    "Klient používá aktuální verzi aplikace a zabezpečené zařízení se zámkem obrazovky.",
                    "Přihlášená zařízení může klient kdykoliv zkontrolovat a odhlásit v Nastavení v části Bezpečnost.",
                ]),
                ("Odpovědnost", [
                    "Banka odpovídá za řádné provedení platby v souladu s platebním příkazem klienta.",
                    "Klient nese ztrátu z neautorizované platby jen v rozsahu stanoveném zákonem, pokud nejednal podvodně nebo hrubě nedbale.",
                ]),
                ("Reklamace", [
                    "Reklamaci může klient uplatnit v George, na pobočce nebo na zákaznické lince.",
                    "Banka reklamaci vyřídí bez zbytečného odkladu a o výsledku klienta informuje.",
                ]),
                ("Změny podmínek", [
                    "Banka může podmínky měnit. Návrh změny doručí klientovi nejméně dva měsíce před účinností.",
                    "Pokud klient se změnou nesouhlasí, může smlouvu bezplatně vypovědět před účinností změny.",
                ]),
                ("Závěrečná ustanovení", [
                    "Vztahy mezi bankou a klientem se řídí českým právem.",
                    "Tyto podmínky nabývají účinnosti dnem uvedeným v záhlaví.",
                ]),
            ]
            for (i, s) in sections.enumerated() {
                b.append(.heading("Článek \(i + 1). \(s.0)"))
                for (j, p) in s.1.enumerated() { b.append(.paragraph("\(i + 1).\(j + 1)  \(p)")) }
                b.append(.spacer(4))
            }
            return b

        case .sazebnik:
            var b: [Block] = [
                .title("Sazebník pro fyzické osoby"),
                .paragraph("Ukázkové ceny pro demo aplikaci · platné od 1. 1. 2026"),
                .spacer(8),
            ]
            let groups: [(String, [(String, String)])] = [
                ("Účty", [("Vedení účtu \(acc.product)", "0 Kč"), ("Výpis v George", "0 Kč"),
                          ("Papírový výpis poštou", "50 Kč"), ("Zrušení účtu", "0 Kč")]),
                ("Platby", [("Tuzemská platba v George", "0 Kč"), ("Okamžitá platba v George", "0 Kč"),
                            ("Trvalý příkaz", "0 Kč"), ("Platba zadaná na pobočce", "50 Kč"),
                            ("Zahraniční platba SEPA", "0 Kč"), ("Zahraniční platba mimo SEPA", "250 Kč")]),
                ("Karty", [("Vedení debetní karty", "0 Kč"), ("Výběr z bankomatu banky", "0 Kč"),
                           ("Výběr z bankomatu jiné banky", "39 Kč"), ("Výběr v zahraničí", "100 Kč"),
                           ("Vydání nové karty při ztrátě", "150 Kč"), ("Zjištění PIN v George", "0 Kč")]),
                ("Informační zprávy", [("Push notifikace", "0 Kč"), ("E-mail", "0 Kč"), ("SMS zpráva", "2 Kč za zprávu")]),
                ("Ostatní", [("Potvrzení o zůstatku", "100 Kč"), ("Dohledání platby", "200 Kč")]),
            ]
            for g in groups {
                b.append(.heading(g.0))
                b.append(.row(["Služba", "Cena"], header: true))
                for item in g.1 { b.append(.row([item.0, item.1], header: false)) }
                b.append(.spacer(10))
            }
            b.append(.paragraph("Ceny jsou uvedeny včetně DPH, pokud jí služba podléhá. Ceny v tomto dokumentu jsou smyšlené a slouží jen k ukázce."))
            return b

        case .vypis(let year, let month):
            let cal = Calendar.current
            let start = cal.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date()
            let end = cal.date(byAdding: .month, value: 1, to: start) ?? Date()
            let all = store.transactions(for: acc.id)
            let inMonth = all.filter { $0.date >= start && $0.date < end }.sorted { $0.date < $1.date }
            let after = all.filter { $0.date >= end }.reduce(Decimal(0)) { $0 + $1.amount }
            let closing = acc.balance - after
            let monthSum = inMonth.reduce(Decimal(0)) { $0 + $1.amount }
            let opening = closing - monthSum
            let credits = inMonth.filter { $0.amount > 0 }.reduce(Decimal(0)) { $0 + $1.amount }
            let debits = inMonth.filter { $0.amount < 0 }.reduce(Decimal(0)) { $0 + $1.amount }
            let lastDay = (cal.date(byAdding: .day, value: -1, to: end) ?? end).gShort

            var b: [Block] = [
                .title("Výpis z účtu"),
                .paragraph("Období \(start.gShort) až \(lastDay) · výpis č. \(month)/\(year)"),
                .spacer(6),
                .keyValue("Majitel účtu", acc.owner),
                .keyValue("Adresa", address),
                .keyValue("Produkt", acc.product),
                .keyValue("Číslo účtu", acc.number),
                .keyValue("IBAN", acc.iban),
                .spacer(8),
                .heading("Souhrn"),
                .row(["Počáteční zůstatek", "Připsáno", "Odepsáno", "Konečný zůstatek"], header: true),
                .row([Money.format(opening), "+" + Money.format(credits), Money.format(debits), Money.format(closing)], header: false),
                .spacer(10),
                .heading("Pohyby na účtu"),
                .row(["Datum", "Popis", "VS / zpráva", "Částka"], header: true),
            ]
            if inMonth.isEmpty {
                b.append(.paragraph("V tomto období nebyly na účtu žádné pohyby."))
            } else {
                for t in inMonth {
                    let detail = [t.variableSymbol.map { "VS \($0)" }, t.message].compactMap { $0 }.joined(separator: " · ")
                    b.append(.row([t.date.gShort, "\(t.title)\n\(t.category.title)", detail.isEmpty ? "–" : detail,
                                   Money.format(t.amount, currency: t.currency, signed: true)], header: false))
                }
            }
            b.append(.spacer(12))
            b.append(.paragraph("Počet pohybů: \(inMonth.count). Zkontrolujte prosím údaje na výpisu. Nesrovnalosti nám oznamte co nejdříve."))
            return b
        }
    }
}
