import SwiftUI

/// Investice tab: portfolio value and chart, products, quick actions, questionnaire and tips.
struct InvesticeView: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    @State private var period: InvestPeriod = .r1
    @State private var selected: InvestPoint?
    @State private var sheet: InvestSheet?

    var body: some View {
        let invest = store.investice
        GScreen {
            VStack(alignment: .leading, spacing: 0) {
                GHeader(title: "Investice") {
                    GHeaderIconButton(icon: "magnifyingglass") { router.sheet = .search }
                    GHeaderIconButton(icon: "person.fill") { router.sheet = .profil }
                }
                InvestValueHeader(label: "Hodnota portfolia", value: invest.totalValue, gain: invest.totalGain,
                                  gainPercent: invest.totalGainPercent,
                                  points: invest.points(for: nil, period: period), tint: .gBrand,
                                  period: $period, selected: $selected)
            }
        } content: {
            actions(invest)
            ForEach(InvestProduct.Kind.allCases, id: \.self) { kind in
                let items = invest.products.filter { $0.kind == kind }
                if !items.isEmpty {
                    GSectionHeader(title: kind.sectionTitle)
                    ForEach(items) { p in
                        NavigationLink(value: InvestPushRoute(productId: p.id)) { InvestProductCard(product: p) }
                            .buttonStyle(GPressStyle())
                    }
                }
            }
            plansCard(invest)
            questionnaireCard(invest)
            GSectionHeader(title: "Jak investovat")
            InvestTipsCarousel()
            Text("Hodnota investice může v čase klesat i stoupat a návratnost není zaručena. Minulé výnosy nejsou zárukou budoucích.")
                .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                .padding(.horizontal, GSpacing.xs)
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: InvestPushRoute.self) { route in
            InvestmentDetailView(productId: route.productId)
        }
        .sheet(item: $sheet) { InvestSheetView(route: $0) }
    }

    private func actions(_ invest: InvesticeStore) -> some View {
        HStack(alignment: .top) {
            GRoundAction(title: "Investovat", icon: "plus") { sheet = .buy(nil) }.frame(maxWidth: .infinity)
            GRoundAction(title: "Prodat", icon: "arrow.uturn.left") { sheet = .sell(nil) }.frame(maxWidth: .infinity)
            GRoundAction(title: "Pravidelně", icon: "repeat") { sheet = .plan(nil) }.frame(maxWidth: .infinity)
            GRoundAction(title: "Dotazník", icon: "list.clipboard") { sheet = .questionnaire }.frame(maxWidth: .infinity)
        }
        .gCard()
    }

    @ViewBuilder
    private func plansCard(_ invest: InvesticeStore) -> some View {
        let plans = invest.plans
        GSectionHeader(title: "Pravidelné investice", action: "Nastavit") { sheet = .plan(nil) }
        VStack(alignment: .leading, spacing: 0) {
            if plans.isEmpty {
                Text("Zatím nemáte nastavenou žádnou pravidelnou investici. Už 500 Kč měsíčně dělá velký rozdíl.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .padding(.vertical, GSpacing.s)
            }
            ForEach(Array(plans.enumerated()), id: \.element.0.id) { n, entry in
                if n > 0 { Divider().overlay(Color.gDivider) }
                Button { sheet = .plan(entry.0.id) } label: {
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: "repeat", accent: Color.gAccent(entry.0.accent))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.0.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                            Text("Další platba \(entry.1.nextDate.gShort)").font(.gCaption)
                                .foregroundStyle(Color.gTextSecondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(Money.format(entry.1.amount)).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                            Text("\(entry.1.day). den v měsíci").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                        }
                    }
                    .padding(.vertical, GSpacing.s)
                    .contentShape(Rectangle())
                }
                .buttonStyle(GPressStyle())
            }
        }
        .gCard()
    }

    private func questionnaireCard(_ invest: InvesticeStore) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                GIconCircle(icon: "list.clipboard.fill", accent: .gInteractive, size: 48)
                VStack(alignment: .leading, spacing: GSpacing.xs) {
                    HStack {
                        Text("Investiční dotazník").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        Spacer()
                        if invest.riskProfile != nil { GStatusBadge(text: "Vyplněno", kind: .ok) }
                    }
                    if let profile = invest.riskProfile {
                        Text("Váš profil: \(profile.rawValue). \(profile.text)")
                            .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    } else {
                        Text("Zjistěte, jaký jste investor, a my vám doporučíme vhodnou strategii. Zabere to 2 minuty.")
                            .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                }
            }
            GPillButton(title: invest.riskProfile == nil ? "Vyplnit dotazník" : "Vyplnit znovu", icon: "arrow.right") {
                sheet = .questionnaire
            }
        }
        .gCard()
    }
}

/// "Jak investovat" tips, horizontally scrolling cards.
private struct InvestTipsCarousel: View {
    private struct TipItem: Identifiable {
        let id: Int
        let icon: String
        let accent: Color
        let title: String
        let text: String
    }

    private let tips = [
        TipItem(id: 0, icon: "leaf.fill", accent: .gForest, title: "Začněte s malou částkou",
                text: "Investovat můžete už od 500 Kč měsíčně. Víc než výše částky rozhoduje pravidelnost."),
        TipItem(id: 1, icon: "square.grid.2x2.fill", accent: .gIndigo, title: "Rozložte riziko",
                text: "Nevkládejte vše do jednoho fondu. Strategie kombinují akcie, dluhopisy i hotovost."),
        TipItem(id: 2, icon: "calendar", accent: .gLila, title: "Myslete dlouhodobě",
                text: "Krátkodobé poklesy jsou běžné. Na horizontu 5 a více let se výkyvy obvykle vyrovnají."),
        TipItem(id: 3, icon: "percent", accent: .gTeal, title: "Využijte daňové výhody",
                text: "S DIP nebo penzijním spořením si můžete snížit základ daně až o 48 000 Kč ročně."),
    ]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                ForEach(tips) { tip in
                    VStack(alignment: .leading, spacing: GSpacing.s) {
                        GIconCircle(icon: tip.icon, accent: tip.accent)
                        Text(tip.title).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        Text(tip.text).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .frame(width: 230, alignment: .leading)
                    .frame(minHeight: 170, alignment: .top)
                    .gCard()
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.m)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -GSpacing.l)
        .padding(.vertical, -GSpacing.m)
    }
}
