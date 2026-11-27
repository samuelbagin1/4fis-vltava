import SwiftUI

/// Local sheets opened from the Přehled screen.
enum PrehledSheet: Identifiable, Hashable {
    case breakdown(PrehledBreakdownMode, Category?)
    case edit
    case scan
    case envelopes
    case color(accountId: String)
    case terminal

    var id: String {
        switch self {
        case .breakdown(let m, let c): return "breakdown-\(m.rawValue)-\(c?.rawValue ?? "")"
        case .edit: return "edit"
        case .scan: return "scan"
        case .envelopes: return "envelopes"
        case .color(let id): return "color-\(id)"
        case .terminal: return "terminal"
        }
    }
}

/// Small feedback banner at the bottom ("Číslo účtu zkopírováno", "Produkt skryt" + Zpět).
struct PrehledToast: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var icon: String = "checkmark.circle.fill"
    var undoAccountId: String? = nil
}

private struct PrehledOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct PrehledView: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    @State private var prefs = PrehledPreferences.shared
    @State private var sheet: PrehledSheet?
    @State private var toast: PrehledToast?
    @State private var renaming: Account?
    @State private var renameText = ""
    @State private var scrollOffset: CGFloat = 0
    /// Transaction pushed after the terminal demo ("Zobrazit účtenku").
    @State private var receiptTransactionId: String?

    /// 0 = big header fully visible, 1 = collapsed into the compact bar.
    private var collapse: CGFloat { min(max(-scrollOffset / 56, 0), 1) }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                    .background(GeometryReader { g in
                        Color.clear.preference(key: PrehledOffsetKey.self, value: g.frame(in: .named("prehled")).minY)
                    })
                content
                    .padding(.horizontal, GSpacing.l)
                    .padding(.top, GSpacing.xl)
                    .padding(.bottom, 140)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gBackground,
                                in: UnevenRoundedRectangle(topLeadingRadius: GRadius.card, topTrailingRadius: GRadius.card, style: .continuous))
            }
        }
        .coordinateSpace(.named("prehled"))
        .onPreferenceChange(PrehledOffsetKey.self) { scrollOffset = $0 }
        .scrollIndicators(.hidden)
        .refreshable {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            prefs.lastRefresh = Date()
        }
        .background(alignment: .top) {
            VStack(spacing: 0) { Color.gBrand.frame(height: 500); Color.gBackground }.ignoresSafeArea()
        }
        .overlay(alignment: .top) { compactBar }
        .overlay(alignment: .bottom) { toastView }
        .toolbar(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .sheet(item: $sheet) { s in sheetContent(s) }
        .navigationDestination(item: $receiptTransactionId) { id in TransactionDetailView(transactionId: id) }
        .alert("Přejmenovat produkt", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Název produktu", text: $renameText)
            Button("Uložit") {
                if let a = renaming {
                    prefs.rename(a.id, to: renameText)
                    show(PrehledToast(text: "Název uložen"))
                }
                renaming = nil
            }
            if let a = renaming, prefs.names[a.id] != nil {
                Button("Obnovit původní název") { prefs.rename(a.id, to: ""); renaming = nil }
            }
            Button("Zrušit", role: .cancel) { renaming = nil }
        } message: {
            if let a = renaming { Text("Původní název: \(a.name)") }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            Text("Přehled")
                .font(.gLargeTitle)
                .foregroundStyle(.white)
                .opacity(1 - collapse)
            Spacer()
            headerButtons(size: 40)
                .opacity(1 - collapse)
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.s)
        .padding(.bottom, GSpacing.xl)
        .frame(maxWidth: .infinity)
        .background(Color.gBrand)
    }

    private func headerButtons(size: CGFloat) -> some View {
        HStack(spacing: GSpacing.s) {
            Button { router.sheet = .search } label: { headerCircle(Image(systemName: "magnifyingglass"), size: size) }
                .buttonStyle(GPressStyle())
                .accessibilityLabel("Hledat")
            NavigationLink(value: Route.cards) { headerCircle(Image(systemName: "creditcard"), size: size) }
                .buttonStyle(GPressStyle())
                .accessibilityLabel("Karty")
            Button { router.sheet = .profil } label: {
                Text(store.customer.initials)
                    .font(.inter(size * 0.36, .semibold))
                    .foregroundStyle(Color.gBrand)
                    .frame(width: size, height: size)
                    .background(.white, in: Circle())
                    .overlay(alignment: .topTrailing) {
                        if store.messages.contains(where: \.unread) {
                            Circle().fill(Color.gRose).frame(width: size * 0.26, height: size * 0.26)
                                .overlay(Circle().stroke(Color.gBrand, lineWidth: 2))
                                .offset(x: 1, y: -1)
                        }
                    }
            }
            .buttonStyle(GPressStyle())
            .accessibilityLabel("Profil")
        }
    }

    private func headerCircle(_ image: Image, size: CGFloat) -> some View {
        image
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(.white.opacity(0.18), in: Circle())
    }

    /// Compact inline bar that fades in once the big title scrolls away.
    private var compactBar: some View {
        HStack {
            Text("Přehled").font(.inter(17, .semibold)).foregroundStyle(.white)
            Spacer()
            headerButtons(size: 32)
        }
        .padding(.horizontal, GSpacing.l)
        .frame(height: 48)
        .frame(maxWidth: .infinity)
        .background(Color.gBrand.ignoresSafeArea(edges: .top))
        .opacity(collapse)
        .allowsHitTesting(collapse > 0.6)
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        VStack(alignment: .leading, spacing: GSpacing.xl) {
            PrehledSummaryRow(sheet: $sheet)
                .padding(.horizontal, -GSpacing.l)

            PrehledQuickActionsRow(prefs: prefs, sheet: $sheet)

            PrehledTerminalCard { sheet = .terminal }

            productsSection

            PrehledTipsSection(prefs: prefs)

            PrehledMoneybackCard()

            PrehledRecentSection()

            Button { sheet = .edit } label: {
                HStack(spacing: GSpacing.s) {
                    Image(systemName: "slider.horizontal.3")
                    Text("Upravit přehled")
                }
                .font(.gButton)
                .foregroundStyle(Color.gInteractive)
                .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                .background(Color.gSurface, in: Capsule())
            }
            .buttonStyle(GPressStyle())
        }
    }

    private var productsSection: some View {
        let visible = prefs.visible(store.accounts)
        return VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("Vaše produkty").font(.gSection).foregroundStyle(Color.gTextPrimary)
                Spacer()
                Button("Upravit") { sheet = .edit }
                    .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
            }
            .padding(.horizontal, GSpacing.xs)

            ForEach(visible) { account in
                PrehledProductCard(
                    account: account,
                    prefs: prefs,
                    onRename: { renameText = prefs.displayName(account); renaming = account },
                    onColor: { sheet = .color(accountId: account.id) },
                    onHide: {
                        withAnimation(.snappy) { prefs.setHidden(true, account.id) }
                        show(PrehledToast(text: "Produkt skryt z přehledu", icon: "eye.slash.fill", undoAccountId: account.id))
                    },
                    onCopy: {
                        UIPasteboard.general.string = account.number
                        show(PrehledToast(text: "Číslo účtu zkopírováno", icon: "doc.on.doc.fill"))
                    })
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            if !prefs.hidden.isEmpty {
                Button { sheet = .edit } label: {
                    Text(hiddenLabel(prefs.hidden.count))
                        .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, GSpacing.s)
                }
            }

            TimelineView(.periodic(from: .now, by: 30)) { context in
                HStack(spacing: 6) {
                    Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .semibold))
                    Text(refreshLabel(now: context.date))
                }
                .font(.gSmall)
                .foregroundStyle(Color.gTextSecondary)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func hiddenLabel(_ n: Int) -> String {
        switch n {
        case 1: return "1 skrytý produkt"
        case 2...4: return "\(n) skryté produkty"
        default: return "\(n) skrytých produktů"
        }
    }

    private func refreshLabel(now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(prefs.lastRefresh) / 60)
        if minutes < 1 { return "Aktualizováno před chvílí" }
        if minutes < 60 { return "Aktualizováno před \(minutes) min" }
        return "Aktualizováno v \(prefs.lastRefresh.gTime)"
    }

    // MARK: Sheets and toast

    @ViewBuilder
    private func sheetContent(_ s: PrehledSheet) -> some View {
        switch s {
        case .breakdown(let mode, let category):
            PrehledBreakdownSheet(mode: mode, initialCategory: category)
        case .edit:
            PrehledEditSheet(prefs: prefs)
        case .scan:
            PrehledScanSheet { accountId in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { router.sheet = .newPayment(accountId: accountId) }
            }
        case .envelopes:
            PrehledEnvelopesSheet(prefs: prefs)
        case .color(let id):
            if let account = store.account(id) {
                PrehledColorSheet(account: account, prefs: prefs)
                    .presentationDetents([.height(360)])
            }
        case .terminal:
            PrehledTerminalSheet { id in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { receiptTransactionId = id }
            }
        }
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            HStack(spacing: GSpacing.s) {
                Image(systemName: toast.icon).foregroundStyle(Color.gHoney)
                Text(toast.text).font(.gCaptionMedium).foregroundStyle(.white)
                if let id = toast.undoAccountId {
                    Spacer(minLength: GSpacing.s)
                    Button("Zpět") {
                        withAnimation(.snappy) { prefs.setHidden(false, id) }
                        withAnimation { self.toast = nil }
                    }
                    .font(.gCaptionMedium).foregroundStyle(Color.gFocus)
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.m)
            .background(Color.gNavy, in: Capsule())
            .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
            .padding(.horizontal, GSpacing.l)
            .padding(.bottom, 100)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .id(toast.id)
        }
    }

    private func show(_ t: PrehledToast) {
        withAnimation(.snappy) { toast = t }
        let id = t.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if toast?.id == id { withAnimation(.snappy) { toast = nil } }
        }
    }
}
