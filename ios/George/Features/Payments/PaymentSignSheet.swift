import SwiftUI
import LocalAuthentication

/// Potvrdit: in-app signature with Face ID / Touch ID or a 5 digit PIN.
struct PaymentSignSheet: View {
    var amount: Decimal
    var recipient: String
    var onSigned: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var pin = ""
    @State private var verifying = false
    @State private var biometry: LABiometryType = .none
    @State private var bioMessage: String?
    @State private var shake = 0

    private let length = 5

    var body: some View {
        VStack(spacing: GSpacing.l) {
            HStack {
                Button("Zrušit") { dismiss() }
                    .font(.gBodyMedium).foregroundStyle(Color.gInteractive)
                Spacer()
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.l)

            VStack(spacing: GSpacing.s) {
                Image(systemName: "signature")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Color.gInteractive)
                    .frame(width: 60, height: 60)
                    .background(Color.gInteractiveWeak, in: Circle())
                Text("Potvrdit platbu").font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text("\(Money.format(amount)) pro \(recipient)")
                    .font(.gCallout).foregroundStyle(Color.gTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, GSpacing.xl)
            }

            Text(verifying ? "Ověřujeme…" : "Zadejte PIN k aplikaci George")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)

            HStack(spacing: GSpacing.l) {
                ForEach(0..<length, id: \.self) { i in
                    Circle()
                        .fill(i < pin.count ? Color.gInteractive : Color.clear)
                        .overlay(Circle().stroke(Color.gInteractive, lineWidth: 1.5))
                        .frame(width: 16, height: 16)
                        .scaleEffect(i < pin.count ? 1.1 : 1)
                        .animation(.spring(duration: 0.2), value: pin.count)
                }
            }
            .modifier(PayShake(animatableData: CGFloat(shake)))
            .overlay {
                if verifying { ProgressView().offset(y: 34) }
            }

            if let bioMessage {
                Text(bioMessage).font(.gSmall).foregroundStyle(Color.gTextSecondary)
            }

            Spacer(minLength: 0)

            pinPad
                .padding(.horizontal, GSpacing.xxl)
                .padding(.bottom, GSpacing.xl)
                .disabled(verifying)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.gSurface.ignoresSafeArea())
        .presentationDetents([.large])
        .interactiveDismissDisabled(verifying)
        .task {
            let ctx = LAContext()
            var err: NSError?
            if ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err) {
                biometry = ctx.biometryType
                try? await Task.sleep(for: .milliseconds(400))
                await authenticateWithBiometrics()
            }
        }
    }

    private var pinPad: some View {
        let rows: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["bio", "0", "del"]]
        return VStack(spacing: GSpacing.m) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: GSpacing.xl) {
                    ForEach(row, id: \.self) { key in keyView(key) }
                }
            }
        }
    }

    @ViewBuilder private func keyView(_ key: String) -> some View {
        switch key {
        case "bio":
            if biometry != .none {
                padButton { Task { await authenticateWithBiometrics() } } label: {
                    Image(systemName: biometry == .touchID ? "touchid" : "faceid").font(.system(size: 28))
                }
                .accessibilityLabel(biometry == .touchID ? "Touch ID" : "Face ID")
            } else {
                Color.clear.frame(width: 72, height: 72)
            }
        case "del":
            padButton { if !pin.isEmpty { pin.removeLast() } } label: {
                Image(systemName: "delete.left").font(.system(size: 24))
            }
            .accessibilityLabel("Smazat")
        default:
            padButton { type(key) } label: {
                Text(key).font(.inter(30, .medium))
            }
        }
    }

    private func padButton<L: View>(_ action: @escaping () -> Void, @ViewBuilder label: () -> L) -> some View {
        Button(action: action) {
            label()
                .foregroundStyle(Color.gTextPrimary)
                .frame(width: 72, height: 72)
                .background(Color.gInteractiveWeak.opacity(0.6), in: Circle())
        }
        .buttonStyle(GPressStyle())
    }

    private func type(_ digit: String) {
        guard pin.count < length else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        pin.append(digit)
        if pin.count == length { verify() }
    }

    /// Any 5 digit PIN is accepted (mock bank), except an obviously wrong one to show the error state.
    private func verify() {
        verifying = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            verifying = false
            if pin == "00000" {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                withAnimation(.default) { shake += 1 }
                bioMessage = "Nesprávný PIN. Zkuste to znovu."
                pin = ""
            } else {
                onSigned()
            }
        }
    }

    @MainActor
    private func authenticateWithBiometrics() async {
        let ctx = LAContext()
        ctx.localizedCancelTitle = "Zadat PIN"
        do {
            let ok = try await ctx.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                                  localizedReason: "Potvrďte platbu \(Money.format(amount))")
            if ok {
                pin = String(repeating: "•", count: length)
                onSigned()
            }
        } catch {
            bioMessage = "Platbu potvrďte PINem."
        }
    }
}
