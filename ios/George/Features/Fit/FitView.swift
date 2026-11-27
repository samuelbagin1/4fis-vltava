import SwiftUI
import Charts

/// Pushes inside the FIT tab.
enum FitRoute: Hashable {
    case area(FitArea)
    case finance
    case category(Category, Int)
    case envelopes
    case envelope(String)
    case tips
}

struct FitView: View {
    @Environment(BankStore.self) private var store
    private let prefs = FitPrefs.shared
    private let envelopes = FitEnvelopeStore.shared
    @State private var showScoreInfo = false

    var body: some View {
        let report = FitReport(store: store, prefs: prefs)
        GScreen {
            header(report)
        } content: {
            statusSection(report)
            financeSection
            envelopesSection
            tipsSection
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: FitRoute.self) { route in
            switch route {
            case .area(let a): FitStatusDetailView(area: a)
            case .finance: FitFinanceView()
            case .category(let c, let offset): FitCategoryView(category: c, monthOffset: offset)
            case .envelopes: FitEnvelopesView()
            case .envelope(let id): FitEnvelopeDetailView(envelopeId: id)
            case .tips: FitTipsView()
            }
        }
        .sheet(isPresented: $showScoreInfo) { FitScoreInfoSheet(report: report) }
    }

    // MARK: Header

