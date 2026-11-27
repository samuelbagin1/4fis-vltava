import SwiftUI

// Inter (bundled, OFL). Falls back to the system font if the file is missing.
extension Font {
    static func inter(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "Inter-Bold"
        case .semibold: name = "Inter-SemiBold"
        case .medium: name = "Inter-Medium"
        default: name = "Inter-Regular"
        }
        return .custom(name, size: size, relativeTo: style)
    }

    static let gLargeTitle = inter(30, .bold, relativeTo: .largeTitle)     // "Přehled" in the blue header
    static let gTitle = inter(22, .bold, relativeTo: .title2)              // screen titles
    static let gHeadline = inter(17, .semibold, relativeTo: .headline)     // card titles
    static let gBody = inter(16, .regular, relativeTo: .body)
    static let gBodyMedium = inter(16, .medium, relativeTo: .body)
    static let gCallout = inter(15, .regular, relativeTo: .callout)
    static let gSection = inter(15, .semibold, relativeTo: .subheadline)   // "Vaše produkty"
    static let gCaption = inter(14, .regular, relativeTo: .footnote)       // secondary lines
    static let gCaptionMedium = inter(14, .medium, relativeTo: .footnote)
    static let gSmall = inter(12, .medium, relativeTo: .caption)           // tab labels, badges
    static let gBalance = inter(28, .semibold, relativeTo: .title)         // big balances
    static let gButton = inter(16, .medium, relativeTo: .body)
}
