import Foundation

extension BankStore {
    /// Accounts you can pay from (Z účtu).
    var payableAccounts: [Account] { accounts.filter { $0.kind == .current || $0.kind == .savings } }

    /// Accounts for Převod mezi mými účty. The credit card account can be repaid.
    var ownTransferAccounts: [Account] { accounts.filter { $0.kind == .current || $0.kind == .savings || $0.kind == .credit } }

    /// Own accounts that can receive a QR payment (need an IBAN).
    var qrReceivingAccounts: [Account] { accounts.filter { !$0.iban.isEmpty && ($0.kind == .current || $0.kind == .savings) } }

    /// Last outgoing transfers with a counterparty account, newest first, one per counterparty.
    var recentOutgoingTransfers: [Transaction] {
        var seen = Set<String>()
        return transactions.filter { tx in
            guard tx.amount < 0, let acc = tx.counterpartyAccount,
                  tx.kind == .transfer || tx.kind == .standingOrder else { return false }
            return seen.insert(acc).inserted
        }
    }

    /// Accounts the user already paid or saved, accepted even if they predate the checksum rules.
    var knownRecipientAccounts: Set<String> {
        var s = Set(contacts.map(\.account))
        s.formUnion(transactions.compactMap(\.counterpartyAccount))
        s.formUnion(accounts.map(\.number))
        return s
    }

    /// Marks a payment as settled (instant payments).
    func settlePayment(_ transactionId: String) {
        if let i = transactions.firstIndex(where: { $0.id == transactionId }) { transactions[i].pending = false }
    }

    /// Instant transfer between two own accounts. Updates both balances and adds both sides.
    @discardableResult
    func transferBetweenOwn(from fromId: String, to toId: String, amount: Decimal, message: String?) -> Transaction? {
        guard fromId != toId, amount > 0,
              let fi = accounts.firstIndex(where: { $0.id == fromId }),
              let ti = accounts.firstIndex(where: { $0.id == toId }) else { return nil }
        let from = accounts[fi], to = accounts[ti]
        let msg = (message?.isEmpty ?? true) ? nil : message
        let now = Date()
        let out = Transaction(id: "tx-\(UUID().uuidString.prefix(8))", accountId: from.id, title: "Převod na \(to.name)",
                              category: .ostatni, amount: -amount, currency: from.currency, date: now, kind: .transfer,
                              counterpartyAccount: to.number, variableSymbol: nil, message: msg, note: nil,
                              pending: false, cardId: nil)
        let inc = Transaction(id: "tx-\(UUID().uuidString.prefix(8))", accountId: to.id, title: "Převod z \(from.name)",
                              category: .prijmy, amount: amount, currency: to.currency, date: now, kind: .incoming,
                              counterpartyAccount: from.number, variableSymbol: nil, message: msg, note: nil,
                              pending: false, cardId: nil)
        transactions.insert(contentsOf: [out, inc], at: 0)
        accounts[fi].balance -= amount
        accounts[ti].balance += amount
        return out
    }
}
