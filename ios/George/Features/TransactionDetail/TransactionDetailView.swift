import SwiftUI

/// One transaction. Card payments made at a terminal also show the digital receipt (Účtenka) with every item.
struct TransactionDetailView: View {
    var transactionId: String

    @Environment(BankStore.self) private var store

    var body: some View {
        if let tx = store.transaction(transactionId) {
            content(tx)
        } else {
            Text("Transakce nenalezena")
                .font(.gBody).foregroundStyle(Color.gTextSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.gBackground)
        }
    }

    private func content(_ tx: Transaction) -> some View {
        GScreen {
            header(tx)
        } content: {
            if let receipt = tx.receipt {
                ReceiptCard(receipt: receipt, transaction: tx, card: tx.cardId.flatMap { store.card($0) })
            } else if tx.kind == .card {
                noReceiptHint
            }
            details(tx)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.gBrand, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    // MARK: Header

    private func header(_ tx: Transaction) -> some View {
        VStack(spacing: GSpacing.m) {
            GMerchantAvatar(name: tx.title, category: tx.category, size: 56)
                .background(Color.gSurface, in: Circle())
            Text(tx.title).font(.gTitle).foregroundStyle(.white).multilineTextAlignment(.center)
            GAmountText(value: tx.amount, currency: tx.currency, size: 32, signed: true, color: .white)
            HStack(spacing: GSpacing.s) {
                Text("\(tx.date.gDayTitle), \(tx.date.gTime)")
                if tx.pending { Text("·"); Text("Čeká na zpracování") }
            }
            .font(.gCaption).foregroundStyle(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.l)
        .padding(.bottom, GSpacing.xxl + GRadius.card)
    }

    // MARK: Details

    private func details(_ tx: Transaction) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            GSectionHeader(title: "Podrobnosti")
            VStack(spacing: 0) {
                GInfoRow(label: "Datum", value: "\(tx.date.gShort) \(tx.date.gTime)")
                GInfoRow(label: "Kategorie", value: tx.category.title)
                GInfoRow(label: "Stav", value: tx.pending ? "Čeká na zpracování" : "Zaúčtováno")
                if let cardId = tx.cardId, let card = store.card(cardId) {
                    GInfoRow(label: "Karta", value: "\(card.name) •••• \(card.last4)")
                }
                if let account = store.account(tx.accountId) {
                    GInfoRow(label: "Účet", value: account.name)
                }
                if let cp = tx.counterpartyAccount { GInfoRow(label: "Protiúčet", value: cp, copyable: true) }
                if let vs = tx.variableSymbol { GInfoRow(label: "Variabilní symbol", value: vs) }
                if let msg = tx.message { GInfoRow(label: "Zpráva pro příjemce", value: msg) }
                if let note = tx.note { GInfoRow(label: "Zpráva pro mě", value: note) }
            }
            .gCard()
        }
    }

    private var noReceiptHint: some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: "doc.text", accent: .gTextSecondary)
            VStack(alignment: .leading, spacing: 2) {
                Text("Účtenka není k dispozici").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text("Tento obchodník zatím neposílá elektronické účtenky z terminálu.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
        }
        .gCard()
    }
}

// MARK: - Receipt

/// Digital receipt as the terminal sent it: store, items with quantity and price, total, VAT recap.
struct ReceiptCard: View {
    var receipt: Receipt
    var transaction: Transaction
    var card: PaymentCard?

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack {
                Label("Účtenka", systemImage: "doc.text.fill")
                    .font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    .labelStyle(.titleAndIcon)
                Spacer()
                GStatusBadge(text: "Z terminálu", kind: .info)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(receipt.store).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text(receipt.branch).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Text("\(transaction.date.gShort) \(transaction.date.gTime)")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }

            ReceiptDivider()

            VStack(spacing: GSpacing.m) {
                ForEach(Array(receipt.items.enumerated()), id: \.offset) { _, item in
                    ReceiptItemRow(item: item, currency: transaction.currency)
                }
            }

