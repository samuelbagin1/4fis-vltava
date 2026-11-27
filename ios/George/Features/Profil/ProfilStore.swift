import Foundation
import Observation
import SwiftUI
import UIKit

// MARK: - Persisted profile state (UserDefaults)

/// Types of "Informační zprávy" the client can switch on.
enum ProfilAlertKind: String, Codable, CaseIterable, Identifiable {
    case incoming, outgoing, lowBalance, card, moneyback, security

    var id: String { rawValue }

    var title: String {
        switch self {
        case .incoming: return "Příchozí platby"
        case .outgoing: return "Odchozí platby"
        case .lowBalance: return "Zůstatek pod limitem"
        case .card: return "Platby kartou"
        case .moneyback: return "Moneyback"
        case .security: return "Bezpečnost"
        }
    }

    var subtitle: String {
        switch self {
        case .incoming: return "Dáme vědět o každé platbě, která vám přijde na účet."
        case .outgoing: return "Upozorníme vás na každou odchozí platbu z účtu."
        case .lowBalance: return "Ozveme se, když zůstatek klesne pod částku, kterou si nastavíte."
        case .card: return "Zpráva po každé platbě nebo výběru kartou."
        case .moneyback: return "Připsané odměny a nové nabídky od obchodníků."
        case .security: return "Nové přihlášení, změna PIN a další důležité události."
        }
    }

    var icon: String {
        switch self {
        case .incoming: return "arrow.down.left"
        case .outgoing: return "arrow.up.right"
        case .lowBalance: return "gauge.with.dots.needle.33percent"
        case .card: return "creditcard.fill"
        case .moneyback: return "gift.fill"
        case .security: return "lock.shield.fill"
        }
    }

    var accent: Color {
        switch self {
        case .incoming: return .gLime
        case .outgoing: return .gIndigo
        case .lowBalance: return .gCarrot
        case .card: return .gRose
        case .moneyback: return .gLavender
        case .security: return .gTeal
        }
    }

    /// Account-bound alerts let the client pick the account.
    var usesAccount: Bool { self == .incoming || self == .outgoing || self == .lowBalance }
    var usesCard: Bool { self == .card }

    /// Sample message used by "Zkusit notifikaci".
    func sample(threshold: Decimal, cardLast4: String?) -> (title: String, body: String) {
        switch self {
        case .incoming:
            return ("Příchozí platba", "+\(Money.format(3000)) od Máma. Zpráva: Na kolej")
        case .outgoing:
            return ("Odchozí platba", "\(Money.format(-1249)) na účet 2801234567/2010, Nájem listopad")
        case .lowBalance:
            return ("Zůstatek pod limitem", "Zůstatek na Plus účtu klesl pod \(Money.format(threshold)).")
        case .card:
            return ("Platba kartou", "\(Money.format(-189)) Billa Praha, karta •••• \(cardLast4 ?? "4821")")
        case .moneyback:
            return ("Moneyback", "Připsali jsme vám odměnu +\(Money.format(45)) za nákup v Rohlik.cz.")
        case .security:
            return ("Nové přihlášení", "Do George jste se právě přihlásili z iPhonu. Nebyli jste to vy? Volejte 800 207 207.")
        }
    }
}

struct ProfilAlertPreference: Codable, Hashable {
    var push = false
    var email = false
    var sms = false
    var threshold: Decimal = 2000
    var accountId: String? = nil
    var cardId: String? = nil

    var isActive: Bool { push || email || sms }

    var channelsText: String {
        var c: [String] = []
        if push { c.append("Push") }
        if email { c.append("E-mail") }
        if sms { c.append("SMS") }
        return c.isEmpty ? "Vypnuto" : c.joined(separator: " · ")
    }
}

struct ProfilInboxItem: Codable, Identifiable, Hashable {
    var id: String
    var kind: ProfilAlertKind
    var title: String
    var body: String
    var date: Date
    var unread: Bool
}

struct ProfilDevice: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var detail: String
    var icon: String
    var lastActive: Date
    var isCurrent: Bool
}

struct ProfilLogin: Codable, Identifiable, Hashable {
    var id: String
    var date: Date
    var device: String
    var method: String
    var place: String
    var success: Bool
}

struct ProfilData: Codable {
    var clientNumber = "1402 6688"
    var address = "Vinohradská 1511/230\n100 00 Praha 10"
    var email: String? = nil          // override of store.customer.email
    var phone: String? = nil          // override of store.customer.phone
    var pin: String? = nil            // nil = any PIN accepted (same as login)
    var faceID = true
    var alerts: [ProfilAlertKind: ProfilAlertPreference] = ProfilData.defaultAlerts
    var inbox: [ProfilInboxItem] = []
    var inboxSeeded = false
    var devices: [ProfilDevice] = []
    var logins: [ProfilLogin] = []
    var dailyLimit: Decimal = 100_000
    var weeklyLimit: Decimal = 300_000
    var instantLimit: Decimal = 50_000
    var lastRating: Int? = nil

