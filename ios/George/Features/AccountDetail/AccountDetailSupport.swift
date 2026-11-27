import SwiftUI
import UIKit
import PDFKit
import CoreImage
import CoreImage.CIFilterBuiltins

// Shared helpers for the account detail and transaction detail screens.

// MARK: BankStore additions

extension BankStore {
    func renameAccount(_ accountId: String, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let i = accounts.firstIndex(where: { $0.id == accountId }) else { return }
        accounts[i].name = trimmed
    }

    func setAccent(_ accent: String, accountId: String) {
        if let i = accounts.firstIndex(where: { $0.id == accountId }) { accounts[i].accent = accent }
    }

    /// Sum of pending outgoing transactions as a positive number ("Blokováno").
    func blockedAmount(for accountId: String) -> Decimal {
        transactions(for: accountId).filter { $0.pending && $0.amount < 0 }.reduce(0) { $0 - $1.amount }
    }
}

// MARK: Account facts that the shared model does not carry

extension Account {
    var accentColor: Color { Color.gAccent(accent) }

    var hasIBAN: Bool { !iban.isEmpty }

    var ibanCompact: String { iban.replacingOccurrences(of: " ", with: "") }

    var bic: String { "GIBACZPX" }

    var kindTitle: String {
        switch kind {
        case .current: return "Běžný účet"
        case .savings: return "Spořicí účet"
        case .credit: return "Kreditní karta"
        case .pension: return "Penzijní spoření"
        case .investment: return "Investice"
        }
    }

    var interestRate: String {
        switch kind {
        case .current: return "0,01 % p. a."
        case .savings: return "3,50 % p. a."
        case .credit: return "24,90 % p. a."
        case .pension: return "Dle výnosu fondu"
        case .investment: return "Dle výnosu fondu"
        }
    }

    var openedDate: Date {
        let comps: DateComponents
        switch kind {
        case .current: comps = DateComponents(year: 2023, month: 9, day: 4)
        case .savings: comps = DateComponents(year: 2023, month: 10, day: 12)
        case .credit: comps = DateComponents(year: 2025, month: 2, day: 20)
        case .pension: comps = DateComponents(year: 2024, month: 1, day: 8)
        case .investment: comps = DateComponents(year: 2025, month: 6, day: 2)
        }
        return Calendar.current.date(from: comps) ?? Date()
    }

    var overdraftInfo: String {
        switch kind {
        case .current: return "Nesjednáno"
        case .credit: return "Úvěrový rámec 30 000,00 Kč"
        default: return "Nelze sjednat"
        }
    }
}

extension Transaction.Kind {
    var title: String {
        switch self {
        case .card: return "Platba kartou"
        case .transfer: return "Odchozí úhrada"
        case .incoming: return "Příchozí úhrada"
        case .standingOrder: return "Trvalý příkaz"
        case .directDebit: return "Inkaso"
        case .atm: return "Výběr z bankomatu"
        }
    }
}

// MARK: Copy toast

struct CopyToastModifier: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                HStack(spacing: GSpacing.s) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.gSuccess)
                    Text(message).font(.gCaptionMedium).foregroundStyle(.white)
                }
                .padding(.horizontal, GSpacing.l)
                .padding(.vertical, GSpacing.m)
                .background(Color.gNavy, in: Capsule())
                .padding(.bottom, 110)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: message) {
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    withAnimation { self.message = nil }
                }
            }
        }
        .animation(.spring(duration: 0.3), value: message)
    }
}

extension View {
    func copyToast(_ message: Binding<String?>) -> some View { modifier(CopyToastModifier(message: message)) }
}

// MARK: White card with rows separated by dividers

struct AccountCardList<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
            .gCardShadow()
    }
}

// MARK: Round action in a colored header (translucent white circle)

