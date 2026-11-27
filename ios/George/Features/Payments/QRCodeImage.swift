import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// QR generation and decoding with CoreImage.
enum QRCodeImage {
    private static let context = CIContext()

    /// Sharp QR bitmap. `scale` multiplies the module size, 16 gives roughly 700 px for a SPAYD.
    static func make(from string: String, scale: CGFloat = 16) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: scale, y: scale)),
              let cg = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// All QR payloads found in an image (gallery import).
    static func decode(_ image: UIImage) -> [String] {
        let ci: CIImage?
        if let cg = image.cgImage { ci = CIImage(cgImage: cg) } else { ci = CIImage(image: image) }
        guard let ci,
              let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: context,
                                        options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]) else { return [] }
        return detector.features(in: ci).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
    }

    static func decode(data: Data) -> [String] {
        guard let image = UIImage(data: data) else { return [] }
        return decode(image)
    }
}
