import SwiftUI
import UIKit
import LocalAuthentication

/// Blue PIN screen with custom keypad and Face ID. Any 5 digits unlock, "00000" shows the wrong-PIN state.
struct LoginView: View {
    var onUnlock: () -> Void

    @Environment(BankStore.self) private var store
    @State private var session = LoginSession.shared

    @State private var pin = ""
    @State private var attemptsLeft = LoginView.maxAttempts
    @State private var status: Status = .prompt
    @State private var shakes: CGFloat = 0
    @State private var unlocking = false
    @State private var biometry: LABiometryType = .faceID
    @State private var showForgot = false
    @State private var showSwitchUser = false

    static let pinLength = 5
    static let maxAttempts = 3
    private static let wrongPin = "00000"

    enum Status: Equatable {
        case prompt
        case error(String)
        case info(String)
    }

    var body: some View {
        ZStack {
            Color.gBrand.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: GSpacing.xl)
                header
                Spacer(minLength: GSpacing.xl)
                keypad
                footerLinks
                    .padding(.top, GSpacing.l)
                    .padding(.bottom, GSpacing.s)
            }
            .padding(.horizontal, GSpacing.xl)
        }
        .onAppear { biometry = Self.availableBiometry() }
        .task(id: session.splashFinished) {
            guard session.splashFinished else { return }
            try? await Task.sleep(for: .milliseconds(350))
            await authenticateWithBiometrics(userInitiated: false)
        }
        .sheet(isPresented: $showForgot, onDismiss: resetIfBlocked) {
            ForgotPinSheet(blocked: attemptsLeft == 0)
        }
        .sheet(isPresented: $showSwitchUser) {
            SwitchUserSheet(firstName: store.customer.firstName)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: GSpacing.l) {
            GBrandMark(size: 56)
            Text("Dobrý den, \(store.customer.firstName)")
                .font(.inter(26, .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            statusText
                .frame(minHeight: 40, alignment: .top)
            dots
                .modifier(ShakeEffect(animatableData: shakes))
        }
    }

    @ViewBuilder private var statusText: some View {
        switch status {
        case .prompt:
            Text("Zadejte PIN").font(.gBody).foregroundStyle(.white.opacity(0.85))
        case .info(let text):
            Text(text).font(.gCallout).foregroundStyle(.white.opacity(0.9)).multilineTextAlignment(.center)
        case .error(let text):
            Label(text, systemImage: "exclamationmark.circle.fill")
                .font(.gCaptionMedium)
                .foregroundStyle(Color.gError)
                .padding(.horizontal, GSpacing.m)
                .padding(.vertical, GSpacing.s)
                .background(.white, in: Capsule())
                .multilineTextAlignment(.center)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
    }

    private var dots: some View {
        HStack(spacing: 18) {
            ForEach(0..<Self.pinLength, id: \.self) { i in
                Circle()
                    .strokeBorder(.white, lineWidth: 1.5)
                    .background(Circle().fill(i < pin.count ? Color.white : Color.clear))
                    .frame(width: 15, height: 15)
                    .scaleEffect(i < pin.count ? 1.1 : 1)
                    .animation(.spring(response: 0.2, dampingFraction: 0.6), value: pin.count)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Zadáno \(pin.count) z \(Self.pinLength) číslic")
    }

    // MARK: Keypad

    private var keypad: some View {
        let rows: [[Key]] = [
            [.digit("1"), .digit("2"), .digit("3")],
            [.digit("4"), .digit("5"), .digit("6")],
            [.digit("7"), .digit("8"), .digit("9")],
            [.biometry, .digit("0"), .delete],
        ]
        return VStack(spacing: GSpacing.m) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(rows[r], id: \.self) { key in
                        keyButton(key).frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .disabled(unlocking)
    }

    private enum Key: Hashable { case digit(String), biometry, delete }

    @ViewBuilder private func keyButton(_ key: Key) -> some View {
        switch key {
        case .digit(let d):
            Button { type(d) } label: {
                Text(d).font(.inter(32, .medium)).foregroundStyle(.white)
            }
            .buttonStyle(KeypadKeyStyle())
            .accessibilityLabel(d)
        case .biometry:
            Button {
                tapHaptic()
                Task { await authenticateWithBiometrics(userInitiated: true) }
            } label: {
                Image(systemName: biometry == .touchID ? "touchid" : "faceid")
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(.white)
            }
            .buttonStyle(KeypadKeyStyle())
            .accessibilityLabel(biometry == .touchID ? "Přihlásit přes Touch ID" : "Přihlásit přes Face ID")
        case .delete:
            Button { deleteLast() } label: {
                Image(systemName: "delete.left")
                    .font(.system(size: 24, weight: .regular))
                    .foregroundStyle(.white.opacity(pin.isEmpty ? 0.4 : 1))
            }
            .buttonStyle(KeypadKeyStyle())
            .disabled(pin.isEmpty)
            .accessibilityLabel("Smazat")
        }
    }

    private var footerLinks: some View {
        VStack(spacing: GSpacing.m) {
            Button("Zapomněli jste PIN?") { showForgot = true }
                .font(.gBodyMedium)
                .foregroundStyle(.white)
            Button { showSwitchUser = true } label: {
                Text(switchUserText)
            }
            .font(.gCaption)
            .multilineTextAlignment(.center)
        }
    }

    private var switchUserText: AttributedString {
        var lead = AttributedString("Nejste \(store.customer.firstName)? ")
        lead.foregroundColor = .white.opacity(0.8)
        var link = AttributedString("Přihlásit jiného uživatele")
        link.foregroundColor = .white
        link.underlineStyle = .single
        return lead + link
    }

    // MARK: Logic

    private func type(_ digit: String) {
        guard pin.count < Self.pinLength, !unlocking else { return }
        if attemptsLeft == 0 { showForgot = true; return }
        tapHaptic()
        if case .error = status { withAnimation(.easeOut(duration: 0.15)) { status = .prompt } }
        if case .info = status { status = .prompt }
        pin.append(digit)
        if pin.count == Self.pinLength { verify() }
    }

    private func deleteLast() {
        guard !pin.isEmpty else { return }
        tapHaptic()
        pin.removeLast()
    }

    private func verify() {
        if pin == Self.wrongPin {
            attemptsLeft -= 1
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            withAnimation(.linear(duration: 0.45)) { shakes += 1 }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                status = .error(Self.errorText(attemptsLeft: attemptsLeft))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                pin = ""
                if attemptsLeft == 0 { showForgot = true }
            }
        } else {
            succeed()
        }
    }

    private func succeed() {
        guard !unlocking else { return }
        unlocking = true
        pin = String(repeating: "•", count: Self.pinLength)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { onUnlock() }
    }

    private func resetIfBlocked() {
        guard attemptsLeft == 0 else { return }
        attemptsLeft = Self.maxAttempts
        status = .info("Pro ukázku jsme PIN odblokovali. Zkuste to znovu.")
    }

    static func errorText(attemptsLeft: Int) -> String {
        switch attemptsLeft {
        case 0: return "PIN je zablokovaný. Odblokujete ho aktivačním kódem."
        case 1: return "Nesprávný PIN. Zbývá vám 1 pokus."
        default: return "Nesprávný PIN. Zbývají vám \(attemptsLeft) pokusy."
        }
    }

    private func tapHaptic() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    // MARK: Biometrics

    private static func availableBiometry() -> LABiometryType {
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        return context.biometryType == .touchID ? .touchID : .faceID
    }

    @MainActor
    private func authenticateWithBiometrics(userInitiated: Bool) async {
        guard !unlocking else { return }
        let context = LAContext()
        context.localizedFallbackTitle = "Zadat PIN"
        context.localizedCancelTitle = "Zrušit"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            if userInitiated {
                let name = biometry == .touchID ? "Touch ID" : "Face ID"
                status = .info("\(name) na tomto zařízení není nastavené. Přihlaste se PINem.")
            }
            return
        }
        do {
            let ok = try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                                      localizedReason: "Přihlášení do aplikace George")
            if ok { succeed() }
        } catch {
            // Cancelled or not recognised: the PIN keypad stays available.
        }
    }
}

// MARK: - Keypad style and shake

private struct KeypadKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: 76, height: 76)
            .background(Circle().fill(.white.opacity(configuration.isPressed ? 0.22 : 0)))
            .contentShape(Circle())
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct ShakeEffect: GeometryEffect {
    var travel: CGFloat = 12
    var shakesPerUnit: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(animatableData * .pi * shakesPerUnit * 2), y: 0))
    }
}

