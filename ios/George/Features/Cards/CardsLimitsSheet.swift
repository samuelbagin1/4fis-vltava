import SwiftUI

/// "Limity": daily ATM / POS limit, internet limit and monthly spending limit. Saved after PIN confirmation.
struct CardsLimitsSheet: View {
    var cardId: String

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var extras = CardsExtras.shared
    @State private var daily: Double = 0
    @State private var online: Double = 0
    @State private var monthly: Double = 0
    @State private var loaded = false
    @State private var step: Step = .edit

    enum Step { case edit, confirm, done }

    var body: some View {
        CardsSheetChrome(title: "Limity karty") {
            switch step {
            case .edit: editor
            case .confirm:
                CardsAuthStep(subtitle: "Potvrďte změnu limitů", reason: "Změna limitů karty") { save() }
                    .padding(.top, GSpacing.l)
            case .done:
                CardsSuccess(title: "Limity jsou uložené",
                             text: "Nové limity platí okamžitě. Denní limit pro bankomaty a obchodníky \(CardsFormat.kc(Decimal(daily))), na internetu \(CardsFormat.kc(Decimal(online))).")
                GPrimaryButton(title: "Hotovo") { dismiss() }
            }
        }
        .onAppear(perform: load)
    }

    private var changed: Bool {
        guard let card = store.card(cardId) else { return false }
        return Decimal(daily) != card.dailyLimit || Decimal(online) != card.onlineLimit || Decimal(monthly) != extras.monthlyLimit(card)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            Text("Limity chrání vaše peníze. Nastavte je podle toho, kolik obvykle utratíte.")
                .font(.gCallout).foregroundStyle(Color.gTextSecondary)
            CardsLimitSlider(title: "Bankomaty a obchodníci", subtitle: "Denní limit pro výběry a platby u obchodníka",
                             icon: "banknote", value: $daily, range: 0...100_000, step: 1_000)
            CardsLimitSlider(title: "Platby na internetu", subtitle: "Denní limit pro platby online",
                             icon: "globe", value: $online, range: 0...100_000, step: 1_000)
            CardsLimitSlider(title: "Měsíční limit útraty", subtitle: "Hlídáme ho v záložce Transakce",
                             icon: "calendar", value: $monthly, range: 5_000...200_000, step: 5_000)
            if online > daily {
                Label("Limit na internetu je vyšší než denní limit karty.", systemImage: "exclamationmark.triangle.fill")
                    .font(.gCaption).foregroundStyle(Color(hex: 0xAD5700))
            }
            GPrimaryButton(title: "Uložit", disabled: !changed) { withAnimation { step = .confirm } }
        }
    }

    private func load() {
        guard !loaded, let card = store.card(cardId) else { return }
        loaded = true
        daily = NSDecimalNumber(decimal: card.dailyLimit).doubleValue
        online = NSDecimalNumber(decimal: card.onlineLimit).doubleValue
        monthly = NSDecimalNumber(decimal: extras.monthlyLimit(card)).doubleValue
    }

    private func save() {
        guard var card = store.card(cardId) else { return }
        card.dailyLimit = Decimal(daily)
        card.onlineLimit = Decimal(online)
        store.updateCard(card)
        extras.monthlyLimits[cardId] = Decimal(monthly)
        withAnimation { step = .done }
    }
}

struct CardsLimitSlider: View {
    var title: String
    var subtitle: String
    var icon: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                GIconCircle(icon: icon, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                Spacer()
            }
            Text(CardsFormat.kc(Decimal(value)))
                .font(.inter(24, .semibold)).foregroundStyle(Color.gTextPrimary)
                .contentTransition(.numericText()).animation(.snappy, value: value)
            HStack(spacing: GSpacing.m) {
                stepButton("minus") { value = max(range.lowerBound, value - step) }
                Slider(value: $value, in: range, step: step)
                stepButton("plus") { value = min(range.upperBound, value + step) }
            }
            HStack {
                Text(CardsFormat.kc(Decimal(range.lowerBound)))
                Spacer()
                Text(CardsFormat.kc(Decimal(range.upperBound)))
            }
            .font(.gSmall).foregroundStyle(Color.gTextSecondary)
        }
        .gCard()
        .sensoryFeedback(.selection, trigger: value)
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundStyle(Color.gInteractive)
                .frame(width: 32, height: 32).background(Color.gInteractiveWeak, in: Circle())
        }
        .buttonStyle(GPressStyle())
    }
}
