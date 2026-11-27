import SwiftUI
import Charts

// Moje finance: spending by category, month switcher, income vs expenses.

struct FitFinanceView: View {
    @Environment(BankStore.self) private var store
    @State private var offset = 0
    @State private var chartKind = ChartKind.donut
    @State private var selectedAngle: Double?

    enum ChartKind: String, CaseIterable, Identifiable {
        case donut = "Koláč", bars = "Sloupce"
        var id: String { rawValue }
    }

    private let maxOffset = 5

    var body: some View {
        let month = store.fitMonth(offset: offset)
        FitBlueScreen(title: "Moje finance", subtitle: store.mainAccount.name) {
            monthSwitcher(month)
        } content: {
            summary(month)
            spendingCard(month)
            categoryList(month)
            incomeVsExpenses
        }
    }

    // MARK: Header

    private func monthSwitcher(_ month: FitMonth) -> some View {
        HStack {
            Button { withAnimation { offset = min(offset + 1, maxOffset) } } label: {
                Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold))
                    .frame(width: 36, height: 36).background(.white.opacity(0.18), in: Circle())
            }
            .disabled(offset >= maxOffset)
            .opacity(offset >= maxOffset ? 0.4 : 1)
            .accessibilityLabel("Předchozí měsíc")
            Spacer()
            Text(FitFormat.monthYear(month.start).capitalized).font(.gHeadline)
            Spacer()
            Button { withAnimation { offset = max(offset - 1, 0) } } label: {
                Image(systemName: "chevron.right").font(.system(size: 15, weight: .semibold))
                    .frame(width: 36, height: 36).background(.white.opacity(0.18), in: Circle())
            }
            .disabled(offset == 0)
            .opacity(offset == 0 ? 0.4 : 1)
            .accessibilityLabel("Další měsíc")
        }
        .foregroundStyle(.white)
        .padding(.top, GSpacing.s)
    }

    // MARK: Cards

    private func summary(_ month: FitMonth) -> some View {
        HStack(spacing: GSpacing.m) {
            summaryTile(title: "Výdaje", value: -month.spending, color: .gTextPrimary)
            summaryTile(title: "Příjmy", value: month.income, color: .gSuccess)
        }
    }

    private func summaryTile(title: String, value: Decimal, color: Color) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.xs) {
            Text(title).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            Text(FitFormat.kc(value, signed: true)).font(.inter(19, .semibold)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .gCard(padding: GSpacing.m)
    }

    private func spendingCard(_ month: FitMonth) -> some View {
        let items = month.sorted
        let total = month.spending
        let selected = selectedCategory(items: items)
        return VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack {
                Text("Výdaje podle kategorií").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                Spacer()
            }
            Picker("Graf", selection: $chartKind) {
                ForEach(ChartKind.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if items.isEmpty {
                Text("V tomto měsíci zatím nemáte žádné výdaje.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if chartKind == .donut {
                Chart(items) { item in
                    SectorMark(angle: .value("Částka", item.amount.fitDouble),
                               innerRadius: .ratio(0.62), angularInset: 1.5)
                        .cornerRadius(4)
                        .foregroundStyle(Color.gAccent(item.category.accent))
                        .opacity(selected == nil || selected == item.category ? 1 : 0.35)
                }
                .chartAngleSelection(value: $selectedAngle)
                .chartBackground { _ in
                    VStack(spacing: 2) {
                        Text(selected?.title ?? "Celkem").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            .multilineTextAlignment(.center).lineLimit(2)
                        Text(FitFormat.kc(selected.flatMap { month.byCategory[$0] } ?? total))
                            .font(.inter(20, .semibold)).foregroundStyle(Color.gTextPrimary)
                    }
                    .frame(maxWidth: 120)
                }
                .frame(height: 220)
            } else {
                Chart(items) { item in
                    BarMark(x: .value("Částka", item.amount.fitDouble),
                            y: .value("Kategorie", item.category.title))
                        .cornerRadius(4)
                        .foregroundStyle(Color.gAccent(item.category.accent))
                        .annotation(position: .trailing) {
                            Text(FitFormat.kc(item.amount)).font(.gSmall).foregroundStyle(Color.gTextSecondary)
                        }
                }
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks { _ in AxisValueLabel().font(.gSmall).foregroundStyle(Color.gTextSecondary) }
                }
                .chartXScale(domain: 0...(items.first?.amount.fitDouble ?? 1) * 1.35)
                .frame(height: CGFloat(items.count) * 34 + 10)
            }
            if month.synthetic {
                Label("Souhrn ze starších výpisů", systemImage: "clock.arrow.circlepath")
                    .font(.gSmall).foregroundStyle(Color.gTextSecondary)
            }
        }
        .gCard()
    }

    private func selectedCategory(items: [FitCategoryAmount]) -> Category? {
        guard let angle = selectedAngle else { return nil }
        var running = 0.0
        for item in items {
            running += item.amount.fitDouble
            if angle <= running { return item.category }
        }
        return nil
    }

    private func categoryList(_ month: FitMonth) -> some View {
        let items = month.sorted
        let total = max(month.spending.fitDouble, 1)
        return VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Kategorie")
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { FitDivider(inset: 52) }
                    NavigationLink(value: FitRoute.category(item.category, offset)) {
                        let share = item.amount.fitDouble / total
                        HStack(spacing: GSpacing.m) {
                            GIconCircle(icon: item.category.icon, accent: .gAccent(item.category.accent))
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(item.category.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                                    Spacer()
                                    Text(FitFormat.kc(-item.amount)).font(.inter(15, .semibold)).foregroundStyle(Color.gTextPrimary)
                                }
                                HStack(spacing: GSpacing.s) {
                                    FitProgressBar(progress: share, color: .gAccent(item.category.accent), height: 6)
                                    Text(FitFormat.percent(share * 100)).font(.gSmall).foregroundStyle(Color.gTextSecondary)
                                        .frame(width: 52, alignment: .trailing)
                                }
                            }
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                        }
                        .padding(.vertical, GSpacing.m)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .gCard(padding: GSpacing.l)
        }
    }

    private var incomeVsExpenses: some View {
        struct Point: Identifiable { let id: String; let month: String; let kind: String; let value: Double }
        let months = (0...maxOffset).reversed().map { store.fitMonth(offset: $0) }
        let points = months.flatMap { m -> [Point] in
            let label = FitFormat.monthShort(m.start)
            return [Point(id: label + "p", month: label, kind: "Příjmy", value: m.income.fitDouble),
                    Point(id: label + "v", month: label, kind: "Výdaje", value: m.spending.fitDouble)]
        }
        let selectedLabel = FitFormat.monthShort(store.fitMonthStart(offset: offset))
        let avgIncome = months.reduce(0.0) { $0 + $1.income.fitDouble } / Double(months.count)
        let avgSpend = months.reduce(0.0) { $0 + $1.spending.fitDouble } / Double(months.count)
        return VStack(alignment: .leading, spacing: GSpacing.m) {
            Text("Příjmy a výdaje za 6 měsíců").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
            Chart(points) { p in
                BarMark(x: .value("Měsíc", p.month), y: .value("Částka", p.value))
                    .position(by: .value("Typ", p.kind))
                    .foregroundStyle(by: .value("Typ", p.kind))
                    .cornerRadius(3)
                    .opacity(p.month == selectedLabel ? 1 : 0.55)
            }
            .chartForegroundStyleScale(["Příjmy": Color.gSuccess, "Výdaje": Color.gInteractive])
            .chartXScale(domain: months.map { FitFormat.monthShort($0.start) })
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine().foregroundStyle(Color.gDivider)
                    AxisValueLabel {
                        if let v = value.as(Double.self) { Text("\(Int(v / 1000)) tis.").font(.gSmall) }
                    }
                }
            }
            .chartLegend(position: .bottom, alignment: .leading)
            .frame(height: 200)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Průměrné příjmy").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                    Text(FitFormat.kc(Decimal(avgIncome))).font(.gCaptionMedium).foregroundStyle(Color.gSuccess)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Průměrné výdaje").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                    Text(FitFormat.kc(Decimal(avgSpend))).font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary)
                }
            }
        }
        .gCard()
    }
}

