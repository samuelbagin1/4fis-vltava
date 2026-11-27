import SwiftUI

// Building blocks used only inside the Profil sheet.

/// Pushed sub-screen: grey background, inline navigation title, scrolling stack of cards.
struct ProfilPage<Content: View>: View {
    var title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.l) { content() }
                .padding(.horizontal, GSpacing.l)
                .padding(.top, GSpacing.l)
                .padding(.bottom, GSpacing.xxxl)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.gBackground.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(Color.gBackground, for: .navigationBar)
    }
}

/// White card holding rows separated by thin dividers.
struct ProfilCard<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            if let title { GSectionHeader(title: title) }
            VStack(spacing: 0) { content() }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
            .gCardShadow()
            if let footer {
                Text(footer).font(.gCaption).foregroundStyle(Color.gTextSecondary).padding(.horizontal, GSpacing.xs)
            }
        }
    }
}

/// Row with a tinted round icon, title, subtitle and a trailing view.
struct ProfilIconRow<Trailing: View>: View {
    var icon: String
    var accent: Color = .gInteractive
    var title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: icon, accent: accent, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                if let subtitle {
                    Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(2)
                }
            }
            Spacer(minLength: GSpacing.s)
            trailing()
        }
        .padding(.vertical, GSpacing.m)
        .contentShape(Rectangle())
    }
}

extension ProfilIconRow where Trailing == ProfilChevron {
    init(icon: String, accent: Color = .gInteractive, title: String, subtitle: String? = nil) {
        self.init(icon: icon, accent: accent, title: title, subtitle: subtitle) { ProfilChevron() }
    }
}

/// Thin separator between rows inside a ProfilCard.
struct ProfilDivider: View {
    var body: some View { Rectangle().fill(Color.gDivider).frame(height: 1) }
}

struct ProfilChevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
    }
}

/// Toggle row in George style.
struct ProfilToggleRow: View {
    var icon: String? = nil
    var title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: GSpacing.m) {
                if let icon {
                    Image(systemName: icon).font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Color.gInteractive).frame(width: 28)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.gBody).foregroundStyle(Color.gTextPrimary)
                    if let subtitle { Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary) }
                }
            }
        }
        .tint(.gInteractive)
        .padding(.vertical, GSpacing.s)
        .onChange(of: isOn) { _, _ in ProfilHaptics.tap() }
    }
}

/// Labeled text field with an error line.
struct ProfilField: View {
    var label: String
    @Binding var text: String
    var placeholder = ""
    var keyboard: UIKeyboardType = .default
    var error: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
            TextField(placeholder, text: $text)
                .font(.gBody)
                .foregroundStyle(Color.gTextPrimary)
                .keyboardType(keyboard)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, GSpacing.m)
                .frame(height: 48)
                .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: GRadius.large, style: .continuous)
                    .stroke(error == nil ? Color.gBorder.opacity(0.6) : Color.gError, lineWidth: 1))
            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.gCaption).foregroundStyle(Color.gError)
            }
        }
    }
}

/// Short confirmation toast shown at the bottom.
struct ProfilToast: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                HStack(spacing: GSpacing.s) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.gSuccess)
                    Text(message).font(.gCaptionMedium).foregroundStyle(.white)
                }
                .padding(.horizontal, GSpacing.l)
                .padding(.vertical, GSpacing.m)
                .background(Color.gNavy, in: Capsule())
                .padding(.bottom, GSpacing.xl)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: message) {
                    try? await Task.sleep(for: .seconds(2.2))
                    withAnimation { self.message = nil }
                }
            }
        }
        .animation(.spring(duration: 0.3), value: message)
    }
}

extension View {
    func profilToast(_ message: Binding<String?>) -> some View { modifier(ProfilToast(message: message)) }
}

// MARK: - PIN confirmation

/// George-style PIN pad. Calls `onSuccess` once the PIN is accepted by `validate`.
struct ProfilPinSheet: View {
    var title = "Potvrďte PINem"
    var subtitle = "Zadejte PIN, kterým se přihlašujete do George."
    var length = 4
    var validate: (String) -> Bool = { ProfilStore.shared.checkPin($0) }
    var onSuccess: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var pin = ""
    @State private var error: String?
    @State private var shake = 0

    var body: some View {
        VStack(spacing: GSpacing.xl) {
            HStack {
                Spacer()
                Button("Zrušit") { dismiss() }.font(.gButton).foregroundStyle(Color.gInteractive)
            }
            VStack(spacing: GSpacing.s) {
                Image(systemName: "lock.fill").font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Color.gInteractive)
                    .frame(width: 60, height: 60).background(Color.gInteractiveWeak, in: Circle())
                Text(title).font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text(subtitle).font(.gCallout).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
            }
            HStack(spacing: GSpacing.l) {
                ForEach(0..<length, id: \.self) { i in
                    Circle()
                        .fill(i < pin.count ? Color.gInteractive : Color.clear)
                        .overlay(Circle().stroke(Color.gInteractive, lineWidth: 1.5))
                        .frame(width: 16, height: 16)
                }
            }
            .modifier(ProfilShake(animatable: CGFloat(shake)))
            Text(error ?? " ").font(.gCaption).foregroundStyle(Color.gError)
            Spacer(minLength: 0)
            ProfilKeypad { key in press(key) }
        }
        .padding(GSpacing.l)
        .background(Color.gBackground.ignoresSafeArea())
        .presentationDetents([.large])
    }

    private func press(_ key: ProfilKeypad.Key) {
        switch key {
        case .digit(let d):
            guard pin.count < length else { return }
            ProfilHaptics.tap()
            error = nil
            pin.append(d)
            if pin.count == length { submit() }
        case .delete:
            if !pin.isEmpty { pin.removeLast() }
        }
    }

    private func submit() {
        if validate(pin) {
            ProfilHaptics.success()
            let value = pin
            dismiss()
            onSuccess(value)
        } else {
            ProfilHaptics.error()
            error = "Nesprávný PIN. Zkuste to znovu."
            withAnimation(.default) { shake += 1 }
            pin = ""
        }
    }
}

struct ProfilKeypad: View {
    enum Key { case digit(String), delete }
    var onKey: (Key) -> Void

    private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["", "0", "⌫"]]

    var body: some View {
        VStack(spacing: GSpacing.m) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: GSpacing.xl) {
                    ForEach(row, id: \.self) { k in
                        if k.isEmpty {
                            Color.clear.frame(width: 72, height: 64)
                        } else {
                            Button { onKey(k == "⌫" ? .delete : .digit(k)) } label: {
                                Group {
                                    if k == "⌫" { Image(systemName: "delete.left").font(.system(size: 22, weight: .medium)) }
                                    else { Text(k).font(.inter(28, .medium)) }
                                }
                                .foregroundStyle(Color.gTextPrimary)
                                .frame(width: 72, height: 64)
                                .background(k == "⌫" ? Color.clear : Color.gSurface, in: Circle())
                            }
                            .buttonStyle(GPressStyle())
                            .accessibilityLabel(k == "⌫" ? "Smazat" : k)
                        }
                    }
                }
            }
        }
        .padding(.bottom, GSpacing.l)
    }
}

struct ProfilShake: GeometryEffect {
    var animatable: CGFloat
    var animatableData: CGFloat {
        get { animatable }
        set { animatable = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(animatable * .pi * 4), y: 0))
    }
}
