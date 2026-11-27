import SwiftUI

enum GSpacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16      // screen side margin
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    static let xxxl: CGFloat = 48
}

enum GRadius {
    static let card: CGFloat = 20   // cards and sheets
    static let large: CGFloat = 12
    static let medium: CGFloat = 8
    static let small: CGFloat = 4
}

enum GSize {
    static let buttonLarge: CGFloat = 46
    static let button: CGFloat = 36
    static let buttonSmall: CGFloat = 26
    static let avatar: CGFloat = 40
    static let roundButton: CGFloat = 52
}

extension View {
    /// George card shadow: y4 blur12 rgba(163,181,201,.6).
    func gCardShadow() -> some View {
        shadow(color: Color(hex: 0xA3B5C9, alpha: 0.35), radius: 8, x: 0, y: 4)
    }

    /// White rounded card with George shadow.
    func gCard(padding: CGFloat = GSpacing.l) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
            .gCardShadow()
    }
}
