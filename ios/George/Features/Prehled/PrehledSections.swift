import SwiftUI

// MARK: Tipy od George

struct PrehledTipsSection: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    var prefs: PrehledPreferences

    var body: some View {
        let tips = store.tips.filter { !prefs.dismissedTips.contains($0.id) }
        if !tips.isEmpty {
            VStack(alignment: .leading, spacing: GSpacing.m) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Tipy od George").font(.gSection).foregroundStyle(Color.gTextPrimary)
                    Spacer()
                    Button("Finanční zdraví") { router.tab = .fit }
                        .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                }
                .padding(.horizontal, GSpacing.xs)

                ScrollView(.horizontal) {
                    HStack(spacing: GSpacing.m) {
                        ForEach(tips) { tip in
                            card(tip)
                                .containerRelativeFrame(.horizontal) { length, _ in tips.count > 1 ? length - 64 : length - 32 }
                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        }
                    }
                    .padding(.horizontal, GSpacing.l)
                    .padding(.vertical, GSpacing.xs)
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
                .padding(.horizontal, -GSpacing.l)
            }
        }
    }

    private func card(_ tip: Tip) -> some View {
        let (icon, color): (String, Color) = switch tip.status {
        case .ok: ("checkmark.circle.fill", .gSuccess)
        case .warning: ("exclamationmark.triangle.fill", .gWarning)
        case .alert: ("exclamationmark.circle.fill", .gError)
        }
        return VStack(alignment: .leading, spacing: GSpacing.s) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 36, height: 36)
                    .background(color.opacity(0.12), in: Circle())
                Text(tip.title)
                    .font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 7)
                Button {
                    withAnimation(.snappy) { _ = prefs.dismissedTips.insert(tip.id) }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.gTextSecondary)
                        .frame(width: 28, height: 28)
                        .background(Color.gBackground, in: Circle())
                }
                .accessibilityLabel("Skrýt tip")
            }
            Text(tip.text)
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                .lineLimit(3, reservesSpace: true)
            Button { router.tab = .fit } label: {
                HStack(spacing: 4) {
                    Text("Zjistit více")
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                }
                .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
            }
            .padding(.top, GSpacing.xxs)
        }
        .gCard()
    }
}

// MARK: Moneyback

struct PrehledMoneybackCard: View {
    @Environment(Router.self) private var router

    var body: some View {
        Button { router.tab = .extra } label: {
            HStack(alignment: .center, spacing: GSpacing.l) {
                VStack(alignment: .leading, spacing: GSpacing.s) {
                    Text("MONEYBACK")
                        .font(.inter(11, .bold)).kerning(0.8)
                        .foregroundStyle(Color.gCarrot)
                    Text("Získejte zpět až 10 %")
                        .font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text("Plaťte kartou u partnerů a část peněz se vám vrátí na účet.")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text("Zobrazit nabídky")
                        Image(systemName: "arrow.right").font(.system(size: 12, weight: .semibold))
                    }
                    .font(.gCaptionMedium)
                    .foregroundStyle(Color.gInteractive)
                    .padding(.horizontal, GSpacing.l)
                    .frame(height: GSize.button)
                    .background(Color.gInteractiveWeak, in: Capsule())
                    .padding(.top, GSpacing.xs)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                ZStack {
                    Circle().fill(Color.gCarrot.opacity(0.12)).frame(width: 76, height: 76)
                    Image(systemName: "gift.fill").font(.system(size: 32, weight: .semibold)).foregroundStyle(Color.gCarrot)
                    Text("%")
                        .font(.inter(13, .bold)).foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Color.gRose, in: Circle())
                        .offset(x: 28, y: -26)
                }
            }
            .gCard()
        }
        .buttonStyle(GPressStyle())
    }
}

// MARK: Poslední pohyby

struct PrehledRecentSection: View {
    @Environment(BankStore.self) private var store
    @State private var prefs = PrehledPreferences.shared

    var body: some View {
        let recent = store.prehledRecent(5)
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("Poslední pohyby").font(.gSection).foregroundStyle(Color.gTextPrimary)
                Spacer()
                NavigationLink(value: Route.account(store.mainAccount.id)) {
                    Text("Zobrazit vše").font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                }
            }
            .padding(.horizontal, GSpacing.xs)

            VStack(spacing: 0) {
                ForEach(Array(recent.enumerated()), id: \.element.id) { i, t in
                    NavigationLink(value: Route.transaction(t.id)) {
                        GTransactionRow(transaction: t, subtitle: subtitle(t))
                    }
                    .buttonStyle(.plain)
                    if i < recent.count - 1 { Divider().overlay(Color.gDivider).padding(.leading, 52) }
                }
            }
            .gCard(padding: GSpacing.l)
        }
    }

    private func subtitle(_ t: Transaction) -> String {
        let account = store.account(t.accountId).map { prefs.displayName($0) }
        let day = t.date.gDayTitle
        let receipt = t.receipt.map { " · účtenka, \(AccountHistoryList.itemCount($0.items.count))" } ?? ""
        if t.accountId != store.mainAccount.id, let account { return "\(day) · \(account)\(receipt)" }
        return "\(day) · \(t.category.title)\(receipt)"
    }
}

// MARK: Platba u terminálu (demo of the receipt feature)

