import SwiftUI

/// "Transakce" tab: filter chips, advanced filter, pending section, month and day groups, paged loading.
struct AccountHistoryList: View {
    var account: Account
    var search: String

    @Environment(BankStore.self) private var store

    enum Chip: String, CaseIterable, Identifiable {
        case all, incoming, outgoing, card, receipt, pending
        var id: String { rawValue }
        var title: String {
            switch self {
            case .all: return "Vše"
            case .incoming: return "Příchozí"
            case .outgoing: return "Odchozí"
            case .card: return "Kartou"
            case .receipt: return "S účtenkou"
            case .pending: return "Čekající"
            }
        }
    }

    @State private var chip: Chip = .all
    @State private var filter = HistoryFilter()
    @State private var showFilter = false
    @State private var visibleCount = HistoryFilter.pageSize
    @State private var loadingMore = false

    var body: some View {
        let all = filtered
        let pending = all.filter(\.pending)
        let booked = all.filter { !$0.pending }
        let shown = Array(booked.prefix(visibleCount))

        VStack(alignment: .leading, spacing: GSpacing.l) {
            chips
            if filter.isActive { activeFilterBar }

            if all.isEmpty {
                emptyState
            } else {
                if !pending.isEmpty {
                    pendingSection(pending)
                }
                ForEach(months(shown), id: \.start) { month in
                    monthSection(month, allBooked: booked)
                }
                if booked.count > shown.count {
                    HStack(spacing: GSpacing.s) {
                        ProgressView()
                        Text("Načítám starší transakce").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, GSpacing.m)
                    .onAppear(perform: loadMore)
                } else if !booked.isEmpty {
                    Text("Zobrazeny všechny transakce")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, GSpacing.s)
                }
            }
        }
        .sheet(isPresented: $showFilter) {
            HistoryFilterSheet(filter: $filter, currency: account.currency)
                .presentationDetents([.large])
        }
        .onChange(of: chip) { _, _ in visibleCount = HistoryFilter.pageSize }
        .onChange(of: filter) { _, _ in visibleCount = HistoryFilter.pageSize }
        .onChange(of: search) { _, _ in visibleCount = HistoryFilter.pageSize }
    }

    // MARK: Filtering

    private var filtered: [Transaction] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        return store.transactions(for: account.id).filter { t in
            switch chip {
            case .all: break
            case .incoming: if t.amount <= 0 { return false }
            case .outgoing: if t.amount >= 0 { return false }
            case .card: if t.kind != .card { return false }
            case .receipt: if t.receipt == nil { return false }
            case .pending: if !t.pending { return false }
            }
            if !filter.matches(t) { return false }
            if query.isEmpty { return true }
            // Receipt item names are searchable too: "banány" finds the Albert payment.
            let items = t.receipt?.items.map(\.name) ?? []
            let haystack = ([t.title, t.category.title, t.message ?? "", t.note ?? "", t.variableSymbol ?? "",
                             t.counterpartyAccount ?? "", Money.format(t.amount), Money.number(t.amount), t.kind.title] + items)
                .joined(separator: " ").lowercased()
            return haystack.contains(query)
        }
    }

    private func loadMore() {
        guard !loadingMore else { return }
        loadingMore = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            withAnimation { visibleCount += HistoryFilter.pageSize }
            loadingMore = false
        }
    }

    // MARK: Pieces

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: GSpacing.s) {
                Button { showFilter = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "line.3.horizontal.decrease")
                        Text("Filtr")
                        if filter.activeCount > 0 {
                            Text("\(filter.activeCount)")
                                .font(.inter(11, .semibold)).foregroundStyle(.white)
                                .frame(width: 18, height: 18)
                                .background(Color.gInteractive, in: Circle())
                        }
                    }
                    .font(.gCaptionMedium)
                    .foregroundStyle(Color.gInteractive)
                    .padding(.horizontal, GSpacing.m)
                    .frame(height: 34)
                    .background(Color.gSurface, in: Capsule())
                    .overlay(Capsule().stroke(Color.gInteractive.opacity(0.4), lineWidth: 1))
                }
                .buttonStyle(GPressStyle())

                ForEach(Chip.allCases) { c in
                    let selected = c == chip
                    Button { withAnimation(.snappy) { chip = c } } label: {
                        Text(c.title)
                            .font(.gCaptionMedium)
                            .foregroundStyle(selected ? .white : Color.gTextPrimary)
                            .padding(.horizontal, GSpacing.m)
                            .frame(height: 34)
                            .background(selected ? Color.gInteractive : Color.gSurface, in: Capsule())
                    }
                    .buttonStyle(GPressStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private var activeFilterBar: some View {
        HStack(spacing: GSpacing.s) {
            Image(systemName: "line.3.horizontal.decrease.circle.fill").foregroundStyle(Color.gInteractive)
            Text(filter.summary(currency: account.currency))
                .font(.gCaption).foregroundStyle(Color.gTextPrimary).lineLimit(2)
            Spacer()
            Button("Zrušit") { withAnimation { filter = HistoryFilter() } }
                .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
        }
        .padding(GSpacing.m)
        .background(Color.gInteractiveWeak, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
    }

    private var emptyState: some View {
        VStack(spacing: GSpacing.m) {
            GIconCircle(icon: "magnifyingglass", size: 56)
            Text("Žádné transakce").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
            Text(search.isEmpty ? "Pro zvolený filtr jsme nic nenašli." : "Pro „\(search)“ jsme nic nenašli.")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
            if chip != .all || filter.isActive {
                GPillButton(title: "Zobrazit vše") { withAnimation { chip = .all; filter = HistoryFilter() } }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, GSpacing.xxl)
    }

    private func pendingSection(_ items: [Transaction]) -> some View {
        let total = items.reduce(Decimal(0)) { $0 + $1.amount }
        return VStack(alignment: .leading, spacing: GSpacing.s) {
            HStack {
                Text("Čekající transakce").font(.gSection).foregroundStyle(Color.gTextPrimary)
                Spacer()
                Text(Money.format(total, currency: account.currency, signed: true))
                    .font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
            }
            .padding(.horizontal, GSpacing.xs)
            AccountCardList {
                rows(items)
            }
        }
    }

    private func monthSection(_ month: MonthGroup, allBooked: [Transaction]) -> some View {
        // Month sums cover every booked transaction of the month that matches the filter, not only the loaded page.
        let cal = Calendar.current
        let inMonth = allBooked.filter { cal.isDate($0.date, equalTo: month.start, toGranularity: .month) }
        let income = inMonth.filter { $0.amount > 0 }.reduce(Decimal(0)) { $0 + $1.amount }
        let spend = inMonth.filter { $0.amount < 0 }.reduce(Decimal(0)) { $0 + $1.amount }
        return VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text(month.title).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    if income > 0 {
                        Text(Money.format(income, currency: account.currency, signed: true))
                            .font(.gCaptionMedium).foregroundStyle(Color.gSuccess)
                    }
                    if spend < 0 {
                        Text(Money.format(spend, currency: account.currency))
                            .font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
                    }
                }
            }
            .padding(.horizontal, GSpacing.xs)
            .padding(.top, GSpacing.xs)

            ForEach(month.days, id: \.day) { day in
                VStack(alignment: .leading, spacing: GSpacing.s) {
                    Text(day.day.gDayTitle)
                        .font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
                        .padding(.horizontal, GSpacing.xs)
                    AccountCardList { rows(day.items) }
                }
            }
        }
    }

    @ViewBuilder
    private func rows(_ items: [Transaction]) -> some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, t in
            NavigationLink(value: Route.transaction(t.id)) {
                GTransactionRow(transaction: t, subtitle: subtitle(t))
            }
            .buttonStyle(.plain)
            if index < items.count - 1 { Divider().overlay(Color.gDivider).padding(.leading, GSize.avatar + GSpacing.m) }
        }
    }

    private func subtitle(_ t: Transaction) -> String {
        if let note = t.note, !note.isEmpty { return note }
        if let receipt = t.receipt { return "\(t.category.title) · účtenka, \(Self.itemCount(receipt.items.count))" }
        if t.kind == .card { return t.category.title }
        return t.kind.title
    }

    /// "1 položka", "3 položky", "7 položek"
    static func itemCount(_ n: Int) -> String {
        switch n {
        case 1: return "1 položka"
        case 2...4: return "\(n) položky"
        default: return "\(n) položek"
        }
    }

    // MARK: Grouping

    struct DayGroup { var day: Date; var items: [Transaction] }
    struct MonthGroup {
        var start: Date
        var days: [DayGroup]
        var title: String {
            let f = DateFormatter()
            f.locale = Locale(identifier: "cs_CZ")
            f.dateFormat = "LLLL yyyy"
            return f.string(from: start).prefix(1).uppercased() + f.string(from: start).dropFirst()
        }
    }

    private func months(_ items: [Transaction]) -> [MonthGroup] {
        let cal = Calendar.current
        var result: [MonthGroup] = []
        for t in items {
            let day = cal.startOfDay(for: t.date)
            let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: day)) ?? day
            if result.last?.start != monthStart { result.append(MonthGroup(start: monthStart, days: [])) }
            if result[result.count - 1].days.last?.day != day {
                result[result.count - 1].days.append(DayGroup(day: day, items: []))
            }
            let m = result.count - 1
            result[m].days[result[m].days.count - 1].items.append(t)
        }
        return result
    }
}

