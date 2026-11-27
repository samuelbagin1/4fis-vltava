import CoreImage.CIFilterBuiltins
import SwiftUI

/// QR výběr z bankomatu: pick an amount (max 30 000 Kč per day), confirm, show QR + 6-digit code valid 15 minutes.
struct CardsQRWithdrawalSheet: View {
    var cardId: String

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var amount: Int = 2000
    @State private var custom = ""
    @State private var useCustom = false
    @State private var step: Step = .amount
    @State private var code = ""
    @State private var expiry = Date()
    @State private var qrImage: UIImage?

    enum Step { case amount, auth, code }

    private let presets = [500, 1000, 2000, 3000, 5000, 10000]
    private let maxAmount = 30000

    private var chosen: Int { useCustom ? (Int(custom) ?? 0) : amount }
    private var valid: Bool { chosen >= 100 && chosen <= maxAmount && chosen % 100 == 0 }

    var body: some View {
        CardsSheetChrome(title: "QR výběr z bankomatu") {
            switch step {
            case .amount: amountStep
            case .auth:
                CardsAuthStep(subtitle: "Potvrďte výběr \(CardsFormat.kc(Decimal(chosen)))", reason: "QR výběr z bankomatu") { generate() }
                    .padding(.top, GSpacing.l)
            case .code: codeStep
            }
        }
    }

    private var amountStep: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: "qrcode")
                Text("Výběr připravíte v mobilu. U bankomatu České spořitelny zvolíte QR výběr a kartu ani PIN nepotřebujete.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            .gCard()

            VStack(alignment: .leading, spacing: GSpacing.m) {
                Text("Kolik chcete vybrat?").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: GSpacing.s), count: 3), spacing: GSpacing.s) {
                    ForEach(presets, id: \.self) { p in
                        let on = !useCustom && amount == p
                        Button { withAnimation(.snappy) { amount = p; useCustom = false } } label: {
                            Text(CardsFormat.kc(Decimal(p))).font(.gCaptionMedium)
                                .foregroundStyle(on ? .white : Color.gInteractive)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(on ? Color.gInteractive : Color.gInteractiveWeak, in: Capsule())
                        }
                        .buttonStyle(GPressStyle())
                    }
                }
                HStack {
                    TextField("Jiná částka", text: $custom)
                        .keyboardType(.numberPad)
                        .font(.gBody)
                        .onChange(of: custom) { _, v in
                            let digits = v.filter(\.isNumber)
                            if digits != v { custom = digits }
                            useCustom = !digits.isEmpty
                        }
                    Text("Kč").font(.gBody).foregroundStyle(Color.gTextSecondary)
                }
                .padding(GSpacing.m)
                .background(Color.gBackground, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                if useCustom && !valid {
                    Text("Zadejte částku od 100 do 30 000 Kč v násobcích 100 Kč.").font(.gCaption).foregroundStyle(Color.gError)
                }
                Text("Denní limit QR výběrů je 30 000 Kč.").font(.gSmall).foregroundStyle(Color.gTextSecondary)
            }
            .gCard()

            if let acc = store.card(cardId).flatMap({ store.account($0.accountId) }) {
                HStack {
                    Text("Z účtu").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(acc.name).font(.gCallout).foregroundStyle(Color.gTextPrimary)
                        Text("Dostupný zůstatek \(Money.format(acc.balance))").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                    }
                }
                .gCard()
            }
            GPrimaryButton(title: "Pokračovat", disabled: !valid) {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                withAnimation { step = .auth }
            }
        }
    }

    private var codeStep: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let left = Int(expiry.timeIntervalSince(ctx.date))
            VStack(spacing: GSpacing.l) {
                Text(CardsFormat.kc(Decimal(chosen))).font(.gBalance).foregroundStyle(Color.gTextPrimary)
                ZStack {
                    if let img = qrImage {
                        Image(uiImage: img).interpolation(.none).resizable().scaledToFit()
                            .padding(GSpacing.l)
                    }
                    if left <= 0 {
                        RoundedRectangle(cornerRadius: GRadius.card).fill(.ultraThinMaterial)
                        Text("Platnost vypršela").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    }
                }
                .frame(width: 240, height: 240)
                .background(.white, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
                .gCardShadow()

                VStack(spacing: GSpacing.xs) {
                    Text("Kód pro výběr").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    HStack(spacing: 6) {
                        Text(String(code.prefix(3)) + " " + String(code.suffix(3))).font(.inter(32, .bold)).tracking(3)
                            .foregroundStyle(Color.gTextPrimary)
                        Button { UIPasteboard.general.string = code } label: {
                            Image(systemName: "doc.on.doc").font(.system(size: 15)).foregroundStyle(Color.gInteractive)
                        }
                        .accessibilityLabel("Kopírovat kód")
                    }
                }
                HStack(spacing: 6) {
                    Image(systemName: "timer")
                    Text(left > 0 ? "Platí ještě \(CardsFormat.countdown(left))" : "Vytvořte nový QR kód")
                        .monospacedDigit()
                }
                .font(.gCaptionMedium)
                .foregroundStyle(left > 60 ? Color.gInteractive : Color.gError)

                VStack(alignment: .leading, spacing: GSpacing.s) {
                    instruction(1, "Na bankomatu České spořitelny zvolte QR výběr.")
                    instruction(2, "Načtěte QR kód, nebo zadejte šestimístný kód.")
                    instruction(3, "Vyzvedněte si hotovost. Kartu ani PIN nepotřebujete.")
                }
                .gCard()

                if left > 0 {
                    GPrimaryButton(title: "Hotovo") { dismiss() }
                } else {
                    GPrimaryButton(title: "Vytvořit nový kód") { withAnimation { step = .auth } }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func instruction(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: GSpacing.m) {
            Text("\(n)").font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                .frame(width: 24, height: 24).background(Color.gInteractiveWeak, in: Circle())
            Text(text).font(.gCaption).foregroundStyle(Color.gTextPrimary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func makeQR() -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data("CSATM*1.0*CODE:\(code)*AM:\(chosen).00*CC:CZK*CARD:\(cardId)*".utf8)
        filter.correctionLevel = "M"
        guard let out = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    private func generate() {
        code = String(format: "%06llu", CardsFormat.stableHash(cardId + "\(Date().timeIntervalSince1970)") % 1_000_000)
        expiry = Date().addingTimeInterval(15 * 60)
        qrImage = makeQR()
        withAnimation { step = .code }
    }
}
