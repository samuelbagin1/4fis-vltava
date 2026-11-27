import LocalAuthentication
import SwiftUI

enum CardsBiometrics {
    static var available: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    }

    static var icon: String {
        let ctx = LAContext()
        _ = ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return ctx.biometryType == .touchID ? "touchid" : "faceid"
    }

    /// Face ID / Touch ID. Returns false when unavailable or cancelled, the caller then falls back to the PIN pad.
    static func authenticate(reason: String) async -> Bool {
        let ctx = LAContext()
        ctx.localizedFallbackTitle = "Zadat PIN"
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return false }
        do { return try await ctx.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) }
        catch { return false }
    }
}

/// Four dots and a numeric keypad. Calls `onComplete` once 4 digits are in.
struct CardsPinPad: View {
    var title: String
    var subtitle: String? = nil
    var errorText: String? = nil
    var showsBiometrics = false
    @Binding var pin: String
    var onBiometrics: () -> Void = {}
    var onComplete: (String) -> Void

    @State private var shake: CGFloat = 0

    var body: some View {
        VStack(spacing: GSpacing.xl) {
            VStack(spacing: GSpacing.s) {
                Text(title).font(.gTitle).foregroundStyle(Color.gTextPrimary).multilineTextAlignment(.center)
                if let subtitle {
                    Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
                }
            }
            HStack(spacing: GSpacing.l) {
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(i < pin.count ? Color.gInteractive : Color.clear)
                        .overlay(Circle().stroke(i < pin.count ? Color.gInteractive : Color.gBorder, lineWidth: 1.5))
                        .frame(width: 16, height: 16)
                        .scaleEffect(i < pin.count ? 1.1 : 1)
                        .animation(.spring(response: 0.25), value: pin.count)
                }
            }
            .modifier(CardsShake(amount: shake))
            Text(errorText ?? " ").font(.gCaptionMedium).foregroundStyle(Color.gError).frame(height: 18)
            keypad
        }
        .onChange(of: errorText) { _, new in
            if new != nil { withAnimation(.linear(duration: 0.4)) { shake += 1 } }
        }
        .sensoryFeedback(.error, trigger: shake)
    }

    private var keypad: some View {
        let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["bio", "0", "del"]]
        return VStack(spacing: GSpacing.m) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: GSpacing.xl) {
                    ForEach(row, id: \.self) { key in keyView(key) }
                }
            }
        }
    }

    @ViewBuilder
    private func keyView(_ key: String) -> some View {
        switch key {
        case "bio":
            Button(action: onBiometrics) {
                Image(systemName: CardsBiometrics.icon).font(.system(size: 26)).foregroundStyle(Color.gInteractive)
                    .frame(width: 72, height: 72)
            }
            .opacity(showsBiometrics ? 1 : 0)
            .disabled(!showsBiometrics)
            .accessibilityLabel("Face ID")
        case "del":
            Button { if !pin.isEmpty { pin.removeLast() } } label: {
                Image(systemName: "delete.left").font(.system(size: 22)).foregroundStyle(Color.gTextPrimary)
                    .frame(width: 72, height: 72)
            }
            .accessibilityLabel("Smazat")
        default:
            Button {
                guard pin.count < 4 else { return }
                pin.append(key)
                if pin.count == 4 {
                    let entered = pin
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { onComplete(entered) }
                }
            } label: {
                Text(key).font(.inter(28, .medium)).foregroundStyle(Color.gTextPrimary)
                    .frame(width: 72, height: 72)
                    .background(Color.gInteractiveWeak, in: Circle())
            }
            .buttonStyle(GPressStyle())
        }
    }
}

struct CardsShake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(amount * .pi * 6), y: 0))
    }
}

/// Confirmation step: tries Face ID first, otherwise the PIN pad (any 4 digits are accepted, like the mock login).
struct CardsAuthStep: View {
    var title = "Potvrďte PINem"
    var subtitle: String? = "Zadejte PIN k aplikaci George"
    var reason = "Potvrzení operace s kartou"
    var onSuccess: () -> Void

    @State private var pin = ""
    @State private var done = false

    var body: some View {
        CardsPinPad(title: title, subtitle: subtitle, showsBiometrics: CardsBiometrics.available, pin: $pin,
                    onBiometrics: { Task { await tryBiometrics() } },
                    onComplete: { _ in finish() })
            .task { await tryBiometrics() }
    }

    private func tryBiometrics() async {
        if await CardsBiometrics.authenticate(reason: reason) { finish() }
    }

    private func finish() {
        guard !done else { return }
        done = true
        onSuccess()
    }
}

/// Sheet chrome used by every card sheet: grabber area, title, close button.
struct CardsSheetChrome<Content: View>: View {
    var title: String
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                content()
                    .padding(.horizontal, GSpacing.l)
                    .padding(.top, GSpacing.s)
                    .padding(.bottom, GSpacing.xxl)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Color.gBackground)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Zavřít")
                }
            }
        }
    }
}

/// Big success state used at the end of flows.
struct CardsSuccess: View {
    var icon = "checkmark"
    var tint: Color = .gSuccess
    var title: String
    var text: String
    @State private var appeared = false

    var body: some View {
        VStack(spacing: GSpacing.l) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .background(tint, in: Circle())
                .scaleEffect(appeared ? 1 : 0.4)
                .opacity(appeared ? 1 : 0)
            Text(title).font(.gTitle).foregroundStyle(Color.gTextPrimary).multilineTextAlignment(.center)
            Text(text).font(.gCallout).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, GSpacing.xl)
        .onAppear { withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) { appeared = true } }
        .sensoryFeedback(.success, trigger: appeared)
    }
}
