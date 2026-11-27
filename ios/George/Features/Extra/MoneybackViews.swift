import SwiftUI

/// Summary card on the Extra tab: earned this month plus a horizontal strip of offers.
struct MoneybackSummaryCard: View {
    @Environment(BankStore.self) private var store
    private var extra: ExtraStore { ExtraStore.shared }

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            NavigationLink { MoneybackListView() } label: {
                HStack(alignment: .center, spacing: GSpacing.m) {
                    GIconCircle(icon: "arrow.uturn.backward.circle.fill", accent: .gForest, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Vráceno za \(Date().gMonthName)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        GAmountText(value: extra.totalEarned(store: store), size: 24, color: .gSuccess)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(extra.activeCount) aktivní").font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ScrollView(.horizontal) {
                HStack(spacing: GSpacing.m) {
                    ForEach(extra.offers.prefix(6)) { offer in
                        NavigationLink { MoneybackDetailView(offerId: offer.id) } label: {
                            MoneybackTile(offer: offer)
                        }
                        .buttonStyle(GPressStyle())
                    }
                }
                .padding(.vertical, GSpacing.xs)
            }
            .scrollIndicators(.hidden)

            NavigationLink { MoneybackListView() } label: {
                Text("Zobrazit všech \(extra.offers.count) nabídek")
                    .font(.gCaptionMedium)
                    .foregroundStyle(Color.gInteractive)
                    .frame(maxWidth: .infinity, minHeight: GSize.button)
                    .background(Color.gInteractiveWeak, in: Capsule())
            }
            .buttonStyle(GPressStyle())
        }
        .gCard()
    }
}

/// Small offer tile for the horizontal strip.
struct MoneybackTile: View {
    var offer: MoneybackOffer

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            HStack {
                GIconCircle(icon: offer.icon, accent: .gAccent(offer.accent), size: 34)
                Spacer()
                if offer.activated {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.gSuccess)
                }
            }
            Text(offer.percentText).font(.inter(22, .bold)).foregroundStyle(Color.gTextPrimary)
            Text(offer.merchant).font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary).lineLimit(1)
        }
        .padding(GSpacing.m)
        .frame(width: 118, alignment: .leading)
        .background(Color.gBackground, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
    }
}

/// Full list with filters and activate buttons.
struct MoneybackListView: View {
    @Environment(BankStore.self) private var store
    private var extra: ExtraStore { ExtraStore.shared }
    @State private var filter = "Vše"

    private var filters: [String] {
        ["Vše", "Aktivované", "Online"] + Array(Set(extra.offers.map(\.category))).sorted()
    }

    private var visible: [MoneybackOffer] {
        switch filter {
        case "Vše": return extra.offers
        case "Aktivované": return extra.offers.filter(\.activated)
        case "Online": return extra.offers.filter(\.online)
        default: return extra.offers.filter { $0.category == filter }
        }
    }

    var body: some View {
        ExtraScreen(title: "Moneyback", subtitle: "Nakupujte kartou České spořitelny a část peněz dostanete zpět.") {
            HStack(spacing: GSpacing.l) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Vráceno za \(Date().gMonthName)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    GAmountText(value: extra.totalEarned(store: store), size: 26, color: .gSuccess)
                    Text("Peníze pošleme na účet do 10. dne příštího měsíce.")
                        .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                }
                Spacer()
            }
            .gCard()

            ScrollView(.horizontal) {
                HStack(spacing: GSpacing.s) {
                    ForEach(filters, id: \.self) { f in
                        ExtraChip(title: f, selected: filter == f) { filter = f }
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)

            if visible.isEmpty {
                VStack(spacing: GSpacing.s) {
                    Image(systemName: "tag").font(.system(size: 28)).foregroundStyle(Color.gBorder)
                    Text("Zatím nemáte aktivovanou žádnou nabídku.")
                        .font(.gCallout).foregroundStyle(Color.gTextSecondary)
                }
                .frame(maxWidth: .infinity)
                .gCard()
            }

            ForEach(visible) { offer in
                MoneybackRow(offer: offer)
            }

            Text("Nabídky jsou ilustrační. Odměna se počítá z plateb kartou vydanou Českou spořitelnou, i přes Apple Pay.")
                .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                .padding(.horizontal, GSpacing.xs)
        }
    }
}

struct MoneybackRow: View {
    @Environment(BankStore.self) private var store
    var offer: MoneybackOffer
    private var extra: ExtraStore { ExtraStore.shared }

    var body: some View {
        HStack(spacing: GSpacing.m) {
            NavigationLink { MoneybackDetailView(offerId: offer.id) } label: {
                HStack(spacing: GSpacing.m) {
                    GIconCircle(icon: offer.icon, accent: .gAccent(offer.accent), size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(offer.merchant) \(offer.percentText)").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Text(offer.activated
                             ? "Získáno \(Money.format(extra.earned(offer, store: store)))"
                             : "Do \(offer.validUntil.gShort) · \(offer.category)")
                            .font(.gCaption)
                            .foregroundStyle(offer.activated ? Color.gSuccess : Color.gTextSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            MoneybackActivateButton(offer: offer, compact: true)
        }
        .gCard(padding: GSpacing.m)
    }
}

struct MoneybackActivateButton: View {
    var offer: MoneybackOffer
    var compact = false

    var body: some View {
        Button {
            withAnimation(.snappy) { ExtraStore.shared.toggle(offer.id) }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            HStack(spacing: 4) {
                if offer.activated { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)) }
                Text(offer.activated ? "Aktivováno" : "Aktivovat").font(.gCaptionMedium)
            }
            .foregroundStyle(offer.activated ? Color.gSuccess : Color.white)
            .padding(.horizontal, compact ? GSpacing.m : GSpacing.l)
            .frame(maxWidth: compact ? nil : .infinity)
            .frame(height: compact ? GSize.button : GSize.buttonLarge)
            .background(offer.activated ? Color.gSuccessWeak : Color.gInteractive, in: Capsule())
        }
        .buttonStyle(GPressStyle())
        .accessibilityHint(offer.activated ? "Klepnutím nabídku deaktivujete" : "Klepnutím nabídku aktivujete")
    }
}

struct MoneybackDetailView: View {
    @Environment(BankStore.self) private var store
    var offerId: String
    @State private var confirmDeactivate = false

