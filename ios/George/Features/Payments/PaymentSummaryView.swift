import SwiftUI

/// Shrnutí: review every field, then Odeslat opens the signature.
struct PaymentSummaryView: View {
    @Environment(PaymentFlow.self) private var flow
    @Environment(BankStore.self) private var store
    @State private var showSign = false
    @State private var signed = false
    private let templates = PaymentTemplateStore.shared

    private var d: PaymentDraft { flow.draft }

    var body: some View {
        let from = store.account(d.fromAccountId)
        ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.l) {
                VStack(spacing: GSpacing.s) {
                    PayInitialsAvatar(name: d.recipientName.isEmpty ? "?" : d.recipientName, size: 56)
                    Text(d.recipientName.isEmpty ? d.counterparty : d.recipientName)
                        .font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        .multilineTextAlignment(.center)
                    GAmountText(value: d.amount ?? 0, size: 36)
                    if d.instant {
                        GStatusBadge(text: "Okamžitá platba", kind: .info)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, GSpacing.s)

                PayCard(title: "Příjemce") {
                    VStack(spacing: 0) {
                        if !d.recipientName.isEmpty { PaySummaryRow(label: "Název příjemce", value: d.recipientName) }
                        PaySummaryRow(label: d.mode == .iban ? "IBAN" : "Číslo účtu", value: d.counterparty)
                        if let bank = d.bankName { PaySummaryRow(label: "Banka", value: bank) }
                    }
                }

                PayCard(title: "Platba") {
                    VStack(spacing: 0) {
                        if let from { PaySummaryRow(label: "Z účtu", value: "\(from.name)\n\(from.number)") }
                        PaySummaryRow(label: "Částka", value: Money.format(d.amount ?? 0))
                        PaySummaryRow(label: "Poplatek", value: "Zdarma", emphasized: true)
                        PaySummaryRow(label: "Datum splatnosti", value: d.isToday ? "Dnes, \(d.dueDate.gShort)" : d.dueDate.gShort)
                        PaySummaryRow(label: "Typ platby", value: d.instant ? "Okamžitá" : "Standardní")
                        if !d.variableSymbol.isEmpty { PaySummaryRow(label: "Variabilní symbol", value: d.variableSymbol) }
                        if !d.constantSymbol.isEmpty { PaySummaryRow(label: "Konstantní symbol", value: d.constantSymbol) }
                        if !d.specificSymbol.isEmpty { PaySummaryRow(label: "Specifický symbol", value: d.specificSymbol) }
                        if !d.message.isEmpty { PaySummaryRow(label: "Zpráva pro příjemce", value: d.message) }
                        if !d.note.isEmpty { PaySummaryRow(label: "Zpráva pro mě", value: d.note) }
                        if d.saveAsTemplate {
                            PaySummaryRow(label: "Šablona", value: d.templateName.isEmpty ? (d.recipientName.isEmpty ? "Nová šablona" : d.recipientName) : d.templateName)
                        }
                    }
                }

                Label("Zkontrolujte prosím, komu a kolik peněz posíláte. Odeslanou platbu už nemusí jít vrátit.",
                      systemImage: "checkmark.shield.fill")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .padding(.horizontal, GSpacing.xs)
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.m)
            .padding(.bottom, GSpacing.xl)
        }
        .payBackground()
        .navigationTitle("Shrnutí")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            GPrimaryButton(title: "Odeslat", icon: "paperplane.fill") { showSign = true }
                .padding(.horizontal, GSpacing.l)
                .padding(.vertical, GSpacing.s)
                .background(Color.gBackground.opacity(0.95).ignoresSafeArea())
        }
        .sheet(isPresented: $showSign, onDismiss: { if signed { send() } }) {
            PaymentSignSheet(amount: d.amount ?? 0,
                             recipient: d.recipientName.isEmpty ? d.counterparty : d.recipientName) {
                signed = true
                showSign = false
            }
        }
    }

    private func send() {
        signed = false
        let d = flow.draft
        guard let amount = d.amount, let from = store.account(d.fromAccountId) else { return }
        let tx = store.sendPayment(from: d.fromAccountId, to: d.counterparty, name: d.recipientName, amount: amount,
                                   variableSymbol: d.variableSymbol.isEmpty ? nil : d.variableSymbol,
                                   message: d.message.isEmpty ? nil : d.message,
                                   note: d.note.isEmpty ? nil : d.note)
        if d.instant { store.settlePayment(tx.id) }
        if d.saveAsTemplate { templates.add(templates.template(from: d, name: d.templateName)) }
        flow.receipt = PaymentReceipt(transactionId: tx.id, amount: amount, recipientName: d.recipientName,
                                      recipientAccount: d.counterparty, fromAccountName: from.name,
                                      fromAccountNumber: from.number, dueDate: d.dueDate,
                                      variableSymbol: d.variableSymbol, message: d.message,
                                      instant: d.instant, isOwnTransfer: false)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        flow.path.append(.success)
    }
}