    static let defaultAlerts: [ProfilAlertKind: ProfilAlertPreference] = [
        .incoming: ProfilAlertPreference(push: true, accountId: "acc-plus"),
        .outgoing: ProfilAlertPreference(accountId: "acc-plus"),
        .lowBalance: ProfilAlertPreference(threshold: 2000, accountId: "acc-plus"),
        .card: ProfilAlertPreference(push: true),
        .moneyback: ProfilAlertPreference(push: true),
        .security: ProfilAlertPreference(push: true, email: true),
    ]
}

@Observable
final class ProfilStore {
    static let shared = ProfilStore()
    private static let key = "profil.data.v1"

    var data: ProfilData { didSet { save() } }

    private init() {
        if let raw = UserDefaults.standard.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(ProfilData.self, from: raw) {
            data = decoded
        } else {
            data = ProfilData()
        }
        if data.devices.isEmpty { data.devices = Self.seedDevices() }
        if data.logins.isEmpty { data.logins = Self.seedLogins() }
    }

    private func save() {
        if let raw = try? JSONEncoder().encode(data) { UserDefaults.standard.set(raw, forKey: Self.key) }
    }

    // MARK: Alerts

    func preference(_ kind: ProfilAlertKind) -> ProfilAlertPreference {
        data.alerts[kind] ?? ProfilAlertPreference()
    }

    func binding(_ kind: ProfilAlertKind) -> Binding<ProfilAlertPreference> {
        Binding(get: { self.preference(kind) }, set: { self.data.alerts[kind] = $0 })
    }

    var activeAlertCount: Int { ProfilAlertKind.allCases.filter { preference($0).isActive }.count }

    // MARK: Inbox

    var unreadCount: Int { data.inbox.filter(\.unread).count }

    func addInbox(kind: ProfilAlertKind, title: String, body: String) {
        let item = ProfilInboxItem(id: UUID().uuidString, kind: kind, title: title, body: body, date: Date(), unread: true)
        data.inbox.insert(item, at: 0)
    }

    func markRead(_ id: String) {
        if let i = data.inbox.firstIndex(where: { $0.id == id }) { data.inbox[i].unread = false }
    }

    func toggleRead(_ id: String) {
        if let i = data.inbox.firstIndex(where: { $0.id == id }) { data.inbox[i].unread.toggle() }
    }

    func markAllRead() {
        for i in data.inbox.indices { data.inbox[i].unread = false }
    }

    func deleteInbox(_ id: String) {
        data.inbox.removeAll { $0.id == id }
    }

    /// First run: build the inbox from the newest real transactions in the store.
    func seedInboxIfNeeded(from store: BankStore) {
        guard !data.inboxSeeded else { return }
        var items: [ProfilInboxItem] = []
        for t in store.transactions.prefix(6) {
            let kind: ProfilAlertKind = t.isIncoming ? .incoming : (t.kind == .card ? .card : .outgoing)
            let title: String
            switch kind {
            case .incoming: title = "Příchozí platba"
            case .card: title = "Platba kartou"
            default: title = "Odchozí platba"
            }
            let body = "\(Money.format(t.amount, currency: t.currency, signed: true)) \(t.isIncoming ? "od" : "·") \(t.title)"
            items.append(ProfilInboxItem(id: "seed-\(t.id)", kind: kind, title: title, body: body, date: t.date, unread: items.count < 2))
        }
        let cal = Calendar.current
        items.append(ProfilInboxItem(id: "seed-sec", kind: .security, title: "Nové přihlášení",
                                     body: "Přihlášení do George na webu z prohlížeče Safari v Praze.",
                                     date: cal.date(byAdding: .day, value: -2, to: Date()) ?? Date(), unread: false))
        items.append(ProfilInboxItem(id: "seed-mb", kind: .moneyback, title: "Moneyback",
                                     body: "Nová nabídka: 10 % zpět na nákup v drogerii. Aktivujte ji v Extra.",
                                     date: cal.date(byAdding: .day, value: -4, to: Date()) ?? Date(), unread: false))
        data.inbox = items.sorted { $0.date > $1.date }
        data.inboxSeeded = true
    }

    // MARK: PIN

    func checkPin(_ pin: String) -> Bool {
        guard pin.count >= 4 else { return false }
        if let stored = data.pin { return stored == pin }
        return true
    }

    // MARK: Devices and logins

    func logout(device id: String) {
        guard let d = data.devices.first(where: { $0.id == id }), !d.isCurrent else { return }
        data.devices.removeAll { $0.id == id }
        addInbox(kind: .security, title: "Zařízení odhlášeno", body: "\(d.name) bylo odhlášeno z George.")
    }