    var body: some View {
        let extra = ExtraStore.shared
        if let offer = extra.offer(offerId) {
            ExtraScreen(title: "\(offer.merchant) \(offer.percentText)", subtitle: offer.category, color: .gAccent(offer.accent)) {
                VStack(spacing: GSpacing.m) {
                    GIconCircle(icon: offer.icon, accent: .gAccent(offer.accent), size: 64)
                    Text("\(offer.percentText) zpět").font(.inter(34, .bold)).foregroundStyle(Color.gTextPrimary)
                    Text(offer.description).font(.gCallout).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
                    if offer.activated {
                        GStatusBadge(text: "Aktivováno", kind: .ok)
                    }
                    Button {
                        if offer.activated { confirmDeactivate = true } else { withAnimation { extra.toggle(offer.id) } }
                    } label: {
                        Text(offer.activated ? "Deaktivovat nabídku" : "Aktivovat")
                            .font(.gButton)
                            .foregroundStyle(offer.activated ? Color.gInteractive : .white)
                            .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                            .background(offer.activated ? Color.gInteractiveWeak : Color.gInteractive, in: Capsule())
                    }
                    .buttonStyle(GPressStyle())
                }
                .frame(maxWidth: .infinity)
                .gCard()

                ExtraDetailCard(title: "Podmínky", details: [
                    ExtraDetail(label: "Platnost nabídky", value: "do \(offer.validUntil.gShort)"),
                    ExtraDetail(label: "Minimální nákup", value: offer.minPurchase > 0 ? ExtraFormat.kc(Double(offer.minPurchase)) : "bez omezení"),
                    ExtraDetail(label: "Maximální odměna", value: "\(ExtraFormat.kc(Double(offer.maxReward))) měsíčně"),
                    ExtraDetail(label: "Kde platí", value: offer.online ? "online i v obchodě" : "v kamenných prodejnách"),
                ])

                VStack(alignment: .leading, spacing: GSpacing.s) {
                    ForEach(offer.conditions, id: \.self) { c in
                        HStack(alignment: .top, spacing: GSpacing.s) {
                            Image(systemName: "checkmark.circle").foregroundStyle(Color.gSuccess).font(.system(size: 15))
                            Text(c).font(.gCallout).foregroundStyle(Color.gTextPrimary)
                        }
                    }
                }
                .gCard()

                GSectionHeader(title: "Jak to funguje")
                VStack(alignment: .leading, spacing: GSpacing.m) {
                    step(1, "Aktivujte si nabídku tady v George.")
                    step(2, "Zaplaťte kartou České spořitelny, klidně mobilem nebo hodinkami.")
                    step(3, "Peníze vám vrátíme na účet do 10. dne následujícího měsíce.")
                }
                .gCard()

                if offer.activated {
                    GSectionHeader(title: "Odměny za \(Date().gMonthName)")
                    let purchases = extra.qualifyingPurchases(offer, store: store)
                    VStack(alignment: .leading, spacing: 0) {
                        if purchases.isEmpty {
                            Text("Zatím tu nejsou žádné nákupy. Zaplaťte u \(offer.merchant) kartou a odměna se tu objeví.")
                                .font(.gCallout).foregroundStyle(Color.gTextSecondary)
                                .padding(.vertical, GSpacing.s)
                        }
                        ForEach(purchases) { t in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(t.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                                    Text("\(t.date.gDayTitle) · \(Money.format(t.amount))").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                                }
                                Spacer()
                                Text(Money.format(extra.reward(for: t, offer: offer), signed: true))
                                    .font(.inter(15, .semibold)).foregroundStyle(Color.gSuccess)
                            }
                            .padding(.vertical, GSpacing.s)
                        }
                        Divider().overlay(Color.gDivider)
                        HStack {
                            Text("Celkem (max. \(ExtraFormat.kc(Double(offer.maxReward))))").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            Spacer()
                            Text(Money.format(extra.earned(offer, store: store))).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        }
                        .padding(.vertical, GSpacing.s)
                    }
                    .gCard()
                }
            }
            .confirmationDialog("Deaktivovat nabídku \(offer.merchant)?", isPresented: $confirmDeactivate, titleVisibility: .visible) {
                Button("Deaktivovat", role: .destructive) { withAnimation { extra.toggle(offer.id) } }
                Button("Ponechat", role: .cancel) {}
            } message: {
                Text("Za další nákupy už odměnu nedostanete.")
            }
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: GSpacing.m) {
            Text("\(n)").font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                .frame(width: 26, height: 26).background(Color.gInteractiveWeak, in: Circle())
            Text(text).font(.gCallout).foregroundStyle(Color.gTextPrimary)
        }
    }
}
