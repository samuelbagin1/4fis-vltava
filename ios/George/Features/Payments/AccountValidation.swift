import Foundation

// Pure validators for Czech domestic account numbers (prefix-number/bank code) and IBAN.
// No UI imports so they can be unit tested on their own.

struct CzechBank: Hashable, Identifiable {
    let code: String
    let name: String
    var id: String { code }
}

enum CzechBanks {
    /// Bank codes from the ČNB code list (common banks only).
    static let all: [CzechBank] = [
        CzechBank(code: "0800", name: "Česká spořitelna"),
        CzechBank(code: "0100", name: "Komerční banka"),
        CzechBank(code: "0300", name: "ČSOB"),
        CzechBank(code: "2010", name: "Fio banka"),
        CzechBank(code: "0600", name: "MONETA Money Bank"),
        CzechBank(code: "5500", name: "Raiffeisenbank"),
        CzechBank(code: "3030", name: "Air Bank"),
        CzechBank(code: "6210", name: "mBank"),
        CzechBank(code: "2700", name: "UniCredit Bank"),
        CzechBank(code: "0710", name: "Česká národní banka"),
        CzechBank(code: "2060", name: "Citfin"),
        CzechBank(code: "2070", name: "TRINITY BANK"),
        CzechBank(code: "2100", name: "Hypoteční banka"),
        CzechBank(code: "2250", name: "Banka CREDITAS"),
        CzechBank(code: "3050", name: "BNP Paribas Personal Finance"),
        CzechBank(code: "3060", name: "PKO BP"),
        CzechBank(code: "3500", name: "ING Bank"),
        CzechBank(code: "4000", name: "Max banka"),
        CzechBank(code: "5800", name: "J&T BANKA"),
        CzechBank(code: "6000", name: "PPF banka"),
        CzechBank(code: "6100", name: "Raiffeisenbank"),
        CzechBank(code: "6200", name: "COMMERZBANK"),
        CzechBank(code: "6300", name: "BNP Paribas"),
        CzechBank(code: "6700", name: "Všeobecná úverová banka"),
        CzechBank(code: "7910", name: "Deutsche Bank"),
        CzechBank(code: "7950", name: "Raiffeisen stavební spořitelna"),
        CzechBank(code: "7960", name: "ČSOB Stavební spořitelna"),
        CzechBank(code: "7970", name: "MONETA Stavební Spořitelna"),
        CzechBank(code: "7990", name: "Modrá pyramida stavební spořitelna"),
        CzechBank(code: "8040", name: "Oberbank"),
        CzechBank(code: "8060", name: "Stavební spořitelna České spořitelny"),
        CzechBank(code: "8090", name: "Česká exportní banka"),
        CzechBank(code: "8150", name: "HSBC"),
    ]

    static func name(for code: String) -> String? { all.first { $0.code == code }?.name }
}

/// A parsed domestic account number. `prefix` and `number` are stored without leading zeros.
struct CzechAccountNumber: Hashable {
    var prefix: String
    var number: String
    var bankCode: String

    /// "19-2000145399/0800" or "2000145401/0800"
    var formatted: String { accountPart + "/" + bankCode }
    /// "19-2000145399"
    var accountPart: String { (prefix.isEmpty ? "" : prefix + "-") + number }

    var iban: String { IBAN.fromCzech(self) }

    /// Accepts "19-2000145399/0800", "2000145399/0800", spaces are ignored. No checksum check.
    static func parse(_ raw: String) -> CzechAccountNumber? {
        let s = raw.filter { !$0.isWhitespace }
        let parts = s.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        guard let (prefix, number) = splitAccountPart(String(parts[0])) else { return nil }
        let bank = String(parts[1])
        guard bank.count == 4, bank.allSatisfy(\.isPayDigit) else { return nil }
        return CzechAccountNumber(prefix: prefix, number: number, bankCode: bank)
    }