    func recordLogin(method: String) {
        let entry = ProfilLogin(id: UUID().uuidString, date: Date(), device: Self.currentDeviceName,
                                method: method, place: "Praha, CZ", success: true)
        data.logins.insert(entry, at: 0)
    }

    static var currentDeviceName: String { UIDevice.current.model == "iPad" ? "iPad" : "iPhone" }

    private static func seedDevices() -> [ProfilDevice] {
        let now = Date()
        func ago(_ h: Double) -> Date { now.addingTimeInterval(-h * 3600) }
        return [
            ProfilDevice(id: "dev-this", name: "Tento \(currentDeviceName)", detail: "Aplikace George · iOS \(UIDevice.current.systemVersion)",
                         icon: "iphone", lastActive: now, isCurrent: true),
            ProfilDevice(id: "dev-mac", name: "MacBook Air", detail: "George na webu · Safari", icon: "laptopcomputer",
                         lastActive: ago(26), isCurrent: false),
            ProfilDevice(id: "dev-ipad", name: "iPad", detail: "Aplikace George · iPadOS", icon: "ipad",
                         lastActive: ago(24 * 9), isCurrent: false),
            ProfilDevice(id: "dev-win", name: "Počítač s Windows", detail: "George na webu · Chrome", icon: "desktopcomputer",
                         lastActive: ago(24 * 21), isCurrent: false),
        ]
    }

    private static func seedLogins() -> [ProfilLogin] {
        let now = Date()
        func ago(_ h: Double) -> Date { now.addingTimeInterval(-h * 3600) }
        return [
            ProfilLogin(id: "l1", date: ago(0.2), device: currentDeviceName, method: "Face ID", place: "Praha, CZ", success: true),
            ProfilLogin(id: "l2", date: ago(5), device: currentDeviceName, method: "Face ID", place: "Praha, CZ", success: true),
            ProfilLogin(id: "l3", date: ago(26), device: "MacBook Air · Safari", method: "George klíč", place: "Praha, CZ", success: true),
            ProfilLogin(id: "l4", date: ago(30), device: currentDeviceName, method: "PIN", place: "Brno, CZ", success: false),
            ProfilLogin(id: "l5", date: ago(30.1), device: currentDeviceName, method: "PIN", place: "Brno, CZ", success: true),
            ProfilLogin(id: "l6", date: ago(24 * 9), device: "iPad", method: "PIN", place: "Praha, CZ", success: true),
            ProfilLogin(id: "l7", date: ago(24 * 21), device: "Windows · Chrome", method: "George klíč", place: "Olomouc, CZ", success: true),
        ]
    }
}

// MARK: - Customer overrides on the shared store

extension BankStore {
    /// Applies email and phone edits made in Profil so every screen sees them.
    func applyProfilOverrides(_ data: ProfilData) {
        if let email = data.email, customer.email != email { customer.email = email }
        if let phone = data.phone, customer.phone != phone { customer.phone = phone }
    }
}

// MARK: - App-wide preferences (AppStorage keys)

enum ProfilKeys {
    static let appearance = "appearance"      // "system" | "light" | "dark"
    static let hideBalances = "hideBalances"  // Bool
    static let haptics = "haptics"            // Bool, default true
    static let language = "language"          // "cs" | "en" | "sk"
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case light, dark, system
    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Světlý"
        case .dark: return "Tmavý"
        case .system: return "Podle systému"
        }
    }

    var icon: String {
        switch self {
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        case .system: return "circle.lefthalf.filled"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }

    var uiStyle: UIUserInterfaceStyle {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return .unspecified
        }
    }

    /// Sets the style on every window, so the change is visible at once, also behind the open sheet.
    func applyToWindows() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows { window.overrideUserInterfaceStyle = uiStyle }
        }
    }
}

private struct ProfilAppearanceModifier: ViewModifier {
    @AppStorage(ProfilKeys.appearance) private var appearance = AppAppearance.system.rawValue

    func body(content: Content) -> some View {
        let mode = AppAppearance(rawValue: appearance) ?? .system
        content
            .preferredColorScheme(mode.colorScheme)
            .onAppear { mode.applyToWindows() }
            .onChange(of: appearance) { _, new in (AppAppearance(rawValue: new) ?? .system).applyToWindows() }
    }
}

extension View {
    /// Applies the Vzhled setting (Světlý / Tmavý / Podle systému). Attach once at the app root.
    func profilAppearance() -> some View { modifier(ProfilAppearanceModifier()) }
}

enum ProfilHaptics {
    static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard UserDefaults.standard.object(forKey: ProfilKeys.haptics) as? Bool ?? true else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    static func success() {
        guard UserDefaults.standard.object(forKey: ProfilKeys.haptics) as? Bool ?? true else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        guard UserDefaults.standard.object(forKey: ProfilKeys.haptics) as? Bool ?? true else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
