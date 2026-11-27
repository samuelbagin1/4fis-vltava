import SwiftUI

/// Annuity loan math. Rate tiers are illustrative. No fees, so RPSN is the effective annual rate.
struct LoanMath {
    var amount: Double
    var months: Int

    var ratePercent: Double {
        switch amount {
        case ..<100_000: return 9.9
        case ..<300_000: return 7.9
        default: return 6.9
        }
    }

    var monthly: Double {
        let r = ratePercent / 100 / 12
        guard months > 0 else { return 0 }
        return amount * r / (1 - pow(1 + r, -Double(months)))
    }

    var total: Double { monthly * Double(months) }
    var interest: Double { total - amount }
    var rpsn: Double { (pow(1 + ratePercent / 100 / 12, 12) - 1) * 100 }
}

struct LoanCalculatorView: View {
    @State private var amount: Double = 150_000
    @State private var months: Double = 60
    @State private var showFlow = false

    var body: some View {
        let calc = LoanMath(amount: amount, months: Int(months))
        ExtraScreen(title: "Kalkulačka půjčky", subtitle: "Spočítejte si splátku nanečisto.") {
            VStack(alignment: .leading, spacing: GSpacing.xl) {
                sliderBlock(title: "Kolik si chcete půjčit", value: ExtraFormat.kc(amount)) {
                    Slider(value: $amount, in: 20_000...1_000_000, step: 10_000)
                        .tint(.gInteractive)
                        .accessibilityValue(ExtraFormat.kc(amount))
                } minLabel: { "20 000 Kč" } maxLabel: { "1 000 000 Kč" }

                sliderBlock(title: "Doba splácení", value: monthsText(Int(months))) {
                    Slider(value: $months, in: 12...120, step: 6)
                        .tint(.gInteractive)
                        .accessibilityValue(monthsText(Int(months)))
                } minLabel: { "1 rok" } maxLabel: { "10 let" }
            }
            .gCard()

            VStack(spacing: GSpacing.s) {
                Text("Měsíční splátka").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Text(ExtraFormat.kc(calc.monthly))
                    .font(.inter(36, .bold)).foregroundStyle(Color.gTextPrimary)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: calc.monthly)
                GStatusBadge(text: "Úrok \(ExtraFormat.percent(calc.ratePercent, digits: 1)) p.a.", kind: .info)
            }
            .frame(maxWidth: .infinity)
            .gCard()

            ExtraDetailCard(details: [
                ExtraDetail(label: "Výše půjčky", value: ExtraFormat.kc(amount)),
                ExtraDetail(label: "Počet splátek", value: "\(Int(months))"),
                ExtraDetail(label: "Úroková sazba", value: "\(ExtraFormat.percent(calc.ratePercent, digits: 2)) p.a."),
                ExtraDetail(label: "RPSN", value: ExtraFormat.percent(calc.rpsn, digits: 2)),
                ExtraDetail(label: "Zaplatíte na úrocích", value: ExtraFormat.kc(calc.interest)),
                ExtraDetail(label: "Celkem zaplatíte", value: ExtraFormat.kc(calc.total)),
                ExtraDetail(label: "Poplatek za sjednání", value: "0 Kč"),
            ])

            Text("Reprezentativní příklad je ilustrační. Sazba závisí na výši půjčky: do 100 000 Kč 9,9 %, do 300 000 Kč 7,9 %, nad 300 000 Kč 6,9 % ročně.")
                .font(.gSmall).foregroundStyle(Color.gTextSecondary)

            GPrimaryButton(title: "Chci tuto půjčku") { showFlow = true }
        }
        .sheet(isPresented: $showFlow) {
            if let loan = ShopCatalog.product("loan") {
                ProductApplicationFlow(product: loan, prefill: ["amount": "\(Int(amount))", "months": "\(Int(months))"])
            }
        }
    }

    private func monthsText(_ m: Int) -> String {
        let years = m / 12, rest = m % 12
        let y = years == 1 ? "1 rok" : (years < 5 ? "\(years) roky" : "\(years) let")
        return rest == 0 ? "\(m) měsíců (\(y))" : "\(m) měsíců"
    }

    private func sliderBlock<S: View>(title: String, value: String, @ViewBuilder slider: () -> S,
                                      minLabel: () -> String, maxLabel: () -> String) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            HStack {
                Text(title).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Spacer()
                Text(value).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
            }
            slider()
            HStack {
                Text(minLabel()).font(.gSmall).foregroundStyle(Color.gTextSecondary)
                Spacer()
                Text(maxLabel()).font(.gSmall).foregroundStyle(Color.gTextSecondary)
            }
        }
    }
}
