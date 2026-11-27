import SwiftUI

/// "Karty": pager of card visuals with page dots, list of all cards, new virtual card.
struct CardsListView: View {
    @Environment(BankStore.self) private var store
    @State private var extras = CardsExtras.shared
    @State private var page: String?
    @State private var showNewCard = false
    @State private var revealId: String?

    private var cards: [PaymentCard] { store.cards }

    var body: some View {
        GScreen(headerColor: .gBrand) {
            VStack(alignment: .leading, spacing: GSpacing.l) {
                Text("Karty").font(.gLargeTitle).foregroundStyle(.white)
                    .padding(.horizontal, GSpacing.l)
                pager
                dots.frame(maxWidth: .infinity)
            }
            .padding(.top, GSpacing.s)
            .padding(.bottom, GSpacing.xxl + GSpacing.s)
        } content: {
            if let current = cards.first(where: { $0.id == page }) ?? cards.first {
                quickActions(current)
            }
            GSectionHeader(title: "Vaše karty")
            VStack(spacing: 0) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { idx, card in
                    NavigationLink(value: Route.card(card.id)) { row(card) }
                        .buttonStyle(.plain)
                    if idx < cards.count - 1 { Divider().overlay(Color.gDivider).padding(.leading, 76) }
                }
            }
            .gCard(padding: GSpacing.l)
            .animation(.spring(response: 0.4), value: cards.count)

            Button { showNewCard = true } label: {
                HStack(spacing: GSpacing.m) {
                    Image(systemName: "plus").font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.gInteractive)
                        .frame(width: GSize.avatar, height: GSize.avatar)
                        .background(Color.gInteractiveWeak, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Nová virtuální karta").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Text("Trvalá nebo jednorázová, ihned k použití").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                }
                .gCard()
            }
            .buttonStyle(GPressStyle())

            Text("Karty vždy pod kontrolou. Kartu můžete kdykoliv dočasně zablokovat, změnit limity nebo si zobrazit PIN.")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                .padding(.horizontal, GSpacing.xs)
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showNewCard) {
            CardsNewVirtualSheet { card in
                withAnimation(.spring(response: 0.5)) { page = card.id }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { revealId = card.id }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { revealId = nil }
            }
        }
        .onAppear {
            store.cardsPurgeExpired()
            if page == nil || !cards.contains(where: { $0.id == page }) { page = cards.first?.id }
        }
    }

    // MARK: Pager

    private var pager: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: GSpacing.m) {
                ForEach(cards) { card in
                    NavigationLink(value: Route.card(card.id)) {
                        CardsCardArt(card: card, status: extras.status(card), oneTime: extras.isOneTime(card))
                            .modifier(CardsReveal(active: revealId == card.id))
                    }
                    .buttonStyle(GPressStyle())
                    .containerRelativeFrame(.horizontal) { w, _ in w - 2 * (GSpacing.l + GSpacing.l) }
                    .id(card.id)
                    .scrollTransition(.interactive, axis: .horizontal) { view, phase in
                        view.scaleEffect(phase.isIdentity ? 1 : 0.92).opacity(phase.isIdentity ? 1 : 0.7)
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, GSpacing.m)
        }
        .contentMargins(.horizontal, GSpacing.l + GSpacing.l, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $page)
        .scrollIndicators(.hidden)
    }

    private var dots: some View {
        HStack(spacing: 6) {
            ForEach(cards) { card in
                Capsule()
                    .fill(card.id == (page ?? cards.first?.id) ? Color.white : Color.white.opacity(0.4))
                    .frame(width: card.id == (page ?? cards.first?.id) ? 18 : 7, height: 7)
                    .onTapGesture { withAnimation { page = card.id } }
            }
        }
        .animation(.spring(response: 0.3), value: page)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Karta \((cards.firstIndex { $0.id == page } ?? 0) + 1) z \(cards.count)")
    }

    // MARK: Quick actions for the selected card

    private func quickActions(_ card: PaymentCard) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.name).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text(store.account(card.accountId)?.name ?? "").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                Spacer()
                statusBadge(card)
            }
            if let exp = extras.oneTimeExpiry[card.id] {
                CardsExpiryLine(expiry: exp)
            }
            NavigationLink(value: Route.card(card.id)) {
                Text("Spravovat kartu")
                    .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                    .padding(.horizontal, GSpacing.l).frame(height: GSize.button)
                    .background(Color.gInteractiveWeak, in: Capsule())
            }
            .buttonStyle(GPressStyle())
        }
        .gCard()
    }

    @ViewBuilder
    private func statusBadge(_ card: PaymentCard) -> some View {
        switch extras.status(card) {
        case .active: GStatusBadge(text: "Aktivní", kind: .ok)
        case .temporary: GStatusBadge(text: "Dočasně zablokována", kind: .warning)
        case .permanent: GStatusBadge(text: "Trvale zablokována", kind: .alert)
        }
    }

    private func row(_ card: PaymentCard) -> some View {
        HStack(spacing: GSpacing.m) {
            CardsCardArt(card: card, status: extras.status(card), oneTime: extras.isOneTime(card))
                .frame(width: 60)
                .shadow(radius: 0)
            VStack(alignment: .leading, spacing: 2) {
                Text(card.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                Text("\(CardsFormat.masked(card)) · \(extras.status(card) == .active ? CardsFormat.typeTitle(card, extras: extras) : extras.status(card).title)")
                    .font(.gCaption)
                    .foregroundStyle(extras.status(card) == .active ? Color.gTextSecondary : Color.gError)
                    .lineLimit(1)
            }
            Spacer(minLength: GSpacing.s)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
        }
        .padding(.vertical, GSpacing.s)
        .contentShape(Rectangle())
    }
}

/// "Platí ještě 59:12" for one-time virtual cards.
struct CardsExpiryLine: View {
    var expiry: Date
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let left = Int(expiry.timeIntervalSince(ctx.date))
            HStack(spacing: 6) {
                Image(systemName: "timer").font(.system(size: 13, weight: .semibold))
                Text(left > 0 ? "Platí ještě \(CardsFormat.countdown(left))" : "Platnost vypršela")
                    .font(.gCaptionMedium).monospacedDigit()
            }
            .foregroundStyle(left > 300 ? Color.gInteractive : Color.gError)
        }
    }
}

/// Flip-in reveal for a freshly created card.
struct CardsReveal: ViewModifier {
    var active: Bool
    @State private var angle: Double = 0
    @State private var shine: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .overlay {
                GeometryReader { geo in
                    LinearGradient(colors: [.clear, .white.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: geo.size.width * 0.4)
                        .rotationEffect(.degrees(20))
                        .offset(x: shine * geo.size.width * 1.4)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .allowsHitTesting(false)
                .opacity(active ? 1 : 0)
            }
            .onChange(of: active) { _, on in
                guard on else { return }
                angle = 90
                shine = -1
                withAnimation(.spring(response: 0.7, dampingFraction: 0.7)) { angle = 0 }
                withAnimation(.easeInOut(duration: 0.9).delay(0.35)) { shine = 1 }
            }
    }
}