struct HeaderRoundAction: View {
    var title: String
    var icon: String
    var body: some View {
        VStack(spacing: GSpacing.s) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: GSize.roundButton, height: GSize.roundButton)
                .background(.white.opacity(0.2), in: Circle())
            Text(title)
                .font(.gSmall)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: Segmented control, selected segment is a white pill

struct PillSegmented<T: Hashable>: View {
    var options: [(T, String)]
    @Binding var selection: T
    var selectedText: Color

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { option in
                let selected = option.0 == selection
                Button {
                    withAnimation(.spring(duration: 0.25)) { selection = option.0 }
                } label: {
                    Text(option.1)
                        .font(.gCaptionMedium)
                        .foregroundStyle(selected ? selectedText : .white)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background {
                            if selected { Capsule().fill(.white).shadow(color: .black.opacity(0.08), radius: 2, y: 1) }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(.white.opacity(0.18), in: Capsule())
    }
}

// MARK: PDF

/// Shows a PDF file with PDFKit and lets the user share it.
struct PDFPreviewSheet: View {
    var url: URL
    var title: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PDFKitView(url: url)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { dismiss() } }
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                    }
                }
        }
    }
}

struct PDFKitView: UIViewRepresentable {
    var url: URL
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.backgroundColor = UIColor.systemGroupedBackground
        view.document = PDFDocument(url: url)
        return view
    }
    func updateUIView(_ view: PDFView, context: Context) {
        if view.document?.documentURL != url { view.document = PDFDocument(url: url) }
    }
}

/// Small layout helper on top of UIGraphicsPDFRenderer: A4 pages, a cursor, automatic page breaks.
final class PDFComposer {
    static let page = CGRect(x: 0, y: 0, width: 595, height: 842)
    let margin: CGFloat = 48
    private(set) var y: CGFloat = 0
    private var context: UIGraphicsPDFRendererContext!
    private var footer: String

    static let navy = UIColor(red: 10 / 255, green: 40 / 255, blue: 92 / 255, alpha: 1)
    static let grey = UIColor(red: 83 / 255, green: 112 / 255, blue: 144 / 255, alpha: 1)
    static let brand = UIColor(red: 40 / 255, green: 112 / 255, blue: 237 / 255, alpha: 1)
    static let green = UIColor(red: 5 / 255, green: 127 / 255, blue: 25 / 255, alpha: 1)
    static let line = UIColor(red: 228 / 255, green: 234 / 255, blue: 240 / 255, alpha: 1)

    static func font(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "Inter-Bold"
        case .semibold: name = "Inter-SemiBold"
        case .medium: name = "Inter-Medium"
        default: name = "Inter-Regular"
        }
        return UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: weight)
    }

    var width: CGFloat { Self.page.width - margin * 2 }

    init(footer: String) { self.footer = footer }

    /// Renders and writes to a temp file. Returns the file URL.
    static func write(fileName: String, footer: String, draw: (PDFComposer) -> Void) -> URL? {
        let composer = PDFComposer(footer: footer)
        let renderer = UIGraphicsPDFRenderer(bounds: page, format: {
            let f = UIGraphicsPDFRendererFormat()
            f.documentInfo = [kCGPDFContextCreator as String: "George", kCGPDFContextTitle as String: fileName]
            return f
        }())
        let data = renderer.pdfData { ctx in
            composer.context = ctx
            composer.newPage()
            draw(composer)
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName).appendingPathExtension("pdf")
        do { try data.write(to: url, options: .atomic); return url } catch { return nil }
    }

    func newPage() {
        context.beginPage()
        y = margin
        // brand strip and footer
        Self.brand.setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: Self.page.width, height: 6))
        let footerAttr: [NSAttributedString.Key: Any] = [.font: Self.font(8), .foregroundColor: Self.grey]
        (footer as NSString).draw(at: CGPoint(x: margin, y: Self.page.height - 32), withAttributes: footerAttr)
    }

    func ensureSpace(_ height: CGFloat) {
        if y + height > Self.page.height - 56 { newPage() }
    }

    func text(_ string: String, size: CGFloat = 10, weight: UIFont.Weight = .regular, color: UIColor = PDFComposer.navy,
              x: CGFloat? = nil, width w: CGFloat? = nil, align: NSTextAlignment = .left, advance: Bool = true) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = .byWordWrapping
        let attr: [NSAttributedString.Key: Any] = [.font: Self.font(size, weight), .foregroundColor: color, .paragraphStyle: style]
        let drawWidth = w ?? width
        let rect = (string as NSString).boundingRect(with: CGSize(width: drawWidth, height: .greatestFiniteMagnitude),
                                                     options: [.usesLineFragmentOrigin], attributes: attr, context: nil)
        ensureSpace(rect.height)
        (string as NSString).draw(with: CGRect(x: x ?? margin, y: y, width: drawWidth, height: rect.height.rounded(.up)),
                                  options: [.usesLineFragmentOrigin], attributes: attr, context: nil)
        if advance { y += rect.height.rounded(.up) }
    }

    /// Label on the left, value on the right, one row.
    func row(_ label: String, _ value: String, valueWeight: UIFont.Weight = .medium, valueColor: UIColor = PDFComposer.navy) {
        ensureSpace(20)
        let startY = y
        text(label, size: 10, color: Self.grey, width: width * 0.45, advance: false)
        text(value, size: 10, weight: valueWeight, color: valueColor, x: margin + width * 0.45, width: width * 0.55, align: .right)
        y = max(y, startY + 16) + 4
    }

    func space(_ h: CGFloat) { y += h }

    func divider() {
        ensureSpace(10)
        Self.line.setFill()
        UIRectFill(CGRect(x: margin, y: y + 4, width: width, height: 1))
        y += 10
    }
}

