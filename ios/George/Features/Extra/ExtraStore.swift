import Foundation
import Observation

// State owned by the Extra tab: Moneyback activations, product applications, service purchases.

struct MoneybackOffer: Identifiable, Codable, Hashable {
    let id: String
    var merchant: String
    var percent: Int
    var category: String
    var icon: String
    var accent: String
    var maxReward: Int
    var minPurchase: Int
    var validDays: Int
    var online: Bool
    var activated: Bool
    var matchTitles: [String]
    var description: String
    var conditions: [String]

    var validUntil: Date {
        Calendar.current.date(byAdding: .day, value: validDays, to: Calendar.current.startOfDay(for: Date())) ?? Date()
    }
    var percentText: String { "\(percent)\u{00A0}%" }
}

struct ProductApplication: Hashable {
    var productId: String
    var reference: String
    var date: Date
    var values: [ExtraDetail]
}

struct ServicePurchase: Identifiable, Hashable {
    enum Kind: String { case topUp, vignette, ticket, travel }
    let id: String
    var kind: Kind
    var title: String
    var subtitle: String
    var amount: Decimal
    var date: Date
    var validFrom: Date?
    var validTo: Date?
    var code: String

    var icon: String {
        switch kind {
        case .topUp: return "iphone"
        case .vignette: return "road.lanes"
        case .ticket: return "ticket.fill"
        case .travel: return "airplane"
        }
    }
    var accent: String {
        switch kind {
        case .topUp: return "teal"
        case .vignette: return "forest"
        case .ticket: return "lila"
        case .travel: return "indigo"
        }
    }
}

@MainActor
@Observable
final class ExtraStore {
    static let shared = ExtraStore()

    var offers: [MoneybackOffer]
    /// When each offer was activated. Purchases before that date earn nothing.
    var activatedAt: [String: Date] = [:]
    var applications: [String: ProductApplication] = [:]
    var purchases: [ServicePurchase] = []

    init() {
        let loaded: [MoneybackOffer]
        if let url = Bundle.main.url(forResource: "MoneybackOffers", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([MoneybackOffer].self, from: data) {
            loaded = decoded
        } else {
            loaded = []
        }
        offers = loaded
        let monthStart = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
        for offer in loaded where offer.activated { activatedAt[offer.id] = monthStart }
    }

    // MARK: Moneyback

    func toggle(_ offerId: String) {
        guard let i = offers.firstIndex(where: { $0.id == offerId }) else { return }
        offers[i].activated.toggle()
        activatedAt[offerId] = offers[i].activated ? Date() : nil
    }

    func offer(_ id: String) -> MoneybackOffer? { offers.first { $0.id == id } }

    /// Card purchases this month that count for the offer (after activation, above the minimum).
    func qualifyingPurchases(_ offer: MoneybackOffer, store: BankStore) -> [Transaction] {
        guard offer.activated, let since = activatedAt[offer.id] else { return [] }
        let names = Set(offer.matchTitles.map { $0.lowercased() })
        let cal = Calendar.current
        return store.transactions.filter { t in
            t.amount < 0 && names.contains(t.title.lowercased()) && t.date >= since
                && cal.isDate(t.date, equalTo: Date(), toGranularity: .month)
                && -t.amount >= Decimal(offer.minPurchase)
        }
    }

    func reward(for transaction: Transaction, offer: MoneybackOffer) -> Decimal {
        roundToHalere(-transaction.amount * Decimal(offer.percent) / 100)
    }

    func earned(_ offer: MoneybackOffer, store: BankStore) -> Decimal {
        let sum = qualifyingPurchases(offer, store: store).reduce(Decimal(0)) { $0 + reward(for: $1, offer: offer) }
        return min(sum, Decimal(offer.maxReward))
    }

    func totalEarned(store: BankStore) -> Decimal {
        offers.reduce(Decimal(0)) { $0 + earned($1, store: store) }
    }

    var activeCount: Int { offers.filter(\.activated).count }

    private func roundToHalere(_ value: Decimal) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, 2, .plain)
        return result
    }

    // MARK: Obchod

    func submitApplication(productId: String, values: [ExtraDetail]) -> ProductApplication {
        let app = ProductApplication(productId: productId, reference: ExtraFormat.reference("ZD"), date: Date(), values: values)
        applications[productId] = app
        return app
    }

    func cancelApplication(productId: String) { applications[productId] = nil }

    // MARK: Další služby

    func add(_ purchase: ServicePurchase) { purchases.insert(purchase, at: 0) }

    func purchases(of kind: ServicePurchase.Kind) -> [ServicePurchase] { purchases.filter { $0.kind == kind } }
}
