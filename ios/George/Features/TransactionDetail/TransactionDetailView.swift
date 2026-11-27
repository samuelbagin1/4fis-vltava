import SwiftUI
import CoreImage.CIFilterBuiltins

/// One transaction. Card payments made at a terminal also show the digital receipt (Účtenka) with every item.
struct TransactionDetailView: View {
    var transactionId: String

    @Environment(BankStore.self) private var store
    @AppStorage(ReceiptSettings.enabledKey) private var receiptsEnabled = true
    @State private var showConsent = false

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
                if receiptsEnabled {
                    ReceiptCard(receipt: receipt, transaction: tx, card: tx.cardId.flatMap { store.card($0) })
                } else {
                    receiptsOffHint
                }
            } else if tx.kind == .card {
                noReceiptHint
            }
            details(tx)
        }
        .sheet(isPresented: $showConsent) { ReceiptConsentSheet() }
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

    /// The shop sent a receipt, but the client switched receipts off.
    private var receiptsOffHint: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: "doc.text.magnifyingglass", accent: .gInteractive)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Účtenky z terminálu jsou vypnuté").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text("Zapněte je a uvidíte, co jste v obchodě koupili.")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
            }
            GPillButton(title: "Zapnout účtenky", icon: "checkmark.shield") { showConsent = true }
        }
        .gCard()
    }
}

// MARK: - Consent ("Účtenky z terminálu")

/// AppStorage key for the client's consent. Default on, because the seed data already has receipts.
enum ReceiptSettings {
    static let enabledKey = "receipts.terminal.enabled"
}

/// What the receipt service does with the data, and the switch to turn it on or off. Opened from the receipt,
/// from Extra > Co nakupujete and from the terminal demo.
struct ReceiptConsentSheet: View {
    @AppStorage(ReceiptSettings.enabledKey) private var receiptsEnabled = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.xl) {
                    VStack(alignment: .leading, spacing: GSpacing.m) {
                        GIconCircle(icon: "doc.text.fill", accent: .gInteractive, size: 56)
                        Text("Účtenky z terminálu").font(.gTitle).foregroundStyle(Color.gTextPrimary)
                        Text("Po zaplacení kartou vám obchod pošle účtenku rovnou do George. Papírovou už nepotřebujete.")
                            .font(.gBody).foregroundStyle(Color.gTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: GSpacing.l) {
                        point("person.crop.circle.badge.checkmark", "Vidíte ji jen vy",
                              "Účtenka patří k vaší kartě. Neuvidí ji ani spoludržitel účtu.")
                        point("lock.shield.fill", "Data zůstávají v bance",
                              "Účtenky nikomu nepředáváme ani neprodáváme.")
                        point("hand.raised.fill", "Nehodnotíme vás podle nákupů",
                              "Položky z účtenek nepoužíváme pro úvěry ani pro posouzení rizika.")
                        point("chart.pie.fill", "Rozbor nákupů jen pro vás",
                              "V Extra › Co nakupujete uvidíte, za co utrácíte a kde nakoupit levněji.")
                        point("arrow.uturn.backward.circle.fill", "Kdykoli vypnete",
                              "Po vypnutí účtenky skryjeme. Papírovou účtenku vám obchod vydá vždy, když o ni požádáte.")
                    }
                    .gCard()

                    Toggle(isOn: $receiptsEnabled.animation(.snappy)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Přijímat účtenky z terminálu").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                            Text(receiptsEnabled ? "Zapnuto" : "Vypnuto").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        }
                    }
                    .tint(Color.gInteractive)
                    .gCard()

                    GPrimaryButton(title: receiptsEnabled ? "Hotovo" : "Zapnout účtenky",
                                   icon: receiptsEnabled ? nil : "checkmark.shield") {
                        if !receiptsEnabled { withAnimation(.snappy) { receiptsEnabled = true } }
                        dismiss()
                    }
                }
                .padding(GSpacing.l)
            }
            .background(Color.gBackground)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Zavřít") { dismiss() }.foregroundStyle(Color.gInteractive)
                }
            }
        }
    }

    private func point(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: GSpacing.m) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.gInteractive)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text(text).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Receipt

/// Digital receipt as the terminal sent it: store, items with quantity and price, total, VAT recap.
struct ReceiptCard: View {
    var receipt: Receipt
    var transaction: Transaction
    var card: PaymentCard?

