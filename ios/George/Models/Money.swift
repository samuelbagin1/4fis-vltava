import Foundation

/// Czech money formatting: "−1 249,00 Kč", "+25 000,00 Kč". Money is always Decimal.
enum Money {
    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        f.groupingSeparator = "\u{00A0}"
        f.decimalSeparator = ","
        return f
    }()

    static func currencySymbol(_ code: String) -> String {
        switch code {
        case "CZK": return "Kč"
        case "EUR": return "€"
        case "USD": return "$"
        default: return code
        }
    }

    /// Number only, no sign handling: "1 249,00"
    static func number(_ value: Decimal) -> String {
        formatter.string(from: abs(value) as NSDecimalNumber) ?? "\(value)"
    }

    /// Full string. `signed` adds "+" for positive values. Negative always gets the "−" minus sign.
    static func format(_ value: Decimal, currency: String = "CZK", signed: Bool = false) -> String {
        let sign = value < 0 ? "\u{2212}" : (signed && value > 0 ? "+" : "")
        return "\(sign)\(number(value))\u{00A0}\(currencySymbol(currency))"
    }

    /// Split into ("−1 249", "00") so the decimals can be drawn raised and smaller.
    static func parts(_ value: Decimal, signed: Bool = false) -> (whole: String, fraction: String) {
        let s = format(value, signed: signed).components(separatedBy: "\u{00A0}").dropLast().joined(separator: "\u{00A0}")
        let pieces = s.components(separatedBy: ",")
        return (pieces.first ?? s, pieces.count > 1 ? pieces[1] : "00")
    }
}

private func abs(_ d: Decimal) -> Decimal { d < 0 ? -d : d }
