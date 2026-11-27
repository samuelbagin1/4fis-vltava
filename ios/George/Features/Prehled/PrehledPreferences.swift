import Foundation
import Observation

/// Quick actions on the Přehled screen ("rychlé volby").
enum PrehledQuickAction: String, CaseIterable, Codable, Identifiable {
    case newPayment, scanAndPay, cards, envelopes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newPayment: return "Nová platba"
        case .scanAndPay: return "Vyfotit a poslat"
        case .cards: return "Moje karty"
        case .envelopes: return "Spořicí obálky"
        }
    }

    var icon: String {
        switch self {
        case .newPayment: return "arrow.up.right"
        case .scanAndPay: return "qrcode.viewfinder"
        case .cards: return "creditcard"
        case .envelopes: return "envelope"
        }
    }
}

/// One savings envelope ("Spořicí obálka") inside the savings account.
struct PrehledEnvelope: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var icon: String
    var accent: String
    var saved: Decimal
    var target: Decimal
}

/// Per-user layout choices for the Přehled screen. Persisted in UserDefaults.
@Observable
final class PrehledPreferences {
    static let shared = PrehledPreferences()

    /// Custom product names by account id.
    var names: [String: String] { didSet { save() } }
    /// Custom accent names by account id.
    var colors: [String: String] { didSet { save() } }
    /// Product order (account ids). Unknown ids are appended at the end.
    var order: [String] { didSet { save() } }
    /// Hidden products (account ids).
    var hidden: Set<String> { didSet { save() } }
    var quickActions: [PrehledQuickAction] { didSet { save() } }
    var dismissedTips: Set<String> { didSet { save() } }
    var envelopes: [PrehledEnvelope] { didSet { save() } }

    /// Last pull to refresh (not persisted, starts at launch).
    var lastRefresh = Date()

    private let defaults = UserDefaults.standard
    private let key = "prehled.preferences.v1"

    private struct Stored: Codable {
        var names: [String: String] = [:]
        var colors: [String: String] = [:]
        var order: [String] = []
        var hidden: [String] = []
        var quickActions: [PrehledQuickAction] = PrehledQuickAction.allCases
        var dismissedTips: [String] = []
        var envelopes: [PrehledEnvelope]? = nil
    }

    static let defaultEnvelopes: [PrehledEnvelope] = [
        PrehledEnvelope(name: "Dovolená v Chorvatsku", icon: "sun.max.fill", accent: "carrot", saved: 12_400, target: 25_000),
        PrehledEnvelope(name: "Nový notebook", icon: "laptopcomputer", accent: "indigo", saved: 18_000, target: 32_000),
        PrehledEnvelope(name: "Rezerva", icon: "lifepreserver", accent: "forest", saved: 15_000, target: 60_000),
    ]

    private init() {
        var stored = Stored()
        if let data = defaults.data(forKey: key), let decoded = try? JSONDecoder().decode(Stored.self, from: data) {
            stored = decoded
        }
        names = stored.names
        colors = stored.colors
        order = stored.order
        hidden = Set(stored.hidden)
        let known = stored.quickActions.filter { PrehledQuickAction.allCases.contains($0) }
        quickActions = known + PrehledQuickAction.allCases.filter { !known.contains($0) }
        dismissedTips = Set(stored.dismissedTips)
        envelopes = stored.envelopes ?? Self.defaultEnvelopes
    }

    private func save() {
        let stored = Stored(names: names, colors: colors, order: order, hidden: Array(hidden),
                            quickActions: quickActions, dismissedTips: Array(dismissedTips), envelopes: envelopes)
        if let data = try? JSONEncoder().encode(stored) { defaults.set(data, forKey: key) }
    }

    // MARK: Product helpers

    func displayName(_ account: Account) -> String {
        let custom = names[account.id]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return custom.isEmpty ? account.name : custom
    }

    func accent(_ account: Account) -> String { colors[account.id] ?? account.accent }

    func rename(_ accountId: String, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { names[accountId] = nil } else { names[accountId] = trimmed }
    }

    /// All accounts in the user's order.
    func ordered(_ accounts: [Account]) -> [Account] {
        let index = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        return accounts.enumerated().sorted { a, b in
            let ia = index[a.element.id] ?? (order.count + a.offset)
            let ib = index[b.element.id] ?? (order.count + b.offset)
            return ia < ib
        }.map(\.element)
    }

    func visible(_ accounts: [Account]) -> [Account] {
        ordered(accounts).filter { !hidden.contains($0.id) }
    }

    func setHidden(_ hide: Bool, _ accountId: String) {
        if hide { hidden.insert(accountId) } else { hidden.remove(accountId) }
    }

    func resetLayout() {
        names = [:]
        colors = [:]
        order = []
        hidden = []
        quickActions = PrehledQuickAction.allCases
        dismissedTips = []
    }
}