    @State private var showClaim = false
    @State private var showConsent = false
    @State private var showBarcode = false

    private var warrantyItems: [ReceiptItem] { receipt.items.filter { $0.warrantyMonths != nil } }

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
                    ReceiptItemRow(item: item, currency: transaction.currency, purchaseDate: transaction.date)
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

            Button { showBarcode = true } label: {
                VStack(spacing: GSpacing.s) {
                    ReceiptBarcodeView(value: ReceiptBarcode.value(for: receipt, date: transaction.date))
                    Label("Kód pro odchod · zvětšit", systemImage: "barcode.viewfinder")
                        .font(.gSmall).foregroundStyle(Color.gInteractive)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(GPressStyle())
            .accessibilityHint("Otevře čárový kód na celou obrazovku pro čtečku u východu")

            HStack(spacing: GSpacing.s) {
                if !warrantyItems.isEmpty {
                    Button { showClaim = true } label: {
                        pill("Reklamovat", icon: "wrench.and.screwdriver")
                    }
                    .buttonStyle(GPressStyle())
                }
                ShareLink(item: shareText) {
                    pill("Sdílet účtenku", icon: "square.and.arrow.up")
                }
                .buttonStyle(GPressStyle())
            }

            Button { showConsent = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield").font(.system(size: 12, weight: .semibold))
                    Text("Vidíte jen vy · Nastavení účtenek")
                }
                .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
        }
        .gCard()
        .sheet(isPresented: $showClaim) {
            ReceiptClaimSheet(receipt: receipt, transaction: transaction, items: warrantyItems)
        }
        .sheet(isPresented: $showConsent) { ReceiptConsentSheet() }
        .sheet(isPresented: $showBarcode) { ReceiptBarcodeSheet(receipt: receipt, transaction: transaction) }
    }

    private func pill(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.gCaptionMedium)
            .foregroundStyle(Color.gInteractive)
            .padding(.horizontal, GSpacing.m)
            .frame(maxWidth: .infinity, minHeight: GSize.button)
            .background(Color.gInteractiveWeak, in: Capsule())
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
    var purchaseDate: Date? = nil