// MARK: - Sheets

/// "Zapomněli jste PIN?" explanation, following the ČS help answer.
struct ForgotPinSheet: View {
    var blocked: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.l) {
                GIconCircle(icon: blocked ? "lock.fill" : "key.fill", accent: blocked ? .gError : .gInteractive, size: 56)
                Text(blocked ? "PIN je zablokovaný" : "Zapomněli jste PIN?")
                    .font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text("Nový PIN si nastavíte v aplikaci George. Budete k tomu potřebovat platný aktivační kód. Získáte ho:")
                    .font(.gBody).foregroundStyle(Color.gTextSecondary)

                VStack(spacing: 0) {
                    option(icon: "creditcard.fill", title: "V bankomatu České spořitelny",
                           text: "Jen s plastovou platební kartou, ne s kartou v mobilu.")
                    Divider().overlay(Color.gDivider)
                    option(icon: "phone.fill", title: "Na klientské lince 800 207 207",
                           text: "Pokud máte nastavené hlasové ověření.")
                    Divider().overlay(Color.gDivider)
                    option(icon: "building.columns.fill", title: "Na kterékoli pobočce",
                           text: "Vezměte si s sebou doklad totožnosti.")
                }
                .gCard(padding: GSpacing.l)

                Text("S aktivačním kódem aplikaci znovu aktivujete a zvolíte si nový PIN. Váš PIN nikdy nikomu nesdělujte, ani pracovníkům banky.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)

                VStack(spacing: GSpacing.m) {
                    GPrimaryButton(title: "Zavolat 800 207 207", icon: "phone.fill") {
                        if let url = URL(string: "tel://800207207") { openURL(url) }
                    }
                    GSecondaryButton(title: "Rozumím") { dismiss() }
                }
                .padding(.top, GSpacing.s)
            }
            .padding(GSpacing.xl)
        }
        .background(Color.gBackground)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func option(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: GSpacing.m) {
            GIconCircle(icon: icon, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text(text).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, GSpacing.m)
    }
}

