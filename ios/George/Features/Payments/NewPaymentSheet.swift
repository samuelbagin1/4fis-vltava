import SwiftUI
import PhotosUI

/// Nová platba. Presented as a sheet with its own NavigationStack.
struct NewPaymentSheet: View {
    var accountId: String?

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var flow: PaymentFlow

    init(accountId: String?) {
        self.accountId = accountId
        _flow = State(initialValue: PaymentFlow(fromAccountId: accountId ?? ""))
    }

    var body: some View {
        @Bindable var flow = flow
        NavigationStack(path: $flow.path) {
            PaymentMenuView()
                .navigationDestination(for: PayStep.self) { step in
                    switch step {
                    case .form: PaymentFormView()
                    case .summary: PaymentSummaryView()
                    case .success: PaymentSuccessView()
                    case .templates: PaymentTemplatesView()
                    case .createQR: CreateQRView()
                    case .ownTransfer: OwnTransferView()
                    }
                }
        }
        .environment(flow)
        .tint(.gInteractive)
        .onAppear {
            if !store.payableAccounts.contains(where: { $0.id == flow.draft.fromAccountId }) {
                flow.draft.fromAccountId = store.payableAccounts.first?.id ?? store.mainAccount.id
            }
            flow.close = { dismiss() }
            #if DEBUG
            PaymentSelfCheck.runOnce()
            #endif
        }
    }
}

/// First screen: Zadat platbu / Vyfotit a poslat / Šablony, recent recipients and payments.
struct PaymentMenuView: View {
    @Environment(PaymentFlow.self) private var flow
    @Environment(BankStore.self) private var store

    @State private var showPhotoOptions = false
    @State private var showQRScanner = false
    @State private var textScanMode: TextScanMode?
    @State private var showGallery = false
    @State private var galleryItem: PhotosPickerItem?
    @State private var galleryError: String?
    @State private var pendingStart: ((inout PaymentDraft) -> Void)?

