import SwiftUI

// MARK: Tipy od George

struct PrehledTipsSection: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    var prefs: PrehledPreferences

    var body: some View {
        let tips = store.tips.filter { !prefs.dismissedTips.contains($0.id) }
        if !tips.isEmpty {
            VStack(alignment: .leading, spacing: GSpacing.m) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Tipy od George").font(.gSection).foregroundStyle(Color.gTextPrimary)
                    Spacer()
                    Button("Finanční zdraví") { router.tab = .fit }
                        .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                }
                .padding(.horizontal, GSpacing.xs)

                ScrollView(.horizontal) {
                    HStack(spacing: GSpacing.m) {
                        ForEach(tips) { tip in
                            card(tip)
                                .containerRelativeFrame(.horizontal) { length, _ in tips.count > 1 ? length - 64 : length - 32 }
                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        }
                    }
                    .padding(.horizontal, GSpacing.l)
                    .padding(.vertical, GSpacing.xs)
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
                .padding(.horizontal, -GSpacing.l)
            }
        }
    }

    private func card(_ tip: Tip) -> some View {
        let (icon, color): (String, Color) = switch tip.status {
        case .ok: ("checkmark.circle.fill", .gSuccess)
        case .warning: ("exclamationmark.triangle.fill", .gWarning)
        case .alert: ("exclamationmark.circle.fill", .gError)
        }
        return VStack(alignment: .leading, spacing: GSpacing.s) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 36, height: 36)
                    .background(color.opacity(0.12), in: Circle())
                Text(tip.title)
                    .font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 7)
                Button {
                    withAnimation(.snappy) { _ = prefs.dismissedTips.insert(tip.id) }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.gTextSecondary)
                        .frame(width: 28, height: 28)
                        .background(Color.gBackground, in: Circle())
                }
                .accessibilityLabel("Skrýt tip")
            }
            Text(tip.text)
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                .lineLimit(3, reservesSpace: true)
            Button { router.tab = .fit } label: {
                HStack(spacing: 4) {
                    Text("Zjistit více")
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                }
                .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
            }
            .padding(.top, GSpacing.xxs)
        }
        .gCard()
    }
}

// MARK: Moneyback

struct PrehledMoneybackCard: View {
    @Environment(Router.self) private var router

    var body: some View {
        Button { router.tab = .extra } label: {
            HStack(alignment: .center, spacing: GSpacing.l) {
                VStack(alignment: .leading, spacing: GSpacing.s) {
                    Text("MONEYBACK")
                        .font(.inter(11, .bold)).kerning(0.8)
                        .foregroundStyle(Color.gCarrot)
                    Text("Získejte zpět až 10 %")
                        .font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text("Plaťte kartou u partnerů a část peněz se vám vrátí na účet.")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text("Zobrazit nabídky")
                        Image(systemName: "arrow.right").font(.system(size: 12, weight: .semibold))
                    }
                    .font(.gCaptionMedium)
                    .foregroundStyle(Color.gInteractive)
                    .padding(.horizontal, GSpacing.l)
                    .frame(height: GSize.button)
                    .background(Color.gInteractiveWeak, in: Capsule())
                    .padding(.top, GSpacing.xs)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                ZStack {
                    Circle().fill(Color.gCarrot.opacity(0.12)).frame(width: 76, height: 76)
                    Image(systemName: "gift.fill").font(.system(size: 32, weight: .semibold)).foregroundStyle(Color.gCarrot)
                    Text("%")
                        .font(.inter(13, .bold)).foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Color.gRose, in: Circle())
                        .offset(x: 28, y: -26)
                }
            }
            .gCard()
        }
        .buttonStyle(GPressStyle())
    }
}

// MARK: Poslední pohyby

struct PrehledRecentSection: View {
    @Environment(BankStore.self) private var store
    @State private var prefs = PrehledPreferences.shared

    var body: some View {
        let recent = store.prehledRecent(5)
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("Poslední pohyby").font(.gSection).foregroundStyle(Color.gTextPrimary)
                Spacer()
                NavigationLink(value: Route.account(store.mainAccount.id)) {
                    Text("Zobrazit vše").font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                }
            }
            .padding(.horizontal, GSpacing.xs)

            VStack(spacing: 0) {
                ForEach(Array(recent.enumerated()), id: \.element.id) { i, t in
                    NavigationLink(value: Route.transaction(t.id)) {
                        GTransactionRow(transaction: t, subtitle: subtitle(t))
                    }
                    .buttonStyle(.plain)
                    if i < recent.count - 1 { Divider().overlay(Color.gDivider).padding(.leading, 52) }
                }
            }
            .gCard(padding: GSpacing.l)
        }
    }

    private func subtitle(_ t: Transaction) -> String {
        let account = store.account(t.accountId).map { prefs.displayName($0) }
        let day = t.date.gDayTitle
        if t.accountId != store.mainAccount.id, let account { return "\(day) · \(account)" }
        return "\(day) · \(t.category.title)"
    }
}