    var body: some View {
        HStack(alignment: .top, spacing: GSpacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.gBody).foregroundStyle(Color.gTextPrimary)
                Text("\(Self.quantityText(item)) × \(Money.format(item.unitPrice, currency: currency))")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .monospacedDigit()
                if let purchaseDate, let end = item.warrantyEnd(purchasedAt: purchaseDate) {
                    GStatusBadge(text: "Záruka do \(end.gShort)", kind: end > Date() ? .ok : .warning)
                        .padding(.top, 2)
                }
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

// MARK: - Kód pro odchod (barcode for self-checkout exit gates)

/// The barcode printed at the bottom of a paper receipt, which exit gates at self-checkouts scan.
/// Demo value: purchase time (yyMMddHHmm) + digits of the receipt number and terminal, as Code 128.
enum ReceiptBarcode {
    static func value(for receipt: Receipt, date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyMMddHHmm"
        let digits = (receipt.receiptNumber + receipt.terminalId).filter { $0.isNumber }
        return f.string(from: date) + String(digits.suffix(10))
    }

    /// Sharp Code 128 image, scaled without smoothing so scanners read it.
    static func image(_ value: String) -> UIImage? {
        let filter = CIFilter.code128BarcodeGenerator()
        filter.message = Data(value.utf8)
        filter.quietSpace = 0
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 4, y: 4))
        guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// Barcode with its digits. Always black on white, also in dark mode, so the gate scanner can read it.
struct ReceiptBarcodeView: View {
    var value: String
    var height: CGFloat = 64

    var body: some View {
        VStack(spacing: GSpacing.xs) {
            if let image = ReceiptBarcode.image(value) {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .accessibilityLabel("Čárový kód účtenky")
            }
            Text(value)
                .font(.gSmall)
                .monospacedDigit()
                .foregroundStyle(Color.black)
        }
        .padding(GSpacing.m)
        .background(Color.white, in: RoundedRectangle(cornerRadius: GRadius.medium, style: .continuous))
    }
}

/// Full-screen "Kód pro odchod": big barcode, screen brightness up while it is open.
struct ReceiptBarcodeSheet: View {
    var receipt: Receipt
    var transaction: Transaction

    @Environment(\.dismiss) private var dismiss
    @State private var previousBrightness: CGFloat?

    var body: some View {
        NavigationStack {
            VStack(spacing: GSpacing.xl) {
                Spacer(minLength: 0)
                VStack(spacing: GSpacing.s) {
                    GIconCircle(icon: "barcode.viewfinder", accent: .gInteractive, size: 56)
                    Text("Kód pro odchod").font(.gTitle).foregroundStyle(Color.gTextPrimary)
                    Text("Přiložte displej ke čtečce u východu ze samoobslužných pokladen.")
                        .font(.gBody).foregroundStyle(Color.gTextSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ReceiptBarcodeView(value: ReceiptBarcode.value(for: receipt, date: transaction.date), height: 150)
                VStack(spacing: 2) {
                    Text(receipt.store).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text("\(transaction.date.gShort) \(transaction.date.gTime) · \(Money.format(receipt.total, currency: transaction.currency))")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(GSpacing.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.gBackground)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Zavřít") { dismiss() }.foregroundStyle(Color.gInteractive)
                }
            }
        }
        .onAppear {
            previousBrightness = UIScreen.main.brightness
            UIScreen.main.brightness = 1
        }
        .onDisappear {
            if let previousBrightness { UIScreen.main.brightness = previousBrightness }
        }
    }
}

// MARK: - Reklamace

/// Warranty claim straight from the receipt: pick the item, describe the problem, send. The receipt goes along,
/// so nobody has to look for the paper one. Demo only: nothing is sent anywhere.
struct ReceiptClaimSheet: View {
    var receipt: Receipt
    var transaction: Transaction
    var items: [ReceiptItem]

    @Environment(\.dismiss) private var dismiss
    @State private var selected = 0
    @State private var problem = ""
    @State private var sent = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                if sent { done } else { form }
            }
            .background(Color.gBackground)
            .navigationTitle("Reklamace")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(sent ? "Hotovo" : "Zrušit") { dismiss() }.foregroundStyle(Color.gInteractive)
                }
            }
            .sensoryFeedback(.success, trigger: sent)
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            VStack(alignment: .leading, spacing: 2) {
                Text(receipt.store).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                Text("Nákup \(transaction.date.gShort) · účtenka \(receipt.receiptNumber)")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }

            GSectionHeader(title: "Co reklamujete")
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    Button { selected = index } label: {
                        HStack(spacing: GSpacing.m) {
                            Image(systemName: selected == index ? "largecircle.fill.circle" : "circle")
                                .font(.system(size: 20))
                                .foregroundStyle(selected == index ? Color.gInteractive : Color.gBorder)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name).font(.gBody).foregroundStyle(Color.gTextPrimary)
                                if let end = item.warrantyEnd(purchasedAt: transaction.date) {
                                    Text("Záruka do \(end.gShort)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                                }
                            }
                            Spacer()
                            Text(Money.format(item.total)).font(.gCallout).foregroundStyle(Color.gTextPrimary).monospacedDigit()
                        }
                        .padding(.vertical, GSpacing.s)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if index < items.count - 1 { Divider().overlay(Color.gDivider) }
                }
            }
            .gCard()

            GSectionHeader(title: "Popis vady")
            TextField("Např. po týdnu se rozpáral šev", text: $problem, axis: .vertical)
                .font(.gBody)
                .lineLimit(3...6)
                .focused($focused)
                .gCard()

            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: "paperclip", accent: .gInteractive, size: 36)
                Text("Účtenku z George k reklamaci přiložíme automaticky.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            GPrimaryButton(title: "Odeslat reklamaci", icon: "paperplane.fill",
                           disabled: problem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                focused = false
                withAnimation(.snappy) { sent = true }
            }
        }
        .padding(GSpacing.l)
    }

    private var done: some View {
        VStack(spacing: GSpacing.l) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56)).foregroundStyle(Color.gSuccess)
                .padding(.top, GSpacing.xxl)
            Text("Reklamace odeslána").font(.gTitle).foregroundStyle(Color.gTextPrimary)
            Text("\(receipt.store) dostal reklamaci na „\(items[min(selected, items.count - 1)].name)“ i s účtenkou. Odpověď vám přijde do zpráv v George.")
                .font(.gBody).foregroundStyle(Color.gTextSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            GStatusBadge(text: "Číslo reklamace R-\(receipt.receiptNumber.filter(\.isNumber).suffix(5))", kind: .info)
        }
        .padding(GSpacing.l)
        .frame(maxWidth: .infinity)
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
