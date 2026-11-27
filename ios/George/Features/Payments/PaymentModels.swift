import Foundation
import Observation

/// Screens inside the Nová platba sheet.
enum PayStep: Hashable {
    case form, summary, success, templates, createQR, ownTransfer
}

enum RecipientMode: String, CaseIterable, Identifiable {
    case account, iban
    var id: String { rawValue }
    var title: String { self == .account ? "Číslo účtu" : "IBAN" }
}

/// Everything the user fills in on the payment form.
struct PaymentDraft: Equatable {
    var fromAccountId: String
    var mode: RecipientMode = .account
    var accountPart = ""          // "19-2000145399"
    var bankCode = ""             // "0800"
    var iban = ""
    var recipientName = ""
    var amountText = ""
    var variableSymbol = ""
    var constantSymbol = ""
    var specificSymbol = ""
    var message = ""
    var note = ""
    var dueDate = Calendar.current.startOfDay(for: Date())
    var instant = false
    var saveAsTemplate = false
    var templateName = ""
    /// Shown as a banner on the form ("Údaje jsme načetli z QR kódu").
    var sourceNote: String? = nil

    var amount: Decimal? { AmountInput.parse(amountText) }

    /// The counterparty the payment goes to: "19-2000145399/0800" or a formatted IBAN.
    var counterparty: String {
        switch mode {
        case .account:
            if let (p, n) = CzechAccountNumber.splitAccountPart(accountPart) {
                return CzechAccountNumber(prefix: p, number: n, bankCode: bankCode).formatted
            }
            return accountPart + "/" + bankCode
        case .iban:
            return IBAN.formatted(iban)
        }
    }

    var bankName: String? {
        switch mode {
        case .account: return CzechBanks.name(for: bankCode)
        case .iban:
            let s = IBAN.normalize(iban)
            if s.hasPrefix("CZ"), let acc = IBAN.toCzechAccount(s) { return CzechBanks.name(for: acc.bankCode) }
            return s.count >= 2 ? "Zahraniční účet (\(s.prefix(2)))" : nil
        }
    }

    var isToday: Bool { Calendar.current.isDateInToday(dueDate) }

    /// Fills the recipient from any text: "19-2000145399/0800", "2000145399/0800" or an IBAN.
    /// Czech IBANs are converted to the domestic number, the way George shows them.
    mutating func setRecipient(_ raw: String) {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = IBAN.normalize(s)
        if normalized.count >= 15, normalized.first?.isLetter == true {
            if normalized.hasPrefix("CZ"), IBAN.isValid(normalized), let acc = IBAN.toCzechAccount(normalized) {
                mode = .account
                accountPart = acc.accountPart
                bankCode = acc.bankCode
            } else {
                mode = .iban
                iban = IBAN.formatted(normalized)
            }
            return
        }
        if let acc = CzechAccountNumber.parse(s) {
            mode = .account
            accountPart = acc.accountPart
            bankCode = acc.bankCode
        } else {
            mode = .account
            accountPart = s
        }
    }

    mutating func apply(_ spayd: SpaydPayment) {
        setRecipient(spayd.iban)
        if let a = spayd.amount { amountText = AmountInput.text(a) }
        variableSymbol = spayd.variableSymbol ?? ""
        constantSymbol = spayd.constantSymbol ?? ""
        specificSymbol = spayd.specificSymbol ?? ""
        message = String((spayd.message ?? "").prefix(PaymentLimits.message))
        recipientName = spayd.recipientName ?? ""
        if let d = spayd.dueDate, d > Date() { dueDate = Calendar.current.startOfDay(for: d) }
        sourceNote = "Údaje jsme načetli z QR kódu. Zkontrolujte je prosím."
    }

    mutating func apply(_ t: PaymentTemplate) {
        setRecipient(t.account)
        recipientName = t.recipientName
        amountText = t.amount.map(AmountInput.text) ?? ""
        variableSymbol = t.variableSymbol
        constantSymbol = t.constantSymbol
        specificSymbol = t.specificSymbol
        message = t.message
        sourceNote = "Platba ze šablony \(t.name)"
    }
}

enum PaymentLimits {
    static let symbol = 10
    static let message = 140
    static let note = 140
    static let recipientName = 70
}

/// What the success screen shows and shares.
struct PaymentReceipt: Hashable {
    var transactionId: String
    var amount: Decimal
    var recipientName: String
    var recipientAccount: String
    var fromAccountName: String
    var fromAccountNumber: String
    var dueDate: Date
    var variableSymbol: String?
    var message: String?
    var instant: Bool
    var isOwnTransfer: Bool