            ReceiptDivider()

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Celkem").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text(itemCountText).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                Spacer()
                GAmountText(value: receipt.total, currency: transaction.currency, size: 22)
            }

            vatTable

            ReceiptDivider()

            VStack(spacing: 0) {
                if let card {
                    GInfoRow(label: "Zaplaceno kartou", value: "\(card.name) •••• \(card.last4)")
                }
                GInfoRow(label: "Číslo účtenky", value: receipt.receiptNumber)
                GInfoRow(label: "Terminál", value: receipt.terminalId)
                if let cashier = receipt.cashier { GInfoRow(label: "Pokladna", value: cashier) }
            }

            ShareLink(item: shareText) {
                Label("Sdílet účtenku", systemImage: "square.and.arrow.up")
                    .font(.gCaptionMedium)
                    .foregroundStyle(Color.gInteractive)
                    .padding(.horizontal, GSpacing.l)
                    .frame(maxWidth: .infinity, minHeight: GSize.button)
                    .background(Color.gInteractiveWeak, in: Capsule())
            }
            .buttonStyle(GPressStyle())
        }
        .gCard()
    }

    private var vatTable: some View {
        VStack(spacing: GSpacing.xs) {
            HStack {
                Text("Sazba DPH").frame(maxWidth: .infinity, alignment: .leading)
                Text("Základ").frame(maxWidth: .infinity, alignment: .trailing)
                Text("DPH").frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.gSmall).foregroundStyle(Color.gTextSecondary)
            ForEach(receipt.vatSummary, id: \.rate) { row in
                HStack {
                    Text("\(row.rate) %").frame(maxWidth: .infinity, alignment: .leading)
                    Text(Money.format(row.base, currency: transaction.currency)).frame(maxWidth: .infinity, alignment: .trailing)
                    Text(Money.format(row.vat, currency: transaction.currency)).frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.gCaption).foregroundStyle(Color.gTextPrimary)
                .monospacedDigit()
            }
        }
        .padding(GSpacing.m)
        .background(Color.gBackground, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
    }

    private var itemCountText: String {
        let n = receipt.items.count
        switch n {
        case 1: return "1 položka"
        case 2...4: return "\(n) položky"
        default: return "\(n) položek"
        }
    }

    private var shareText: String {
        var lines = ["Účtenka – \(receipt.store)", receipt.branch, "\(transaction.date.gShort) \(transaction.date.gTime)", ""]
        for item in receipt.items {
            lines.append("\(item.name)  \(ReceiptItemRow.quantityText(item)) × \(Money.format(item.unitPrice, currency: transaction.currency))  = \(Money.format(item.total, currency: transaction.currency))")
        }
        lines.append("")
        lines.append("Celkem: \(Money.format(receipt.total, currency: transaction.currency))")
        lines.append("Číslo účtenky: \(receipt.receiptNumber)")
        return lines.joined(separator: "\n")
    }
}

/// "Mléko polotučné 1 l" / "2 ks × 24,90 Kč" on the left, line total on the right.
struct ReceiptItemRow: View {
    var item: ReceiptItem
    var currency: String

    var body: some View {
        HStack(alignment: .top, spacing: GSpacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.gBody).foregroundStyle(Color.gTextPrimary)
                Text("\(Self.quantityText(item)) × \(Money.format(item.unitPrice, currency: currency))")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .monospacedDigit()
            }
            Spacer(minLength: GSpacing.s)
            Text(Money.format(item.total, currency: currency))
                .font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                .monospacedDigit()
        }
    }

    private static let quantityFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 3
        return f
    }()

    /// "2 ks", "0,642 kg"
    static func quantityText(_ item: ReceiptItem) -> String {
        let q = quantityFormatter.string(from: item.quantity as NSDecimalNumber) ?? "\(item.quantity)"
        return "\(q) \(item.unit)"
    }
}

/// Dashed line like on a paper receipt.
private struct ReceiptDivider: View {
    var body: some View {
        DashedLine()
            .stroke(Color.gDivider, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .frame(height: 1)
    }

    private struct DashedLine: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return p
        }
    }
}

#Preview {
    NavigationStack { TransactionDetailView(transactionId: "tx-001") }
        .environment(BankStore())
}
