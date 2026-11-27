import SwiftUI

/// Převod mezi vlastními účty: form, review, signature, then the shared success screen.
struct OwnTransferView: View {
    @Environment(BankStore.self) private var store
    @Environment(PaymentFlow.self) private var flow

    @State private var fromId = ""
    @State private var toId = ""
    @State private var amountText = ""
    @State private var message = ""
    @State private var submitted = false
    @State private var reviewing = false
    @State private var showSign = false
    @State private var signed = false
    @State private var shake = 0
    @FocusState private var amountFocused: Bool
    @FocusState private var messageFocused: Bool

    private var fromAccounts: [Account] { store.payableAccounts }
    private var toAccounts: [Account] { store.ownTransferAccounts.filter { $0.id != fromId } }
    private var from: Account? { store.account(fromId) }
    private var to: Account? { store.account(toId) }
    private var amount: Decimal? { AmountInput.parse(amountText) }
    private var trimmedMessage: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var amountIssue: String? {
        guard let amount else { return "Zadejte částku" }
        if let from, amount > from.balance {
            return "Na účtu nemáte dostatek peněz. Disponibilní zůstatek je \(Money.format(from.balance, currency: from.currency))."
        }
        return nil
    }
    private var accountsIssue: String? {
        if from == nil { return "Vyberte účet, ze kterého převádíte" }
        if to == nil { return "Vyberte účet, na který převádíte" }
        return nil
    }
    private var isValid: Bool { amountIssue == nil && accountsIssue == nil }
    private var canSwap: Bool { to.map { acc in fromAccounts.contains { $0.id == acc.id } } ?? false }

    var body: some View {
        ScrollView {
            Group {
                if reviewing, let from, let to, let amount {
                    review(from: from, to: to, amount: amount)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    form
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.m)
            .padding(.bottom, GSpacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .payBackground()
        .navigationTitle("Převod mezi vlastními účty")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(reviewing)
        .toolbar {
            if reviewing {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        withAnimation(.spring(duration: 0.35)) { reviewing = false }
                    } label: {
                        Label("Upravit", systemImage: "chevron.left").labelStyle(.titleAndIcon)
                    }
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Hotovo") { amountFocused = false; messageFocused = false }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Group {
                if reviewing {
                    GPrimaryButton(title: "Převést", icon: "arrow.left.arrow.right") { showSign = true }
                } else {
                    GPrimaryButton(title: "Pokračovat") { submit() }
                        .modifier(PayShake(animatableData: CGFloat(shake)))
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.s)
            .background(Color.gBackground.opacity(0.95).ignoresSafeArea())
        }
        .sheet(isPresented: $showSign, onDismiss: { if signed { perform() } }) {
            PaymentSignSheet(amount: amount ?? 0, recipient: to?.name ?? "") {
                signed = true
                showSign = false
            }
        }
        .onAppear(perform: setUp)
        .onChange(of: fromId) { _, _ in
            if !toAccounts.contains(where: { $0.id == toId }) { toId = toAccounts.first?.id ?? "" }
        }
    }

    // MARK: Form

    private var form: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            PayCard {
                PayAccountPicker(label: "Z účtu", accounts: fromAccounts, selection: $fromId)
                ZStack {
                    Divider().overlay(Color.gDivider)
                    Button(action: swap) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(canSwap ? Color.gInteractive : Color.gBorder)
                            .frame(width: GSize.button, height: GSize.button)
                            .background(Color.gInteractiveWeak, in: Circle())
                    }
                    .buttonStyle(GPressStyle())
                    .disabled(!canSwap)
                    .accessibilityLabel("Prohodit účty")
                }
                PayAccountPicker(label: "Na účet", accounts: toAccounts, selection: $toId)
                if let to, to.kind == .credit, to.balance < 0 {
                    HStack {
                        Text("Dlužná částka \(Money.format(-to.balance, currency: to.currency))")
                            .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                        Spacer()
                        GPillButton(title: "Splatit vše") { amountText = AmountInput.text(-to.balance) }
                    }
                }
            }

            PayCard(title: "Částka") {
                PayAmountField(text: $amountText,
                               error: submitted || (!amountText.isEmpty && amount != nil) ? amountIssue : nil,
                               focus: $amountFocused)
                if let from {
                    Text("Disponibilní zůstatek \(Money.format(from.balance, currency: from.currency))")
                        .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                        .frame(maxWidth: .infinity)
                }
            }

            PayCard(title: "Zpráva") {
                PayField(label: "Zpráva k převodu", hint: "Nepovinné. Uvidíte ji v historii obou účtů.",
                         counter: "\(message.count)/\(PaymentLimits.message)") {
                    TextField("Např. Na dovolenou", text: $message)
                        .focused($messageFocused)
                        .onChange(of: message) { _, v in
                            if v.count > PaymentLimits.message { message = String(v.prefix(PaymentLimits.message)) }
                        }
                }
            }

            if submitted, let accountsIssue {
                Label(accountsIssue, systemImage: "exclamationmark.circle.fill")
                    .font(.gSmall).foregroundStyle(Color.gError)
            }
        }
    }

