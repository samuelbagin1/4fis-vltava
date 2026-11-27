import Foundation
import Observation
import SwiftUI

/// Card state that PaymentCard does not hold (ATM toggle, PIN, monthly limit, one-time expiry, permanent blocks, orders).
@Observable
final class CardsExtras {
    static let shared = CardsExtras()

    struct PermanentBlock: Hashable {
        var reason: CardsBlockReason
        var code: String
        var date: Date
        var replacementOrdered: Bool
    }

    struct Order: Hashable {
        var date: Date
        var delivery: String
        var design: String
        var deliveryDate: Date
    }

    var atmEnabled: [String: Bool] = [:]
    var pins: [String: String] = [:]
    var monthlyLimits: [String: Decimal] = [:]
    var oneTimeExpiry: [String: Date] = [:]
    var permanentBlocks: [String: PermanentBlock] = [:]
    var orders: [String: Order] = [:]
    /// Card ids created in this session, used for the reveal animation.
    var freshlyCreated: Set<String> = []

    func atm(_ card: PaymentCard) -> Bool { atmEnabled[card.id] ?? (card.kind != .virtual) }

    func pin(_ card: PaymentCard) -> String {
        if let p = pins[card.id] { return p }
        let h = CardsFormat.stableHash(card.id + "pin")
        return String(format: "%04d", Int(h % 9000) + 1000)
    }

    func monthlyLimit(_ card: PaymentCard) -> Decimal {
        monthlyLimits[card.id] ?? (card.kind == .credit ? 40000 : (card.kind == .virtual ? card.onlineLimit : 25000))
    }

    func isOneTime(_ card: PaymentCard) -> Bool { oneTimeExpiry[card.id] != nil }

    func status(_ card: PaymentCard) -> CardsStatus {
        if permanentBlocks[card.id] != nil { return .permanent }
        if card.blocked { return .temporary }
        return .active
    }
}

enum CardsStatus {
    case active, temporary, permanent

    var title: String {
        switch self {
        case .active: return "Aktivní"
        case .temporary: return "Dočasně zablokována"
        case .permanent: return "Trvale zablokována"
        }
    }
}

enum CardsBlockReason: String, CaseIterable, Hashable, Identifiable {
    case lost, stolen, misuse
    var id: String { rawValue }
    var title: String {
        switch self {
        case .lost: return "Ztráta karty"
        case .stolen: return "Krádež karty"
        case .misuse: return "Podezření na zneužití"
        }
    }
    var subtitle: String {
        switch self {
        case .lost: return "Kartu nemůžete najít"
        case .stolen: return "Kartu vám někdo odcizil"
        case .misuse: return "Na účtu vidíte platbu, kterou jste neprovedli"
        }
    }
    var icon: String {
        switch self {
        case .lost: return "questionmark.circle"
        case .stolen: return "exclamationmark.triangle"
        case .misuse: return "shield.slash"
        }
    }
}

/// Formatting and deterministic mock details derived from a card (no randomness across launches).
enum CardsFormat {
    static func stableHash(_ s: String) -> UInt64 {
        var h: UInt64 = 5381
        for b in s.utf8 { h = (h &* 33) &+ UInt64(b) }
        return h
    }

    static func network(_ card: PaymentCard) -> String {
        card.name.localizedCaseInsensitiveContains("mastercard") ? "mastercard" : "VISA"
    }

    static func masked(_ card: PaymentCard) -> String { "•••• \(card.last4)" }

    static func fullNumber(_ card: PaymentCard) -> String {
        let h = stableHash(card.id)
        let middle = String(format: "%08llu", h % 100_000_000)
        let prefix = network(card) == "VISA" ? "4176" : "5168"
        let digits = prefix + middle + card.last4
        return stride(from: 0, to: 16, by: 4).map { i -> String in
            let start = digits.index(digits.startIndex, offsetBy: i)
            return String(digits[start..<digits.index(start, offsetBy: 4)])
        }.joined(separator: " ")
    }

    static func cvv(_ card: PaymentCard) -> String {
        String(format: "%03llu", stableHash(card.id + "cvv") % 1000)
    }

    static func typeTitle(_ card: PaymentCard, extras: CardsExtras) -> String {
        if extras.isOneTime(card) { return "Jednorázová virtuální karta" }
        switch card.kind {
        case .debit: return "Debetní karta"
        case .credit: return "Kreditní karta"
        case .virtual: return "Virtuální karta"
        }
    }

    /// Issued 4 years before expiry, on the first day of the month.
    static func issued(_ card: PaymentCard) -> String {
        let parts = card.expiry.split(separator: "/")
        guard parts.count == 2, let m = Int(parts[0]), let y = Int(parts[1]) else { return "" }
        return "1. \(m). \(2000 + y - 4)"
    }

    /// "30 000 Kč"
    static func kc(_ d: Decimal) -> String {
        Money.number(d).replacingOccurrences(of: ",00", with: "") + "\u{00A0}Kč"
    }

    static func countdown(_ seconds: Int) -> String {
        String(format: "%d:%02d", max(0, seconds) / 60, max(0, seconds) % 60)
    }
}
