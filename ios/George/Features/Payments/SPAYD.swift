import Foundation

// Short Payment Descriptor (SPAYD), the Czech QR payment format ("QR Platba").
// Example: SPD*1.0*ACC:CZ6508000000192000145399*AM:249.00*CC:CZK*X-VS:2026001*MSG:Obed*

struct SpaydPayment: Equatable {
    var iban: String
    var bic: String? = nil
    var amount: Decimal? = nil
    var currency: String? = nil
    var variableSymbol: String? = nil
    var constantSymbol: String? = nil
    var specificSymbol: String? = nil
    var message: String? = nil
    var recipientName: String? = nil
    var dueDate: Date? = nil

    /// Czech domestic account when the IBAN is Czech, for display ("19-2000145399/0800").
    var czechAccount: CzechAccountNumber? { IBAN.toCzechAccount(iban) }
    var displayAccount: String { czechAccount?.formatted ?? IBAN.formatted(iban) }
}

enum SPAYD {
    static let sample = "SPD*1.0*ACC:CZ6508000000192000145399*AM:249.00*CC:CZK*X-VS:2026001*MSG:Obed*"
    /// Used by the "Vložit testovací QR" button where there is no camera (simulator).
    static let testSample = "SPD*1.0*ACC:CZ1320100000002700345607*AM:249.00*CC:CZK*X-VS:2026001*MSG:Obed*RN:Bistro Vltava*"

    private static let posix = Locale(identifier: "en_US_POSIX")

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = posix
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyyMMdd"
        return f
    }()

    /// Returns nil when the string is not a SPAYD or has no valid account.
    static func parse(_ raw: String) -> SpaydPayment? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let fields = s.split(separator: "*", omittingEmptySubsequences: true).map(String.init)
        guard fields.count >= 3, fields[0].uppercased() == "SPD" else { return nil }
        guard fields[1].range(of: #"^\d+\.\d+$"#, options: .regularExpression) != nil else { return nil }

        var values: [String: String] = [:]
        for field in fields.dropFirst(2) {
            guard let colon = field.firstIndex(of: ":") else { continue }
            let key = field[..<colon].uppercased()
            let value = String(field[field.index(after: colon)...])
            if values[key] == nil { values[key] = decode(value) }
        }

        guard let acc = values["ACC"] else { return nil }
        let accParts = acc.split(separator: "+", maxSplits: 1).map(String.init)
        let iban = IBAN.normalize(accParts[0])
        guard IBAN.isValid(iban) else { return nil }

        var p = SpaydPayment(iban: iban)
        p.bic = accParts.count > 1 ? accParts[1] : nil
        if let am = values["AM"], let d = Decimal(string: am, locale: posix), d > 0 { p.amount = d }
        p.currency = values["CC"]?.uppercased()
        p.variableSymbol = digits(values["X-VS"])
        p.constantSymbol = digits(values["X-KS"])
        p.specificSymbol = digits(values["X-SS"])
        p.message = nonEmpty(values["MSG"])
        p.recipientName = nonEmpty(values["RN"])
        if let dt = values["DT"] { p.dueDate = dateFormatter.date(from: dt) }
        return p
    }

    /// Builds a SPAYD string. Values are escaped so "*" never breaks the format.
    static func build(iban: String, amount: Decimal?, currency: String = "CZK", message: String? = nil,
                      recipientName: String? = nil, variableSymbol: String? = nil) -> String {
        var out = "SPD*1.0*ACC:\(IBAN.normalize(iban))"
        if let amount, amount > 0 { out += "*AM:\(amountString(amount))" }
        out += "*CC:\(currency)"
        if let v = nonEmpty(variableSymbol) { out += "*X-VS:\(v)" }
        if let m = nonEmpty(message) { out += "*MSG:\(encode(String(m.prefix(60))))" }
        if let r = nonEmpty(recipientName) { out += "*RN:\(encode(String(r.prefix(35))))" }
        return out + "*"
    }

    static func amountString(_ d: Decimal) -> String {
        let f = NumberFormatter()
        f.locale = posix
        f.numberStyle = .decimal
        f.usesGroupingSeparator = false
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f.string(from: d as NSDecimalNumber) ?? "\(d)"
    }

    private static func encode(_ s: String) -> String {
        s.replacingOccurrences(of: "%", with: "%25").replacingOccurrences(of: "*", with: "%2A")
    }

    private static func decode(_ s: String) -> String {
        s.removingPercentEncoding ?? s
    }

    private static func digits(_ s: String?) -> String? {
        guard let s, !s.isEmpty, s.count <= 10, s.allSatisfy(\.isPayDigit) else { return nil }
        return s
    }

    private static func nonEmpty(_ s: String?) -> String? {
        guard let t = s?.trimmingCharacters(in: .whitespaces), !t.isEmpty else { return nil }
        return t
    }
}
