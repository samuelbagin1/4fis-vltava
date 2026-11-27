import Foundation

/// Executes confirmed assistant actions against the store and words the result.
/// This is the only place where the assistant mutates data, so every brain gets the same safe behavior.
@MainActor
enum AssistantOperations {
    static func perform(_ operation: AssistantOperation, store: BankStore) -> AssistantReply {
        switch operation {
        case .blockCard(let id):
            guard let card = store.card(id) else { return missingCard }
            store.setBlocked(true, cardId: id)
            return AssistantReply(
                text: "Hotovo. Karta \(card.name) •••• \(card.last4) je dočasně zablokovaná. Odblokovat ji můžete kdykoliv tady nebo v detailu karty.",
                cards: [.cards(cardIds: [id])],
                suggestions: ["Odblokuj kartu \(card.last4)", "Moje karty", "Spojit s bankéřem"]
            )

        case .unblockCard(let id):
            guard let card = store.card(id) else { return missingCard }
            store.setBlocked(false, cardId: id)
            return AssistantReply(
                text: "Karta \(card.name) •••• \(card.last4) je znovu aktivní.",
                cards: [.cards(cardIds: [id])],
                suggestions: ["Moje karty", "Poslední platby"]
            )

        case .payment(let p):
            guard let from = store.account(p.fromAccountId) else {
                return AssistantReply(text: "Účet pro platbu už neexistuje. Zkuste to prosím znovu.")
            }
            guard p.amount <= from.balance else {
                return AssistantReply(text: "Na účtu \(from.name) už není dost peněz. Platba neodešla.")
            }
            store.sendPayment(from: p.fromAccountId, to: p.toAccount, name: p.recipientName, amount: p.amount,
                              variableSymbol: nil, message: p.message, note: nil)
            let updated = store.account(p.fromAccountId) ?? from
            return AssistantReply(
                text: "Hotovo. Platba \(Money.format(p.amount)) pro příjemce \(p.recipientName) je odeslaná a čeká na zpracování.",
                cards: [
                    .balances(accounts: [updated], total: nil),
                    .actions([.init(title: "Zobrazit v Přehledu", icon: "list.bullet.rectangle", action: .tab(.prehled))])
                ],
                suggestions: ["Poslední platby", "Kolik jsem utratila tento měsíc?"]
            )
        }
    }

    private static var missingCard: AssistantReply {
        AssistantReply(text: "Tuto kartu už nevidím. Zkontrolujte prosím seznam karet.", suggestions: ["Moje karty"])
    }
}
