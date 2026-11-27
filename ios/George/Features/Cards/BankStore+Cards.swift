import Foundation

extension BankStore {
    func cardsTransactions(cardId: String) -> [Transaction] {
        transactions.filter { $0.cardId == cardId }
    }

    /// Outgoing card spending in the current calendar month, as a positive number.
    func cardsMonthSpending(cardId: String) -> Decimal {
        let cal = Calendar.current
        return cardsTransactions(cardId: cardId)
            .filter { $0.amount < 0 && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 - $1.amount }
    }

    /// Creates a virtual card on `accountId` and appends it to `cards`.
    /// One-time cards are valid 60 minutes and only one can exist at a time, so an older one is removed first.
    @discardableResult
    func cardsCreateVirtual(oneTime: Bool, limit: Decimal, accountId: String) -> PaymentCard {
        let extras = CardsExtras.shared
        if oneTime {
            let old = cards.filter { extras.isOneTime($0) }.map(\.id)
            for id in old { cardsRemove(cardId: id) }
        }
        let id = "card-v-\(UUID().uuidString.prefix(6).lowercased())"
        let last4 = String(format: "%04llu", CardsFormat.stableHash(id) % 10000)
        let now = Date()
        let cal = Calendar.current
        let expiryDate = oneTime ? now : (cal.date(byAdding: .year, value: 3, to: now) ?? now)
        let m = cal.component(.month, from: expiryDate)
        let y = cal.component(.year, from: expiryDate) % 100
        let card = PaymentCard(id: id, accountId: accountId,
                               name: oneTime ? "Jednorázová virtuální karta" : "Virtuální karta Visa",
                               holder: customer.fullName.uppercased(), last4: last4,
                               expiry: String(format: "%02d/%02d", m, y), kind: .virtual, blocked: false,
                               dailyLimit: limit, onlineLimit: limit, contactless: false, onlinePayments: true,
                               abroad: true, applePay: false, accent: oneTime ? "teal" : "lavender")
        if oneTime { extras.oneTimeExpiry[id] = now.addingTimeInterval(60 * 60) }
        extras.atmEnabled[id] = false
        extras.freshlyCreated.insert(id)
        cards.append(card)
        return card
    }

    func cardsRemove(cardId: String) {
        cards.removeAll { $0.id == cardId }
        CardsExtras.shared.oneTimeExpiry[cardId] = nil
    }

    func cardsPurgeExpired() {
        let now = Date()
        for (id, exp) in CardsExtras.shared.oneTimeExpiry where exp <= now { cardsRemove(cardId: id) }
    }

    /// Permanent block after loss or theft. Returns the blocking code ("blokační kód").
    @discardableResult
    func cardsBlockPermanently(cardId: String, reason: CardsBlockReason, orderReplacement: Bool) -> String {
        let code = String(format: "%08llu", CardsFormat.stableHash(cardId + "\(Date().timeIntervalSince1970)") % 100_000_000)
        setBlocked(true, cardId: cardId)
        CardsExtras.shared.permanentBlocks[cardId] = .init(reason: reason, code: code, date: Date(), replacementOrdered: orderReplacement)
        if orderReplacement {
            CardsExtras.shared.orders[cardId] = .init(date: Date(), delivery: "Na korespondenční adresu", design: "Stejný jako původní",
                                                      deliveryDate: Date().addingTimeInterval(7 * 86400))
        }
        return code
    }
}
