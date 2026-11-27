import SwiftUI

/// Full-screen QR Platba scanner. Calls `onScan` once with the first valid SPAYD it sees.
struct QRScannerScreen: View {
    var onScan: (SpaydPayment) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var access: PayCameraAccess = .checking
    @State private var camera: PayCameraSession?
    @State private var torchOn = false
    @State private var errorText: String?
    @State private var errorToken = 0
    @State private var lastInvalid: String?
    @State private var found = false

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
                PayNoCameraView(text: "Tady nelze skenovat. Vyzkoušejte načtení s ukázkovou QR Platbou.",
                                onSimulate: { handle(SPAYD.testSample) },
                                onClose: close)
                    .overlay(alignment: .bottom) {
                        if let errorText { PayScannerMessage(text: errorText, isError: true).padding(.bottom, 140) }
                    }
            }
        }
        .statusBarHidden(access == .authorized)
        .task {
            let result = await PayCameraAccess.resolve()
            if result == .authorized {
                let session = PayCameraSession()
                session.onCode = { handle($0) }
                session.start(detectQR: true, capturePhotos: false)
                camera = session
            }
            access = result
        }
        .onDisappear {
            if torchOn { PayTorch.set(false) }
            camera?.stop()
        }
    }

    private var cameraLayer: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let camera {
                PayCameraPreview(session: camera.session).ignoresSafeArea()
            }
            GeometryReader { geo in
                let side = min(geo.size.width * 0.72, 300)
                PayViewfinder(size: CGSize(width: side, height: side), highlighted: found)
            }
            .ignoresSafeArea()
            VStack {
                PayScannerTopBar(title: "QR kód", showsTorch: PayTorch.isAvailable, torchOn: $torchOn, onClose: close)
                Spacer()
                Group {
                    if let errorText {
                        PayScannerMessage(text: errorText, isError: true)
                    } else if found {
                        PayScannerMessage(text: "QR Platba načtena")
                    } else {
                        PayScannerMessage(text: "Namiřte fotoaparát na QR kód s platbou")
                    }
                }
                .animation(.easeOut(duration: 0.2), value: errorText)
                .padding(.bottom, GSpacing.xxxl)
            }
        }
    }

    private func handle(_ code: String) {
        guard !found else { return }
        if let payment = SPAYD.parse(code) {
            found = true
            errorText = nil
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            camera?.stop()
            if torchOn { PayTorch.set(false); torchOn = false }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onScan(payment) }
            return
        }
        // The same wrong code is reported every frame. Warn once until it disappears for a while.
        guard code != lastInvalid || errorText == nil else { return }
        let repeated = code == lastInvalid
        lastInvalid = code
        withAnimation { errorText = "Tento QR kód neobsahuje platbu. Naskenujte QR Platbu z faktury nebo od příjemce." }
        if !repeated { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
        errorToken += 1
        let token = errorToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if token == errorToken { withAnimation { errorText = nil } }
        }
    }

    private func close() {
        if torchOn { PayTorch.set(false) }
        camera?.stop()
        dismiss()
    }
}