// MARK: Category transactions

struct FitCategoryView: View {
    var category: Category
    var monthOffset: Int
    @Environment(BankStore.self) private var store

    var body: some View {
        let month = store.fitMonth(offset: monthOffset)
        let txs = store.fitTransactions(monthOffset: monthOffset, category: category)
        let total = month.byCategory[category] ?? 0
        FitBlueScreen(title: category.title, subtitle: FitFormat.monthYear(month.start).capitalized,
                      color: .gAccent(category.accent)) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Utraceno").font(.gCaption).foregroundStyle(.white.opacity(0.85))
                GAmountText(value: -total, size: 28, color: .white)
            }
            .padding(.top, GSpacing.s)
        } content: {
            if txs.isEmpty {
                VStack(alignment: .leading, spacing: GSpacing.m) {
                    Text(month.synthetic
                         ? "Jednotlivé platby za \(FitFormat.monthYear(month.start)) najdete v historii účtu."
                         : "V této kategorii nemáte v tomto měsíci žádné platby.")
                        .font(.gCallout).foregroundStyle(Color.gTextSecondary)
                    NavigationLink(value: Route.account(store.mainAccount.id)) {
                        FitSecondaryLabel(title: "Otevřít historii účtu")
                    }
                }
                .gCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(txs.enumerated()), id: \.element.id) { index, t in
                        if index > 0 { FitDivider(inset: 52) }
                        NavigationLink(value: Route.transaction(t.id)) {
                            GTransactionRow(transaction: t, subtitle: t.date.gDayTitle)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .gCard()
                Text("\(txs.count) \(txs.count == 1 ? "platba" : (txs.count < 5 ? "platby" : "plateb")) · průměrně \(FitFormat.kc(total / Decimal(txs.count)))")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .padding(.horizontal, GSpacing.xs)
            }
        }
    }
}
