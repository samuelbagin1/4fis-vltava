import SwiftUI
import VisionKit

/// What Vyfotit a poslat should look for.
enum TextScanMode: String, Identifiable {
    case iban, account, slip
    var id: String { rawValue }

    var title: String {
        switch self {
        case .iban: return "Naskenovat IBAN"
        case .account: return "Naskenovat číslo účtu"
        case .slip: return "Naskenovat složenku"
        }
    }

    var hint: String {
        switch self {
        case .iban: return "Namiřte fotoaparát na IBAN"
        case .account: return "Namiřte fotoaparát na číslo účtu"
        case .slip: return "Namiřte fotoaparát na složenku nebo fakturu"
        }
    }

    /// Sample text for the simulated scan where there is no camera.
    var sampleText: String {
        switch self {
        case .iban: return "Bistro Vltava s.r.o.\nIBAN: CZ13 2010 0000 0027 0034 5607\nBIC: FIOBCZPPXXX"
        case .account: return "Platbu pošlete na účet\nČíslo účtu: 2700345607/2010"
        case .slip: return "Složenka\nČíslo účtu příjemce: 2700345607/2010\nČástka: 1 249,00 Kč\nVariabilní symbol: 2026114"
        }
    }
}

struct TextScanResult {
    var account: String
    var amount: Decimal?
    var variableSymbol: String?
}

/// What the scanner found so far. Values stay once found, so a shaky camera does not lose them.
struct TextScanFindings: Equatable {
    var account: String?
    var amount: Decimal?
    var variableSymbol: String?

    var isEmpty: Bool { account == nil && amount == nil && variableSymbol == nil }

    func isComplete(for mode: TextScanMode) -> Bool {
        mode == .slip ? (account != nil && amount != nil && variableSymbol != nil) : account != nil
    }

    func canUse(for mode: TextScanMode) -> Bool {
        mode == .slip ? !isEmpty : account != nil
    }

    mutating func merge(_ text: String, mode: TextScanMode) {
        switch mode {
        case .iban:
            if account == nil { account = Self.iban(in: text) }
        case .account:
            if account == nil { account = ScanTextExtractor.account(in: text) ?? Self.iban(in: text) }
        case .slip:
            if account == nil { account = ScanTextExtractor.account(in: text) ?? Self.iban(in: text) }
            if amount == nil { amount = ScanTextExtractor.amount(in: text) }
            if variableSymbol == nil { variableSymbol = ScanTextExtractor.variableSymbol(in: text) }
        }
    }

    /// IBAN that passes mod 97 and, for CZ, the domestic checksum.
    private static func iban(in text: String) -> String? {
        guard let iban = ScanTextExtractor.iban(in: text), AccountValidation.ibanIssue(iban) == nil else { return nil }
        return iban
    }

    var displayAccount: String? {
        guard let account else { return nil }
        return account.first?.isLetter == true ? IBAN.formatted(account) : account
    }

    var result: TextScanResult { TextScanResult(account: account ?? "", amount: amount, variableSymbol: variableSymbol) }
}

/// Full-screen text scanner. Live recognition with VisionKit when supported, otherwise a photo read with Vision.
struct TextScanScreen: View {
    var mode: TextScanMode
    var onResult: (TextScanResult) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var access: PayCameraAccess = .checking
    @State private var findings = TextScanFindings()
    @State private var torchOn = false
    @State private var camera: PayCameraSession?
    @State private var processing = false
    @State private var errorText: String?