    var body: some View {
        @Bindable var flow = flow
        ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.l) {
                PayCard {
                    PayAccountPicker(label: "Z účtu", accounts: store.payableAccounts, selection: $flow.draft.fromAccountId)
                }

                VStack(spacing: 0) {
                    optionRow(icon: "person.fill", title: "Zadat platbu",
                              subtitle: "Vyberte kontakt z adresáře nebo zadejte nového příjemce") {
                        flow.startPayment()
                    }
                    Divider().overlay(Color.gDivider).padding(.leading, 68)
                    optionRow(icon: "camera.fill", title: "Vyfotit a poslat",
                              subtitle: "Naskenovat číslo účtu, složenku nebo QR kód") {
                        showPhotoOptions = true
                    }
                    Divider().overlay(Color.gDivider).padding(.leading, 68)
                    optionRow(icon: "list.bullet.rectangle.fill", title: "Šablony",
                              subtitle: "Použijte šablony k zadání platby.") {
                        flow.path.append(.templates)
                    }
                }
                .padding(.horizontal, GSpacing.l)
                .padding(.vertical, GSpacing.xs)
                .frame(maxWidth: .infinity)
                .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
                .gCardShadow()

                if !store.contacts.isEmpty {
                    GSectionHeader(title: "Poslední příjemci")
                    ScrollView(.horizontal) {
                        HStack(spacing: GSpacing.m) {
                            ForEach(store.contacts) { c in
                                Button {
                                    flow.startPayment { d in
                                        d.setRecipient(c.account)
                                        d.recipientName = c.name
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        PayInitialsAvatar(name: c.name, size: 52)
                                        Text(c.name.components(separatedBy: " – ").first ?? c.name)
                                            .font(.gSmall).foregroundStyle(Color.gTextPrimary)
                                            .lineLimit(1)
                                            .frame(width: 76)
                                    }
                                }
                                .buttonStyle(GPressStyle())
                            }
                        }
                        .padding(.horizontal, GSpacing.xs)
                        .padding(.vertical, GSpacing.xs)
                    }
                    .scrollIndicators(.hidden)
                }

                let recent = Array(store.recentOutgoingTransfers.prefix(5))
                if !recent.isEmpty {
                    GSectionHeader(title: "Poslední platby")
                    VStack(spacing: 0) {
                        ForEach(recent) { tx in
                            Button { repeatPayment(tx) } label: {
                                GTransactionRow(transaction: tx,
                                                subtitle: "\(tx.counterpartyAccount ?? "") · \(tx.date.gDayTitle)")
                            }
                            .buttonStyle(.plain)
                            if tx.id != recent.last?.id { Divider().overlay(Color.gDivider) }
                        }
                    }
                    .gCard(padding: GSpacing.m)
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.m)
            .padding(.bottom, GSpacing.xxxl)
        }
        .payBackground()
        .navigationTitle("Nová platba")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { flow.close() } label: { Image(systemName: "xmark") }
                    .accessibilityLabel("Zavřít")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { flow.path.append(.ownTransfer) } label: {
                        Label("Převod mezi mými účty", systemImage: "arrow.left.arrow.right")
                    }
                    Button { flow.path.append(.createQR) } label: {
                        Label("Vytvořit QR kód", systemImage: "qrcode")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel("Další možnosti")
            }
        }
        .confirmationDialog("Vyfotit a poslat", isPresented: $showPhotoOptions, titleVisibility: .visible) {
            Button("IBAN") { textScanMode = .iban }
            Button("Číslo účtu") { textScanMode = .account }
            Button("QR kód") { showQRScanner = true }
            Button("Složenka") { textScanMode = .slip }
            Button("QR kód z galerie") { showGallery = true }
            Button("Zpět", role: .cancel) {}
        }
        .fullScreenCover(isPresented: $showQRScanner, onDismiss: runPendingStart) {
            QRScannerScreen { payment in
                pendingStart = { $0.apply(payment) }
                showQRScanner = false
            }
        }
        .fullScreenCover(item: $textScanMode, onDismiss: runPendingStart) { mode in
            TextScanScreen(mode: mode) { result in
                pendingStart = { d in
                    d.setRecipient(result.account)
                    if let a = result.amount { d.amountText = AmountInput.text(a) }
                    if let vs = result.variableSymbol { d.variableSymbol = vs }
                    d.sourceNote = result.account.isEmpty ? nil : "Číslo účtu jsme načetli z fotoaparátu. Zkontrolujte ho prosím."
                }
                textScanMode = nil
            }
        }
        .photosPicker(isPresented: $showGallery, selection: $galleryItem, matching: .images)
        .onChange(of: galleryItem) { _, item in
            guard let item else { return }
            Task { await importFromGallery(item) }
        }
        .alert("QR kód z galerie", isPresented: Binding(get: { galleryError != nil }, set: { if !$0 { galleryError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(galleryError ?? "")
        }
    }

    private func optionRow(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: icon, accent: .gInteractive)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: GSpacing.s)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
            }
            .padding(.vertical, GSpacing.m)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func repeatPayment(_ tx: Transaction) {
        flow.startPayment { d in
            d.setRecipient(tx.counterpartyAccount ?? "")
            d.recipientName = tx.title
            d.amountText = AmountInput.text(-tx.amount)
            d.variableSymbol = tx.variableSymbol ?? ""
            d.message = tx.message ?? ""
            d.sourceNote = "Opakujete platbu z \(tx.date.gShort)."
        }
    }

    private func runPendingStart() {
        guard let start = pendingStart else { return }
        pendingStart = nil
        flow.startPayment(start)
    }

    @MainActor
    private func importFromGallery(_ item: PhotosPickerItem) async {
        defer { galleryItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            galleryError = "Obrázek se nepodařilo načíst."
            return
        }
        let codes = QRCodeImage.decode(data: data)
        if let payment = codes.lazy.compactMap(SPAYD.parse).first {
            flow.startPayment { $0.apply(payment) }
        } else if codes.isEmpty {
            galleryError = "Na obrázku jsme nenašli žádný QR kód."
        } else {
            galleryError = "Tento QR kód neobsahuje platbu."
        }
    }
}
