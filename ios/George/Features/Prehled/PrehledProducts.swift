import SwiftUI

extension Account.Kind {
    /// SF Symbol for the round product icon.
    var prehledIcon: String {
        switch self {
        case .current: return "banknote"
        case .savings: return "building.columns"
        case .credit: return "creditcard"
        case .pension: return "umbrella"
        case .investment: return "chart.line.uptrend.xyaxis"
        }
    }

    var prehledBalanceLabel: String {
        switch self {
        case .current: return "Disponibilní zůstatek"
        case .savings: return "Zůstatek"
        case .credit: return "Vyčerpáno"
        case .pension: return "Naspořeno"
        case .investment: return "Aktuální hodnota"
        }
    }
}

/// One product card on Přehled: 4pt accent strip, name, big balance, pill action, ••• menu, round tinted icon.
struct PrehledProductCard: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    var account: Account
    var prefs: PrehledPreferences
    var onRename: () -> Void
    var onColor: () -> Void
    var onHide: () -> Void
    var onCopy: () -> Void

    private var accent: Color { .gAccent(prefs.accent(account)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            accent.frame(height: 4)

            VStack(alignment: .leading, spacing: GSpacing.l) {
                NavigationLink(value: Route.account(account.id)) {
                    top
                }
                .buttonStyle(.plain)

                actions
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.l)
            .padding(.bottom, GSpacing.m)
        }
        .background(Color.gSurface)
        .clipShape(RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
        .gCardShadow()
        .contextMenu { menuItems }
    }

    private var top: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(prefs.displayName(account))
                        .font(.gHeadline)
                        .foregroundStyle(Color.gTextPrimary)
                        .lineLimit(1)
                    Text(account.number)
                        .font(.gCaption)
                        .foregroundStyle(Color.gTextSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: GSpacing.s)
                GIconCircle(icon: account.kind.prehledIcon, accent: accent, size: 40)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(account.kind.prehledBalanceLabel)
                    .font(.gSmall)
                    .foregroundStyle(Color.gTextSecondary)
                balance
                detailLine
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var balance: some View {
        switch account.kind {
        case .credit:
            GAmountText(value: account.balance < 0 ? -account.balance : account.balance,
                        currency: account.currency, size: 28, color: .gTextPrimary)
        case .current, .savings:
            GAmountText(value: account.balance, currency: account.currency, size: 28,
                        color: account.balance > 0 ? .gSuccess : .gTextPrimary)
        case .pension, .investment:
            GAmountText(value: account.balance, currency: account.currency, size: 28, color: .gTextPrimary)
        }
    }

    @ViewBuilder
    private var detailLine: some View {
        switch account.kind {
        case .credit:
            HStack(spacing: 4) {
                Text("Dostupný limit")
                Text(Money.format(store.prehledAvailableCredit(account), currency: account.currency))
                    .foregroundStyle(Color.gTextPrimary).fontWeight(.semibold)
            }
            .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            .padding(.top, 2)
        case .investment:
            if let change = store.prehledInvestmentChange(account) {
                HStack(spacing: 4) {
                    Image(systemName: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 11, weight: .bold))
                    Text("\(change >= 0 ? "+" : "\u{2212}")\(percentText(change)) %")
                    Text("od začátku").foregroundStyle(Color.gTextSecondary)
                }
                .font(.gCaptionMedium)
                .foregroundStyle(change >= 0 ? Color.gSuccess : Color.gError)
                .padding(.top, 2)
            }
        case .pension:
            Text("Státní příspěvek je aktivní")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary).padding(.top, 2)
        default:
            EmptyView()
        }
    }

    private func percentText(_ d: Decimal) -> String {
        let v = NSDecimalNumber(decimal: d < 0 ? -d : d).doubleValue
        return String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }

    private var actions: some View {
        HStack {
            if account.kind == .investment {
                GPillButton(title: "Najdi a kup", icon: "magnifyingglass") { router.tab = .investice }
            } else {
                GPillButton(title: "Nová platba", icon: "arrow.up.right") {
                    router.sheet = .newPayment(accountId: account.id)
                }
            }
            Spacer()
            Menu { menuItems } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color.gInteractive)
                    .frame(width: 40, height: 36)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Další možnosti")
        }
    }

    @ViewBuilder
    private var menuItems: some View {
        Button { onRename() } label: { Label("Přejmenovat", systemImage: "pencil") }
        Button { onColor() } label: { Label("Změnit barvu", systemImage: "paintpalette") }
        Button { onHide() } label: { Label("Skrýt z přehledu", systemImage: "eye.slash") }
        Divider()
        Button { onCopy() } label: { Label("Kopírovat číslo účtu", systemImage: "doc.on.doc") }
        if !account.iban.isEmpty {
            ShareLink(item: "\(prefs.displayName(account))\n\(account.owner)\nIBAN: \(account.iban)\nČíslo účtu: \(account.number)") {
                Label("Sdílet IBAN", systemImage: "square.and.arrow.up")
            }
        }
    }
}

/// Color picker for a product accent.
struct PrehledColorSheet: View {
    @Environment(\.dismiss) private var dismiss
    var account: Account
    var prefs: PrehledPreferences

    static let palette = ["indigo", "lila", "lavender", "rose", "carrot", "honey", "lime", "forest", "teal", "stone", "brand"]

    var body: some View {
        let selected = prefs.accent(account)
        NavigationStack {
            VStack(alignment: .leading, spacing: GSpacing.xl) {
                // Preview strip
                VStack(alignment: .leading, spacing: 0) {
                    Color.gAccent(selected).frame(height: 4)
                    HStack {
                        Text(prefs.displayName(account)).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        Spacer()
                        GIconCircle(icon: account.kind.prehledIcon, accent: .gAccent(selected), size: 36)
                    }
                    .padding(GSpacing.l)
                }
                .background(Color.gSurface)
                .clipShape(RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                .gCardShadow()

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: GSpacing.m), count: 6), spacing: GSpacing.m) {
                    ForEach(Self.palette, id: \.self) { name in
                        Button {
                            withAnimation(.snappy) { prefs.colors[account.id] = name == account.accent ? nil : name }
                        } label: {
                            Circle()
                                .fill(Color.gAccent(name))
                                .frame(width: 40, height: 40)
                                .overlay {
                                    if name == selected {
                                        Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                                    }
                                }
                                .overlay(Circle().stroke(Color.gTextPrimary.opacity(name == selected ? 0.35 : 0), lineWidth: 3).padding(-4))
                        }
                        .buttonStyle(GPressStyle())
                        .accessibilityLabel(name)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(GSpacing.l)
            .background(Color.gBackground)
            .navigationTitle("Změnit barvu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } }
                if prefs.colors[account.id] != nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Původní") { withAnimation { prefs.colors[account.id] = nil } }
                    }
                }
            }
        }
    }
}
