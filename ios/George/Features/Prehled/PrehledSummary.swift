import SwiftUI
import Charts

/// Horizontal summary cards: Výdaje za <měsíc>, Příjmy za <měsíc>, top category.
struct PrehledSummaryRow: View {
    @Environment(BankStore.self) private var store
    @Binding var sheet: PrehledSheet?

    var body: some View {
        let month = Date().gMonthName
        ScrollView(.horizontal) {
            HStack(spacing: GSpacing.m) {
                card(icon: "arrow.up.right", accent: .gInteractive,
                     label: "Výdaje za \(month)", value: store.monthSpending, color: .gTextPrimary) {
                    sheet = .breakdown(.spending, nil)
                }
                card(icon: "arrow.down.left", accent: .gSuccess,
                     label: "Příjmy za \(month)", value: store.monthIncome, color: .gSuccess) {
                    sheet = .breakdown(.income, nil)
                }
                if let (category, amount) = store.topCategory {
                    card(icon: category.icon, accent: .gAccent(category.accent),
                         label: category.title, badge: "Nejvíc utrácíte", value: amount, color: .gTextPrimary) {
                        sheet = .breakdown(.spending, category)
                    }
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.xs)
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
    }

    private func card(icon: String, accent: Color, label: String, badge: String? = nil, value: Decimal, color: Color,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: GSpacing.m) {
                HStack {
                    GIconCircle(icon: icon, accent: accent, size: 32)
                    Spacer()
                    if let badge {
                        GStatusBadge(text: badge, kind: .info)
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.gBorder)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.gCaption)
                        .foregroundStyle(Color.gTextSecondary)
                        .lineLimit(1)
                    GAmountText(value: value, size: 20, color: color)
                }
            }
            .padding(GSpacing.l)
            .frame(width: 186, alignment: .leading)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
            .gCardShadow()
        }
        .buttonStyle(GPressStyle())
    }
}

// MARK: Breakdown sheet

struct PrehledBreakdownSheet: View {
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var mode: PrehledBreakdownMode
    var initialCategory: Category?
    @State private var path = NavigationPath()
    @State private var didOpenInitial = false

    init(mode: PrehledBreakdownMode, initialCategory: Category?) {
        _mode = State(initialValue: mode)
        self.initialCategory = initialCategory
    }

    var body: some View {
        let groups = store.prehledBreakdown(mode)
        let total = groups.reduce(Decimal(0)) { $0 + $1.total }
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.xl) {
                    Picker("Typ", selection: $mode) {
                        ForEach(PrehledBreakdownMode.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: GSpacing.xs) {
                        Text("\(mode.title) za \(Date().gMonthName)")
                            .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        GAmountText(value: total, size: 30, color: mode == .income ? .gSuccess : .gTextPrimary)
                        Text(countLabel(groups.reduce(0) { $0 + $1.transactions.count }))
                            .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }

                    if groups.isEmpty {
                        Text("Tento měsíc zatím žádné pohyby.")
                            .font(.gBody).foregroundStyle(Color.gTextSecondary)
                            .frame(maxWidth: .infinity).padding(.vertical, GSpacing.xxl)
                    } else {
                        chart(groups)
                            .gCard()
                        list(groups, total: total)
                    }
                }
                .padding(GSpacing.l)
            }
            .background(Color.gBackground)
            .navigationTitle("Výdaje a příjmy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } }
            }
            .navigationDestination(for: PrehledBreakdownGroup.self) { group in
                PrehledCategoryDetail(group: group, mode: mode)
            }
            .gRouteDestinations()
        }
        .onAppear {
            guard !didOpenInitial else { return }
            didOpenInitial = true
            if let c = initialCategory, let g = groups.first(where: { $0.category == c }) { path.append(g) }
        }
    }

    private func chart(_ groups: [PrehledBreakdownGroup]) -> some View {
        let top = Array(groups.prefix(6))
        return Chart(top) { g in
            BarMark(x: .value("Částka", NSDecimalNumber(decimal: g.total).doubleValue),
                    y: .value("Kategorie", g.title))
                .foregroundStyle(Color.gAccent(g.accent))
                .cornerRadius(6)
                .annotation(position: .trailing, alignment: .leading) {
                    Text(Money.format(g.total).replacingOccurrences(of: ",00", with: ""))
                        .font(.inter(11, .medium)).foregroundStyle(Color.gTextSecondary)
                }
        }
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks { _ in AxisValueLabel().font(.inter(12, .medium)).foregroundStyle(Color.gTextPrimary) }
        }
        .chartXScale(range: .plotDimension(endPadding: 70))
        .frame(height: CGFloat(top.count) * 38 + 8)
    }

    private func list(_ groups: [PrehledBreakdownGroup], total: Decimal) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(groups.enumerated()), id: \.element.id) { i, g in
                NavigationLink(value: g) {
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: g.icon, accent: .gAccent(g.accent))
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(g.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                                Spacer()
                                Text(Money.format(g.total)).font(.inter(15, .semibold)).foregroundStyle(Color.gTextPrimary)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.gDivider)
                                    Capsule().fill(Color.gAccent(g.accent))
                                        .frame(width: geo.size.width * share(g.total, of: total))
                                }
                            }
                            .frame(height: 5)
                            Text("\(percent(g.total, of: total)) · \(countLabel(g.transactions.count))")
                                .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                        }
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                    }
                    .padding(.vertical, GSpacing.m)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if i < groups.count - 1 { Divider().overlay(Color.gDivider).padding(.leading, 52) }
            }
        }
        .gCard(padding: GSpacing.l)
    }

    private func share(_ v: Decimal, of total: Decimal) -> CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(NSDecimalNumber(decimal: v / total).doubleValue)
    }

    private func percent(_ v: Decimal, of total: Decimal) -> String {
        "\(Int((share(v, of: total) * 100).rounded())) %"
    }
}

func prehledCountLabel(_ n: Int) -> String {
    switch n {
    case 1: return "1 transakce"
    case 2...4: return "\(n) transakce"
    default: return "\(n) transakcí"
    }
}

private func countLabel(_ n: Int) -> String { prehledCountLabel(n) }

/// Transactions of one category (or income source) this month.
struct PrehledCategoryDetail: View {
    var group: PrehledBreakdownGroup
    var mode: PrehledBreakdownMode

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.xl) {
                HStack(spacing: GSpacing.m) {
                    GIconCircle(icon: group.icon, accent: .gAccent(group.accent), size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.title).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        Text("\(mode.title) za \(Date().gMonthName)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                    Spacer()
                }
                VStack(alignment: .leading, spacing: GSpacing.xs) {
                    GAmountText(value: group.total, size: 30, color: mode == .income ? .gSuccess : .gTextPrimary)
                    Text(prehledCountLabel(group.transactions.count)).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                VStack(spacing: 0) {
                    ForEach(Array(group.transactions.enumerated()), id: \.element.id) { i, t in
                        NavigationLink(value: Route.transaction(t.id)) {
                            GTransactionRow(transaction: t, subtitle: "\(t.date.gDayTitle) · \(t.date.gTime)")
                        }
                        .buttonStyle(.plain)
                        if i < group.transactions.count - 1 { Divider().overlay(Color.gDivider).padding(.leading, 52) }
                    }
                }
                .gCard(padding: GSpacing.l)
            }
            .padding(GSpacing.l)
        }
        .background(Color.gBackground)
        .navigationTitle(group.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
