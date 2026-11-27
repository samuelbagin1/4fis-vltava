import Foundation
import Observation

/// A saved payment ("Šablona"). Persisted on device.
struct PaymentTemplate: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var account: String            // "19-1234560287/0100" or IBAN
    var recipientName: String
    var amount: Decimal?
    var variableSymbol: String = ""
    var constantSymbol: String = ""
    var specificSymbol: String = ""
    var message: String = ""
    var icon: String = "doc.text"
}

/// Payment templates, stored as JSON in UserDefaults. Seeded on first launch.
@Observable
final class PaymentTemplateStore {
    static let shared = PaymentTemplateStore()

    private let key = "payments.templates.v1"
    private let defaults: UserDefaults

    var templates: [PaymentTemplate] = [] {
        didSet { save() }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode([PaymentTemplate].self, from: data) {
            templates = saved
        } else {
            templates = Self.seed
        }
    }

    static let seed: [PaymentTemplate] = [
        PaymentTemplate(name: "Nájem", account: "2400123456/2010", recipientName: "Pronajímatel – p. Svoboda",
                        amount: 9500, variableSymbol: "1124", message: "Nájem Tereza Nováková", icon: "house.fill"),
        PaymentTemplate(name: "Máma", account: "1234567890/0800", recipientName: "Máma",
                        amount: nil, message: "Díky mami", icon: "heart.fill"),
        PaymentTemplate(name: "Kolej", account: "19-1234560287/0100", recipientName: "Kolej Jarov",
                        amount: 4200, variableSymbol: "2026118", constantSymbol: "0308",
                        message: "Ubytování Nováková", icon: "building.2.fill"),
    ]

    func add(_ t: PaymentTemplate) { templates.insert(t, at: 0) }

    func update(_ t: PaymentTemplate) {
        if let i = templates.firstIndex(where: { $0.id == t.id }) { templates[i] = t } else { add(t) }
    }

    func delete(at offsets: IndexSet) { templates.remove(atOffsets: offsets) }

    func delete(_ id: String) { templates.removeAll { $0.id == id } }

    func template(from d: PaymentDraft, name: String) -> PaymentTemplate {
        PaymentTemplate(name: name.isEmpty ? (d.recipientName.isEmpty ? d.counterparty : d.recipientName) : name,
                        account: d.counterparty, recipientName: d.recipientName, amount: d.amount,
                        variableSymbol: d.variableSymbol, constantSymbol: d.constantSymbol,
                        specificSymbol: d.specificSymbol, message: d.message)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(templates) { defaults.set(data, forKey: key) }
    }
}
