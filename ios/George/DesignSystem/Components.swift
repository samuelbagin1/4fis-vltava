import SwiftUI

// Reusable George-style components. Feature views build from these.

/// Amount with raised, smaller decimals: "24 871,³⁵ Kč". Green when positive and `colored`.
struct GAmountText: View {
    var value: Decimal
    var currency: String = "CZK"
    var size: CGFloat = 28
    var weight: Font.Weight = .semibold
    var signed = false
    var colored = false
    var color: Color? = nil

    var body: some View {
        let parts = Money.parts(value, signed: signed)
        let tint = color ?? (colored ? (value > 0 ? Color.gSuccess : (value < 0 ? Color.gTextPrimary : Color.gTextPrimary)) : Color.gTextPrimary)
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(parts.whole + ",").font(.inter(size, weight))
            Text(parts.fraction).font(.inter(size * 0.62, weight)).baselineOffset(size * 0.3)
            Text("\u{00A0}" + Money.currencySymbol(currency)).font(.inter(size, weight))
        }
        .foregroundStyle(tint)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityLabel(Money.format(value, currency: currency, signed: signed))
    }
}

/// Filled pill button (#135EE2 with white label).
struct GPrimaryButton: View {
    var title: String
    var icon: String? = nil
    var disabled = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: GSpacing.s) {
                if let icon { Image(systemName: icon) }
                Text(title)
            }
            .font(.gButton)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
            .background(disabled ? Color.gBorder : Color.gInteractive, in: Capsule())
        }
        .disabled(disabled)
        .buttonStyle(GPressStyle())
    }
}

/// Light blue pill (e.g. "Nová platba" on product cards).
struct GPillButton: View {
    var title: String
    var icon: String? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 13, weight: .semibold)) }
                Text(title).font(.gCaptionMedium)
            }
            .foregroundStyle(Color.gInteractive)
            .padding(.horizontal, GSpacing.l)
            .frame(height: GSize.button)
            .background(Color.gInteractiveWeak, in: Capsule())
        }
        .buttonStyle(GPressStyle())
    }
}

/// Outline / secondary pill.
struct GSecondaryButton: View {
    var title: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.gButton).foregroundStyle(Color.gInteractive)
                .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                .overlay(Capsule().stroke(Color.gInteractive, lineWidth: 1.5))
        }
        .buttonStyle(GPressStyle())
    }
}

/// Round light-blue action with label below (card detail: Limity / Zablokovat / PIN).
struct GRoundAction: View {
    var title: String
    var icon: String
    var tint: Color = .gInteractive
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: GSpacing.s) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: GSize.roundButton, height: GSize.roundButton)
                    .background(Color.gInteractiveWeak, in: Circle())
                Text(title).font(.gCaptionMedium).foregroundStyle(tint).lineLimit(1)
            }
        }
        .buttonStyle(GPressStyle())
    }
}

/// Round translucent icon button for the blue header (search, cards, profile).
struct GHeaderIconButton: View {
    var icon: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(.white.opacity(0.18), in: Circle())
        }
        .buttonStyle(GPressStyle())
    }
}

/// Round tinted icon (category, product).
struct GIconCircle: View {
    var icon: String
    var accent: Color = .gInteractive
    var size: CGFloat = GSize.avatar
    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(accent)
            .frame(width: size, height: size)
            .background(accent.opacity(0.12), in: Circle())
    }
}

/// Merchant avatar: initials on a tinted circle (no real logos).
struct GMerchantAvatar: View {
    var name: String
    var category: Category
    var size: CGFloat = GSize.avatar
    var body: some View {
        let accent = Color.gAccent(category.accent)
        Image(systemName: category.icon)
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(accent)
            .frame(width: size, height: size)
            .background(accent.opacity(0.12), in: Circle())
    }
}

/// One transaction line: avatar, title + subtitle, amount on the right.
struct GTransactionRow: View {
    var transaction: Transaction
    var subtitle: String? = nil

    var body: some View {
        HStack(spacing: GSpacing.m) {
            GMerchantAvatar(name: transaction.title, category: transaction.category)
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                Text(subtitle ?? transaction.category.title)
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(1)
            }
            Spacer(minLength: GSpacing.s)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Money.format(transaction.amount, currency: transaction.currency, signed: true))
                    .font(.inter(16, .semibold))
                    .foregroundStyle(transaction.isIncoming ? Color.gSuccess : Color.gTextPrimary)
                if transaction.pending {
                    Text("Čeká na zpracování").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                }
            }
        }
        .padding(.vertical, GSpacing.s)
        .contentShape(Rectangle())
    }
}

/// Small navy semibold section title ("Vaše produkty").
struct GSectionHeader: View {
    var title: String
    var action: String? = nil
    var onAction: (() -> Void)? = nil
    var body: some View {
        HStack {
            Text(title).font(.gSection).foregroundStyle(Color.gTextPrimary)
            Spacer()
            if let action, let onAction {
                Button(action, action: onAction).font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
            }
        }
        .padding(.horizontal, GSpacing.xs)
    }
}

