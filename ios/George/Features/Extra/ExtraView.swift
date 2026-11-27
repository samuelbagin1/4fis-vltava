import SwiftUI

/// Extra tab: Moneyback, Obchod (product catalog), loan calculator, Další služby and your purchases.
struct ExtraView: View {
    @Environment(Router.self) private var router
    @State private var sheet: ServiceSheet?

    enum ServiceSheet: String, Identifiable {
        case topUp, vignette, travel
        var id: String { rawValue }
    }

    private var extra: ExtraStore { ExtraStore.shared }

    var body: some View {
        GScreen {
            GHeader(title: "Extra") {
                GHeaderIconButton(icon: "magnifyingglass") { router.sheet = .search }
                GHeaderIconButton(icon: "person.fill") { router.sheet = .profil }
            }
        } content: {
            GSectionHeader(title: "Moneyback")
            MoneybackSummaryCard()

            GSectionHeader(title: "Obchod")
            ObchodGrid()

            NavigationLink { LoanCalculatorView() } label: {
                HStack(spacing: GSpacing.m) {
                    GIconCircle(icon: "function", accent: .gCarrot, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Kalkulačka půjčky").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Text("Spočítejte si splátku a RPSN").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .gCard(padding: GSpacing.m)

            GSectionHeader(title: "Další služby")
            ExtraCard {
                serviceRow(icon: "iphone.radiowaves.left.and.right", accent: .gTeal, title: "Dobití kreditu",
                           subtitle: "O2, T-Mobile, Vodafone") { sheet = .topUp }
                Divider().overlay(Color.gDivider)
                NavigationLink { TicketsView() } label: {
                    serviceLabel(icon: "ticket.fill", accent: .gLila, title: "Vstupenky", subtitle: "Koncerty, divadlo, sport")
                }
                .buttonStyle(.plain)
                Divider().overlay(Color.gDivider)
                serviceRow(icon: "road.lanes", accent: .gForest, title: "Dálniční známka",
                           subtitle: "Elektronická známka podle SPZ") { sheet = .vignette }
                Divider().overlay(Color.gDivider)
                serviceRow(icon: "airplane", accent: .gIndigo, title: "Pojištění cest",
                           subtitle: "Sjednáte za minutu, platí ihned") { sheet = .travel }
            }

            if !extra.purchases.isEmpty {
                GSectionHeader(title: "Moje nákupy")
                ExtraCard {
                    ForEach(Array(extra.purchases.prefix(5).enumerated()), id: \.element.id) { index, p in
                        if index > 0 { Divider().overlay(Color.gDivider) }
                        NavigationLink { PurchaseDetailView(purchaseId: p.id) } label: { PurchaseRow(purchase: p) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $sheet) { s in
            switch s {
            case .topUp: TopUpFlow()
            case .vignette: VignetteFlow()
            case .travel: TravelInsuranceFlow()
            }
        }
    }

    private func serviceRow(icon: String, accent: Color, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { serviceLabel(icon: icon, accent: accent, title: title, subtitle: subtitle) }
            .buttonStyle(.plain)
    }

    private func serviceLabel(icon: String, accent: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: icon, accent: accent, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
        }
        .padding(.vertical, GSpacing.m)
        .contentShape(Rectangle())
    }
}
