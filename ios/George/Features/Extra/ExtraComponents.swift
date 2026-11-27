import SwiftUI
import CoreImage.CIFilterBuiltins

// Building blocks shared by the Extra and Kontakty screens.

/// Pushed screen: blue header with a white title that the grey sheet slides under. Back button stays in the nav bar.
struct ExtraScreen<Content: View>: View {
    var title: String
    var subtitle: String? = nil
    var color: Color = .gBrand
    @ViewBuilder var content: () -> Content

    var body: some View {
        GScreen(headerColor: color) {
            VStack(alignment: .leading, spacing: GSpacing.xs) {
                Text(title).font(.gTitle).foregroundStyle(.white)
                if let subtitle {
                    Text(subtitle).font(.gCallout).foregroundStyle(.white.opacity(0.85))
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.xs)
            .padding(.bottom, GSpacing.xxl + GSpacing.s)
        } content: {
            content()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

/// Sheet scaffold for multi-step flows: grey background, inline title, close button, pinned footer.
struct ExtraSheet<Content: View, Footer: View>: View {
    var title: String
    var step: String? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    if let step {
                        Text(step).font(.gSmall).foregroundStyle(Color.gTextSecondary).textCase(.uppercase)
                    }
                    content()
                }
                .padding(GSpacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.gBackground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                footer()
                    .padding(.horizontal, GSpacing.l)
                    .padding(.top, GSpacing.s)
                    .padding(.bottom, GSpacing.s)
                    .background(Color.gBackground.opacity(0.96))
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onBack {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { onBack() } label: { Image(systemName: "chevron.left") }
                            .accessibilityLabel("Zpět")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Zavřít") { dismiss() }
                }
            }
        }
    }
}

/// Labeled input with George style border and inline error.
struct ExtraField: View {
    var label: String
    @Binding var text: String
    var placeholder: String = ""
    var keyboard: UIKeyboardType = .default
    var suffix: String? = nil
    var error: String? = nil
    var capitalization: TextInputAutocapitalization = .sentences
    var axis: Axis = .horizontal

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.xs) {
            Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            HStack {
                TextField(placeholder, text: $text, axis: axis)
                    .font(.gBody)
                    .foregroundStyle(Color.gTextPrimary)
                    .keyboardType(keyboard)
                    .textInputAutocapitalization(capitalization)
                    .autocorrectionDisabled(keyboard != .default)
                    .lineLimit(axis == .vertical ? 3...6 : 1...1)
                if let suffix {
                    Text(suffix).font(.gBodyMedium).foregroundStyle(Color.gTextSecondary)
                }
            }
            .padding(.horizontal, GSpacing.m)
            .padding(.vertical, GSpacing.m)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: GRadius.large, style: .continuous)
                    .stroke(error == nil ? Color.gDivider : Color.gError, lineWidth: 1)
            )
            if let error {
                Text(error).font(.gSmall).foregroundStyle(Color.gError)
            }
        }
    }
}

/// Selectable chip (filters, amounts, operators).
struct ExtraChip: View {
    var title: String
    var icon: String? = nil
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 13, weight: .semibold)) }
                Text(title).font(.gCaptionMedium)
            }
            .foregroundStyle(selected ? Color.white : Color.gInteractive)
            .padding(.horizontal, GSpacing.m + 2)
            .frame(height: GSize.button)
            .background(selected ? Color.gInteractive : Color.gSurface, in: Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : Color.gDivider, lineWidth: 1))
        }
        .buttonStyle(GPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Big option card with radio mark (variants, topics).
struct ExtraOptionRow: View {
    var title: String
    var subtitle: String? = nil
    var trailing: String? = nil
    var icon: String? = nil
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: GSpacing.m) {
                if let icon { GIconCircle(icon: icon, size: 36) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    if let subtitle {
                        Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: GSpacing.s)
                if let trailing { Text(trailing).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary) }
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(selected ? Color.gInteractive : Color.gBorder)
            }
            .padding(GSpacing.l)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: GRadius.large, style: .continuous)
                    .stroke(selected ? Color.gInteractive : Color.gDivider, lineWidth: selected ? 1.5 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(GPressStyle())
    }
}

/// PIN confirmation step. Any 4 digits pass (mock bank).
struct ExtraPinPad: View {
    var title: String = "Potvrďte PINem"
    var subtitle: String? = "Zadejte 4místný PIN, kterým se přihlašujete do George."
    var onComplete: () -> Void
    @State private var pin = ""
    @State private var checking = false