/// Card on Přehled that starts the terminal demo.
struct PrehledTerminalCard: View {
    var onPay: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                GIconCircle(icon: "wave.3.right", accent: .gInteractive, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: GSpacing.s) {
                        Text("Účtenky z terminálu").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        GStatusBadge(text: "Nové", kind: .info)
                    }
                    Text("Zaplaťte kartou a v George uvidíte každou položku z účtenky.")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            GPillButton(title: "Zaplatit u terminálu", icon: "wave.3.right", action: onPay)
        }
        .gCard()
    }
}

/// Sheet that plays a contactless payment: ready, paying, paid. The paid step offers "Zobrazit účtenku".
struct PrehledTerminalSheet: View {
    /// Called with the new transaction id after the sheet is dismissed via "Zobrazit účtenku".
    var onShowReceipt: (String) -> Void

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum Stage: Equatable { case ready, paying, paid(String) }
    @State private var stage: Stage = .ready
    @State private var pulse = false
    @State private var showConsent = false
    @State private var exitCodeTransactionId: String?
    @AppStorage(ReceiptSettings.enabledKey) private var receiptsEnabled = true

    var body: some View {
        let basket = store.prehledNextTerminalBasket
        VStack(spacing: GSpacing.xl) {
            Capsule().fill(Color.gDivider).frame(width: 36, height: 5).padding(.top, GSpacing.s)

            switch stage {
            case .ready:
                ready(basket)
            case .paying:
                paying
            case .paid(let id):
                if let tx = store.transaction(id) { paid(tx) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.bottom, GSpacing.l)
        .frame(maxWidth: .infinity)
        .background(Color.gBackground)
        .presentationDetents([.height(560)])
        .presentationDragIndicator(.hidden)
        .sensoryFeedback(.success, trigger: stage) { _, new in if case .paid = new { return true } else { return false } }
        .interactiveDismissDisabled(stage == .paying)
        .sheet(isPresented: $showConsent) { ReceiptConsentSheet() }
        .sheet(isPresented: Binding(get: { exitCodeTransactionId != nil }, set: { if !$0 { exitCodeTransactionId = nil } })) {
            if let id = exitCodeTransactionId, let tx = store.transaction(id), let receipt = tx.receipt {
                ReceiptBarcodeSheet(receipt: receipt, transaction: tx)
            }
        }
    }

    private var receiptsOffButton: some View {
        Button { showConsent = true } label: {
            Label("Účtenky z terminálu jsou vypnuté · Zapnout", systemImage: "doc.text.magnifyingglass")
                .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
        }
        .buttonStyle(.plain)
    }

    private func ready(_ basket: PrehledTerminalBasket) -> some View {
        VStack(spacing: GSpacing.l) {
            VStack(spacing: GSpacing.xs) {
                Text(basket.store).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                Text("K úhradě").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                GAmountText(value: basket.total, size: 30)
            }
            .frame(maxWidth: .infinity)
            .gCard()

            Image(systemName: "wave.3.right")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.gInteractive)
                .frame(width: 84, height: 84)
                .background(Color.gInteractiveWeak, in: Circle())
                .scaleEffect(pulse ? 1.08 : 0.96)
                .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulse)
                .onAppear { pulse = true }

            Text(cardLine).font(.gCaption).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)

            if !receiptsEnabled { receiptsOffButton }

            GPrimaryButton(title: "Přiložit kartu k terminálu", icon: "wave.3.right") { pay() }
        }
    }

    private var paying: some View {
        VStack(spacing: GSpacing.l) {
            ProgressView().controlSize(.large).tint(Color.gInteractive).padding(.top, GSpacing.xxl)
            Text("Probíhá platba…").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
            Text(receiptsEnabled ? "Terminál posílá účtenku do George" : "Komunikace s terminálem")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func paid(_ tx: Transaction) -> some View {
        VStack(spacing: GSpacing.l) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56)).foregroundStyle(Color.gSuccess)
                .padding(.top, GSpacing.l)
            VStack(spacing: GSpacing.xs) {
                Text("Zaplaceno").font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text(tx.title).font(.gBody).foregroundStyle(Color.gTextSecondary)
                GAmountText(value: tx.amount, size: 26)
            }
            if let receipt = tx.receipt, receiptsEnabled {
                Label("Účtenka přijata · \(AccountHistoryList.itemCount(receipt.items.count))", systemImage: "doc.text.fill")
                    .font(.gCaptionMedium).foregroundStyle(Color.gSuccess)
                    .padding(.horizontal, GSpacing.m).padding(.vertical, GSpacing.s)
                    .background(Color.gSuccessWeak, in: Capsule())
            } else if !receiptsEnabled {
                receiptsOffButton
            }
            if tx.receipt != nil, receiptsEnabled {
                GPillButton(title: "Kód pro odchod", icon: "barcode.viewfinder") { exitCodeTransactionId = tx.id }
            }
            GPrimaryButton(title: receiptsEnabled ? "Zobrazit účtenku" : "Zobrazit platbu", icon: "doc.text") {
                dismiss()
                onShowReceipt(tx.id)
            }
            Button("Hotovo") { dismiss() }
                .font(.gButton).foregroundStyle(Color.gInteractive)
        }
        .frame(maxWidth: .infinity)
    }

    private var cardLine: String {
        guard let card = store.prehledTerminalCard else { return "Přiložte kartu nebo telefon k terminálu" }
        return "Platíte kartou \(card.name) •••• \(card.last4)"
    }

    private func pay() {
        withAnimation(.snappy) { stage = .paying }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            let tx = store.prehledTerminalPayment()
            withAnimation(.snappy) { stage = .paid(tx.id) }
        }
    }
}