    /// "19-2000145399" -> ("19", "2000145399"). Prefix up to 6 digits, number 2 to 10 digits.
    static func splitAccountPart(_ raw: String) -> (String, String)? {
        let s = raw.filter { !$0.isWhitespace }
        let pieces = s.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        let prefix: String, number: String
        switch pieces.count {
        case 1: prefix = ""; number = pieces[0]
        case 2: prefix = pieces[0]; number = pieces[1]
        default: return nil
        }
        guard prefix.count <= 6, prefix.allSatisfy(\.isPayDigit),
              (2...10).contains(number.count), number.allSatisfy(\.isPayDigit) else { return nil }
        let p = stripZeros(prefix)
        let n = stripZeros(number)
        guard !n.isEmpty else { return nil }
        return (p, n)
    }

    static func stripZeros(_ s: String) -> String {
        let t = s.drop { $0 == "0" }
        return String(t)
    }
}

enum AccountIssue: Equatable {
    case empty, format, prefixChecksum, numberChecksum, bankCodeFormat, unknownBank, ibanFormat, ibanChecksum

    var message: String {
        switch self {
        case .empty: return "Zadejte číslo účtu příjemce"
        case .format: return "Číslo účtu má nesprávný formát"
        case .prefixChecksum: return "Předčíslí účtu není platné"
        case .numberChecksum: return "Číslo účtu není platné, zkontrolujte ho"
        case .bankCodeFormat: return "Kód banky má 4 číslice"
        case .unknownBank: return "Tento kód banky neznáme"
        case .ibanFormat: return "IBAN má nesprávný formát"
        case .ibanChecksum: return "IBAN není platný, zkontrolujte ho"
        }
    }
}

enum AccountValidation {
    static let prefixWeights = [10, 5, 8, 4, 2, 1]
    static let numberWeights = [6, 3, 7, 9, 10, 5, 8, 4, 2, 1]

    /// ČNB modulo 11 check. Digits are left padded with zeros to the weight count.
    static func mod11(_ digits: String, weights: [Int]) -> Bool {
        guard digits.count <= weights.count, digits.allSatisfy(\.isPayDigit) else { return false }
        let padded = String(repeating: "0", count: weights.count - digits.count) + digits
        let sum = zip(padded, weights).reduce(0) { $0 + Int(String($1.0))! * $1.1 }
        return sum % 11 == 0
    }

    static func isValidPrefix(_ prefix: String) -> Bool { prefix.isEmpty || mod11(prefix, weights: prefixWeights) }
    static func isValidNumber(_ number: String) -> Bool { mod11(number, weights: numberWeights) }

    /// Checks the account part only ("19-2000145399"). Returns nil when the part is valid.
    static func accountPartIssue(_ part: String) -> AccountIssue? {
        let trimmed = part.filter { !$0.isWhitespace }
        if trimmed.isEmpty { return .empty }
        guard let (prefix, number) = CzechAccountNumber.splitAccountPart(trimmed) else { return .format }
        if !isValidPrefix(prefix) { return .prefixChecksum }
        if !isValidNumber(number) { return .numberChecksum }
        return nil
    }

    static func bankCodeIssue(_ code: String) -> AccountIssue? {
        if code.count != 4 || !code.allSatisfy(\.isPayDigit) { return .bankCodeFormat }
        if CzechBanks.name(for: code) == nil { return .unknownBank }
        return nil
    }

    /// Full domestic check: format, mod 11 on prefix and number, known bank code.
    static func issue(accountPart: String, bankCode: String) -> AccountIssue? {
        accountPartIssue(accountPart) ?? bankCodeIssue(bankCode)
    }

    static func isValid(_ formatted: String) -> Bool {
        guard let acc = CzechAccountNumber.parse(formatted) else { return false }
        return issue(accountPart: acc.accountPart, bankCode: acc.bankCode) == nil
    }