    private func header(_ report: FitReport) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            HStack {
                Text("FIT").font(.gLargeTitle).foregroundStyle(.white)
                Spacer()
                GHeaderIconButton(icon: "info") { showScoreInfo = true }
                    .accessibilityLabel("Jak počítáme skóre")
            }
            Button { showScoreInfo = true } label: {
                HStack(spacing: GSpacing.l) {
                    ZStack {
                        FitProgressRing(progress: Double(report.score) / 100, color: .white, track: .white.opacity(0.22), lineWidth: 9)
                        VStack(spacing: 0) {
                            Text("\(report.score)").font(.inter(30, .bold)).foregroundStyle(.white)
                            Text("ze 100").font(.gSmall).foregroundStyle(.white.opacity(0.8))
                        }
                    }
                    .frame(width: 96, height: 96)
                    VStack(alignment: .leading, spacing: GSpacing.s) {
                        Text("Finanční zdraví").font(.gCaptionMedium).foregroundStyle(.white.opacity(0.85))
                        Text(report.verdict).font(.gHeadline).foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: GSpacing.m) {
                            countDot(report.count(.ok), .gSuccess)
                            countDot(report.count(.warning), .gWarning)
                            countDot(report.count(.alert), .gError)
                        }
                    }
                }
            }
            .buttonStyle(GPressStyle())
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.s)
        .padding(.bottom, GSpacing.xxl + GSpacing.s)
    }

    private func countDot(_ count: Int, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 10, height: 10).overlay(Circle().stroke(.white, lineWidth: 1.5))
            Text("\(count)").font(.gCaptionMedium).foregroundStyle(.white)
        }
    }

    // MARK: Status

    private func statusSection(_ report: FitReport) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Stav vašich financí")
            VStack(spacing: 0) {
                ForEach(Array(report.areas.enumerated()), id: \.element.id) { index, r in
                    if index > 0 { FitDivider(inset: 56) }
                    NavigationLink(value: FitRoute.area(r.area)) {
                        HStack(spacing: GSpacing.m) {
                            FitStatusIcon(status: r.status)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.area.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                                Text(r.summary).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                                    .lineLimit(2).multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: GSpacing.s)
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

    // MARK: Moje finance

    private var financeSection: some View {
        let month = store.fitMonth(offset: 0)
        let items = month.sorted
        return VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Moje finance")
            NavigationLink(value: FitRoute.finance) {
                HStack(spacing: GSpacing.l) {
                    Chart(items) { item in
                        SectorMark(angle: .value("Částka", item.amount.fitDouble), innerRadius: .ratio(0.6), angularInset: 1)
                            .foregroundStyle(Color.gAccent(item.category.accent))
                    }
                    .frame(width: 92, height: 92)
                    .overlay {
                        if items.isEmpty { Circle().stroke(Color.gDivider, lineWidth: 14).frame(width: 78, height: 78) }
                    }
                    VStack(alignment: .leading, spacing: GSpacing.xs) {
                        Text("Výdaje za \(month.start.gMonthName)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        Text(FitFormat.kc(-month.spending)).font(.inter(20, .semibold)).foregroundStyle(Color.gTextPrimary)
                        ForEach(items.prefix(3)) { item in
                            HStack(spacing: 6) {
                                Circle().fill(Color.gAccent(item.category.accent)).frame(width: 8, height: 8)
                                Text(item.category.title).font(.gSmall).foregroundStyle(Color.gTextSecondary).lineLimit(1)
                                Spacer(minLength: 4)
                                Text(FitFormat.kc(item.amount)).font(.gSmall).foregroundStyle(Color.gTextPrimary)
                            }
                        }
                    }
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                }
                .gCard()
            }
            .buttonStyle(GPressStyle())
        }
    }

    // MARK: Spořicí obálky

    private var envelopesSection: some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            HStack {
                GSectionHeader(title: "Spořicí obálky")
                NavigationLink(value: FitRoute.envelopes) {
                    Text("Spravovat").font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                }
                .padding(.trailing, GSpacing.xs)
            }
            if envelopes.envelopes.isEmpty {
                NavigationLink(value: FitRoute.envelopes) {
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: "envelope.fill")
                        Text("Založte si první spořicí obálku").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                    }
                    .gCard()
                }
                .buttonStyle(GPressStyle())
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: GSpacing.m) {
                        ForEach(envelopes.envelopes) { e in
                            NavigationLink(value: FitRoute.envelope(e.id)) { envelopeTile(e) }
                                .buttonStyle(GPressStyle())
                        }
                        NavigationLink(value: FitRoute.envelopes) {
                            VStack(spacing: GSpacing.s) {
                                Image(systemName: "plus").font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(Color.gInteractive)
                                    .frame(width: 44, height: 44).background(Color.gInteractiveWeak, in: Circle())
                                Text("Nová obálka").font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                            }
                            .frame(width: 120, height: 150)
                            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
                            .gCardShadow()
                        }
                        .buttonStyle(GPressStyle())
                    }
                    .padding(.vertical, GSpacing.s)
                    .padding(.horizontal, GSpacing.l)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -GSpacing.l)
            }
        }
    }

    private func envelopeTile(_ e: FitEnvelope) -> some View {
        let accent = Color.gAccent(e.accent)
        return VStack(alignment: .leading, spacing: GSpacing.s) {
            ZStack {
                FitProgressRing(progress: e.progress, color: accent, lineWidth: 4)
                Image(systemName: e.icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(accent)
            }
            .frame(width: 44, height: 44)
            Text(e.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
            VStack(alignment: .leading, spacing: 0) {
                Text(FitFormat.kc(e.saved)).font(.inter(15, .semibold)).foregroundStyle(Color.gTextPrimary)
                Text("z \(FitFormat.kc(e.goal))").font(.gSmall).foregroundStyle(Color.gTextSecondary)
            }
        }
        .padding(GSpacing.m)
        .frame(width: 150, height: 150, alignment: .topLeading)
        .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
        .gCardShadow()
    }

    // MARK: Tipy

    private var tipsSection: some View {
        let visible = FitTips.all(store: store).filter { !prefs.dismissedTips.contains($0.id) }
        return VStack(alignment: .leading, spacing: GSpacing.s) {
            HStack {
                GSectionHeader(title: "Tipy pro vaše finanční zdraví")
                NavigationLink(value: FitRoute.tips) {
                    Text("Všechny").font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                }
                .padding(.trailing, GSpacing.xs)
            }
            if visible.isEmpty {
                NavigationLink(value: FitRoute.tips) {
                    HStack {
                        Text("Všechny tipy máte přečtené").font(.gCallout).foregroundStyle(Color.gTextSecondary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                    }
                    .gCard()
                }
                .buttonStyle(GPressStyle())
            }
            ForEach(visible.prefix(2)) { FitTipCard(tip: $0) }
        }
    }
}

// MARK: Score explanation

struct FitScoreInfoSheet: View {
    var report: FitReport
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    Text("Skóre finančního zdraví shrnuje pět oblastí. Každá má až 20 bodů. Počítáme ho z vašich účtů v Georgi a aktualizujeme po každé platbě.")
                        .font(.gCallout).foregroundStyle(Color.gTextSecondary)
                    VStack(spacing: 0) {
                        ForEach(Array(report.areas.enumerated()), id: \.element.id) { index, r in
                            if index > 0 { FitDivider(inset: 48) }
                            HStack(spacing: GSpacing.m) {
                                FitStatusIcon(status: r.status, size: 32)
                                Text(r.area.title).font(.gBody).foregroundStyle(Color.gTextPrimary)
                                Spacer()
                                Text("\(Int(r.score.rounded())) / 20").font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary)
                            }
                            .padding(.vertical, GSpacing.s)
                        }
                        FitDivider()
                        HStack {
                            Text("Celkem").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                            Spacer()
                            Text("\(report.score) / 100").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        }
                        .padding(.top, GSpacing.m)
                    }
                    .gCard()
                    VStack(alignment: .leading, spacing: GSpacing.s) {
                        legend(.ok, "V pořádku: oblast máte pod kontrolou.")
                        legend(.warning, "Pozor: je co zlepšit.")
                        legend(.alert, "Doporučujeme řešit: tady vám hrozí největší riziko.")
                    }
                    .gCard()
                }
                .padding(GSpacing.l)
            }
            .background(Color.gBackground.ignoresSafeArea())
            .navigationTitle("Jak počítáme skóre")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Zavřít") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func legend(_ status: FitStatus, _ text: String) -> some View {
        HStack(spacing: GSpacing.m) {
            FitStatusIcon(status: status, size: 28)
            Text(text).font(.gCaption).foregroundStyle(Color.gTextPrimary)
        }
    }
}
