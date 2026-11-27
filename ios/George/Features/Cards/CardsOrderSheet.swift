import SwiftUI

/// "Objednat novou kartu": reason, design, delivery, PIN confirm, success with delivery date.
struct CardsOrderSheet: View {
    var cardId: String

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var extras = CardsExtras.shared
    @State private var reason = "Poškozená karta"
    @State private var design = "indigo"
    @State private var delivery = "Na korespondenční adresu"
    @State private var step: Step = .form

    enum Step { case form, auth, done }

    private let reasons = ["Poškozená karta", "Nefunkční čip", "Změna jména", "Nový design"]
    private let designs = ["indigo", "rose", "forest", "lila", "stone", "carrot"]
    private let deliveries = ["Na korespondenční adresu", "Na pobočku Praha, Rytířská", "Na pobočku Praha, Anděl"]

    private var deliveryDate: Date {
        var d = Date()
        var added = 0
        let cal = Calendar.current
        while added < 7 {
            d = cal.date(byAdding: .day, value: 1, to: d) ?? d
            if !cal.isDateInWeekend(d) { added += 1 }
        }
        return d
    }

    var body: some View {
        CardsSheetChrome(title: "Objednat novou kartu") {
            switch step {
            case .form: form
            case .auth:
                CardsAuthStep(subtitle: "Potvrďte objednávku karty", reason: "Objednávka nové karty") { order() }
                    .padding(.top, GSpacing.l)
            case .done:
                CardsSuccess(icon: "shippingbox.fill", tint: .gInteractive, title: "Karta je objednaná",
                             text: "Doručíme ji do \(deliveryDate.gShort). Stávající karta funguje, dokud novou neaktivujete.")
                GPrimaryButton(title: "Hotovo") { dismiss() }
            }
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            if let order = extras.orders[cardId] {
                Label("Novou kartu už jste objednali \(order.date.gShort). Další objednávka tu předchozí nahradí.", systemImage: "info.circle")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            if let card = store.card(cardId) {
                CardsCardArt(card: preview(card))
                    .padding(.horizontal, GSpacing.xl)
                    .animation(.easeInOut, value: design)
            }
            VStack(alignment: .leading, spacing: GSpacing.m) {
                Text("Barva karty").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                HStack(spacing: GSpacing.m) {
                    ForEach(designs, id: \.self) { d in
                        Button { withAnimation { design = d } } label: {
                            Circle().fill(Color.gAccent(d)).frame(width: 36, height: 36)
                                .overlay(Circle().stroke(Color.gInteractive, lineWidth: design == d ? 3 : 0).padding(-4))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(d)
                    }
                }
                .padding(.horizontal, GSpacing.xs)
            }
            .gCard()
            VStack(spacing: 0) {
                picker("Důvod", selection: $reason, options: reasons)
                Divider().overlay(Color.gDivider)
                picker("Doručení", selection: $delivery, options: deliveries)
                Divider().overlay(Color.gDivider)
                GInfoRow(label: "Předpokládané doručení", value: deliveryDate.gShort)
                Divider().overlay(Color.gDivider)
                GInfoRow(label: "Poplatek", value: reason == "Nový design" ? "149 Kč" : "Zdarma")
            }
            .gCard()
            GPrimaryButton(title: "Objednat kartu") { withAnimation { step = .auth } }
        }
    }

    private func picker(_ label: String, selection: Binding<String>, options: [String]) -> some View {
        HStack {
            Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            Spacer()
            Picker(label, selection: selection) {
                ForEach(options, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.menu)
            .tint(Color.gTextPrimary)
        }
    }

    private func preview(_ card: PaymentCard) -> PaymentCard {
        var c = card
        c.accent = design
        c.blocked = false
        return c
    }

    private func order() {
        extras.orders[cardId] = .init(date: Date(), delivery: delivery, design: design, deliveryDate: deliveryDate)
        withAnimation { step = .done }
    }
}