    var body: some View {
        VStack(spacing: GSpacing.xl) {
            VStack(spacing: GSpacing.s) {
                GIconCircle(icon: "lock.fill", size: 56)
                Text(title).font(.gTitle).foregroundStyle(Color.gTextPrimary)
                if let subtitle {
                    Text(subtitle).font(.gCallout).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
                }
            }
            HStack(spacing: GSpacing.l) {
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(i < pin.count ? Color.gInteractive : Color.clear)
                        .overlay(Circle().stroke(Color.gInteractive, lineWidth: 1.5))
                        .frame(width: 16, height: 16)
                }
            }
            if checking {
                ProgressView().tint(.gInteractive)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: GSpacing.l), count: 3), spacing: GSpacing.m) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "del"], id: \.self) { key in
                    keyView(key)
                }
            }
            .padding(.horizontal, GSpacing.l)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, GSpacing.l)
    }

    @ViewBuilder private func keyView(_ key: String) -> some View {
        if key.isEmpty {
            Color.clear.frame(height: 64)
        } else {
            Button {
                guard !checking else { return }
                if key == "del" {
                    if !pin.isEmpty { pin.removeLast() }
                } else if pin.count < 4 {
                    pin.append(key)
                    if pin.count == 4 {
                        checking = true
                        Task {
                            try? await Task.sleep(for: .milliseconds(700))
                            onComplete()
                        }
                    }
                }
            } label: {
                Group {
                    if key == "del" {
                        Image(systemName: "delete.left").font(.system(size: 22, weight: .medium))
                    } else {
                        Text(key).font(.inter(26, .medium))
                    }
                }
                .foregroundStyle(Color.gTextPrimary)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(key == "del" ? Color.clear : Color.gSurface, in: Circle())
            }
            .buttonStyle(GPressStyle())
            .accessibilityLabel(key == "del" ? "Smazat" : key)
        }
    }
}

/// Final green check screen of a flow.
struct ExtraSuccessView: View {
    var title: String
    var message: String
    var details: [ExtraDetail] = []

    var body: some View {
        VStack(spacing: GSpacing.l) {
            Image(systemName: "checkmark")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .background(Color.gSuccess, in: Circle())
                .padding(.top, GSpacing.xl)
            Text(title).font(.gTitle).foregroundStyle(Color.gTextPrimary).multilineTextAlignment(.center)
            Text(message).font(.gCallout).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
            if !details.isEmpty {
                ExtraDetailCard(details: details)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

struct ExtraDetail: Identifiable, Hashable {
    var id: String { label }
    var label: String
    var value: String
}

/// White card with label / value rows (summaries).
struct ExtraDetailCard: View {
    var title: String? = nil
    var details: [ExtraDetail]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                Text(title).font(.gHeadline).foregroundStyle(Color.gTextPrimary).padding(.bottom, GSpacing.s)
            }
            ForEach(Array(details.enumerated()), id: \.offset) { index, d in
                if index > 0 { Divider().overlay(Color.gDivider) }
                GInfoRow(label: d.label, value: d.value)
            }
        }
        .gCard()
    }
}

/// White card that groups rows.
struct ExtraCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
            .gCardShadow()
    }
}

enum ExtraFormat {
    private static let whole: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        f.groupingSeparator = "\u{00A0}"
        return f
    }()

    /// "200 000 Kč" without decimals.
    static func kc(_ value: Double) -> String {
        "\(whole.string(from: NSNumber(value: value.rounded())) ?? "\(Int(value))")\u{00A0}Kč"
    }

    static func kc(_ value: Decimal) -> String { kc(NSDecimalNumber(decimal: value).doubleValue) }

    /// "7,9 %"
    static func percent(_ value: Double, digits: Int = 1) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        return "\(f.string(from: NSNumber(value: value)) ?? "\(value)")\u{00A0}%"
    }

    /// Parses "1 500,50" or "1500" into Decimal.
    static func amount(_ text: String) -> Decimal? {
        let clean = text.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !clean.isEmpty, let d = Decimal(string: clean), d > 0 else { return nil }
        return d
    }

    static func reference(_ prefix: String) -> String {
        "\(prefix)-\(Calendar.current.component(.year, from: Date()))-\(Int.random(in: 10000...99999))"
    }

    static func dateLong(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.dateFormat = "EEEE d. MMMM"
        return f.string(from: date)
    }
}

/// QR image for tickets and policies.
enum ExtraQR {
    static func image(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

extension BankStore {
    /// Pays a bank service (top-up, vignette, tickets, insurance) from the main account.
    @discardableResult
    func payService(name: String, amount: Decimal, message: String) -> Transaction {
        sendPayment(from: mainAccount.id, to: "Česká spořitelna, a.s.", name: name, amount: amount,
                    variableSymbol: nil, message: message, note: nil)
    }
}