// MARK: QR (SPAYD)

enum SpaydQR {
    /// "SPD*1.0*ACC:CZ65...*AM:249.00*CC:CZK*X-VS:2026001*MSG:Obed*"
    static func payload(iban: String, amount: Decimal?, currency: String, variableSymbol: String, message: String) -> String {
        var parts = ["SPD", "1.0", "ACC:\(iban.replacingOccurrences(of: " ", with: ""))"]
        if let amount, amount > 0 {
            let f = NumberFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.minimumFractionDigits = 2
            f.maximumFractionDigits = 2
            f.usesGroupingSeparator = false
            parts.append("AM:\(f.string(from: amount as NSDecimalNumber) ?? "0.00")")
        }
        parts.append("CC:\(currency)")
        let vs = variableSymbol.filter(\.isNumber)
        if !vs.isEmpty { parts.append("X-VS:\(vs.prefix(10))") }
        let msg = message.replacingOccurrences(of: "*", with: "").trimmingCharacters(in: .whitespaces)
        if !msg.isEmpty { parts.append("MSG:\(msg.prefix(60))") }
        return parts.joined(separator: "*") + "*"
    }

    static func image(for string: String, scale: CGFloat = 12) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: scale, y: scale)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

// MARK: Parsing user input

enum FormAmount {
    /// Accepts "1 249,50", "1249.5", "249".
    static func parse(_ text: String) -> Decimal? {
        let cleaned = text.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let d = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")), d >= 0 else { return nil }
        return d
    }
}

enum FormAccount {
    /// "19-2000145399/0800" or "2000145399/0800", or a CZ IBAN.
    static func isValid(_ text: String) -> Bool {
        let t = text.replacingOccurrences(of: " ", with: "").uppercased()
        if t.hasPrefix("CZ") { return t.count == 24 && t.dropFirst(2).allSatisfy(\.isNumber) }
        let pieces = t.split(separator: "/")
        guard pieces.count == 2, pieces[1].count == 4, pieces[1].allSatisfy(\.isNumber) else { return false }
        let number = pieces[0].split(separator: "-", omittingEmptySubsequences: false)
        switch number.count {
        case 1: return (2...10).contains(number[0].count) && number[0].allSatisfy(\.isNumber)
        case 2: return (1...6).contains(number[0].count) && number[0].allSatisfy(\.isNumber)
            && (2...10).contains(number[1].count) && number[1].allSatisfy(\.isNumber)
        default: return false
        }
    }
}