    private var liveSupported: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    var body: some View {
        ZStack {
            switch access {
            case .checking:
                Color.black.ignoresSafeArea()
                ProgressView().tint(.white)
            case .authorized:
                cameraLayer
            case .denied:
                PayCameraDeniedView(onClose: close)
            case .unavailable:
                PayNoCameraView(text: "Tady nelze skenovat. Vyzkoušejte načtení s ukázkovým textem.",
                                onSimulate: simulate,
                                onClose: close)
            }
        }
        .overlay(alignment: .bottom) {
            if !findings.isEmpty {
                resultCard
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: findings)
        .statusBarHidden(access == .authorized)
        .task {
            let result = await PayCameraAccess.resolve()
            if result == .authorized && !liveSupported {
                let session = PayCameraSession()
                session.start(detectQR: false, capturePhotos: true)
                camera = session
            }
            access = result
        }
        .onDisappear {
            if torchOn { PayTorch.set(false) }
            camera?.stop()
        }
    }

    // MARK: Camera

    private var cameraLayer: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if liveSupported {
                PayLiveTextScanner { text in
                    var f = findings
                    f.merge(text, mode: mode)
                    if f != findings {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        findings = f
                    }
                }
                .ignoresSafeArea()
            } else if let camera {
                PayCameraPreview(session: camera.session).ignoresSafeArea()
            }
            GeometryReader { geo in
                let w = geo.size.width - 2 * GSpacing.xl
                PayViewfinder(size: CGSize(width: w, height: mode == .slip ? w * 0.75 : 130),
                              highlighted: findings.isComplete(for: mode))
            }
            .ignoresSafeArea()
            VStack(spacing: GSpacing.m) {
                PayScannerTopBar(title: mode.title, showsTorch: PayTorch.isAvailable, torchOn: $torchOn, onClose: close)
                Spacer()
                if findings.isEmpty {
                    if let errorText {
                        PayScannerMessage(text: errorText, isError: true)
                    } else {
                        PayScannerMessage(text: liveSupported ? mode.hint : mode.hint + " a vyfoťte ho")
                    }
                    if !liveSupported {
                        captureButton
                    }
                }
            }
            .padding(.bottom, GSpacing.xl)
            .animation(.easeOut(duration: 0.2), value: errorText)
        }
    }

    private var captureButton: some View {
        Button(action: capture) {
            ZStack {
                Circle().stroke(Color.white, lineWidth: 4).frame(width: 76, height: 76)
                Circle().fill(Color.white).frame(width: 62, height: 62)
                if processing { ProgressView().tint(Color.gInteractive) }
            }
        }
        .buttonStyle(GPressStyle())
        .disabled(processing)
        .accessibilityLabel("Vyfotit")
    }

    // MARK: Result

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack {
                Text("Načtené údaje").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                Spacer()
                if findings.isComplete(for: mode) {
                    GStatusBadge(text: "Hotovo", kind: .ok)
                } else if access == .authorized && liveSupported {
                    GStatusBadge(text: "Hledáme…", kind: .info)
                }
            }
            VStack(spacing: 0) {
                resultRow(label: findings.account?.first?.isLetter == true ? "IBAN" : "Číslo účtu",
                          value: findings.displayAccount)
                if mode == .slip {
                    resultRow(label: "Částka", value: findings.amount.map { Money.format($0) })
                    resultRow(label: "Variabilní symbol", value: findings.variableSymbol)
                }
            }
            Text("Údaje před odesláním platby zkontrolujte.")
                .font(.gSmall).foregroundStyle(Color.gTextSecondary)
            GPrimaryButton(title: "Použít", icon: "checkmark", disabled: !findings.canUse(for: mode)) {
                finish()
            }
            Button("Skenovat znovu") {
                findings = TextScanFindings()
                errorText = nil
            }
            .font(.gButton).foregroundStyle(Color.gInteractive)
            .frame(maxWidth: .infinity)
        }
        .padding(GSpacing.l)
        .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
        .padding(.horizontal, GSpacing.m)
        .padding(.bottom, GSpacing.s)
    }

    private func resultRow(label: String, value: String?) -> some View {
        HStack {
            Image(systemName: value == nil ? "circle.dashed" : "checkmark.circle.fill")
                .foregroundStyle(value == nil ? Color.gBorder : Color.gSuccess)
            Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            Spacer(minLength: GSpacing.m)
            Text(value ?? "Nenalezeno")
                .font(value == nil ? .gCaption : .gBodyMedium)
                .foregroundStyle(value == nil ? Color.gTextSecondary : Color.gTextPrimary)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.vertical, 6)
    }

    // MARK: Actions

    private func capture() {
        guard let camera, !processing else { return }
        processing = true
        errorText = nil
        camera.capturePhoto { image in
            guard let image else {
                processing = false
                errorText = "Fotku se nepodařilo pořídit. Zkuste to znovu."
                return
            }
            Task { @MainActor in
                let text = await PayTextRecognizer.recognize(image)
                var f = findings
                f.merge(text, mode: mode)
                processing = false
                if f.isEmpty {
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                    errorText = mode == .slip
                        ? "Na fotce jsme nenašli údaje k platbě. Zkuste to blíž a při lepším světle."
                        : "Na fotce jsme nenašli platné číslo účtu. Zkuste to blíž a při lepším světle."
                } else {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    findings = f
                }
            }
        }
    }

    private func simulate() {
        var f = TextScanFindings()
        f.merge(mode.sampleText, mode: mode)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        findings = f
    }

    private func finish() {
        if torchOn { PayTorch.set(false) }
        camera?.stop()
        onResult(findings.result)
    }

    private func close() {
        if torchOn { PayTorch.set(false) }
        camera?.stop()
        dismiss()
    }
}

/// VisionKit live text scanner. Reports all text currently in view.
struct PayLiveTextScanner: UIViewControllerRepresentable {
    var onText: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.text()],
                                           qualityLevel: .accurate,
                                           recognizesMultipleItems: true,
                                           isHighFrameRateTrackingEnabled: false,
                                           isPinchToZoomEnabled: true,
                                           isGuidanceEnabled: false,
                                           isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {
        context.coordinator.parent = self
        if !vc.isScanning { try? vc.startScanning() }
    }

    static func dismantleUIViewController(_ vc: DataScannerViewController, coordinator: Coordinator) {
        vc.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var parent: PayLiveTextScanner
        init(parent: PayLiveTextScanner) { self.parent = parent }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            report(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            report(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            report([item])
        }

        private func report(_ items: [RecognizedItem]) {
            let text = items.compactMap { item -> String? in
                if case .text(let t) = item { return t.transcript }
                return nil
            }.joined(separator: "\n")
            if !text.isEmpty { parent.onText(text) }
        }
    }
}
