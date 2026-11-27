import SwiftUI

// Shared building blocks for the FIT and Investice tabs.

// MARK: Formatting

enum FitFormat {
    private static let whole: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        f.minimumFractionDigits = 0
        f.groupingSeparator = "\u{00A0}"
        return f
    }()

    private static let oneDecimal: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 1
        f.minimumFractionDigits = 1
        f.groupingSeparator = "\u{00A0}"
        f.decimalSeparator = ","
        return f
    }()

    /// "9 899 Kč" (rounded, no decimals). Negative values get "−".
    static func kc(_ value: Decimal, signed: Bool = false) -> String {
        let d = value.fitDouble
        let sign = d < -0.5 ? "\u{2212}" : (signed && d > 0.5 ? "+" : "")
        let n = whole.string(from: NSNumber(value: abs(d).rounded())) ?? "\(d)"
        return "\(sign)\(n)\u{00A0}Kč"
    }

    /// "9,3 %"
    static func percent(_ value: Double, signed: Bool = false) -> String {
        let sign = value < 0 ? "\u{2212}" : (signed && value > 0 ? "+" : "")
        let n = oneDecimal.string(from: NSNumber(value: abs(value))) ?? "\(value)"
        return "\(sign)\(n)\u{00A0}%"
    }

    /// "3,3"
    static func one(_ value: Double) -> String {
        oneDecimal.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// "listopad 2026"
    static func monthYear(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.dateFormat = "LLLL yyyy"
        return f.string(from: date)
    }

    /// "lis"
    static func monthShort(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.dateFormat = "LLL"
        return f.string(from: date).replacingOccurrences(of: ".", with: "")
    }
}

extension Decimal {
    var fitDouble: Double { NSDecimalNumber(decimal: self).doubleValue }

    /// Rounded to two decimals (money).
    var fitRounded: Decimal {
        var source = self
        var result = Decimal()
        NSDecimalRound(&result, &source, 2, .plain)
        return result
    }
}

/// Deterministic pseudo random value in 0..<1 for the given seeds. Same input, same output, every launch.
func fitNoise(_ a: Int, _ b: Int = 0) -> Double {
    var x = UInt64(bitPattern: Int64((a &* 73_856_093) ^ (b &* 19_349_663) ^ 0x5DEECE66D))
    x = x &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    x ^= x >> 33
    x = x &* 0xFF51AFD7ED558CCD
    x ^= x >> 29
    return Double(x % 10_000) / 10_000
}

// MARK: Screens

/// Pushed screen with the blue George header, round back button and grey sheet.
struct FitBlueScreen<Header: View, Content: View>: View {
    var title: String
    var subtitle: String? = nil
    var color: Color = .gBrand
    @ViewBuilder var header: () -> Header
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GScreen(headerColor: color) {
            VStack(alignment: .leading, spacing: GSpacing.m) {
                GHeaderIconButton(icon: "chevron.left") { dismiss() }
                    .accessibilityLabel("Zpět")
                Text(title).font(.gTitle).foregroundStyle(.white)
                if let subtitle {
                    Text(subtitle).font(.gCallout).foregroundStyle(.white.opacity(0.85))
                }
                header()
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.s)
            .padding(.bottom, GSpacing.xxl + GSpacing.s)
        } content: {
            content()
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

extension FitBlueScreen where Header == EmptyView {
    init(title: String, subtitle: String? = nil, color: Color = .gBrand, @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, subtitle: subtitle, color: color, header: { EmptyView() }, content: content)
    }
}

// MARK: Controls

/// Big amount input with "Kč" suffix, underline and error line.
struct FitAmountField: View {
    var title: String
    @Binding var text: String
    var error: String? = nil
    var quickAmounts: [Int] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            HStack(alignment: .firstTextBaseline) {
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.inter(30, .semibold))
                    .foregroundStyle(Color.gTextPrimary)
                Text("Kč").font(.inter(22, .semibold)).foregroundStyle(Color.gTextSecondary)
            }
            Rectangle().fill(error == nil ? Color.gDivider : Color.gError).frame(height: 1)
            if let error {
                Text(error).font(.gSmall).foregroundStyle(Color.gError)
            }
            if !quickAmounts.isEmpty {
                HStack(spacing: GSpacing.s) {
                    ForEach(quickAmounts, id: \.self) { value in
                        Button { text = "\(value)" } label: {
                            Text(FitFormat.kc(Decimal(value)))
                                .font(.gCaptionMedium)
                                .foregroundStyle(Color.gInteractive)
                                .padding(.horizontal, GSpacing.m)
                                .frame(height: 32)
                                .background(Color.gInteractiveWeak, in: Capsule())
                        }
                        .buttonStyle(GPressStyle())
                    }
                }
                .padding(.top, GSpacing.xs)
            }
        }
    }

    /// "1 500,50" -> 1500.50
    static func parse(_ text: String) -> Decimal? {
        let t = text.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, let d = Decimal(string: t, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        return d.fitRounded
    }
}

/// Label that looks like GPrimaryButton, for NavigationLinks.
struct FitPrimaryLabel: View {
    var title: String
    var icon: String? = nil
    var body: some View {
        HStack(spacing: GSpacing.s) {
            if let icon { Image(systemName: icon) }
            Text(title)
        }
        .font(.gButton)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
        .background(Color.gInteractive, in: Capsule())
    }
}

/// Label that looks like GSecondaryButton, for NavigationLinks.
struct FitSecondaryLabel: View {
    var title: String
    var body: some View {
        Text(title).font(.gButton).foregroundStyle(Color.gInteractive)
            .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
            .overlay(Capsule().stroke(Color.gInteractive, lineWidth: 1.5))
    }
}

/// Ringed status icon used in the FIT rows: green check, orange or red warning.
struct FitStatusIcon: View {
    var status: FitStatus
    var icon: String? = nil
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle().fill(status.weak)
            Circle().stroke(status.color, lineWidth: 2.5)
            Image(systemName: icon ?? status.symbol)
                .font(.system(size: size * 0.4, weight: .bold))
                .foregroundStyle(status.color)
        }
        .frame(width: size, height: size)
    }
}

/// Circular progress ring.
struct FitProgressRing: View {
    var progress: Double
    var color: Color
    var track: Color = Color.gDivider
    var lineWidth: CGFloat = 6

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(progress, 1)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

/// Horizontal progress bar.
struct FitProgressBar: View {
    var progress: Double
    var color: Color
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.gDivider)
                Capsule().fill(color).frame(width: max(height, geo.size.width * min(max(progress, 0), 1)))
            }
        }
        .frame(height: height)
    }
}

/// Thin divider inside white cards.
struct FitDivider: View {
    var inset: CGFloat = 0
    var body: some View {
        Rectangle().fill(Color.gDivider).frame(height: 1).padding(.leading, inset)
    }
}

/// Small green confirmation banner shown after an action.
struct FitToast: View {
    var text: String
    var body: some View {
        HStack(spacing: GSpacing.s) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.gSuccess)
            Text(text).font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary)
            Spacer(minLength: 0)
        }
        .padding(GSpacing.m)
        .background(Color.gSuccessWeak, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
    }
}
