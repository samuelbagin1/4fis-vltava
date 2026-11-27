import SwiftUI

/// "Nová virtuální karta": trvalá virtuální karta or jednorázová (60 min, one payment, max 50 000 Kč).
struct CardsNewVirtualSheet: View {
    var onCreated: (PaymentCard) -> Void

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var oneTime = true
    @State private var limit: Double = 2000
    @State private var accountId = ""
    @State private var step: Step = .form
    @State private var created: PaymentCard?

    enum Step { case form, auth, done }

    private var currentAccounts: [Account] { store.accounts.filter { $0.kind == .current } }

    var body: some View {
        CardsSheetChrome(title: oneTime ? "Jednorázová virtuální karta" : "Nová virtuální karta") {
            switch step {
            case .form: form
            case .auth:
                CardsAuthStep(subtitle: "Potvrďte vytvoření karty", reason: "Vytvoření virtuální karty") { create() }
                    .padding(.top, GSpacing.l)
            case .done:
                CardsSuccess(icon: "creditcard.fill", tint: .gInteractive, title: "Karta je připravená",
                             text: oneTime
                             ? "Jednorázovou kartu můžete použít na jednu platbu na internetu do 60 minut."
                             : "Virtuální kartu můžete hned používat k platbám na internetu.")
                GPrimaryButton(title: "Zobrazit kartu") { dismiss() }
            }
        }
        .presentationDetents([.large])
        .onAppear { if accountId.isEmpty { accountId = store.mainAccount.id } }
        .onDisappear { if let created { onCreated(created) } }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            VStack(spacing: 0) {
                typeRow(true, icon: "timer", title: "Jednorázová virtuální karta",
                        text: "Na jednu platbu na internetu. Platí 60 minut, pak se sama zruší.")
                Divider().overlay(Color.gDivider)
                typeRow(false, icon: "creditcard.and.123", title: "Virtuální karta",
                        text: "Trvalá karta pro předplatné a nákupy online. Platnost 3 roky.")
            }
            .gCard()

            VStack(alignment: .leading, spacing: GSpacing.m) {
                Text("Účet").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Picker("Účet", selection: $accountId) {
                    ForEach(currentAccounts) { a in Text("\(a.name) · \(a.number)").tag(a.id) }
                }
                .pickerStyle(.menu)
                .tint(Color.gTextPrimary)
                Divider().overlay(Color.gDivider)
                HStack {
                    Text(oneTime ? "Limit platby" : "Denní limit na internetu").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    Spacer()
                    Text(CardsFormat.kc(Decimal(limit))).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        .contentTransition(.numericText()).animation(.snappy, value: limit)
                }
                Slider(value: $limit, in: 500...50000, step: 500)
                HStack {
                    Text("500 Kč"); Spacer(); Text("50 000 Kč")
                }
                .font(.gSmall).foregroundStyle(Color.gTextSecondary)
            }
            .gCard()

            if oneTime {
                Label("Jednorázovou kartu nelze přidat do Apple Wallet. Současně může platit jen jedna, předchozí se zruší.",
                      systemImage: "info.circle")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            GPrimaryButton(title: "Vytvořit kartu") { withAnimation { step = .auth } }
        }
    }

    private func typeRow(_ value: Bool, icon: String, title: String, text: String) -> some View {
        Button { withAnimation(.snappy) { oneTime = value } } label: {
            HStack(alignment: .top, spacing: GSpacing.m) {
                GIconCircle(icon: icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text(text).font(.gCaption).foregroundStyle(Color.gTextSecondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: oneTime == value ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 22)).foregroundStyle(oneTime == value ? Color.gInteractive : Color.gBorder)
            }
            .padding(.vertical, GSpacing.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func create() {
        let card = store.cardsCreateVirtual(oneTime: oneTime, limit: Decimal(limit), accountId: accountId)
        created = card
        withAnimation { step = .done }
    }
}
