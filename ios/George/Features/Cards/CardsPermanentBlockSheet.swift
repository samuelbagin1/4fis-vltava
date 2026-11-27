import SwiftUI

/// Trvalé zablokování (ztráta / krádež): reason, warning, optional replacement card, PIN confirm, blocking code.
struct CardsPermanentBlockSheet: View {
    var cardId: String

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var reason: CardsBlockReason?
    @State private var replacement = true
    @State private var understood = false
    @State private var step: Step = .reason
    @State private var code = ""

    enum Step { case reason, auth, done }

    var body: some View {
        CardsSheetChrome(title: "Trvalé zablokování") {
            switch step {
            case .reason: form
            case .auth:
                CardsAuthStep(subtitle: "Potvrďte trvalé zablokování karty", reason: "Trvalé zablokování karty") { block() }
                    .padding(.top, GSpacing.l)
            case .done: done
            }
        }
        .interactiveDismissDisabled(step == .auth)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.gError)
                Text("Trvale zablokovanou kartu už nepůjde odblokovat. Pokud kartu jen nemůžete najít, stačí ji dočasně zablokovat.")
                    .font(.gCaption).foregroundStyle(Color.gTextPrimary)
            }
            .padding(GSpacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.gErrorWeak, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))

            Text("Proč kartu blokujete?").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
            VStack(spacing: 0) {
                ForEach(Array(CardsBlockReason.allCases.enumerated()), id: \.element) { idx, r in
                    Button { withAnimation(.snappy) { reason = r } } label: {
                        HStack(spacing: GSpacing.m) {
                            GIconCircle(icon: r.icon, accent: reason == r ? .gError : .gInteractive)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                                Text(r.subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                            Spacer()
                            Image(systemName: reason == r ? "largecircle.fill.circle" : "circle")
                                .font(.system(size: 22)).foregroundStyle(reason == r ? Color.gInteractive : Color.gBorder)
                        }
                        .padding(.vertical, GSpacing.s)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if idx < CardsBlockReason.allCases.count - 1 { Divider().overlay(Color.gDivider) }
                }
            }
            .gCard()

            VStack(spacing: 0) {
                Toggle(isOn: $replacement) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Objednat náhradní kartu").font(.gBody).foregroundStyle(Color.gTextPrimary)
                        Text("Nová karta s novým číslem přijde poštou do 7 pracovních dnů").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                }
                .tint(Color.gInteractive)
                .padding(.vertical, GSpacing.s)
                Divider().overlay(Color.gDivider)
                Toggle(isOn: $understood) {
                    Text("Rozumím, že kartu už nepůjde odblokovat").font(.gBody).foregroundStyle(Color.gTextPrimary)
                }
                .tint(Color.gError)
                .padding(.vertical, GSpacing.s)
            }
            .gCard()

            if reason == .misuse {
                Label("Při podezření na zneužití nám zavolejte na 800 207 207, pomůžeme vám s reklamací plateb.", systemImage: "phone")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }

            Button { withAnimation { step = .auth } } label: {
                Text("Trvale zablokovat kartu").font(.gButton).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                    .background(reason != nil && understood ? Color.gError : Color.gBorder, in: Capsule())
            }
            .buttonStyle(GPressStyle())
            .disabled(reason == nil || !understood)
        }
    }

    private var done: some View {
        VStack(spacing: GSpacing.l) {
            CardsSuccess(icon: "lock.fill", tint: .gError, title: "Karta je trvale zablokovaná",
                         text: replacement ? "Náhradní kartu vám pošleme poštou do 7 pracovních dnů." : "Kartu už nelze používat.")
            VStack(spacing: GSpacing.xs) {
                Text("Blokační kód").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                HStack(spacing: GSpacing.s) {
                    Text(code).font(.inter(28, .bold)).tracking(2).foregroundStyle(Color.gTextPrimary)
                    Button { UIPasteboard.general.string = code } label: {
                        Image(systemName: "doc.on.doc").foregroundStyle(Color.gInteractive)
                    }
                    .accessibilityLabel("Kopírovat blokační kód")
                }
                Text("Kód potvrzuje, že jste ztrátu nebo krádež nahlásili. Uschovejte si ho, najdete ho i v záložce Info.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .gCard()
            GPrimaryButton(title: "Hotovo") { dismiss() }
        }
    }

    private func block() {
        guard let reason else { return }
        withAnimation(.easeInOut(duration: 0.45)) {
            code = store.cardsBlockPermanently(cardId: cardId, reason: reason, orderReplacement: replacement)
            step = .done
        }
    }
}
