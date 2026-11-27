import SwiftUI

/// "Funkce": persistent toggles, Apple Pay, QR výběr, card details, permanent block, new card.
struct CardsFunctionsTab: View {
    var card: PaymentCard
    @Binding var sheet: CardsSheet?
    @Binding var toast: String?

    @Environment(BankStore.self) private var store
    @State private var extras = CardsExtras.shared

    private var status: CardsStatus { extras.status(card) }
    private var oneTime: Bool { extras.isOneTime(card) }
    private var physical: Bool { card.kind != .virtual }

    var body: some View {
        if status == .permanent {
            Label("Karta je trvale zablokovaná. Funkce už nelze měnit.", systemImage: "lock.fill")
                .font(.gCaptionMedium).foregroundStyle(Color.gError)
                .frame(maxWidth: .infinity, alignment: .leading)
                .gCard()
        }

        GSectionHeader(title: "Nastavení plateb")
        VStack(spacing: 0) {
            toggle("Bezkontaktní platby", icon: "wave.3.right", subtitle: physical ? "Platby přiložením karty nebo mobilu" : "Platby mobilem",
                   value: card.contactless) { c, v in c.contactless = v }
            divider
            toggle("Platby na internetu", icon: "globe", subtitle: "E-shopy a předplatné",
                   value: card.onlinePayments) { c, v in c.onlinePayments = v }
            divider
            toggle("Platby v zahraničí", icon: "airplane", subtitle: "Platby a výběry mimo Českou republiku",
                   value: card.abroad) { c, v in c.abroad = v }
            if physical {
                divider
                Toggle(isOn: Binding(get: { extras.atm(card) }, set: { v in
                    extras.atmEnabled[card.id] = v
                    toast = v ? "Výběry z bankomatu zapnuty" : "Výběry z bankomatu vypnuty"
                })) {
                    label("Výběry z bankomatu", icon: "banknote", subtitle: "Výběry hotovosti kartou")
                }
                .tint(Color.gInteractive)
                .padding(.vertical, GSpacing.s)
            }
        }
        .gCard(padding: GSpacing.l)
        .disabled(status == .permanent)

        GSectionHeader(title: "Mobilní platby")
        applePay.gCard()

        GSectionHeader(title: "Další funkce")
        VStack(spacing: 0) {
            if physical {
                row(.qr, icon: "qrcode", title: "QR výběr z bankomatu", subtitle: "Výběr hotovosti bez karty")
                divider
            }
            row(.details, icon: "creditcard.viewfinder", title: "Zobrazit údaje karty", subtitle: "Číslo karty, platnost a CVV")
            if !oneTime {
                divider
                row(.permanentBlock, icon: "exclamationmark.octagon", title: "Trvalé zablokování (ztráta / krádež)",
                    subtitle: "Kartu zablokujete natrvalo", tint: .gError)
                divider
                row(.order, icon: "shippingbox", title: "Objednat novou kartu",
                    subtitle: extras.orders[card.id].map { "Objednáno, doručení do \($0.deliveryDate.gShort)" } ?? "Náhradní karta nebo nový design")
            } else {
                divider
                Button {
                    store.cardsRemove(cardId: card.id)
                } label: {
                    GListRow(icon: "trash", title: "Zrušit jednorázovou kartu", subtitle: "Karta se okamžitě zruší", showsChevron: false, tint: .gError)
                }
                .buttonStyle(.plain)
            }
        }
        .gCard(padding: GSpacing.l)
    }

    private var divider: some View { Divider().overlay(Color.gDivider) }

    private func label(_ title: String, icon: String, subtitle: String) -> some View {
        HStack(spacing: GSpacing.m) {
            Image(systemName: icon).font(.system(size: 18, weight: .medium)).foregroundStyle(Color.gInteractive).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.gBody).foregroundStyle(Color.gTextPrimary)
                Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
        }
    }

    private func toggle(_ title: String, icon: String, subtitle: String, value: Bool,
                        apply: @escaping (inout PaymentCard, Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { value }, set: { v in
            guard var c = store.card(card.id) else { return }
            apply(&c, v)
            withAnimation { store.updateCard(c) }
            toast = "\(title): \(v ? "zapnuto" : "vypnuto")"
        })) {
            label(title, icon: icon, subtitle: subtitle)
        }
        .tint(Color.gInteractive)
        .padding(.vertical, GSpacing.s)
    }

    private func row(_ target: CardsSheet, icon: String, title: String, subtitle: String, tint: Color = .gInteractive) -> some View {
        Button { sheet = target } label: {
            GListRow(icon: icon, title: title, subtitle: subtitle, tint: tint)
        }
        .buttonStyle(.plain)
        .disabled(status == .permanent && target != .details && target != .order)
        .opacity(status == .permanent && target != .details && target != .order ? 0.45 : 1)
    }

    private var applePay: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: GSpacing.m) {
                Image(systemName: "wallet.pass").font(.system(size: 20, weight: .medium)).foregroundStyle(Color.gTextPrimary).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Apple Pay").font(.gBody).foregroundStyle(Color.gTextPrimary)
                    Text(card.applePay ? "Karta je v Apple Wallet" : (oneTime ? "Jednorázovou kartu nelze přidat" : "Plaťte iPhonem a hodinkami"))
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                Spacer()
                if card.applePay {
                    GStatusBadge(text: "Přidáno", kind: .ok)
                }
            }
            if !card.applePay && !oneTime && status == .active {
                Button { sheet = .wallet } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                        Text("Přidat do Apple Wallet")
                    }
                    .font(.gButton).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                    .background(.black, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                }
                .buttonStyle(GPressStyle())
                .padding(.top, GSpacing.m)
            }
        }
    }
}
