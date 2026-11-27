import SwiftUI

// Detail of one financial health area: explanation, numbers, call to action.

struct FitStatusDetailView: View {
    var area: FitArea
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    private let prefs = FitPrefs.shared

    var body: some View {
        let report = FitReport(store: store, prefs: prefs)
        if let r = report.area(area) {
            FitBlueScreen(title: area.title) {
                HStack(spacing: GSpacing.m) {
                    FitStatusIcon(status: r.status, icon: area.icon, size: 52)
                        .background(Circle().fill(.white))
                    VStack(alignment: .leading, spacing: 4) {
                        GStatusBadge(text: r.status.label, kind: r.status.badge)
                        Text(r.summary).font(.gCallout).foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, GSpacing.s)
            } content: {
                VStack(alignment: .leading, spacing: GSpacing.s) {
                    Text("Proč na tom záleží").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text(r.explanation).font(.gCallout).foregroundStyle(Color.gTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .gCard()

                VStack(spacing: 0) {
                    ForEach(r.facts, id: \.self) { GInfoRow(label: $0.label, value: $0.value) }
                    HStack {
                        Text("Body do skóre").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        Spacer()
                        Text("\(Int(r.score.rounded())) z 20").font(.gCaptionMedium).foregroundStyle(r.status.color)
                    }
                    .padding(.vertical, GSpacing.s)
                    FitProgressBar(progress: r.score / 20, color: r.status.color, height: 6)
                }
                .gCard()

                if area == .predplatne { subscriptions(r) }
                if area == .rezerva { rezervaEnvelope }

                VStack(spacing: GSpacing.m) {
                    actionButton(r.primary, primary: true)
                    if let s = r.secondary { actionButton(s, primary: false) }
                }
            }
        }
    }

    @ViewBuilder
    private func actionButton(_ action: FitAction, primary: Bool) -> some View {
        switch action.cta {
        case .envelopes:
            NavigationLink(value: FitRoute.envelopes) { label(action, primary) }.buttonStyle(GPressStyle())
        case .finance:
            NavigationLink(value: FitRoute.finance) { label(action, primary) }.buttonStyle(GPressStyle())
        case .account(let id):
            NavigationLink(value: Route.account(id)) { label(action, primary) }.buttonStyle(GPressStyle())
        case .cards:
            NavigationLink(value: Route.cards) { label(action, primary) }.buttonStyle(GPressStyle())
        case .newPayment:
            Button { router.sheet = .newPayment(accountId: store.mainAccount.id) } label: { label(action, primary) }
                .buttonStyle(GPressStyle())
        case .tab(let tab):
            Button { router.tab = tab } label: { label(action, primary) }.buttonStyle(GPressStyle())
        case .insuranceElsewhere(let value):
            Button { withAnimation { prefs.setInsuranceElsewhere(value) } } label: { label(action, primary) }
                .buttonStyle(GPressStyle())
        }
    }

    @ViewBuilder
    private func label(_ action: FitAction, _ primary: Bool) -> some View {
        if primary { FitPrimaryLabel(title: action.title, icon: action.icon) } else { FitSecondaryLabel(title: action.title) }
    }

    private func subscriptions(_ r: FitAreaResult) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Vaše předplatné tento měsíc")
            VStack(spacing: 0) {
                ForEach(Array(r.transactionIds.enumerated()), id: \.element) { index, id in
                    if let t = store.transaction(id) {
                        if index > 0 { FitDivider(inset: 52) }
                        NavigationLink(value: Route.transaction(t.id)) {
                            GTransactionRow(transaction: t, subtitle: t.date.gDayTitle)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if r.transactionIds.isEmpty {
                    Text("Tento měsíc jste za předplatné nic nezaplatili.")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .gCard()
        }
    }

    @ViewBuilder
    private var rezervaEnvelope: some View {
        if let e = FitEnvelopeStore.shared.envelopes.first(where: { $0.name.localizedCaseInsensitiveContains("rezerva") }) {
            VStack(alignment: .leading, spacing: GSpacing.s) {
                GSectionHeader(title: "Vaše obálka na rezervu")
                NavigationLink(value: FitRoute.envelope(e.id)) { FitEnvelopeCard(envelope: e) }
                    .buttonStyle(GPressStyle())
            }
        }
    }
}
