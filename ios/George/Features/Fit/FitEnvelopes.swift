import SwiftUI
import Observation

// Spořicí obálky: named savings goals that live inside the savings account.

struct FitEnvelope: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var icon: String
    var accent: String
    var goal: Decimal
    var saved: Decimal
    var targetDate: Date
    var history: [FitEnvelopeMove]

    var progress: Double { goal > 0 ? min(saved.fitDouble / goal.fitDouble, 1) : 0 }
    var remaining: Decimal { max(goal - saved, 0) }
    var isDone: Bool { saved >= goal }

    /// How much to put aside each month to reach the goal on time.
    var monthlyNeeded: Decimal {
        let months = Calendar.current.dateComponents([.month], from: Date(), to: targetDate).month ?? 0
        guard remaining > 0 else { return 0 }
        return (remaining / Decimal(max(months, 1))).fitRounded
    }
}

struct FitEnvelopeMove: Identifiable, Codable, Hashable {
    var id: String
    var amount: Decimal      // positive = vloženo, negative = vybráno
    var date: Date
}

@Observable
final class FitEnvelopeStore {
    static let shared = FitEnvelopeStore()

    /// SF Symbols offered when creating an envelope.
    static let icons = ["airplane", "shield.lefthalf.filled", "laptopcomputer", "car.fill", "house.fill", "gift.fill",
                        "graduationcap.fill", "heart.fill", "pawprint.fill", "bicycle", "gamecontroller.fill",
                        "camera.fill", "iphone", "sofa.fill", "beach.umbrella.fill", "music.note"]
    static let accents = ["forest", "teal", "indigo", "lila", "lavender", "rose", "carrot", "stone"]

    private(set) var envelopes: [FitEnvelope]
    private let key = "fit.envelopes.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([FitEnvelope].self, from: data) {
            envelopes = saved
        } else {
            envelopes = FitEnvelopeStore.seed()
        }
    }

    var totalSaved: Decimal { envelopes.reduce(0) { $0 + $1.saved } }

    func envelope(_ id: String) -> FitEnvelope? { envelopes.first { $0.id == id } }

    func create(name: String, icon: String, accent: String, goal: Decimal, targetDate: Date) -> FitEnvelope {
        let e = FitEnvelope(id: "env-\(UUID().uuidString.prefix(8))", name: name, icon: icon, accent: accent,
                            goal: goal, saved: 0, targetDate: targetDate, history: [])
        envelopes.append(e)
        save()
        return e
    }

    func update(_ envelope: FitEnvelope) {
        guard let i = envelopes.firstIndex(where: { $0.id == envelope.id }) else { return }
        envelopes[i] = envelope
        save()
    }

    /// Deletes the envelope. The money stays on the savings account as unassigned.
    func delete(_ id: String) {
        envelopes.removeAll { $0.id == id }
        save()
    }

    /// Moves money from the main account into the envelope (savings account). Returns an error text or nil.
    func deposit(_ amount: Decimal, into id: String, store: BankStore) -> String? {
        guard let i = envelopes.firstIndex(where: { $0.id == id }) else { return "Obálka neexistuje." }
        guard amount > 0 else { return "Zadejte částku." }
        guard let savings = store.fitSavingsAccount else { return "Nemáte spořicí účet." }
        guard amount <= store.mainAccount.balance else { return "Na účtu \(store.mainAccount.name) nemáte dost peněz." }
        let ok = store.fitTransfer(from: store.mainAccount.id, to: savings.id, amount: amount,
                                   title: "Spořicí obálka \(envelopes[i].name)", message: "Vklad do obálky")
        guard ok else { return "Převod se nepodařil." }
        envelopes[i].saved += amount
        envelopes[i].history.insert(FitEnvelopeMove(id: UUID().uuidString, amount: amount, date: Date()), at: 0)
        save()
        return nil
    }

    /// Moves money from the envelope back to the main account. Returns an error text or nil.
    func withdraw(_ amount: Decimal, from id: String, store: BankStore) -> String? {
        guard let i = envelopes.firstIndex(where: { $0.id == id }) else { return "Obálka neexistuje." }
        guard amount > 0 else { return "Zadejte částku." }
        guard amount <= envelopes[i].saved else { return "V obálce je jen \(FitFormat.kc(envelopes[i].saved))." }
        guard let savings = store.fitSavingsAccount else { return "Nemáte spořicí účet." }
        guard amount <= savings.balance else { return "Na spořicím účtu není dost peněz." }
        let ok = store.fitTransfer(from: savings.id, to: store.mainAccount.id, amount: amount,
                                   title: "Spořicí obálka \(envelopes[i].name)", message: "Výběr z obálky")
        guard ok else { return "Převod se nepodařil." }
        envelopes[i].saved -= amount
        envelopes[i].history.insert(FitEnvelopeMove(id: UUID().uuidString, amount: -amount, date: Date()), at: 0)
        save()
        return nil
    }

    private func save() {
        if let data = try? JSONEncoder().encode(envelopes) { UserDefaults.standard.set(data, forKey: key) }
    }

    private static func seed() -> [FitEnvelope] {
        let cal = Calendar.current
        func inMonths(_ m: Int) -> Date { cal.date(byAdding: .month, value: m, to: Date()) ?? Date() }
        func ago(_ d: Int) -> Date { cal.date(byAdding: .day, value: -d, to: Date()) ?? Date() }
        return [
            FitEnvelope(id: "env-dovolena", name: "Dovolená", icon: "airplane", accent: "teal",
                        goal: 25_000, saved: 12_500, targetDate: inMonths(7),
                        history: [FitEnvelopeMove(id: "m1", amount: 2_000, date: ago(7)),
                                  FitEnvelopeMove(id: "m2", amount: 2_000, date: ago(37)),
                                  FitEnvelopeMove(id: "m3", amount: 8_500, date: ago(90))]),
            FitEnvelope(id: "env-rezerva", name: "Rezerva", icon: "shield.lefthalf.filled", accent: "forest",
                        goal: 60_000, saved: 45_000, targetDate: inMonths(12),
                        history: [FitEnvelopeMove(id: "m4", amount: 45_000, date: ago(120))]),
            FitEnvelope(id: "env-notebook", name: "Notebook", icon: "laptopcomputer", accent: "indigo",
                        goal: 32_000, saved: 6_800, targetDate: inMonths(4),
                        history: [FitEnvelopeMove(id: "m5", amount: 1_800, date: ago(20)),
                                  FitEnvelopeMove(id: "m6", amount: 5_000, date: ago(60))])
        ]
    }
}
