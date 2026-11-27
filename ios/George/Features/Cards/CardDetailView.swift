import SwiftUI

/// Card detail: indigo header with the card, segmented Transakce / Funkce / Info, round actions Limity / Zablokovat / PIN.
struct CardDetailView: View {
    var cardId: String

    @Environment(BankStore.self) private var store
    @State private var extras = CardsExtras.shared
    @State private var tab: CardsTab = .transakce
    @State private var sheet: CardsSheet?
    @State private var confirmBlock = false
    @State private var toast: String?
    @Namespace private var pill

    var body: some View {
        if let card = store.card(cardId) {
            content(card)
        } else {
            VStack(spacing: GSpacing.m) {
                Image(systemName: "creditcard.trianglebadge.exclamationmark").font(.system(size: 40)).foregroundStyle(Color.gTextSecondary)
                Text("Karta už neexistuje").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                Text("Platnost jednorázové karty vypršela nebo byla zrušena.").font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.gBackground)
        }
    }

    private func content(_ card: PaymentCard) -> some View {
        let status = extras.status(card)
        return GScreen(headerColor: .gIndigo) {
            header(card, status: status)
        } content: {
            actions(card, status: status)
            switch tab {
            case .transakce: CardsTransactionsTab(card: card)
            case .funkce: CardsFunctionsTab(card: card, sheet: $sheet, toast: $toast)
            case .info: CardsInfoTab(card: card)
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(card.blocked ? "Odblokovat kartu?" : "Dočasně zablokovat kartu?",
                            isPresented: $confirmBlock, titleVisibility: .visible) {
            if card.blocked {
                Button("Odblokovat") { setBlocked(false, card) }
            } else {
                Button("Zablokovat", role: .destructive) { setBlocked(true, card) }
            }
            Button("Zrušit", role: .cancel) {}
        } message: {
            Text(card.blocked
                 ? "Karta bude znovu fungovat pro všechny platby a výběry."
                 : "Dokud kartu neodblokujete, nebude fungovat pro platby ani výběry. Odblokovat ji můžete kdykoliv.")
        }
        .sheet(item: $sheet) { s in
            switch s {
            case .limits: CardsLimitsSheet(cardId: card.id)
            case .pin: CardsPinSheet(cardId: card.id)
            case .wallet: CardsWalletSheet(cardId: card.id)
            case .qr: CardsQRWithdrawalSheet(cardId: card.id)
            case .details: CardsDetailsSheet(cardId: card.id)
            case .permanentBlock: CardsPermanentBlockSheet(cardId: card.id)
            case .order: CardsOrderSheet(cardId: card.id)
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                Text(toast).font(.gCaptionMedium).foregroundStyle(.white)
                    .padding(.horizontal, GSpacing.l).padding(.vertical, GSpacing.m)
                    .background(Color.gNavy, in: Capsule())
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
                    .padding(.top, GSpacing.s)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task {
                        try? await Task.sleep(nanoseconds: 2_200_000_000)
                        withAnimation { self.toast = nil }
                    }
            }
        }
        .animation(.spring(response: 0.4), value: toast)
    }

    // MARK: Header

    private func header(_ card: PaymentCard, status: CardsStatus) -> some View {
        VStack(spacing: GSpacing.l) {
            CardsCardArt(card: card, status: status, oneTime: extras.isOneTime(card))
                .padding(.horizontal, GSpacing.xxl + GSpacing.s)
                .animation(.easeInOut(duration: 0.45), value: status)
            VStack(spacing: 2) {
                Text(card.name).font(.gHeadline).foregroundStyle(.white)
                Text("\(CardsFormat.masked(card)) · \(store.account(card.accountId)?.name ?? "")")
                    .font(.gCaption).foregroundStyle(.white.opacity(0.75))
                if let exp = extras.oneTimeExpiry[card.id] {
                    CardsExpiryLine(expiry: exp).colorScheme(.dark).padding(.top, 4)
                }
            }
            segmented
                .padding(.horizontal, GSpacing.l)
        }
        .padding(.top, GSpacing.s)
        .padding(.bottom, GSpacing.xl + GSpacing.xl)
    }

    private var segmented: some View {
        HStack(spacing: 0) {
            ForEach(CardsTab.allCases) { t in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { tab = t }
                } label: {
                    Text(t.title)
                        .font(.gCaptionMedium)
                        .foregroundStyle(tab == t ? Color.gIndigo : .white)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background {
                            if tab == t {
                                Capsule().fill(.white).matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == t ? .isSelected : [])
            }
        }
        .padding(3)
        .background(.white.opacity(0.16), in: Capsule())
        .sensoryFeedback(.selection, trigger: tab)
    }

    // MARK: Round actions

    private func actions(_ card: PaymentCard, status: CardsStatus) -> some View {
        HStack {
            Spacer()
            GRoundAction(title: "Limity", icon: "speedometer") { sheet = .limits }
                .disabled(status == .permanent)
                .opacity(status == .permanent ? 0.4 : 1)
            Spacer()
            GRoundAction(title: card.blocked ? "Odblokovat" : "Zablokovat",
                         icon: card.blocked ? "lock.open.fill" : "lock.fill",
                         tint: card.blocked ? .gSuccess : .gInteractive) { confirmBlock = true }
                .disabled(status == .permanent)
                .opacity(status == .permanent ? 0.4 : 1)
            Spacer()
            GRoundAction(title: "PIN", icon: "ellipsis.rectangle") { sheet = .pin }
                .disabled(card.kind == .virtual || status == .permanent)
                .opacity(card.kind == .virtual || status == .permanent ? 0.4 : 1)
            Spacer()
        }
        .gCard(padding: GSpacing.l)
    }

    private func setBlocked(_ blocked: Bool, _ card: PaymentCard) {
        withAnimation(.easeInOut(duration: 0.45)) { store.setBlocked(blocked, cardId: card.id) }
        toast = blocked ? "Karta je dočasně zablokovaná" : "Karta je odblokovaná"
    }
}

enum CardsTab: String, CaseIterable, Identifiable {
    case transakce, funkce, info
    var id: String { rawValue }
    var title: String {
        switch self {
        case .transakce: return "Transakce"
        case .funkce: return "Funkce"
        case .info: return "Info"
        }
    }
}

enum CardsSheet: String, Identifiable {
    case limits, pin, wallet, qr, details, permanentBlock, order
    var id: String { rawValue }
}

// MARK: Transakce

struct CardsTransactionsTab: View {
    var card: PaymentCard
    @Environment(BankStore.self) private var store
    @State private var extras = CardsExtras.shared

    var body: some View {
        let spent = store.cardsMonthSpending(cardId: card.id)
        let limit = extras.monthlyLimit(card)
        let ratio = limit > 0 ? min(1, NSDecimalNumber(decimal: spent / limit).doubleValue) : 0
        let txs = store.cardsTransactions(cardId: card.id)
        let groups = Dictionary(grouping: txs) { Calendar.current.startOfDay(for: $0.date) }
            .sorted { $0.key > $1.key }

        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("Utraceno za \(Date().gMonthName)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Spacer()
                Text("z \(CardsFormat.kc(limit))").font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            GAmountText(value: spent, size: 26)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.gInteractiveWeak)
                    Capsule().fill(ratio >= 0.9 ? Color.gError : (ratio >= 0.7 ? Color.gWarning : Color.gInteractive))
                        .frame(width: max(8, geo.size.width * ratio))
                }
            }
            .frame(height: 8)
            .animation(.spring(response: 0.6), value: ratio)
            Text(ratio >= 1 ? "Měsíční limit je vyčerpaný" : "Zbývá \(CardsFormat.kc(max(0, limit - spent))) do měsíčního limitu")
                .font(.gSmall).foregroundStyle(ratio >= 0.9 ? Color.gError : Color.gTextSecondary)
        }
        .gCard()

        if txs.isEmpty {
            VStack(spacing: GSpacing.s) {
                Image(systemName: "list.bullet.rectangle").font(.system(size: 30)).foregroundStyle(Color.gBorder)
                Text("Zatím tu nejsou žádné transakce").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text("Platby touto kartou se tu objeví hned po zaplacení.").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .gCard(padding: GSpacing.xl)
        } else {
            ForEach(groups, id: \.key) { day, items in
                VStack(alignment: .leading, spacing: GSpacing.s) {
                    GSectionHeader(title: day.gDayTitle)
                    VStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, t in
                            NavigationLink(value: Route.transaction(t.id)) {
                                GTransactionRow(transaction: t, subtitle: "\(t.category.title) · \(t.date.gTime)")
                            }
                            .buttonStyle(.plain)
                            if idx < items.count - 1 { Divider().overlay(Color.gDivider).padding(.leading, 52) }
                        }
                    }
                    .gCard(padding: GSpacing.m)
                }
            }
        }
    }
}