/// "Přihlásit jiného uživatele" explanation. One active user per device in George.
struct SwitchUserSheet: View {
    var firstName: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.l) {
                GIconCircle(icon: "person.2.fill", size: 56)
                Text("Přihlásit jiného uživatele")
                    .font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text("V tomto telefonu je George aktivovaný pro uživatele \(firstName). Když se přihlásí někdo jiný, aktivace pro \(firstName) se z telefonu odebere a bude potřeba ji později obnovit.")
                    .font(.gBody).foregroundStyle(Color.gTextSecondary)

                VStack(alignment: .leading, spacing: 0) {
                    step(1, "Zadejte své klientské číslo nebo uživatelské jméno.")
                    Divider().overlay(Color.gDivider)
                    step(2, "Ověřte se heslem a SMS kódem, nebo aktivačním kódem.")
                    Divider().overlay(Color.gDivider)
                    step(3, "Zvolte si PIN a zapněte přihlášení přes Face ID.")
                }
                .gCard(padding: GSpacing.l)

                VStack(spacing: GSpacing.m) {
                    GPrimaryButton(title: "Zůstat jako \(firstName)") { dismiss() }
                    GSecondaryButton(title: "Poradit se na 800 207 207") {
                        if let url = URL(string: "tel://800207207") { openURL(url) }
                    }
                }
                .padding(.top, GSpacing.s)
            }
            .padding(GSpacing.xl)
        }
        .background(Color.gBackground)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: GSpacing.m) {
            Text("\(n)")
                .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                .frame(width: 28, height: 28)
                .background(Color.gInteractiveWeak, in: Circle())
            Text(text).font(.gCallout).foregroundStyle(Color.gTextPrimary)
            Spacer(minLength: 0)
        }
        .padding(.vertical, GSpacing.m)
    }
}
