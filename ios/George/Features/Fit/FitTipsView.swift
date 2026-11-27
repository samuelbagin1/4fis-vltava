import SwiftUI

// Tipy od George: store tips plus tips computed from spending, with dismiss and "Užitečné" feedback.

enum FitTips {
    static func all(store: BankStore) -> [Tip] {
        var tips = store.tips
        let month = store.fitMonth(offset: 0)
        if let top = month.sorted.first, month.spending > 0 {
            let share = top.amount.fitDouble / month.spending.fitDouble * 100
            tips.append(Tip(id: "fit-top-\(top.category.rawValue)",
                            title: "Nejvíc utrácíte za \(top.category.title.lowercased())",
                            text: "Tento měsíc to je \(FitFormat.kc(top.amount)), tedy \(FitFormat.percent(share)) všech výdajů.",
                            status: share > 50 ? .warning : .ok))
        }
        tips.append(Tip(id: "fit-platim-sporim", title: "Platím a spořím",
                        text: "Zaokrouhlujte platby kartou nahoru a rozdíl posílejte na spoření. Za měsíc se tak bez námahy nasbírají stovky korun.",
                        status: .ok))
        tips.append(Tip(id: "fit-moneyback", title: "Moneyback",
                        text: "Nakupujte u partnerů přes nabídky v Georgi a část zaplacené částky vám vrátíme na účet.",
                        status: .ok))
        tips.append(Tip(id: "fit-volame", title: "Ověřte si, že voláme opravdu my",
                        text: "Když vám někdo volá jménem banky, v Georgi hned uvidíte, jestli jde opravdu o nás. Nikdy nikomu nesdělujte PIN ani kódy.",
                        status: .warning))
        return tips
    }
}

struct FitTipCard: View {
    var tip: Tip
    private let prefs = FitPrefs.shared

    var body: some View {
        let status = FitStatus(tip.status)
        let useful = prefs.usefulTips.contains(tip.id)
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(status == .ok ? Color.gInteractive : status.color)
                    .frame(width: 36, height: 36)
                    .background((status == .ok ? Color.gInteractive : status.color).opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(tip.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text(tip.text).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button {
                    withAnimation { prefs.dismiss(tip.id) }
                } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Color.gTextSecondary)
                        .frame(width: 28, height: 28).background(Color.gBackground, in: Circle())
                }
                .accessibilityLabel("Skrýt tip")
            }
            HStack(spacing: GSpacing.s) {
                Button {
                    withAnimation { prefs.toggleUseful(tip.id) }
                } label: {
                    Label(useful ? "Užitečné" : "Užitečné?", systemImage: useful ? "hand.thumbsup.fill" : "hand.thumbsup")
                        .font(.gCaptionMedium)
                        .foregroundStyle(useful ? .white : Color.gInteractive)
                        .padding(.horizontal, GSpacing.m)
                        .frame(height: 32)
                        .background(useful ? Color.gInteractive : Color.gInteractiveWeak, in: Capsule())
                }
                .buttonStyle(GPressStyle())
                if useful {
                    Text("Děkujeme za zpětnou vazbu").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                        .transition(.opacity)
                }
                Spacer()
            }
            .padding(.leading, 48)
        }
        .gCard()
        .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
    }
}

struct FitTipsView: View {
    @Environment(BankStore.self) private var store
    private let prefs = FitPrefs.shared

    var body: some View {
        let all = FitTips.all(store: store)
        let visible = all.filter { !prefs.dismissedTips.contains($0.id) }
        let hidden = all.count - visible.count
        FitBlueScreen(title: "Tipy od George", subtitle: "Tipy pro vaše finanční zdraví") {
            if visible.isEmpty {
                VStack(spacing: GSpacing.m) {
                    FitStatusIcon(status: .ok, size: 56)
                    Text("Všechny tipy máte přečtené").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text("Nové tipy vám pošleme, jakmile pro vás něco najdeme.")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .gCard(padding: GSpacing.xl)
            }
            ForEach(visible) { FitTipCard(tip: $0) }
            if hidden > 0 {
                Button {
                    withAnimation { prefs.restoreTips() }
                } label: {
                    Text("Zobrazit skryté tipy (\(hidden))").font(.gButton).foregroundStyle(Color.gInteractive)
                        .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                }
            }
        }
    }
}