// MARK: Info

struct CardsInfoTab: View {
    var card: PaymentCard
    @Environment(BankStore.self) private var store
    @State private var extras = CardsExtras.shared

    var body: some View {
        let account = store.account(card.accountId)
        VStack(spacing: 0) {
            GInfoRow(label: "Typ karty", value: CardsFormat.typeTitle(card, extras: extras))
            divider
            GInfoRow(label: "Produkt", value: card.name)
            divider
            GInfoRow(label: "Stav", value: extras.status(card).title)
            divider
            GInfoRow(label: "Účet", value: [account?.name, account?.number].compactMap { $0 }.joined(separator: "\n"))
            divider
            GInfoRow(label: "Držitel karty", value: card.holder)
            divider
            GInfoRow(label: "Číslo karty", value: CardsFormat.masked(card))
            divider
            GInfoRow(label: "Platnost do", value: card.expiry)
            divider
            GInfoRow(label: "Datum vydání", value: extras.isOneTime(card) ? Date().gShort : CardsFormat.issued(card))
            divider
            GInfoRow(label: "Karetní asociace", value: CardsFormat.network(card) == "VISA" ? "Visa" : "Mastercard")
        }
        .gCard()

        GSectionHeader(title: "Pojištění")
        VStack(spacing: 0) {
            GInfoRow(label: "Pojištění zneužití karty", value: card.kind == .virtual ? "Nesjednáno" : "Aktivní")
            divider
            GInfoRow(label: "Cestovní pojištění", value: card.kind == .credit ? "Aktivní, Evropa" : "Nesjednáno")
            divider
            GInfoRow(label: "Pojištění nákupů", value: card.kind == .credit ? "Aktivní" : "Nesjednáno")
        }
        .gCard()

        if let block = extras.permanentBlocks[card.id] {
            GSectionHeader(title: "Trvalé zablokování")
            VStack(spacing: 0) {
                GInfoRow(label: "Důvod", value: block.reason.title)
                divider
                GInfoRow(label: "Blokační kód", value: block.code, copyable: true)
                divider
                GInfoRow(label: "Zablokováno", value: "\(block.date.gShort) \(block.date.gTime)")
            }
            .gCard()
        }
    }

    private var divider: some View { Divider().overlay(Color.gDivider) }
}
