import SwiftUI
import Charts

// Building blocks shared by the Investice tab and the product detail.

/// Line chart with a soft fill. Drag across it to read a value at a date.
struct InvestLineChart: View {
    var points: [InvestPoint]
    var lineColor: Color = .white
    @Binding var selected: InvestPoint?
    @State private var rawSelection: Date?

    var body: some View {
        let values = points.map(\.value)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 1
        let pad = Swift.max((hi - lo) * 0.18, hi * 0.01, 1)
        let floor = Swift.max(0, lo - pad)
        Chart {
            ForEach(points) { p in
                AreaMark(x: .value("Datum", p.date), yStart: .value("Základ", floor), yEnd: .value("Hodnota", p.value))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(LinearGradient(colors: [lineColor.opacity(0.32), lineColor.opacity(0)],
                                                    startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Datum", p.date), y: .value("Hodnota", p.value))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(lineColor)
            }
            if let s = selected {
                RuleMark(x: .value("Datum", s.date))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundStyle(lineColor.opacity(0.7))
                PointMark(x: .value("Datum", s.date), y: .value("Hodnota", s.value))
                    .symbolSize(70)
                    .foregroundStyle(lineColor)
            }
        }
        .chartYScale(domain: floor...(hi + pad))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartXSelection(value: $rawSelection)
        .onChange(of: rawSelection) { _, date in
            guard let date else { selected = nil; return }
            selected = points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
        }
        .animation(.easeInOut(duration: 0.3), value: points)
        .accessibilityLabel("Graf vývoje hodnoty")
    }
}

/// 1M / 6M / 1R / 5R / Vše switch for a colored header.
struct InvestPeriodPicker: View {
    @Binding var period: InvestPeriod
    var tint: Color

    var body: some View {
        HStack(spacing: GSpacing.xs) {
            ForEach(InvestPeriod.allCases) { p in
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { period = p }
                } label: {
                    Text(p.rawValue)
                        .font(.gCaptionMedium)
                        .foregroundStyle(period == p ? tint : .white)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(period == p ? Color.white : Color.white.opacity(0.14), in: Capsule())
                }
                .buttonStyle(GPressStyle())
                .accessibilityAddTraits(period == p ? .isSelected : [])
            }
        }
    }
}

/// Value, gain and chart on a colored header. Shows the scrubbed point while the chart is touched.
struct InvestValueHeader: View {
    var label: String
    var value: Decimal
    var gain: Decimal
    var gainPercent: Decimal
    var points: [InvestPoint]
    var tint: Color
    @Binding var period: InvestPeriod
    @Binding var selected: InvestPoint?

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            Text(selected.map { "Hodnota k \($0.date.gShort)" } ?? label)
                .font(.gCaption)
                .foregroundStyle(.white.opacity(0.85))
            GAmountText(value: selected.map { Decimal($0.value) } ?? value, size: 34, weight: .bold, color: .white)
                .contentTransition(.numericText())
            HStack(spacing: GSpacing.xs) {
                Image(systemName: gain < 0 ? "arrow.down.right" : "arrow.up.right")
                    .font(.system(size: 12, weight: .bold))
                Text("\(Money.format(gain, signed: true)) (\(InvestFormat.percent(gainPercent)))")
                    .font(.gCaptionMedium)
                Text("celkové zhodnocení").font(.gCaption).opacity(0.8)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, GSpacing.s)
            .padding(.vertical, GSpacing.xs)
            .background(.white.opacity(0.14), in: Capsule())
            .opacity(selected == nil ? 1 : 0)

            InvestLineChart(points: points, selected: $selected)
                .frame(height: 150)
                .padding(.top, GSpacing.s)
            InvestPeriodPicker(period: $period, tint: tint)
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.bottom, GSpacing.xl + GRadius.card)
        .onChange(of: period) { _, _ in selected = nil }
    }
}

/// Product card with accent strip, used in the product list.
struct InvestProductCard: View {
    var product: InvestProduct

