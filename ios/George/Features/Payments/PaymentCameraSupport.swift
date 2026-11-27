import AVFoundation
import SwiftUI
import UIKit
import Vision

// Camera plumbing shared by the QR scanner and the text scanner (Vyfotit a poslat).

/// Camera permission and hardware state.
enum PayCameraAccess: Equatable {
    case checking, authorized, denied, unavailable

    static var backCamera: AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) ?? AVCaptureDevice.default(for: .video)
    }

    /// Asks for permission when it was never asked. `unavailable` means no camera (simulator).
    static func resolve() async -> PayCameraAccess {
        guard backCamera != nil else { return .unavailable }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .authorized
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .video) ? .authorized : .denied
        default: return .denied
        }
    }
}

enum PayTorch {
    static var isAvailable: Bool { PayCameraAccess.backCamera?.hasTorch == true }

    static func set(_ on: Bool) {
        guard let device = PayCameraAccess.backCamera, device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        } catch {}
    }
}

/// AVCaptureSession with optional QR detection and still photo capture.
final class PayCameraSession: NSObject, AVCaptureMetadataOutputObjectsDelegate, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    /// Called on the main queue for every QR payload seen in a frame.
    var onCode: ((String) -> Void)?

    private let queue = DispatchQueue(label: "cz.vltava.george.camera")
    private let photoOutput = AVCapturePhotoOutput()
    private var configured = false
    private var photoHandler: ((UIImage?) -> Void)?

    func start(detectQR: Bool, capturePhotos: Bool) {
        queue.async { [self] in
            if !configured {
                configured = true
                configure(detectQR: detectQR, capturePhotos: capturePhotos)
            }
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func configure(detectQR: Bool, capturePhotos: Bool) {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = capturePhotos ? .photo : .high
        guard let device = PayCameraAccess.backCamera,
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)
        if detectQR {
            let output = AVCaptureMetadataOutput()
            if session.canAddOutput(output) {
                session.addOutput(output)
                output.setMetadataObjectsDelegate(self, queue: .main)
                if output.availableMetadataObjectTypes.contains(.qr) { output.metadataObjectTypes = [.qr] }
            }
        }
        if capturePhotos, session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }
    }

    func capturePhoto(_ done: @escaping (UIImage?) -> Void) {
        queue.async { [self] in
            guard session.isRunning, session.outputs.contains(photoOutput) else {
                DispatchQueue.main.async { done(nil) }
                return
            }
            photoHandler = done
            photoOutput.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        for object in metadataObjects {
            if let code = (object as? AVMetadataMachineReadableCodeObject)?.stringValue {
                onCode?(code)
                return
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let image = photo.fileDataRepresentation().flatMap(UIImage.init(data:))
        let handler = photoHandler
        photoHandler = nil
        DispatchQueue.main.async { handler?(image) }
    }
}

/// Live camera preview layer.
struct PayCameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.backgroundColor = .black
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}

/// Vision text recognition on a still image. Returns all lines joined by newlines.
enum PayTextRecognizer {
    static func recognize(_ image: UIImage) async -> String {
        guard let cg = image.cgImage else { return "" }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            let supported = (try? request.supportedRecognitionLanguages()) ?? []
            let wanted = ["cs-CZ", "sk-SK", "en-US"].filter(supported.contains)
            if !wanted.isEmpty { request.recognitionLanguages = wanted }
            let handler = VNImageRequestHandler(cgImage: cg, orientation: orientation)
            do { try handler.perform([request]) } catch { return "" }
            let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            return lines.joined(separator: "\n")
        }.value
    }
}

