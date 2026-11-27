import SwiftUI

/// Mock "add to Apple Wallet" flow (no PassKit): card preview, terms, activation progress, done.
struct CardsWalletSheet: View {
    var cardId: String

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var step: Step = .intro
    @State private var progress: CGFloat = 0

    enum Step { case intro, terms, activating, done }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: GSpacing.xl) {
                HStack {
                    Button("Zrušit") { dismiss() }.foregroundStyle(.white).opacity(step == .activating ? 0 : 1)
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "wallet.pass.fill")
                        Text("Wallet").font(.inter(17, .semibold))
                    }
                    .foregroundStyle(.white)
                    Spacer()
                    Button("Zrušit") {}.hidden()
                }
                .padding(.top, GSpacing.l)

                if let card = store.card(cardId) {
                    CardsCardArt(card: card)
                        .padding(.horizontal, GSpacing.xl)
                        .rotation3DEffect(.degrees(step == .activating ? 8 : 0), axis: (x: 1, y: 0, z: 0))
                        .scaleEffect(step == .done ? 0.92 : 1)
                        .animation(.spring(response: 0.6), value: step)
                }

                switch step {
                case .intro: intro
                case .terms: terms
                case .activating: activating
                case .done: done
                }
                Spacer()
            }
            .padding(.horizontal, GSpacing.l)
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.large])
        .interactiveDismissDisabled(step == .activating)
    }

    private var intro: some View {
        VStack(spacing: GSpacing.l) {
            Text("Přidat kartu do Apple Wallet").font(.inter(24, .bold)).foregroundStyle(.white).multilineTextAlignment(.center)
            Text("S Apple Pay zaplatíte iPhonem nebo Apple Watch všude, kde přijímají bezkontaktní platby, i v aplikacích a na webu.")
                .font(.gCallout).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
            walletButton("Pokračovat") { withAnimation { step = .terms } }
        }
    }

    private var terms: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            Text("Podmínky vydavatele karty").font(.inter(20, .bold)).foregroundStyle(.white)
            ScrollView {
                Text("Přidáním karty do Apple Wallet souhlasíte s podmínkami používání tokenizované platební karty. Token karty je uložený v zabezpečeném čipu zařízení. Při platbě se nesdílí číslo vaší karty. Limity a nastavení karty platí i pro platby Apple Pay. Kartu můžete z Apple Wallet kdykoliv odebrat.")
                    .font(.gCaption).foregroundStyle(.white.opacity(0.7))
            }
            .frame(maxHeight: 140)
            HStack(spacing: GSpacing.m) {
                Button("Nesouhlasím") { dismiss() }
                    .font(.gButton).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                    .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                walletButton("Souhlasím") { activate() }
            }
        }
    }

    private var activating: some View {
        VStack(spacing: GSpacing.l) {
            Text("Aktivace karty…").font(.inter(20, .semibold)).foregroundStyle(.white)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.15))
                    Capsule().fill(.white).frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 6)
            Text("Ověřujeme kartu u vydavatele").font(.gCaption).foregroundStyle(.white.opacity(0.6))
        }
    }

    private var done: some View {
        VStack(spacing: GSpacing.l) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(Color(hex: 0x34C759))
                .transition(.scale)
            Text("Karta je připravená k použití").font(.inter(22, .bold)).foregroundStyle(.white).multilineTextAlignment(.center)
            Text("Pro platbu dvakrát stiskněte boční tlačítko a přiložte iPhone k terminálu.")
                .font(.gCallout).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
            walletButton("Hotovo") { dismiss() }
        }
        .sensoryFeedback(.success, trigger: step)
    }

    private func walletButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.gButton).foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                .background(.white, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
        }
        .buttonStyle(GPressStyle())
    }

    private func activate() {
        withAnimation { step = .activating }
        withAnimation(.easeInOut(duration: 2.2)) { progress = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if var card = store.card(cardId) {
                card.applePay = true
                store.updateCard(card)
            }
            withAnimation(.spring) { step = .done }
        }
    }
}