    static func ibanIssue(_ raw: String) -> AccountIssue? {
        let s = IBAN.normalize(raw)
        if s.isEmpty { return .empty }
        guard IBAN.hasValidShape(s) else { return .ibanFormat }
        guard IBAN.isValid(s) else { return .ibanChecksum }
        if s.hasPrefix("CZ"), let acc = IBAN.toCzechAccount(s) {
            if !isValidPrefix(acc.prefix) { return .prefixChecksum }
            if !isValidNumber(acc.number) { return .numberChecksum }
        }
        return nil
    }
}

enum IBAN {
    /// Country lengths for the SEPA countries we expect most often. Others fall back to 15...34.
    static let lengths: [String: Int] = [
        "CZ": 24, "SK": 24, "AT": 20, "DE": 22, "PL": 28, "HU": 28, "FR": 27, "IT": 27, "ES": 24,
        "NL": 18, "BE": 16, "GB": 22, "IE": 22, "LT": 20, "LV": 21, "EE": 20, "SI": 19, "HR": 21, "CH": 21,
    ]

    static func normalize(_ raw: String) -> String {
        raw.uppercased().filter { !$0.isWhitespace && $0 != "-" }
    }

    static func hasValidShape(_ s: String) -> Bool {
        let chars = Array(s)
        guard chars.count >= 15, chars.count <= 34,
              chars[0].isPayLetter, chars[1].isPayLetter,
              chars[2].isPayDigit, chars[3].isPayDigit,
              chars.allSatisfy({ $0.isPayDigit || $0.isPayLetter }) else { return false }
        if let len = lengths[String(chars[0...1])], len != chars.count { return false }
        return true
    }

    /// ISO 13616 mod 97 check.
    static func isValid(_ raw: String) -> Bool {
        let s = normalize(raw)
        guard hasValidShape(s) else { return false }
        let rearranged = s.dropFirst(4) + s.prefix(4)
        return mod97(String(rearranged)) == 1
    }

    static func mod97(_ s: String) -> Int {
        var rem = 0
        for ch in s {
            if let d = ch.wholeNumberValue, ch.isPayDigit {
                rem = (rem * 10 + d) % 97
            } else if let a = ch.asciiValue, ch.isPayLetter {
                let v = Int(a) - 55   // A = 10
                rem = (rem * 100 + v) % 97
            }
        }
        return rem
    }

    /// CZ IBAN -> domestic account. CZkk BBBB PPPPPP NNNNNNNNNN
    static func toCzechAccount(_ raw: String) -> CzechAccountNumber? {
        let s = Array(normalize(raw))
        guard s.count == 24, String(s[0...1]) == "CZ" else { return nil }
        let bank = String(s[4..<8])
        let prefix = CzechAccountNumber.stripZeros(String(s[8..<14]))
        let number = CzechAccountNumber.stripZeros(String(s[14..<24]))
        guard !number.isEmpty, (bank + prefix + number).allSatisfy(\.isPayDigit) else { return nil }
        return CzechAccountNumber(prefix: prefix, number: number, bankCode: bank)
    }

    static func fromCzech(_ acc: CzechAccountNumber) -> String {
        let bban = acc.bankCode
            + String(repeating: "0", count: max(0, 6 - acc.prefix.count)) + acc.prefix
            + String(repeating: "0", count: max(0, 10 - acc.number.count)) + acc.number
        let check = 98 - mod97(bban + "CZ00")
        return "CZ" + (check < 10 ? "0\(check)" : "\(check)") + bban
    }

    /// "CZ65 0800 0000 1920 0014 5399"
    static func formatted(_ raw: String) -> String {
        let s = normalize(raw)
        var out = ""
        for (i, ch) in s.enumerated() {
            if i > 0 && i % 4 == 0 { out.append(" ") }
            out.append(ch)
        }
        return out
    }
}

extension Character {
    var isPayDigit: Bool { isASCII && isNumber }
    var isPayLetter: Bool { isASCII && isLetter }
}
