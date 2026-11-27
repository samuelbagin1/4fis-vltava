import SwiftUI

/// PIN karty: "Zjistit PIN" (shown for 10 s after Face ID / PIN) and "Změnit PIN" (two entries, must match).
struct CardsPinSheet: View {
    var cardId: String

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var extras = CardsExtras.shared
    @State private var step: Step = .menu
    @State private var revealLeft = 10
    @State private var newPin = ""
    @State private var entry = ""
    @State private var error: String?

    enum Step: Equatable { case menu, authReveal, reveal, authChange, enterNew, confirmNew, changed }

    var body: some View {
        CardsSheetChrome(title: "PIN karty") {
            Group {
                switch step {
                case .menu: menu
                case .authReveal:
                    CardsAuthStep(subtitle: "Pro zobrazení PINu karty se ověřte", reason: "Zobrazení PINu karty") {
                        withAnimation { step = .reveal }
                    }
                case .reveal: reveal
                case .authChange:
                    CardsAuthStep(subtitle: "Pro změnu PINu karty se ověřte", reason: "Změna PINu karty") {
                        withAnimation { step = .enterNew }
                    }
                case .enterNew:
                    CardsPinPad(title: "Nový PIN karty", subtitle: "Zadejte 4 číslice. Nepoužívejte datum narození ani 1234.",
                                errorText: error, pin: $entry) { pin in enteredNew(pin) }
                case .confirmNew:
                    CardsPinPad(title: "Zopakujte nový PIN", subtitle: "Pro kontrolu zadejte PIN ještě jednou",
                                errorText: error, pin: $entry) { pin in confirmed(pin) }
                case .changed:
                    VStack(spacing: GSpacing.l) {
                        CardsSuccess(title: "PIN je změněný",
                                     text: "Nový PIN platí hned pro platby u obchodníků. V bankomatu ho použijte při příštím výběru.")
                        GPrimaryButton(title: "Hotovo") { dismiss() }
                    }
                }
            }
            .padding(.top, GSpacing.m)
        }
        .presentationDetents([.large])
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            if let card = store.card(cardId) {
                HStack(spacing: GSpacing.m) {
                    CardsCardArt(card: card, status: extras.status(card)).frame(width: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Text(CardsFormat.masked(card)).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                }
            }
            VStack(spacing: 0) {
                Button { error = nil; withAnimation { step = .authReveal } } label: {
                    GListRow(icon: "eye", title: "Zjistit PIN", subtitle: "Zobrazí se na 10 sekund")
                }
                .buttonStyle(.plain)
                Divider().overlay(Color.gDivider)
                Button { error = nil; entry = ""; withAnimation { step = .authChange } } label: {
                    GListRow(icon: "pencil", title: "Změnit PIN", subtitle: "Nastavte si vlastní čtyřmístný PIN")
                }
                .buttonStyle(.plain)
            }
            .gCard()
            Label("PIN nikomu nesdělujte. Banka po vás PIN nikdy nebude chtít, ani po telefonu.", systemImage: "lock.shield")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
        }
    }

    private var reveal: some View {
        let pin = store.card(cardId).map { extras.pin($0) } ?? "----"
        return VStack(spacing: GSpacing.xl) {
            Text("Váš PIN").font(.gTitle).foregroundStyle(Color.gTextPrimary)
            HStack(spacing: GSpacing.m) {
                ForEach(Array(pin.enumerated()), id: \.offset) { _, digit in
                    Text(String(digit))
                        .font(.inter(40, .bold)).foregroundStyle(Color.gTextPrimary)
                        .frame(width: 60, height: 76)
                        .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                        .gCardShadow()
                }
            }
            ZStack {
                Circle().stroke(Color.gInteractiveWeak, lineWidth: 6)
                Circle().trim(from: 0, to: CGFloat(revealLeft) / 10)
                    .stroke(Color.gInteractive, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: revealLeft)
                Text("\(revealLeft)").font(.inter(20, .semibold)).foregroundStyle(Color.gTextPrimary)
                    .contentTransition(.numericText(countsDown: true))
            }
            .frame(width: 64, height: 64)
            Text("PIN se skryje za \(revealLeft) s").font(.gCaption).foregroundStyle(Color.gTextSecondary)
            GSecondaryButton(title: "Skrýt PIN") { withAnimation { step = .menu } }
        }
        .frame(maxWidth: .infinity)
        .task {
            revealLeft = 10
            while revealLeft > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                withAnimation { revealLeft -= 1 }
            }
            withAnimation { step = .menu }
        }
    }

    private func enteredNew(_ pin: String) {
        let weak = ["0000", "1111", "1234", "4321", "2222", "9999", "1212"]
        if weak.contains(pin) {
            error = "Tento PIN je příliš jednoduchý"
            entry = ""
            return
        }
        error = nil
        newPin = pin
        entry = ""
        withAnimation { step = .confirmNew }
    }

    private func confirmed(_ pin: String) {
        if pin == newPin {
            extras.pins[cardId] = pin
            error = nil
            withAnimation { step = .changed }
        } else {
            error = "PINy se neshodují. Zadejte nový PIN znovu."
            entry = ""
            newPin = ""
            withAnimation { step = .enterNew }
        }
    }
}