    // MARK: Review

    private func review(from: Account, to: Account, amount: Decimal) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            VStack(spacing: GSpacing.s) {
                GIconCircle(icon: "arrow.left.arrow.right", accent: .gInteractive, size: 56)
                Text("Převod na \(to.name)").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                GAmountText(value: amount, currency: from.currency, size: 36)
                GStatusBadge(text: "Okamžitě a zdarma", kind: .info)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, GSpacing.s)

            PayCard(title: "Účty") {
                VStack(spacing: GSpacing.m) {
                    PayAccountRow(account: from)
                    HStack(spacing: GSpacing.s) {
                        Image(systemName: "arrow.down").font(.system(size: 13, weight: .semibold))
                        Text("Zůstatek po převodu \(Money.format(from.balance - amount, currency: from.currency))")
                            .font(.gSmall)
                    }
                    .foregroundStyle(Color.gTextSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, GSize.avatar + GSpacing.m)
                    Divider().overlay(Color.gDivider)
                    PayAccountRow(account: to)
                    Text("Zůstatek po převodu \(Money.format(to.balance + amount, currency: to.currency))")
                        .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, GSize.avatar + GSpacing.m)
                }
            }

            PayCard(title: "Převod") {
                VStack(spacing: 0) {
                    PaySummaryRow(label: "Částka", value: Money.format(amount, currency: from.currency))
                    PaySummaryRow(label: "Poplatek", value: "Zdarma", emphasized: true)
                    PaySummaryRow(label: "Datum", value: "Dnes, \(Date().gShort)")
                    if !trimmedMessage.isEmpty { PaySummaryRow(label: "Zpráva", value: trimmedMessage) }
                }
            }
        }
    }

    // MARK: Actions

    private func setUp() {
        if !fromAccounts.contains(where: { $0.id == fromId }) {
            fromId = fromAccounts.first(where: { $0.id == flow.draft.fromAccountId })?.id ?? fromAccounts.first?.id ?? ""
        }
        if !toAccounts.contains(where: { $0.id == toId }) {
            toId = toAccounts.first?.id ?? ""
        }
    }

    private func swap() {
        guard canSwap else { return }
        let oldFrom = fromId
        fromId = toId
        toId = oldFrom
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func submit() {
        amountFocused = false
        messageFocused = false
        submitted = true
        if isValid {
            withAnimation(.spring(duration: 0.35)) { reviewing = true }
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            withAnimation(.default) { shake += 1 }
        }
    }

    private func perform() {
        signed = false
        guard isValid, let amount, let from, let to,
              let tx = store.transferBetweenOwn(from: from.id, to: to.id, amount: amount,
                                                message: trimmedMessage.isEmpty ? nil : trimmedMessage) else { return }
        flow.receipt = PaymentReceipt(transactionId: tx.id, amount: amount, recipientName: to.name,
                                      recipientAccount: to.number, fromAccountName: from.name,
                                      fromAccountNumber: from.number, dueDate: Date(), variableSymbol: nil,
                                      message: trimmedMessage.isEmpty ? nil : trimmedMessage,
                                      instant: false, isOwnTransfer: true)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        flow.path.append(.success)
    }
}