    var isScheduled: Bool { !Calendar.current.isDateInToday(dueDate) && dueDate > Date() }

    var shareText: String {
        var lines = [
            isOwnTransfer ? "Potvrzení o převodu" : "Potvrzení o platbě",
            "Částka: \(Money.format(amount))",
            "Příjemce: \(recipientName.isEmpty ? recipientAccount : recipientName)",
            "Účet příjemce: \(recipientAccount)",
            "Z účtu: \(fromAccountName), \(fromAccountNumber)",
            "Datum splatnosti: \(dueDate.gShort)",
        ]
        if let v = variableSymbol, !v.isEmpty { lines.append("Variabilní symbol: \(v)") }
        if let m = message, !m.isEmpty { lines.append("Zpráva pro příjemce: \(m)") }
        if instant { lines.append("Okamžitá platba") }
        lines.append("Číslo transakce: \(transactionId)")
        return lines.joined(separator: "\n")
    }
}

/// Shared state of one Nová platba sheet. Lives as long as the sheet.
@Observable
final class PaymentFlow {
    var draft: PaymentDraft
    var path: [PayStep] = []
    var receipt: PaymentReceipt?
    var close: () -> Void = {}

    init(fromAccountId: String) {
        draft = PaymentDraft(fromAccountId: fromAccountId)
    }

    /// Starts a fresh form, keeping the selected source account.
    func startPayment(_ configure: (inout PaymentDraft) -> Void = { _ in }) {
        var d = PaymentDraft(fromAccountId: draft.fromAccountId)
        configure(&d)
        draft = d
        path = [.form]
    }
}

/// Czech amount input: "1 250,50" <-> Decimal.
enum AmountInput {
    static func parse(_ text: String) -> Decimal? {
        let cleaned = text.filter { !$0.isWhitespace }.replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let d = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")), d > 0 else { return nil }
        return d
    }

    /// Decimal -> "249" or "249,50" for editing.
    static func text(_ d: Decimal) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = false
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 2
        return (f.string(from: d as NSDecimalNumber) ?? "\(d)").replacingOccurrences(of: ".", with: ",")
    }

    /// Keeps digits and one comma with at most 2 decimals, max 9 whole digits.
    static func sanitize(_ text: String) -> String {
        var out = ""
        var hasComma = false
        var decimals = 0
        var whole = 0
        for ch in text {
            if ch == "," || ch == "." {
                if hasComma { continue }
                hasComma = true
                out.append(out.isEmpty ? "0," : ",")
            } else if ch.isPayDigit {
                if hasComma {
                    guard decimals < 2 else { continue }
                    decimals += 1
                } else {
                    guard whole < 9 else { continue }
                    if out == "0" { out = "" ; whole = 0 }
                    whole += 1
                }
                out.append(ch)
            }
        }
        return out
    }
}

/// Pulls account numbers, IBANs, amounts and VS out of OCR text (Vyfotit a poslat).
enum ScanTextExtractor {
    static func iban(in text: String) -> String? {
        let pattern = #"[A-Z]{2}\d{2}(?:\s?[A-Z0-9]{4}){3,7}(?:\s?[A-Z0-9]{1,4})?"#
        for m in matches(pattern, in: text.uppercased()) {
            let n = IBAN.normalize(m)
            if IBAN.isValid(n) { return n }
            // OCR often glues trailing text; try the Czech length.
            if n.hasPrefix("CZ"), n.count > 24, IBAN.isValid(String(n.prefix(24))) { return String(n.prefix(24)) }
        }
        return nil
    }

    static func account(in text: String) -> String? {
        let pattern = #"(?:\d{1,6}\s?-\s?)?\d{2,10}\s?/\s?\d{4}"#
        for m in matches(pattern, in: text) {
            let compact = m.filter { !$0.isWhitespace }
            if AccountValidation.isValid(compact), let acc = CzechAccountNumber.parse(compact) { return acc.formatted }
        }
        return nil
    }

    static func variableSymbol(in text: String) -> String? {
        let pattern = #"(?i)(?:VS|V\.S\.|variabilní symbol|var\. symbol)[:\s]*(\d{1,10})"#
        guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)), m.numberOfRanges > 1 else { return nil }
        return ns.substring(with: m.range(at: 1))
    }

    static func amount(in text: String) -> Decimal? {
        let pattern = #"(\d{1,3}(?:[  ]\d{3})+|\d+)[,.](\d{2})(?!\d)"#
        for m in matches(pattern, in: text) {
            if let d = AmountInput.parse(m.replacingOccurrences(of: "\u{00A0}", with: "")), d < 1_000_000 { return d }
        }
        return nil
    }

    private static func matches(_ pattern: String, in text: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }
}