/// List row with icon, title, optional value and chevron.
struct GListRow: View {
    var icon: String? = nil
    var title: String
    var subtitle: String? = nil
    var value: String? = nil
    var showsChevron = true
    var tint: Color = .gInteractive

    var body: some View {
        HStack(spacing: GSpacing.m) {
            if let icon {
                Image(systemName: icon).font(.system(size: 18, weight: .medium)).foregroundStyle(tint).frame(width: 28)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.gBody).foregroundStyle(Color.gTextPrimary)
                if let subtitle { Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary) }
            }
            Spacer()
            if let value { Text(value).font(.gCallout).foregroundStyle(Color.gTextSecondary) }
            if showsChevron {
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
            }
        }
        .padding(.vertical, GSpacing.m)
        .contentShape(Rectangle())
    }
}

/// Key / value line for detail screens.
struct GInfoRow: View {
    var label: String
    var value: String
    var copyable = false
    var body: some View {
        HStack(alignment: .top) {
            Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            Spacer(minLength: GSpacing.l)
            Text(value).font(.gCallout).foregroundStyle(Color.gTextPrimary).multilineTextAlignment(.trailing)
            if copyable {
                Button { UIPasteboard.general.string = value } label: {
                    Image(systemName: "doc.on.doc").font(.system(size: 13)).foregroundStyle(Color.gInteractive)
                }
            }
        }
        .padding(.vertical, GSpacing.s)
    }
}

/// Blue George header with big white title and round buttons on the right. Content goes below in a grey sheet.
struct GHeader<Trailing: View>: View {
    var title: String
    var color: Color = .gBrand
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center) {
            Text(title).font(.gLargeTitle).foregroundStyle(.white)
            Spacer()
            HStack(spacing: GSpacing.s) { trailing() }
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.s)
        .padding(.bottom, GSpacing.xl)
        .frame(maxWidth: .infinity)
        .background(color)
    }
}

/// Screen scaffold: colored header area that bleeds under the status bar, then a grey sheet with rounded top.
struct GScreen<Header: View, Content: View>: View {
    var headerColor: Color = .gBrand
    @ViewBuilder var header: () -> Header
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(headerColor)
                VStack(alignment: .leading, spacing: GSpacing.l) { content() }
                    .padding(.horizontal, GSpacing.l)
                    .padding(.top, GSpacing.xl)
                    .padding(.bottom, 120)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gBackground,
                                in: UnevenRoundedRectangle(topLeadingRadius: GRadius.card, topTrailingRadius: GRadius.card, style: .continuous))
                    .offset(y: -GRadius.card)
                    .padding(.bottom, -GRadius.card)
            }
        }
        .background(alignment: .top) {
            VStack(spacing: 0) { headerColor.frame(height: 400); Color.gBackground }.ignoresSafeArea()
        }
        .scrollIndicators(.hidden)
    }
}

/// Our own placeholder brand mark (white rounded "G"). Not the real George logo.
struct GBrandMark: View {
    var size: CGFloat = 64
    var body: some View {
        Text("G")
            .font(.inter(size * 0.62, .bold))
            .foregroundStyle(Color.gBrand)
            .frame(width: size, height: size)
            .background(.white, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

/// Status chip (green / orange / red).
struct GStatusBadge: View {
    enum Kind { case ok, warning, alert, info }
    var text: String
    var kind: Kind
    var body: some View {
        let (fg, bg): (Color, Color) = switch kind {
        case .ok: (.gSuccess, .gSuccessWeak)
        case .warning: (Color(hex: 0xAD5700), .gWarningWeak)
        case .alert: (.gError, .gErrorWeak)
        case .info: (.gInteractive, .gInteractiveWeak)
        }
        Text(text).font(.gSmall).foregroundStyle(fg)
            .padding(.horizontal, GSpacing.s).padding(.vertical, 4)
            .background(bg, in: Capsule())
    }
}

struct GPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension Date {
    /// "Dnes", "Včera", "25. listopadu", "25. listopadu 2025"
    var gDayTitle: String {
        let cal = Calendar.current
        if cal.isDateInToday(self) { return "Dnes" }
        if cal.isDateInYesterday(self) { return "Včera" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.dateFormat = cal.isDate(self, equalTo: Date(), toGranularity: .year) ? "d. MMMM" : "d. MMMM yyyy"
        return f.string(from: self)
    }

    /// "27. 11. 2026"
    var gShort: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.dateFormat = "d. M. yyyy"
        return f.string(from: self)
    }

    /// "14:05"
    var gTime: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: self)
    }

    /// "listopad"
    var gMonthName: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.dateFormat = "LLLL"
        return f.string(from: self)
    }
}