// MARK: Advanced filter

struct HistoryFilter: Equatable {
    static let pageSize = 10

    var useFrom = false
    var from = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    var useTo = false
    var to = Date()
    var minAmount = ""
    var maxAmount = ""

    var minValue: Decimal? { FormAmount.parse(minAmount) }
    var maxValue: Decimal? { FormAmount.parse(maxAmount) }

    var activeCount: Int {
        (useFrom || useTo ? 1 : 0) + (minValue != nil || maxValue != nil ? 1 : 0)
    }
    var isActive: Bool { activeCount > 0 }

    func matches(_ t: Transaction) -> Bool {
        let cal = Calendar.current
        if useFrom && t.date < cal.startOfDay(for: from) { return false }
        if useTo, let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: to)), t.date >= end { return false }
        let absolute = t.amount < 0 ? -t.amount : t.amount
        if let minValue, absolute < minValue { return false }
        if let maxValue, absolute > maxValue { return false }
        return true
    }

    func summary(currency: String) -> String {
        var parts: [String] = []
        if useFrom && useTo { parts.append("\(from.gShort) až \(to.gShort)") }
        else if useFrom { parts.append("od \(from.gShort)") }
        else if useTo { parts.append("do \(to.gShort)") }
        switch (minValue, maxValue) {
        case let (min?, max?): parts.append("\(Money.format(min, currency: currency)) až \(Money.format(max, currency: currency))")
        case let (min?, nil): parts.append("od \(Money.format(min, currency: currency))")
        case let (nil, max?): parts.append("do \(Money.format(max, currency: currency))")
        default: break
        }
        return parts.joined(separator: " · ")
    }
}