    var body: some View {
        let accent = Color.gAccent(product.accent)
        let up = product.gain >= 0
        HStack(spacing: 0) {
            Rectangle().fill(accent).frame(width: 6)
            VStack(alignment: .leading, spacing: GSpacing.m) {
                HStack(alignment: .top, spacing: GSpacing.m) {
                    GIconCircle(icon: product.icon, accent: accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(product.name).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                            .multilineTextAlignment(.leading)
                        Text(product.subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    if product.dip { GStatusBadge(text: "DIP", kind: .info) }
                }
                HStack(alignment: .lastTextBaseline) {
                    GAmountText(value: product.value, size: 22)
                    Spacer(minLength: GSpacing.s)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(InvestFormat.percent(product.gainPercent))
                            .font(.gBodyMedium)
                            .foregroundStyle(up ? Color.gSuccess : Color.gError)
                        Text(Money.format(product.gain, signed: true))
                            .font(.gSmall)
                            .foregroundStyle(up ? Color.gSuccess : Color.gError)
                    }
                }
                if let plan = product.plan {
                    Label("\(product.planTitle) \(Money.format(plan.amount)) vždy \(plan.day). den v měsíci",
                          systemImage: "repeat")
                        .font(.gSmall)
                        .foregroundStyle(Color.gTextSecondary)
                }
            }
            .padding(GSpacing.l)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.gSurface)
        .clipShape(RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
        .gCardShadow()
        .contentShape(RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
    }
}

/// Donut with legend for the holdings breakdown.
struct InvestHoldingsDonut: View {
    var holdings: [InvestHolding]

    var body: some View {
        HStack(spacing: GSpacing.l) {
            Chart(holdings) { h in
                SectorMark(angle: .value("Podíl", h.share), innerRadius: .ratio(0.62), angularInset: 1.5)
                    .cornerRadius(3)
                    .foregroundStyle(Color.gAccent(h.accent))
            }
            .chartLegend(.hidden)
            .frame(width: 128, height: 128)
            VStack(alignment: .leading, spacing: GSpacing.s) {
                ForEach(holdings) { h in
                    HStack(spacing: GSpacing.s) {
                        Circle().fill(Color.gAccent(h.accent)).frame(width: 10, height: 10)
                        Text(h.name).font(.gCaption).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                        Spacer(minLength: GSpacing.xs)
                        Text(InvestFormat.percent(Decimal(h.share), signed: false))
                            .font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary)
                    }
                }
            }
        }
    }
}

/// One line of a product's transaction history.
struct InvestActivityRow: View {
    var item: InvestActivity
    var accent: Color

    var body: some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: item.icon, accent: item.kind == .sell ? .gStone : accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text(item.pending ? "\(item.date.gShort) · Čeká na vypořádání" : item.date.gShort)
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            Spacer(minLength: GSpacing.s)
            Text(Money.format(item.amount, signed: true))
                .font(.gBodyMedium)
                .foregroundStyle(item.amount > 0 ? Color.gSuccess : Color.gTextPrimary)
        }
        .padding(.vertical, GSpacing.s)
    }
}

/// Selected product row inside the trade and plan sheets. A menu lets the user switch product.
struct InvestProductPicker: View {
    var products: [InvestProduct]
    @Binding var productId: String

    var body: some View {
        let current = products.first { $0.id == productId }
        Menu {
            ForEach(products) { p in
                Button { productId = p.id } label: {
                    if p.id == productId { Label(p.name, systemImage: "checkmark") } else { Text(p.name) }
                }
            }
        } label: {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: current?.icon ?? "chart.pie.fill", accent: Color.gAccent(current?.accent ?? ""))
                VStack(alignment: .leading, spacing: 2) {
                    Text(current?.name ?? "Vyberte produkt").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    if let current {
                        Text("Hodnota \(Money.format(current.value))").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                }
                Spacer()
                if products.count > 1 {
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.gInteractive)
                }
            }
            .gCard()
        }
        .disabled(products.count < 2)
    }
}

/// Source or target account row inside the sheets.
struct InvestAccountRow: View {
    var label: String
    var account: Account

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: "creditcard.fill", accent: Color.gAccent(account.accent))
                VStack(alignment: .leading, spacing: 2) {
                    Text(account.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text(account.number).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Zůstatek").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                    Text(Money.format(account.balance)).font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary)
                }
            }
        }
        .gCard()
    }
}

/// Amount entry with quick chips and an error line.
struct InvestAmountField: View {
    var title: String
    @Binding var text: String
    var chips: [(String, String)]     // (label, value to put into the field)
    var error: String?
    var focused: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            Text(title).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            HStack(alignment: .firstTextBaseline, spacing: GSpacing.s) {
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.gBalance)
                    .foregroundStyle(Color.gTextPrimary)
                    .focused(focused)
                Text("Kč").font(.gBalance).foregroundStyle(Color.gTextSecondary)
            }
            Rectangle().fill(error == nil ? Color.gDivider : Color.gError).frame(height: 1)
            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.gCaption).foregroundStyle(Color.gError)
            }
            ScrollView(.horizontal) {
                HStack(spacing: GSpacing.s) {
                    ForEach(chips, id: \.0) { chip in
                        GPillButton(title: chip.0) { text = chip.1 }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .gCard()
    }
}
