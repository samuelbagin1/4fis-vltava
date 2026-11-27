import SwiftUI

/// One investment product: chart, actions, recurring plan, holdings, details and history.
struct InvestmentDetailView: View {
    var productId: String
    @Environment(BankStore.self) private var store
    @State private var period: InvestPeriod = .r1
    @State private var selected: InvestPoint?
    @State private var sheet: InvestSheet?
    @State private var showAllActivity = false

    var body: some View {
        let invest = store.investice
        if let product = invest.product(productId) {
            content(invest, product)
        } else {
            Text("Produkt nebyl nalezen.").font(.gBody).foregroundStyle(Color.gTextSecondary)
        }
    }

    private func content(_ invest: InvesticeStore, _ product: InvestProduct) -> some View {
        let accent = Color.gAccent(product.accent)
        return GScreen(headerColor: accent) {
            VStack(alignment: .leading, spacing: GSpacing.s) {
                Text(product.subtitle).font(.gCaptionMedium).foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, GSpacing.l)
                    .padding(.top, GSpacing.s)
                InvestValueHeader(label: "Aktuální hodnota", value: product.value, gain: product.gain,
                                  gainPercent: product.gainPercent,
                                  points: invest.points(for: product.id, period: period), tint: accent,
                                  period: $period, selected: $selected)
            }
        } content: {
            actions(product)
            planCard(invest, product)
            GSectionHeader(title: "Složení")
            VStack(alignment: .leading, spacing: GSpacing.l) {
                Text(product.holdingsTitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                InvestHoldingsDonut(holdings: product.holdings)
            }
            .gCard()
            GSectionHeader(title: "Informace o produktu")
            infoCard(product)
            GSectionHeader(title: "Historie transakcí")
            activityCard(product, accent: accent)
        }
        .navigationTitle(product.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(accent, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .tint(.white)
        .sheet(item: $sheet) { InvestSheetView(route: $0) }
    }

    private func actions(_ product: InvestProduct) -> some View {
        HStack(alignment: .top) {
            GRoundAction(title: product.kind == .penze ? "Přispět" : "Investovat", icon: "plus") {
                sheet = .buy(product.id)
            }
            .frame(maxWidth: .infinity)
            if product.kind != .penze {
                GRoundAction(title: "Prodat", icon: "arrow.uturn.left", tint: product.canSell ? .gInteractive : .gBorder) {
                    if product.canSell { sheet = .sell(product.id) }
                }
                .frame(maxWidth: .infinity)
            }
            GRoundAction(title: "Pravidelně", icon: "repeat") { sheet = .plan(product.id) }
                .frame(maxWidth: .infinity)
        }
        .gCard()
    }

    @ViewBuilder
    private func planCard(_ invest: InvesticeStore, _ product: InvestProduct) -> some View {
        GSectionHeader(title: product.planTitle)
        VStack(alignment: .leading, spacing: GSpacing.m) {
            if let plan = product.plan {
                HStack(alignment: .firstTextBaseline) {
                    GAmountText(value: plan.amount, size: 22)
                    Text("měsíčně").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    Spacer()
                    GStatusBadge(text: "Aktivní", kind: .ok)
                }
                VStack(spacing: 0) {
                    GInfoRow(label: "Den platby", value: "\(plan.day). den v měsíci")
                    GInfoRow(label: "Další platba", value: plan.nextDate.gShort)
                    GInfoRow(label: "Z účtu", value: store.account(plan.accountId)?.name ?? invest.sourceAccount.name)
                }
                GPillButton(title: "Upravit", icon: "pencil") { sheet = .plan(product.id) }
            } else {
                Text("Investujte automaticky každý měsíc. Pravidelnou částkou rozložíte nákupy v čase a nemusíte hlídat trh.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                GPillButton(title: "Nastavit pravidelnou investici", icon: "repeat") { sheet = .plan(product.id) }
            }
        }
        .gCard()
    }

    private func infoCard(_ product: InvestProduct) -> some View {
        VStack(spacing: 0) {
            GInfoRow(label: "Číslo smlouvy", value: product.number, copyable: true)
            Divider().overlay(Color.gDivider)
            GInfoRow(label: "Vloženo celkem", value: Money.format(product.invested))
            Divider().overlay(Color.gDivider)
            GInfoRow(label: "Zhodnocení",
                     value: "\(Money.format(product.gain, signed: true)) (\(InvestFormat.percent(product.gainPercent)))")
            Divider().overlay(Color.gDivider)
            HStack {
                Text("Rizikovost").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Spacer()
                InvestRiskScale(risk: product.risk)
            }
            .padding(.vertical, GSpacing.s)
            Divider().overlay(Color.gDivider)
            GInfoRow(label: "Doporučený horizont", value: product.horizon)
            Divider().overlay(Color.gDivider)
            GInfoRow(label: "Poplatek za správu", value: product.fee)
            Divider().overlay(Color.gDivider)
            GInfoRow(label: "Měna", value: "CZK")
            if product.dip {
                Divider().overlay(Color.gDivider)
                GInfoRow(label: "Režim", value: "Dlouhodobý investiční produkt (DIP)")
            }
            if product.kind == .penze {
                Divider().overlay(Color.gDivider)
                GInfoRow(label: "Státní příspěvek", value: "až 340,00 Kč měsíčně")
                Divider().overlay(Color.gDivider)
                GInfoRow(label: "Výběr úspor", value: "od 60 let věku")
            }
        }
        .gCard()
    }

    private func activityCard(_ product: InvestProduct, accent: Color) -> some View {
        let items = showAllActivity ? product.activity : Array(product.activity.prefix(5))
        return VStack(alignment: .leading, spacing: 0) {
            if items.isEmpty {
                Text("Zatím zde nejsou žádné transakce.").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .padding(.vertical, GSpacing.s)
            }
            ForEach(Array(items.enumerated()), id: \.element.id) { n, item in
                if n > 0 { Divider().overlay(Color.gDivider) }
                InvestActivityRow(item: item, accent: accent)
            }
            if product.activity.count > 5 {
                Button(showAllActivity ? "Zobrazit méně" : "Zobrazit vše (\(product.activity.count))") {
                    withAnimation { showAllActivity.toggle() }
                }
                .font(.gCaptionMedium)
                .foregroundStyle(Color.gInteractive)
                .padding(.top, GSpacing.s)
            }
        }
        .gCard()
    }
}

/// SRI risk scale 1 to 7 with the product's level highlighted.
private struct InvestRiskScale: View {
    var risk: Int

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...7, id: \.self) { level in
                Text("\(level)")
                    .font(.gSmall)
                    .foregroundStyle(level == risk ? Color.white : Color.gTextSecondary)
                    .frame(width: 22, height: 22)
                    .background(level == risk ? Color.gInteractive : Color.gInteractiveWeak,
                                in: RoundedRectangle(cornerRadius: GRadius.small, style: .continuous))
            }
        }
        .accessibilityLabel("Rizikovost \(risk) ze 7")
    }
}
