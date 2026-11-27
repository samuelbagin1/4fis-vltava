import SwiftUI

/// Account detail: colored header with balances and actions, then Transakce / Funkce / Info.
struct AccountDetailView: View {
    var accountId: String

    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router

    enum Segment: Hashable { case transakce, funkce, info }

    @State private var segment: Segment = .transakce
    @State private var search = ""
    @State private var showQR = false
    @State private var showStatements = false
    @State private var showSettings = false
    @State private var toast: String?

    var body: some View {
        if let account = store.account(accountId) {
            content(account)
        } else {
            ContentUnavailableView("Účet nenalezen", systemImage: "exclamationmark.triangle",
                                   description: Text("Tento produkt už není dostupný."))
        }
    }

    private func content(_ account: Account) -> some View {
        GScreen(headerColor: account.accentColor) {
            header(account)
        } content: {
            switch segment {
            case .transakce:
                AccountHistoryList(account: account, search: search)
            case .funkce:
                AccountFunctionsTab(account: account)
            case .info:
                AccountInfoTab(account: account, toast: $toast)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(account.accentColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showSettings = true } label: { Label("Nastavení účtu", systemImage: "gearshape") }
                    Button { showStatements = true } label: { Label("Výpisy", systemImage: "doc.text") }
                    if account.hasIBAN {
                        Button {
                            UIPasteboard.general.string = account.iban
                            toast = "IBAN zkopírován"
                        } label: { Label("Kopírovat IBAN", systemImage: "doc.on.doc") }
                    }
                } label: {
                    Image(systemName: "ellipsis").foregroundStyle(.white)
                }
            }
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Hledat v transakcích")
        .onChange(of: search) { _, value in
            if !value.isEmpty && segment != .transakce { withAnimation { segment = .transakce } }
        }
        .navigationDestination(isPresented: $showStatements) { StatementsView(account: account) }
        .navigationDestination(isPresented: $showSettings) { AccountSettingsView(accountId: account.id) }
        .sheet(isPresented: $showQR) { AccountQRSheet(account: account) }
        .copyToast($toast)
    }

    // MARK: Header

    private func header(_ account: Account) -> some View {
        let blocked = store.blockedAmount(for: account.id)
        return VStack(alignment: .leading, spacing: GSpacing.l) {
            VStack(alignment: .leading, spacing: GSpacing.xs) {
                Text(account.name).font(.gTitle).foregroundStyle(.white)
                Button {
                    UIPasteboard.general.string = account.number
                    toast = "Číslo účtu zkopírováno"
                } label: {
                    HStack(spacing: 6) {
                        Text(account.number).font(.gCaption)
                        Image(systemName: "doc.on.doc").font(.system(size: 11))
                    }
                    .foregroundStyle(.white.opacity(0.85))
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: GSpacing.xxs) {
                Text(account.kind == .credit ? "Čerpáno" : "Disponibilní zůstatek")
                    .font(.gCaption).foregroundStyle(.white.opacity(0.85))
                GAmountText(value: account.balance, currency: account.currency, size: 34, weight: .bold, color: .white)
            }

            HStack(alignment: .top, spacing: GSpacing.xl) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Účetní zůstatek").font(.gSmall).foregroundStyle(.white.opacity(0.8))
                    Text(Money.format(account.balance + blocked, currency: account.currency))
                        .font(.inter(15, .semibold)).foregroundStyle(.white)
                }
                if blocked > 0 {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Blokováno").font(.gSmall).foregroundStyle(.white.opacity(0.8))
                        Text(Money.format(blocked, currency: account.currency))
                            .font(.inter(15, .semibold)).foregroundStyle(.white)
                    }
                }
            }

            actions(account)

            PillSegmented(options: [(Segment.transakce, "Transakce"), (.funkce, "Funkce"), (.info, "Info")],
                          selection: $segment, selectedText: account.accentColor)
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.s)
        .padding(.bottom, GSpacing.xxl + GSpacing.s)
    }

    private func actions(_ account: Account) -> some View {
        HStack(alignment: .top, spacing: GSpacing.s) {
            Button { router.sheet = .newPayment(accountId: account.id) } label: {
                HeaderRoundAction(title: "Nová platba", icon: "arrow.up.right")
            }
            .buttonStyle(GPressStyle())

            if account.hasIBAN {
                Button { showQR = true } label: { HeaderRoundAction(title: "Vytvořit QR", icon: "qrcode") }
                    .buttonStyle(GPressStyle())

                ShareLink(item: shareText(account), subject: Text(account.name), message: Text("Moje číslo účtu")) {
                    HeaderRoundAction(title: "Sdílet číslo účtu", icon: "square.and.arrow.up")
                }
                .buttonStyle(GPressStyle())
            }

            Button { showStatements = true } label: { HeaderRoundAction(title: "Výpisy", icon: "doc.text") }
                .buttonStyle(GPressStyle())
        }
    }

    private func shareText(_ account: Account) -> String {
        "\(account.owner)\nČíslo účtu: \(account.number)\nIBAN: \(account.iban)\nBIC: \(account.bic)"
    }
}
