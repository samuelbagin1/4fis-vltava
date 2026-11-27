import Foundation

#if DEBUG
/// Tiny runtime self-check of the pure payment helpers. Runs once per launch in Debug builds.
enum PaymentSelfCheck {
    private static var didRun = false

    static func runOnce() {
        guard !didRun else { return }
        didRun = true
        run()
    }

    static func run() {
        let p = SPAYD.parse(SPAYD.sample)
        assert(p != nil, "Sample SPAYD must parse")
        assert(p?.iban == "CZ6508000000192000145399", "SPAYD ACC")
        assert(p?.amount == Decimal(string: "249.00"), "SPAYD AM")
        assert(p?.currency == "CZK", "SPAYD CC")
        assert(p?.variableSymbol == "2026001", "SPAYD X-VS")
        assert(p?.message == "Obed", "SPAYD MSG")
        assert(p?.displayAccount == "19-2000145399/0800", "IBAN to Czech account")
        assert(SPAYD.parse(SPAYD.testSample) != nil, "Test SPAYD must parse")

        assert(AccountValidation.isValid("19-2000145399/0800"), "19-2000145399/0800 must validate")
        assert(!AccountValidation.isValid("19-2000145398/0800"), "Wrong checksum must fail")
        assert(AccountValidation.issue(accountPart: "2000145399", bankCode: "9999") == .unknownBank, "Unknown bank")
        assert(IBAN.isValid("CZ65 0800 0000 1920 0014 5399"), "IBAN mod 97")
        assert(!IBAN.isValid("CZ66 0800 0000 1920 0014 5399"), "IBAN mod 97 negative")
        if let acc = CzechAccountNumber.parse("19-2000145399/0800") {
            assert(acc.iban == "CZ6508000000192000145399", "Czech account to IBAN")
        }
        let built = SPAYD.build(iban: "CZ6508000000192000145399", amount: 249, message: "Obed")
        assert(SPAYD.parse(built)?.amount == 249, "SPAYD round trip")
    }
}
#endif
