import Foundation
import Observation

/// What the search sheet can find besides data: app features with Czech keywords.
struct SearchFeature: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let keywords: [String]
    let action: Action

    enum Action: Hashable {
        case tab(AppTab)
        case sheet(SheetRoute)
        case push(Route)
    }
}

enum SearchScope: String, CaseIterable, Identifiable {
    case all = "Vše"
    case transactions = "Transakce"
    case accounts = "Účty"
    case cards = "Karty"
    case features = "Funkce"
    var id: String { rawValue }
}

struct SearchResults {
    var features: [SearchFeature] = []
    var accounts: [Account] = []
    var cards: [PaymentCard] = []
    var transactions: [Transaction] = []
    var isEmpty: Bool { features.isEmpty && accounts.isEmpty && cards.isEmpty && transactions.isEmpty }
}

/// Diacritic and case insensitive matching over the store.
enum SearchEngine {
    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "cs_CZ"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func search(_ rawQuery: String, scope: SearchScope, category: Category?, store: BankStore) -> SearchResults {
        let q = fold(rawQuery)
        var r = SearchResults()

        if let category {
            r.transactions = store.transactions.filter { $0.category == category && (q.isEmpty || matches($0, q)) }
            return r
        }
        guard !q.isEmpty else { return r }

        if scope == .all || scope == .features {
            r.features = features(store: store).filter { featureMatches($0, q) }
        }
        if scope == .all || scope == .accounts {
            r.accounts = store.accounts.filter { a in
                [a.name, a.product, a.number, a.iban, a.iban.replacingOccurrences(of: " ", with: "")]
                    .contains { fold($0).contains(q) }
            }
        }
        if scope == .all || scope == .cards {
            r.cards = store.cards.filter { c in
                let kind: String = switch c.kind {
                case .debit: "debetni karta"
                case .credit: "kreditni karta"
                case .virtual: "virtualni karta"
                }
                return [c.name, c.last4, c.holder, kind, "karta", "karty"].contains { fold($0).contains(q) }
            }
        }
        if scope == .all || scope == .transactions {
            r.transactions = store.transactions.filter { matches($0, q) }
        }
        return r
    }

    /// Title contains the query, or a keyword starts with it. Czech endings are tolerated ("platby" finds "platba").
    static func featureMatches(_ f: SearchFeature, _ q: String) -> Bool {
        if fold(f.title).contains(q) { return true }
        let stem = q.count >= 4 ? String(q.dropLast()) : q
        return f.keywords.contains { k in
            let key = fold(k)
            return key.hasPrefix(q) || key.hasPrefix(stem) || q == key || q.hasPrefix(key + " ")
        }
    }

