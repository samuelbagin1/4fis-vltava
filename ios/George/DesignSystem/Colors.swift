import SwiftUI
import UIKit

// George design tokens. Light / dark pairs. Use these instead of hex values in feature views.
extension Color {
    static let gBrand = Color(hex: 0x2870ED)                                  // blue header, login, splash
    static let gInteractive = Color(light: 0x135EE2, dark: 0x4B99FF)          // buttons, links, icons
    static let gInteractiveWeak = Color(light: 0xEEF4FE, dark: 0x1E2A44)      // pill button fill, round icon buttons
    static let gFocus = Color(hex: 0xA2CEFF)
    static let gTextPrimary = Color(light: 0x0A285C, dark: 0xFFFFFF)          // titles, amounts
    static let gTextSecondary = Color(light: 0x537090, dark: 0x9696AA)        // labels
    static let gSurface = Color(light: 0xFFFFFF, dark: 0x22222C)              // cards
    static let gBackground = Color(light: 0xEEF0F4, dark: 0x14141A)           // screen background
    static let gDivider = Color(light: 0xE4EAF0, dark: 0x373945)
    static let gBorder = Color(light: 0xA3B5C9, dark: 0x4A4C5A)
    static let gSuccess = Color(light: 0x057F19, dark: 0x59D05E)
    static let gSuccessWeak = Color(light: 0xECFFE7, dark: 0x16301A)
    static let gError = Color(light: 0xCF2A1E, dark: 0xFF6369)
    static let gErrorWeak = Color(light: 0xFEEBEA, dark: 0x3A1A1C)
    static let gWarning = Color(light: 0xF2A91E, dark: 0xFFD15E)
    static let gWarningWeak = Color(light: 0xFFF4D5, dark: 0x3A3016)
    static let gNavy = Color(hex: 0x0A285C)

    // Product accent colors
    static let gIndigo = Color(hex: 0x2F2D91)
    static let gLila = Color(hex: 0x721C7A)
    static let gLavender = Color(hex: 0xAA4BB3)
    static let gRose = Color(hex: 0xEB4C79)
    static let gForest = Color(hex: 0x028661)
    static let gLime = Color(hex: 0x0CB43F)
    static let gTeal = Color(hex: 0x028485)
    static let gCarrot = Color(hex: 0xFF6130)
    static let gHoney = Color(hex: 0xFFD32A)
    static let gStone = Color(hex: 0x245375)

    /// Accent by name, used by MockData.json ("indigo", "forest", ...).
    static func gAccent(_ name: String) -> Color {
        switch name {
        case "indigo": return .gIndigo
        case "lila": return .gLila
        case "lavender": return .gLavender
        case "rose": return .gRose
        case "forest": return .gForest
        case "lime": return .gLime
        case "teal": return .gTeal
        case "carrot": return .gCarrot
        case "honey": return .gHoney
        case "stone": return .gStone
        default: return .gBrand
        }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        })
    }
}