struct HistoryFilterSheet: View {
    @Binding var filter: HistoryFilter
    var currency: String
    @Environment(\.dismiss) private var dismiss
    @State private var draft = HistoryFilter()

    var body: some View {
        NavigationStack {
            Form {
                Section("Období") {
                    HStack(spacing: GSpacing.s) {
                        quickRange("Tento měsíc", months: 0)
                        quickRange("3 měsíce", months: 3)
                        quickRange("Rok", months: 12)
                    }
                    .listRowInsets(EdgeInsets(top: GSpacing.s, leading: GSpacing.l, bottom: GSpacing.s, trailing: GSpacing.l))
                    Toggle("Od", isOn: $draft.useFrom.animation())
                    if draft.useFrom {
                        DatePicker("Datum od", selection: $draft.from, in: ...Date(), displayedComponents: .date)
                            .environment(\.locale, Locale(identifier: "cs_CZ"))
                    }
                    Toggle("Do", isOn: $draft.useTo.animation())
                    if draft.useTo {
                        DatePicker("Datum do", selection: $draft.to, in: ...Date(), displayedComponents: .date)
                            .environment(\.locale, Locale(identifier: "cs_CZ"))
                    }
                }
                Section {
                    HStack {
                        Text("Od")
                        TextField("0", text: $draft.minAmount).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text(Money.currencySymbol(currency)).foregroundStyle(Color.gTextSecondary)
                    }
                    HStack {
                        Text("Do")
                        TextField("Bez omezení", text: $draft.maxAmount).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text(Money.currencySymbol(currency)).foregroundStyle(Color.gTextSecondary)
                    }
                } header: {
                    Text("Částka")
                } footer: {
                    if let min = draft.minValue, let max = draft.maxValue, min > max {
                        Text("Částka od nesmí být vyšší než částka do.").foregroundStyle(Color.gError)
                    } else if draft.useFrom && draft.useTo && draft.from > draft.to {
                        Text("Datum od nesmí být pozdější než datum do.").foregroundStyle(Color.gError)
                    }
                }
                Section {
                    Button("Zrušit všechny filtry", role: .destructive) { draft = HistoryFilter() }
                }
            }
            .font(.gBody)
            .navigationTitle("Filtr transakcí")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Použít") { filter = draft; dismiss() }.disabled(!isValid).fontWeight(.semibold)
                }
            }
            .onAppear { draft = filter }
        }
    }

    private var isValid: Bool {
        if let min = draft.minValue, let max = draft.maxValue, min > max { return false }
        if draft.useFrom && draft.useTo && draft.from > draft.to { return false }
        return true
    }

    private func quickRange(_ title: String, months: Int) -> some View {
        Button {
            let cal = Calendar.current
            let now = Date()
            draft.useFrom = true
            draft.useTo = true
            draft.to = now
            if months == 0 {
                draft.from = cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now
            } else {
                draft.from = cal.date(byAdding: .month, value: -months, to: now) ?? now
            }
        } label: {
            Text(title).font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                .padding(.horizontal, GSpacing.m).frame(height: 32)
                .background(Color.gInteractiveWeak, in: Capsule())
        }
        .buttonStyle(.borderless)
    }
}