    /// Title, message, note, VS, counterparty account, category, or amount ("249", "1 249,00", "1249.5").
    static func matches(_ t: Transaction, _ q: String) -> Bool {
        let fields = [t.title, t.message, t.note, t.variableSymbol, t.counterpartyAccount, t.category.title].compactMap { $0 }
        if fields.contains(where: { fold($0).contains(q) }) { return true }

        let amountQuery = q
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "kc", with: "")
            .replacingOccurrences(of: ".", with: ",")
            .trimmingCharacters(in: CharacterSet(charactersIn: "+-\u{2212}"))
        guard !amountQuery.isEmpty, amountQuery.allSatisfy({ $0.isNumber || $0 == "," }) else { return false }
        let amount = Money.number(t.amount).replacingOccurrences(of: "\u{00A0}", with: "")
        return amount.hasPrefix(amountQuery)
    }

    static func features(store: BankStore) -> [SearchFeature] {
        let main = store.mainAccount.id
        let card = store.cards.first { $0.accountId == main } ?? store.cards.first
        let cardRoute: Route = card.map { .card($0.id) } ?? .cards
        let savings = store.accounts.first { $0.kind == .savings }?.id ?? main

        return [
            SearchFeature(id: "pay", title: "Nová platba", subtitle: "Zadat tuzemskou platbu",
                          icon: "arrow.up.right", keywords: ["platba", "platit", "zaplatit", "poslat", "převod", "příkaz", "odeslat"],
                          action: .sheet(.newPayment(accountId: main))),
            SearchFeature(id: "qr", title: "QR platba", subtitle: "Vyfotit a poslat",
                          icon: "qrcode.viewfinder", keywords: ["qr", "qr kód", "vyfotit", "naskenovat", "sken", "faktura"],
                          action: .sheet(.newPayment(accountId: main))),
            SearchFeature(id: "cards", title: "Moje karty", subtitle: "Přehled všech karet",
                          icon: "creditcard.fill", keywords: ["karta", "karty", "visa", "mastercard"],
                          action: .push(.cards)),
            SearchFeature(id: "limits", title: "Limity karty", subtitle: "Denní limit a limit na internetu",
                          icon: "slider.horizontal.3", keywords: ["limit", "limity", "internet", "výběr"],
                          action: .push(cardRoute)),
            SearchFeature(id: "block", title: "Dočasně zablokovat kartu", subtitle: "Při ztrátě nebo podezření",
                          icon: "lock.fill", keywords: ["blokace", "zablokovat", "ztráta", "krádež", "odblokovat"],
                          action: .push(cardRoute)),
            SearchFeature(id: "pin", title: "Zjistit PIN ke kartě", subtitle: "Zobrazit PIN",
                          icon: "key.fill", keywords: ["pin", "kód karty"],
                          action: .push(cardRoute)),
            SearchFeature(id: "atm", title: "QR výběr z bankomatu", subtitle: "Výběr hotovosti bez karty",
                          icon: "banknote.fill", keywords: ["bankomat", "hotovost", "výběr", "qr"],
                          action: .push(cardRoute)),
            SearchFeature(id: "statements", title: "Výpisy z účtu", subtitle: "Plus účet",
                          icon: "doc.text.fill", keywords: ["výpis", "výpisy", "pdf", "potvrzení"],
                          action: .push(.account(main))),
            SearchFeature(id: "iban", title: "Číslo účtu a IBAN", subtitle: "Sdílet údaje o účtu",
                          icon: "number", keywords: ["iban", "číslo účtu", "účet", "swift", "bic"],
                          action: .push(.account(main))),
            SearchFeature(id: "savings", title: "Spoření", subtitle: "Spořicí účet a obálky",
                          icon: "banknote", keywords: ["spoření", "spořit", "obálky", "úrok"],
                          action: .push(.account(savings))),
            SearchFeature(id: "fit", title: "Finanční zdraví", subtitle: "FIT a Tipy od George",
                          icon: "heart.text.square.fill", keywords: ["fit", "zdraví", "tipy", "rozpočet", "výdaje"],
                          action: .tab(.fit)),
            SearchFeature(id: "invest", title: "Investice", subtitle: "Fondy, akcie, George Strategie",
                          icon: "chart.line.uptrend.xyaxis", keywords: ["investice", "investovat", "akcie", "fondy", "strategie", "etf"],
                          action: .tab(.investice)),
            SearchFeature(id: "moneyback", title: "Moneyback", subtitle: "Peníze zpět za nákupy",
                          icon: "gift.fill", keywords: ["moneyback", "cashback", "slevy", "nabídky", "extra"],
                          action: .tab(.extra)),
            SearchFeature(id: "banker", title: "Zprávy s bankéřem", subtitle: "Napsat, sejít se, zavolat",
                          icon: "bubble.left.and.bubble.right.fill", keywords: ["bankéř", "zpráva", "zprávy", "chat", "schůzka", "pobočka"],
                          action: .tab(.kontakty)),
            SearchFeature(id: "call", title: "Zavolejte nám", subtitle: "800 207 207",
                          icon: "phone.fill", keywords: ["telefon", "kontakt", "pomoc", "linka", "zavolat"],
                          action: .tab(.kontakty)),
            SearchFeature(id: "profile", title: "Profil a nastavení", subtitle: "Smlouvy a dokumenty, odhlášení",
                          icon: "person.crop.circle.fill", keywords: ["profil", "nastavení", "smlouvy", "dokumenty", "odhlásit", "heslo", "face id"],
                          action: .sheet(.profil)),
            SearchFeature(id: "assistant", title: "Asistent George", subtitle: "Zeptejte se na cokoliv",
                          icon: "sparkles", keywords: ["asistent", "ai", "poradit", "otázka", "pomoc"],
                          action: .sheet(.assistant)),
        ]
    }

    /// Shown as quick chips before the user types.
    static let suggestions = ["platba", "karta", "limit", "výpis", "QR"]
}

/// Recent searches, newest first, kept in UserDefaults.
@Observable
final class RecentSearches {
    static let shared = RecentSearches()
    private static let key = "search.recent"
    private static let limit = 8

    private(set) var items: [String]

    init() {
        items = UserDefaults.standard.stringArray(forKey: Self.key) ?? []
    }

    func add(_ query: String) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return }
        items.removeAll { SearchEngine.fold($0) == SearchEngine.fold(q) }
        items.insert(q, at: 0)
        if items.count > Self.limit { items.removeLast(items.count - Self.limit) }
        save()
    }

    func remove(_ query: String) {
        items.removeAll { $0 == query }
        save()
    }

    func clear() {
        items = []
        save()
    }

    private func save() { UserDefaults.standard.set(items, forKey: Self.key) }
}
