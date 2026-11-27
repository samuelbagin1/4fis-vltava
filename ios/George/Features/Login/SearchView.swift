import SwiftUI

/// Search sheet from the Přehled header: transactions, accounts, cards and app features.
struct SearchView: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var scope: SearchScope = .all
    @State private var category: Category?
    @State private var path: [Route] = []
    @State private var recent = RecentSearches.shared
    @FocusState private var fieldFocused: Bool

    private let previewLimit = 4

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                searchBar
                scopeChips
                content
            }
            .background(Color.gBackground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .gRouteDestinations()
        }
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            fieldFocused = true
        }
    }

    private var results: SearchResults {
        SearchEngine.search(query, scope: scope, category: category, store: store)
    }

    private var isIdle: Bool {
        SearchEngine.fold(query).isEmpty && category == nil
    }

    // MARK: Header

    private var searchBar: some View {
        HStack(spacing: GSpacing.m) {
            HStack(spacing: GSpacing.s) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.gTextSecondary)
                TextField("Hledat transakce, účty a funkce", text: $query)
                    .font(.gBody)
                    .foregroundStyle(Color.gTextPrimary)
                    .focused($fieldFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit { recent.add(query) }
                if !query.isEmpty {
                    Button { query = ""; fieldFocused = true } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Color.gBorder)
                    }
                    .accessibilityLabel("Vymazat text")
                }
            }
            .padding(.horizontal, GSpacing.m)
            .frame(height: 44)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: GRadius.large, style: .continuous)
                    .stroke(fieldFocused ? Color.gInteractive : Color.gDivider, lineWidth: fieldFocused ? 1.5 : 1)
            )

            Button("Zrušit") { dismiss() }
                .font(.gBodyMedium)
                .foregroundStyle(Color.gInteractive)
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.l)
        .padding(.bottom, GSpacing.m)
    }

    private var scopeChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: GSpacing.s) {
                if let category {
                    Button {
                        withAnimation(.snappy) { self.category = nil; scope = .all }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: category.icon).font(.system(size: 12, weight: .semibold))
                            Text(category.title)
                            Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                        }
                        .chip(selected: true)
                    }
                    .buttonStyle(GPressStyle())
                    .accessibilityLabel("Zrušit filtr \(category.title)")
                } else {
                    ForEach(SearchScope.allCases) { s in
                        Button {
                            withAnimation(.snappy) { scope = s }
                        } label: {
                            Text(s.rawValue).chip(selected: scope == s)
                        }
                        .buttonStyle(GPressStyle())
                    }
                }
            }
            .padding(.horizontal, GSpacing.l)
        }
        .scrollIndicators(.hidden)
        .padding(.bottom, GSpacing.m)
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.xl) {
                if isIdle {
                    idleContent
                } else {
                    let r = results
                    if r.isEmpty {
                        emptyState
                    } else {
                        resultSections(r)
                    }
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.s)
            .padding(.bottom, GSpacing.xxxl)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    @ViewBuilder private var idleContent: some View {
        if !recent.items.isEmpty {
            VStack(alignment: .leading, spacing: GSpacing.s) {
                GSectionHeader(title: "Poslední hledání", action: "Vymazat") {
                    withAnimation { recent.clear() }
                }
                VStack(spacing: 0) {
                    ForEach(Array(recent.items.enumerated()), id: \.element) { i, item in
                        if i > 0 { Divider().overlay(Color.gDivider) }
                        HStack(spacing: GSpacing.m) {
                            Button { query = item } label: {
                                HStack(spacing: GSpacing.m) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundStyle(Color.gTextSecondary)
                                        .frame(width: 28)
                                    Text(item).font(.gBody).foregroundStyle(Color.gTextPrimary)
                                    Spacer()
                                }
                                .padding(.vertical, GSpacing.m)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Button { withAnimation { recent.remove(item) } } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Color.gBorder)
                                    .frame(width: 32, height: 32)
                            }
                            .accessibilityLabel("Odebrat \(item)")
                        }
                    }
                }
                .padding(.horizontal, GSpacing.l)
                .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
                .gCardShadow()
            }
        }

        VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Zkuste vyhledat")
            FlowChips(items: SearchEngine.suggestions) { s in
                Button { query = s } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .semibold))
                        Text(s)
                    }
                    .chip(selected: false)
                }
                .buttonStyle(GPressStyle())
            }
        }

        VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Procházet podle kategorie")
            FlowChips(items: Category.allCases.filter { c in store.transactions.contains { $0.category == c } }) { c in
                Button {
                    withAnimation(.snappy) { category = c; scope = .transactions }
                    fieldFocused = false
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: c.icon)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.gAccent(c.accent))
                        Text(c.title)
                    }
                    .chip(selected: false)
                }
                .buttonStyle(GPressStyle())
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: GSpacing.m) {
            GIconCircle(icon: "magnifyingglass", size: 64)
            Text("Nic jsme nenašli")
                .font(.gHeadline).foregroundStyle(Color.gTextPrimary)
            Text("Zkuste jiný výraz, třeba název obchodníka, částku, variabilní symbol nebo funkci jako „platba“ či „limit“.")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                .multilineTextAlignment(.center)
            if scope != .all && category == nil {
                GPillButton(title: "Hledat ve všem") { withAnimation(.snappy) { scope = .all } }
                    .padding(.top, GSpacing.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, GSpacing.xxxl)
        .padding(.horizontal, GSpacing.l)
    }

    @ViewBuilder private func resultSections(_ r: SearchResults) -> some View {
        let preview = scope == .all && category == nil

        if !r.features.isEmpty {
            section(title: "Funkce", total: r.features.count, preview: preview, target: .features) {
                ForEach(Array(limited(r.features, preview).enumerated()), id: \.element.id) { i, f in
                    if i > 0 { Divider().overlay(Color.gDivider) }
                    Button { open(f) } label: {
                        HStack(spacing: GSpacing.m) {
                            GIconCircle(icon: f.icon, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                                Text(f.subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                        }
                        .padding(.vertical, GSpacing.m)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        if !r.accounts.isEmpty {
            section(title: "Účty", total: r.accounts.count, preview: preview, target: .accounts) {
                ForEach(Array(limited(r.accounts, preview).enumerated()), id: \.element.id) { i, a in
                    if i > 0 { Divider().overlay(Color.gDivider) }
                    Button { push(.account(a.id)) } label: {
                        HStack(spacing: GSpacing.m) {
                            GIconCircle(icon: accountIcon(a.kind), accent: .gAccent(a.accent), size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                                Text(a.number).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                            Spacer(minLength: GSpacing.s)
                            Text(Money.format(a.balance, currency: a.currency))
                                .font(.inter(15, .semibold)).foregroundStyle(Color.gTextPrimary)
                        }
                        .padding(.vertical, GSpacing.m)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        if !r.cards.isEmpty {
            section(title: "Karty", total: r.cards.count, preview: preview, target: .cards) {
                ForEach(Array(limited(r.cards, preview).enumerated()), id: \.element.id) { i, c in
                    if i > 0 { Divider().overlay(Color.gDivider) }
                    Button { push(.card(c.id)) } label: {
                        HStack(spacing: GSpacing.m) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color.gAccent(c.accent))
                                .frame(width: 36, height: 24)
                                .overlay(alignment: .bottomTrailing) {
                                    Circle().fill(.white.opacity(0.7)).frame(width: 7, height: 7).padding(3)
                                }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                                Text("•••• \(c.last4) · platnost \(c.expiry)")
                                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                            Spacer(minLength: GSpacing.s)
                            if c.blocked { GStatusBadge(text: "Zablokovaná", kind: .alert) }
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                        }
                        .padding(.vertical, GSpacing.m)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        if !r.transactions.isEmpty {
            section(title: category?.title ?? "Transakce", total: r.transactions.count, preview: preview, target: .transactions) {
                ForEach(Array(limited(r.transactions, preview).enumerated()), id: \.element.id) { i, t in
                    if i > 0 { Divider().overlay(Color.gDivider) }
                    Button { push(.transaction(t.id)) } label: {
                        GTransactionRow(transaction: t, subtitle: transactionSubtitle(t))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func section<Rows: View>(title: String, total: Int, preview: Bool, target: SearchScope,
                                     @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            if preview && total > previewLimit {
                GSectionHeader(title: title, action: "Zobrazit vše (\(total))") {
                    withAnimation(.snappy) { scope = target }
                }
            } else {
                GSectionHeader(title: "\(title) (\(total))")
            }
            VStack(spacing: 0) { rows() }
                .padding(.horizontal, GSpacing.l)
                .padding(.vertical, GSpacing.xs)
                .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
                .gCardShadow()
        }
    }

    // MARK: Helpers

    private func limited<T>(_ items: [T], _ preview: Bool) -> [T] {
        preview ? Array(items.prefix(previewLimit)) : items
    }

    private func transactionSubtitle(_ t: Transaction) -> String {
        var parts = [t.date.gDayTitle]
        let q = SearchEngine.fold(query)
        if !q.isEmpty, let vs = t.variableSymbol, SearchEngine.fold(vs).contains(q) {
            parts.append("VS \(vs)")
        } else if !q.isEmpty, let m = t.message, SearchEngine.fold(m).contains(q) {
            parts.append(m)
        } else {
            parts.append(t.category.title)
        }
        return parts.joined(separator: " · ")
    }

    private func accountIcon(_ kind: Account.Kind) -> String {
        switch kind {
        case .current: return "building.columns.fill"
        case .savings: return "banknote.fill"
        case .credit: return "creditcard.fill"
        case .pension: return "umbrella.fill"
        case .investment: return "chart.line.uptrend.xyaxis"
        }
    }

    private func push(_ route: Route) {
        recent.add(query)
        fieldFocused = false
        path.append(route)
    }

    private func open(_ feature: SearchFeature) {
        recent.add(query)
        fieldFocused = false
        switch feature.action {
        case .push(let route):
            path.append(route)
        case .tab(let tab):
            router.tab = tab
            router.sheet = nil
        case .sheet(let next):
            router.sheet = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { router.sheet = next }
        }
    }
}

// MARK: - Chips

private extension View {
    func chip(selected: Bool) -> some View {
        self
            .font(.gCaptionMedium)
            .foregroundStyle(selected ? Color.white : Color.gInteractive)
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(selected ? Color.gInteractive : Color.gSurface, in: Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : Color.gDivider, lineWidth: 1))
    }
}

/// Wrapping row of chips.
private struct FlowChips<Item: Hashable, ChipView: View>: View {
    var items: [Item]
    @ViewBuilder var chip: (Item) -> ChipView

    var body: some View {
        FlowLayout(spacing: GSpacing.s) {
            ForEach(items, id: \.self) { chip($0) }
        }
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let isFirst = rows[rows.count - 1].indices.isEmpty
            rows[rows.count - 1].indices.append(i)
            rows[rows.count - 1].width += isFirst ? size.width : size.width + spacing
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}
