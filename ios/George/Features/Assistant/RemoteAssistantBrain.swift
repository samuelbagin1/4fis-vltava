import Foundation

/// Optional brain backed by an HTTP endpoint. Off by default: AssistantConfig only creates it when an endpoint is configured.
/// It POSTs `WireRequest` as JSON and expects `WireReply` back (both defined below). No credentials are sent.
/// Any network or decoding error falls back to the local rules, so the assistant keeps working offline.
@MainActor
final class RemoteAssistantBrain: AssistantBrain {
    let endpoint: URL
    let fallback: AssistantBrain
    var timeout: TimeInterval = 20
    private var history: [WireTurn] = []

    init(endpoint: URL, fallback: AssistantBrain) {
        self.endpoint = endpoint
        self.fallback = fallback
    }

    func reset() {
        history = []
        fallback.reset()
    }

    func reply(to text: String, store: BankStore) async -> AssistantReply {
        let body = WireRequest(message: text, locale: "cs-CZ", history: history, context: .init(store: store))
        do {
            var request = URLRequest(url: endpoint, timeoutInterval: timeout)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder.assistant.encode(body)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return await fallback.reply(to: text, store: store)
            }
            let wire = try JSONDecoder().decode(WireReply.self, from: data)
            history.append(.init(role: "user", text: text))
            history.append(.init(role: "assistant", text: wire.text))
            history = Array(history.suffix(20))
            return wire.resolve(store: store)
        } catch {
            return await fallback.reply(to: text, store: store)
        }
    }
}

// MARK: - Wire format

struct WireTurn: Codable { var role: String; var text: String }

struct WireRequest: Encodable {
    var message: String
    var locale: String
    var history: [WireTurn]
    var context: Context

    struct Context: Encodable {
        struct Acc: Encodable { var id, name, kind, number, currency: String; var balance: Decimal }
        struct Card: Encodable { var id, name, last4, accountId: String; var blocked: Bool }
        struct Person: Encodable { var id, name, account: String }
        struct Tx: Encodable { var id, accountId, title, category: String; var amount: Decimal; var date: Date; var pending: Bool }

        var customerFirstName: String
        var today: Date
        var accounts: [Acc]
        var cards: [Card]
        var contacts: [Person]
        var transactions: [Tx]

        @MainActor
        init(store: BankStore) {
            customerFirstName = store.customer.firstName
            today = Date()
            accounts = store.accounts.map { .init(id: $0.id, name: $0.name, kind: $0.kind.rawValue, number: $0.number, currency: $0.currency, balance: $0.balance) }
            cards = store.cards.map { .init(id: $0.id, name: $0.name, last4: $0.last4, accountId: $0.accountId, blocked: $0.blocked) }
            contacts = store.contacts.map { .init(id: $0.id, name: $0.name, account: $0.account) }
            transactions = store.transactions.prefix(60).map {
                .init(id: $0.id, accountId: $0.accountId, title: $0.title, category: $0.category.rawValue,
                      amount: $0.amount, date: $0.date, pending: $0.pending)
            }
        }
    }
}

struct WireReply: Decodable {
    var text: String
    var suggestions: [String]?
    var cards: [WireCard]?

    struct WireCard: Decodable {
        var type: String
        var accountIds: [String]?
        var transactionIds: [String]?
        var cardIds: [String]?
        var title: String?
        var period: String?        // "thisMonth" | "lastMonth"
        var cardId: String?
        var contactId: String?
        var amount: Decimal?
        var message: String?
        var actions: [WireAction]?
    }

    struct WireAction: Decodable {
        var title: String
        var icon: String?
        var tab: String?           // prehled | fit | investice | extra | kontakty
        var sheet: String?         // newPayment | profil | search
        var prompt: String?
        var call: String?
    }

    /// Turns ids from the backend into real store values. Unknown ids and types are skipped.
    @MainActor
    func resolve(store: BankStore) -> AssistantReply {
        var out: [AssistantCard] = []
        for c in cards ?? [] {
            switch c.type {
            case "balances":
                let accs = (c.accountIds ?? store.accounts.map(\.id)).compactMap(store.account)
                if !accs.isEmpty { out.append(.balances(accounts: accs, total: nil)) }
            case "transactions":
                let txs = (c.transactionIds ?? []).compactMap(store.transaction)
                if !txs.isEmpty { out.append(.transactions(title: c.title ?? "Platby", items: txs)) }
            case "spending":
                let prompt = c.period == "lastMonth" ? "Výdaje minulý měsíc" : "Kolik jsem utratila tento měsíc?"
                if let card = LocalSpending.card(prompt: prompt, store: store) { out.append(card) }
            case "cards":
                out.append(.cards(cardIds: c.cardIds ?? store.cards.map(\.id)))
            case "investments":
                out.append(.investments(store.investments))
            case "confirmBlockCard", "confirmUnblockCard":
                guard let id = c.cardId, let card = store.card(id) else { continue }
                let block = c.type == "confirmBlockCard"
                out.append(.confirmation(AssistantConfirmation(
                    title: block ? "Dočasně zablokovat kartu" : "Odblokovat kartu",
                    rows: [.init(label: "Karta", value: "\(card.name) •••• \(card.last4)")],
                    operation: block ? .blockCard(cardId: id) : .unblockCard(cardId: id))))
            case "confirmPayment":
                guard let cid = c.contactId, let contact = store.contacts.first(where: { $0.id == cid }),
                      let amount = c.amount, amount > 0 else { continue }
                let from = store.mainAccount
                out.append(.confirmation(AssistantConfirmation(
                    title: "Nová platba",
                    rows: [.init(label: "Příjemce", value: contact.name),
                           .init(label: "Účet příjemce", value: contact.account),
                           .init(label: "Z účtu", value: "\(from.name) · \(from.number)")],
                    amount: amount,
                    note: "Po potvrzení zadáte PIN.",
                    operation: .payment(.init(fromAccountId: from.id, toAccount: contact.account,
                                              recipientName: contact.name, amount: amount, message: c.message)))))
            case "actions":
                let buttons = (c.actions ?? []).compactMap { $0.resolve(store: store) }
                if !buttons.isEmpty { out.append(.actions(buttons)) }
            default:
                continue
            }
        }
        return AssistantReply(text: text, cards: out, suggestions: suggestions ?? [])
    }
}

extension WireReply.WireAction {
    @MainActor
    func resolve(store: BankStore) -> AssistantActionButton? {
        let action: AssistantQuickAction
        if let tab, let t = [ "prehled": AppTab.prehled, "fit": .fit, "investice": .investice, "extra": .extra, "kontakty": .kontakty ][tab] {
            action = .tab(t)
        } else if let sheet {
            switch sheet {
            case "newPayment": action = .sheet(.newPayment(accountId: store.mainAccount.id))
            case "profil": action = .sheet(.profil)
            case "search": action = .sheet(.search)
            default: return nil
            }
        } else if let prompt {
            action = .prompt(prompt)
        } else if let call {
            action = .call(call)
        } else {
            return nil
        }
        return AssistantActionButton(title: title, icon: icon ?? "arrow.right", action: action)
    }
}

/// Reuses the local spending breakdown so a backend can just ask for "spending".
@MainActor
enum LocalSpending {
    static func card(prompt: String, store: BankStore) -> AssistantCard? {
        LocalAssistantBrain().spendingCard(AssistantQuery(prompt), store: store)
    }
}

private extension JSONEncoder {
    static var assistant: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }
}
