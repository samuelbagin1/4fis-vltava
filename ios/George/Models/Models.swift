import Foundation

// Flat app models. Comments map fields to the ČS Accounts API v3 shape so a real API can replace MockData later.

struct Account: Identifiable, Codable, Hashable {
    let id: String
    var name: String              // nameI18N, e.g. "Plus účet"
    var product: String           // productI18N
    var kind: Kind
    var number: String            // identification.other, "19-2000145399/0800"
    var iban: String              // identification.iban
    var balance: Decimal
    var currency: String
    var accent: String            // product color name, see Color.gAccent
    var owner: String

    enum Kind: String, Codable { case current, savings, credit, pension, investment }
}

struct Transaction: Identifiable, Codable, Hashable {
    let id: String                // entryReference
    var accountId: String
    var title: String             // counterparty or merchant name
    var category: Category
    var amount: Decimal           // negative = outgoing (creditDebitIndicator DBIT)
    var currency: String
    var date: Date                // bookingDate
    var kind: Kind
    var counterpartyAccount: String?
    var variableSymbol: String?   // remittanceInformation structured VS
    var message: String?          // remittanceInformation unstructured
    var note: String?             // "Zpráva pro mě"
    var pending: Bool             // status PDNG
    var cardId: String?
    var receipt: Receipt? = nil   // line items sent by the card terminal, only for in-store card payments

    enum Kind: String, Codable { case card, transfer, incoming, standingOrder, directDebit, atm }

    var isIncoming: Bool { amount > 0 }
}

/// Digital receipt (Účtenka) the card terminal sends to the bank together with the payment.
/// Prices include VAT. Items always add up to the transaction amount.
struct Receipt: Codable, Hashable {
    var store: String             // "Albert Supermarket"
    var branch: String            // "Praha 3 – Vinohradská 50"
    var receiptNumber: String     // "0142/0087"
    var terminalId: String        // "T-48213"
    var cashier: String?          // "Pokladna 3"
    var items: [ReceiptItem]

    var total: Decimal { items.reduce(0) { $0 + $1.total } }

    /// VAT recap by rate, highest rate first.
    var vatSummary: [VatLine] {
        let byRate = Dictionary(grouping: items, by: { $0.vatRate })
        return byRate.keys.sorted(by: >).map { rate in
            let gross = byRate[rate, default: []].reduce(Decimal(0)) { $0 + $1.total }
            let base = (gross / (1 + Decimal(rate) / 100)).rounded2
            return VatLine(rate: rate, base: base, vat: gross - base, total: gross)
        }
    }

    struct VatLine: Hashable {
        var rate: Int                 // percent
        var base: Decimal             // without VAT
        var vat: Decimal
        var total: Decimal            // with VAT
    }
}

struct ReceiptItem: Codable, Hashable {
    var name: String              // "Mléko polotučné 1 l"
    var quantity: Decimal         // 2, or 0.456 for weighed goods
    var unit: String              // "ks", "kg", "l"
    var unitPrice: Decimal        // price per unit incl. VAT
    var vatRate: Int              // 21, 12 or 0 (percent)
    var warrantyMonths: Int? = nil // goods with a warranty (e.g. 24), nil for food and consumables

    var total: Decimal { (quantity * unitPrice).rounded2 }

    /// Last day of the warranty, counted from the purchase date.
    func warrantyEnd(purchasedAt date: Date) -> Date? {
        guard let warrantyMonths else { return nil }
        return Calendar.current.date(byAdding: .month, value: warrantyMonths, to: date)
    }
}

extension Decimal {
    /// Rounded half-up to 2 decimals (haléře).
    var rounded2: Decimal {
        var value = self, result = Decimal()
        NSDecimalRound(&result, &value, 2, .plain)
        return result
    }
}

enum Category: String, Codable, CaseIterable, Hashable {
    case potraviny, restaurace, doprava, predplatne, nakupy, bydleni, prijmy, zabava, zdravi, ostatni

    var title: String {
        switch self {
        case .potraviny: return "Potraviny"
        case .restaurace: return "Restaurace a kavárny"
        case .doprava: return "Doprava"
        case .predplatne: return "Předplatné"
        case .nakupy: return "Nákupy"
        case .bydleni: return "Bydlení"
        case .prijmy: return "Příjmy"
        case .zabava: return "Zábava"
        case .zdravi: return "Zdraví a krása"
        case .ostatni: return "Ostatní"
        }
    }

    /// SF Symbol name
    var icon: String {
        switch self {
        case .potraviny: return "cart.fill"
        case .restaurace: return "fork.knife"
        case .doprava: return "tram.fill"
        case .predplatne: return "play.rectangle.fill"
        case .nakupy: return "bag.fill"
        case .bydleni: return "house.fill"
        case .prijmy: return "arrow.down.left"
        case .zabava: return "ticket.fill"
        case .zdravi: return "heart.fill"
        case .ostatni: return "ellipsis"
        }
    }

    /// Accent name for Color.gAccent
    var accent: String {
        switch self {
        case .potraviny: return "forest"
        case .restaurace: return "carrot"
        case .doprava: return "teal"
        case .predplatne: return "lila"
        case .nakupy: return "rose"
        case .bydleni: return "stone"
        case .prijmy: return "lime"
        case .zabava: return "lavender"
        case .zdravi: return "rose"
        case .ostatni: return "stone"
        }
    }
}

struct PaymentCard: Identifiable, Codable, Hashable {
    let id: String
    var accountId: String
    var name: String              // "Visa Classic", "Mastercard Standard"
    var holder: String
    var last4: String
    var expiry: String            // "08/29"
    var kind: Kind
    var blocked: Bool
    var dailyLimit: Decimal
    var onlineLimit: Decimal
    var contactless: Bool
    var onlinePayments: Bool
    var abroad: Bool
    var applePay: Bool
    var accent: String

    enum Kind: String, Codable { case debit, credit, virtual }
}

struct Investment: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var value: Decimal
    var change: Decimal           // percent, e.g. 4.8
    var accent: String
}

struct Contact: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var account: String
}

struct BankerMessage: Identifiable, Codable, Hashable {
    let id: String
    var from: String
    var text: String
    var date: Date
    var unread: Bool
}

struct Tip: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var text: String
    var status: Status

    enum Status: String, Codable { case ok, warning, alert }
}

struct Customer: Codable, Hashable {
    var firstName: String
    var lastName: String
    var email: String
    var phone: String
    var fullName: String { "\(firstName) \(lastName)" }
    var initials: String { "\(firstName.prefix(1))\(lastName.prefix(1))" }
}
