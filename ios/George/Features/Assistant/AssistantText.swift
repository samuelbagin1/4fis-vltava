import Foundation

/// Czech text helpers for the rule-based brain: diacritics folding, tokens, amounts, plurals.
enum AssistantText {
    private static let czech = Locale(identifier: "cs_CZ")

    /// "Pošli Mámě 1 500,50 Kč!" -> "posli mame 1 500,50 kc!" (lowercase, no diacritics, punctuation kept)
    static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: czech).lowercased()
    }

    /// Folded and reduced to letters, digits and single spaces: "posli mame 1 500 50 kc"
    static func normalize(_ s: String) -> String {
        let scalars = fold(s).unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        return String(scalars).split(separator: " ").joined(separator: " ")
    }

    /// Stem used to match Czech declension: "Máma" -> "mam" matches "mámě", "mamince"; "Jakub" -> "jaku" matches "jakubovi".
    static func stem(_ token: String) -> String {
        token.count >= 5 ? String(token.dropLast()) : String(token.prefix(3))
    }

    /// Czech plural: plural(1, "platba", "platby", "plateb") -> "platba"
    static func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        switch n {
        case 1: return one
        case 2...4: return few
        default: return many
        }
    }

    private static let wordAmounts: [String: Decimal] = [
        "stovku": 100, "dvoustovku": 200, "petistovku": 500, "tisic": 1000, "tisicovku": 1000,
        "litr": 1000, "dvoutisicovku": 2000, "petitisicovku": 5000
    ]

    /// First money amount in the text: "500", "1 500", "1500,50", "2 tisíce", "2k", "pětistovku".
    static func amount(in raw: String) -> Decimal? {
        let s = fold(raw)
        let pattern = #"(\d{1,3}(?:[  ]\d{3})+|\d+)(?:[,.](\d{1,2}))?(?:\s*(tisic\w*|tis\b|k\b))?"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let m = regex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
           let wholeRange = Range(m.range(at: 1), in: s) {
            let whole = s[wholeRange].filter(\.isNumber)
            var text = String(whole)
            if let fr = Range(m.range(at: 2), in: s) { text += "." + s[fr] }
            guard var value = Decimal(string: text) else { return nil }
            if Range(m.range(at: 3), in: s) != nil { value *= 1000 }
            return value
        }
        for token in normalize(raw).split(separator: " ") {
            if let v = wordAmounts[String(token)] { return v }
        }
        return nil
    }

    private static let wordCounts: [String: Int] = ["dve": 2, "tri": 3, "ctyri": 4, "pet": 5, "deset": 10]

    /// A small count like "posledních 10 plateb" or "tři platby".
    static func count(in raw: String) -> Int? {
        for token in normalize(raw).split(separator: " ") {
            if let n = Int(token), n > 0, n < 100 { return n }
            if let n = wordCounts[String(token)] { return n }
        }
        return nil
    }
}

/// A parsed user message with cheap matchers.
struct AssistantQuery {
    let raw: String
    let text: String
    let tokens: [String]

    init(_ raw: String) {
        self.raw = raw
        text = AssistantText.normalize(raw)
        tokens = text.split(separator: " ").map(String.init)
    }

    /// Any token starts with any of the prefixes.
    func has(_ prefixes: String...) -> Bool { has(prefixes) }
    func has(_ prefixes: [String]) -> Bool {
        tokens.contains { t in prefixes.contains { t.hasPrefix($0) } }
    }

    /// Any token equals one of the words.
    func hasWord(_ words: String...) -> Bool { tokens.contains { words.contains($0) } }

    /// Whole phrase appears on word boundaries.
    func contains(_ phrase: String) -> Bool { " \(text) ".contains(" \(phrase) ") }
}
