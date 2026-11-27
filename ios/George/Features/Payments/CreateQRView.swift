import SwiftUI
import UIKit

/// Vytvořit QR kód: a QR Platba other people scan to send money to one of your accounts.
struct CreateQRView: View {
    @Environment(BankStore.self) private var store
    @Environment(PaymentFlow.self) private var flow

    enum Field: Hashable { case vs, message }

    @State private var accountId = ""
    @State private var amountText = ""
    @State private var variableSymbol = ""
    @State private var message = ""
    @State private var showsQR = false
    @State private var copied = false
    @FocusState private var amountFocused: Bool
    @FocusState private var focus: Field?

    private let messageLimit = 60

    private var account: Account? { store.account(accountId) }
    private var amount: Decimal? { AmountInput.parse(amountText) }

    private var payload: String? {
        guard let account, !account.iban.isEmpty else { return nil }
        return SPAYD.build(iban: account.iban, amount: amount, message: message.trimmingCharacters(in: .whitespaces),
                           recipientName: store.customer.fullName, variableSymbol: variableSymbol)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.l) {
                if showsQR, let account, let payload {
                    qrResult(account: account, payload: payload)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else {
                    form
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.m)
            .padding(.bottom, GSpacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .payBackground()
        .navigationTitle("Vytvořit QR kód")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if !showsQR {
                GPrimaryButton(title: "Vytvořit QR kód", icon: "qrcode", disabled: payload == nil) {
                    focus = nil
                    amountFocused = false
                    withAnimation(.spring(duration: 0.35)) { showsQR = true }
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
                .padding(.horizontal, GSpacing.l)
                .padding(.vertical, GSpacing.s)
                .background(Color.gBackground.opacity(0.95).ignoresSafeArea())
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Hotovo") { focus = nil; amountFocused = false }
            }
        }
        .onAppear {
            let accounts = store.qrReceivingAccounts
            if !accounts.contains(where: { $0.id == accountId }) {
                accountId = accounts.first(where: { $0.id == flow.draft.fromAccountId })?.id ?? accounts.first?.id ?? ""
            }
        }
    }

    // MARK: Form

    private var form: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            Label("Vytvořte QR kód a nechte si poslat peníze. Plátce ho naskenuje ve své bankovní aplikaci.",
                  systemImage: "qrcode.viewfinder")
                .font(.gCaption).foregroundStyle(Color.gInteractive)
                .padding(GSpacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.gInteractiveWeak, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))

            PayCard {
                PayAccountPicker(label: "Na účet", accounts: store.qrReceivingAccounts, selection: $accountId)
            }

            PayCard(title: "Částka") {
                PayAmountField(text: $amountText, focus: $amountFocused)
                Text("Nepovinné. Bez částky ji plátce zadá sám.")
                    .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                    .frame(maxWidth: .infinity)
            }

            PayCard(title: "Platební údaje") {
                PayField(label: "Variabilní symbol", hint: "Nepovinné, až 10 číslic.") {
                    TextField("", text: $variableSymbol)
                        .keyboardType(.numberPad)
                        .focused($focus, equals: .vs)
                        .onChange(of: variableSymbol) { _, v in
                            let d = String(v.filter(\.isPayDigit).prefix(PaymentLimits.symbol))
                            if d != v { variableSymbol = d }
                        }
                }
                PayField(label: "Zpráva pro plátce", counter: "\(message.count)/\(messageLimit)") {
                    TextField("Např. Za lístky do kina", text: $message)
                        .focused($focus, equals: .message)
                        .submitLabel(.done)
                        .onChange(of: message) { _, v in
                            if v.count > messageLimit { message = String(v.prefix(messageLimit)) }
                        }
                }
            }
        }
    }

    // MARK: Result

    private func qrResult(account: Account, payload: String) -> some View {
        let qr = QRCodeImage.make(from: payload)
        let shareImage = qr.map { Self.shareImage(qr: $0, caption: captionLines(account: account)) }
        return VStack(spacing: GSpacing.l) {
            VStack(spacing: GSpacing.m) {
                if let qr {
                    Image(uiImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .padding(GSpacing.m)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                        .frame(maxWidth: 260)
                        .accessibilityLabel("QR kód pro platbu na účet \(account.number)")
                }
                if let amount {
                    GAmountText(value: amount, size: 30)
                } else {
                    Text("Částku zadá plátce").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                }
                Text(store.customer.fullName).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            .frame(maxWidth: .infinity)
            .gCard()

            PayCard(title: "Údaje k platbě") {
                VStack(spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Číslo účtu").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        Spacer(minLength: GSpacing.l)
                        Text(account.number).font(.gCallout).foregroundStyle(Color.gTextPrimary)
                    }
                    .padding(.vertical, 6)
                    PaySummaryRow(label: "IBAN", value: IBAN.formatted(account.iban))
                    PaySummaryRow(label: "Účet", value: account.name)
                    if !variableSymbol.isEmpty { PaySummaryRow(label: "Variabilní symbol", value: variableSymbol) }
                    if !message.isEmpty { PaySummaryRow(label: "Zpráva", value: message) }
                }
            }

            VStack(spacing: GSpacing.m) {
                if let shareImage {
                    let image = Image(uiImage: shareImage)
                    ShareLink(item: image,
                              subject: Text("QR Platba"),
                              message: Text(shareText(account: account)),
                              preview: SharePreview("QR Platba", image: image)) {
                        Label("Sdílet QR kód", systemImage: "square.and.arrow.up")
                            .font(.gButton).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                            .background(Color.gInteractive, in: Capsule())
                    }
                    .buttonStyle(GPressStyle())
                }
                Button {
                    UIPasteboard.general.string = account.number
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    withAnimation { copied = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { copied = false } }
                } label: {
                    Label(copied ? "Zkopírováno" : "Kopírovat číslo účtu", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.gButton).foregroundStyle(Color.gInteractive)
                        .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                        .overlay(Capsule().stroke(Color.gInteractive, lineWidth: 1.5))
                }
                .buttonStyle(GPressStyle())
                Button("Upravit údaje") {
                    withAnimation(.spring(duration: 0.35)) { showsQR = false }
                }
                .font(.gButton).foregroundStyle(Color.gInteractive)
                .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
            }
        }
    }

    private func captionLines(account: Account) -> [String] {
        var lines = [store.customer.fullName, account.number]
        if let amount { lines.insert(Money.format(amount), at: 0) }
        return lines
    }

    private func shareText(account: Account) -> String {
        var lines = ["Pošlete mi prosím platbu.", "Příjemce: \(store.customer.fullName)",
                     "Číslo účtu: \(account.number)", "IBAN: \(IBAN.formatted(account.iban))"]
        if let amount { lines.append("Částka: \(Money.format(amount))") }
        if !variableSymbol.isEmpty { lines.append("Variabilní symbol: \(variableSymbol)") }
        if !message.isEmpty { lines.append("Zpráva: \(message)") }
        return lines.joined(separator: "\n")
    }

    /// QR on a white card with a quiet zone and a short caption, so it scans from any chat app.
    static func shareImage(qr: UIImage, caption: [String]) -> UIImage {
        let side: CGFloat = 900
        let margin: CGFloat = 70
        let lineHeight: CGFloat = 52
        let size = CGSize(width: side, height: side + CGFloat(caption.count) * lineHeight + margin / 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            ctx.cgContext.interpolationQuality = .none
            qr.draw(in: CGRect(x: margin, y: margin, width: side - 2 * margin, height: side - 2 * margin))
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            for (i, line) in caption.enumerated() {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: i == 0 ? 40 : 32, weight: i == 0 ? .semibold : .regular),
                    .foregroundColor: UIColor(Color.gNavy),
                    .paragraphStyle: style,
                ]
                let rect = CGRect(x: margin, y: side - margin / 2 + CGFloat(i) * lineHeight, width: side - 2 * margin, height: lineHeight)
                (line as NSString).draw(in: rect, withAttributes: attrs)
            }
        }
    }
}