extension CGImagePropertyOrientation {
    init(_ o: UIImage.Orientation) {
        switch o {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

// MARK: Shared scanner chrome

/// Dimmed overlay with a clear rounded cutout and corner brackets.
struct PayViewfinder: View {
    var size: CGSize
    var highlighted = false

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height * 0.42)
            ZStack {
                Rectangle()
                    .fill(Color.black.opacity(0.55))
                    .overlay {
                        RoundedRectangle(cornerRadius: GRadius.card, style: .continuous)
                            .frame(width: size.width, height: size.height)
                            .position(center)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                PayViewfinderCorners()
                    .stroke(highlighted ? Color.gSuccess : Color.white,
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    .frame(width: size.width, height: size.height)
                    .position(center)
                    .animation(.easeOut(duration: 0.2), value: highlighted)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct PayViewfinderCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let len = min(rect.width, rect.height) * 0.18
        let r = GRadius.card
        var p = Path()
        // top left
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))
        // top right
        p.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))
        // bottom right
        p.move(to: CGPoint(x: rect.maxX, y: rect.maxY - len))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        // bottom left
        p.move(to: CGPoint(x: rect.minX + len, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - r), control: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        return p
    }
}

/// Close button, title and torch toggle over the camera.
struct PayScannerTopBar: View {
    var title: String
    var showsTorch: Bool
    @Binding var torchOn: Bool
    var onClose: () -> Void

    var body: some View {
        HStack {
            GHeaderIconButton(icon: "xmark", action: onClose)
                .accessibilityLabel("Zavřít")
            Spacer()
            Text(title).font(.gHeadline).foregroundStyle(.white)
            Spacer()
            if showsTorch {
                GHeaderIconButton(icon: torchOn ? "flashlight.on.fill" : "flashlight.off.fill") {
                    torchOn.toggle()
                    PayTorch.set(torchOn)
                }
                .accessibilityLabel(torchOn ? "Vypnout svítilnu" : "Zapnout svítilnu")
            } else {
                Color.clear.frame(width: 40, height: 40)
            }
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.s)
    }
}

/// Short message under the viewfinder: hint (white) or error (red chip).
struct PayScannerMessage: View {
    var text: String
    var isError = false

    var body: some View {
        Label(text, systemImage: isError ? "exclamationmark.triangle.fill" : "viewfinder")
            .font(.gCaptionMedium)
            .foregroundStyle(isError ? Color.gError : Color.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.m)
            .background(isError ? Color.gErrorWeak : Color.black.opacity(0.45),
                        in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
            .padding(.horizontal, GSpacing.xl)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
}

/// Camera permission denied: explain and open Settings.
struct PayCameraDeniedView: View {
    var onClose: () -> Void

    var body: some View {
        PayScannerInfoCard(icon: "camera.fill",
                           title: "Přístup k fotoaparátu je vypnutý",
                           text: "Abyste mohli skenovat platby, povolte aplikaci George přístup k fotoaparátu v Nastavení.",
                           onClose: onClose) {
            GPrimaryButton(title: "Otevřít Nastavení", icon: "gearshape.fill") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        }
    }
}

/// No camera (simulator): offer a simulated scan.
struct PayNoCameraView: View {
    var text: String
    var onSimulate: () -> Void
    var onClose: () -> Void

    var body: some View {
        PayScannerInfoCard(icon: "camera.metering.unknown",
                           title: "Fotoaparát není k dispozici",
                           text: text,
                           onClose: onClose) {
            GPrimaryButton(title: "Simulovat sken", icon: "wand.and.stars", action: onSimulate)
        }
    }
}

struct PayScannerInfoCard<Actions: View>: View {
    var icon: String
    var title: String
    var text: String
    var onClose: () -> Void
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        VStack(spacing: GSpacing.l) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.gInteractive)
                        .frame(width: 40, height: 40)
                        .background(Color.gInteractiveWeak, in: Circle())
                }
                .accessibilityLabel("Zavřít")
                Spacer()
            }
            Spacer()
            GIconCircle(icon: icon, accent: .gInteractive, size: 76)
            VStack(spacing: GSpacing.s) {
                Text(title).font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text(text).font(.gCallout).foregroundStyle(Color.gTextSecondary)
            }
            .multilineTextAlignment(.center)
            Spacer()
            actions()
            GSecondaryButton(title: "Zavřít", action: onClose)
        }
        .padding(GSpacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.gBackground.ignoresSafeArea())
    }
}
