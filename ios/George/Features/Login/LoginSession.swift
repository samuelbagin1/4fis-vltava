import SwiftUI
import UIKit
import Observation

/// Launch and lock state shared by the splash, the login screen and the auto-lock.
@Observable
final class LoginSession {
    static let shared = LoginSession()

    /// Seconds in background after which the app asks for PIN or Face ID again.
    static let autoLockAfter: TimeInterval = 60

    var splashFinished = false
    var backgroundedAt: Date?
}

extension View {
    /// Splash on launch, auto-lock after 60 s in background, privacy cover in the app switcher.
    func gLaunchAndLock() -> some View { modifier(LaunchAndLockModifier()) }
}

private struct LaunchAndLockModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(Router.self) private var router
    @State private var session = LoginSession.shared

    func body(content: Content) -> some View {
        content
            .overlay {
                if !session.splashFinished {
                    SplashView().transition(.opacity)
                }
            }
            .task {
                guard !session.splashFinished else { return }
                try? await Task.sleep(for: .milliseconds(900))
                withAnimation(.easeOut(duration: 0.4)) { session.splashFinished = true }
            }
            .onChange(of: scenePhase) { _, phase in handle(phase) }
    }

    private func handle(_ phase: ScenePhase) {
        switch phase {
        case .inactive:
            if router.isUnlocked { PrivacyShield.shared.show() }
        case .background:
            session.backgroundedAt = Date()
            if router.isUnlocked { PrivacyShield.shared.show() }
        case .active:
            if let since = session.backgroundedAt,
               Date().timeIntervalSince(since) > LoginSession.autoLockAfter,
               router.isUnlocked {
                router.sheet = nil
                router.isUnlocked = false
            }
            session.backgroundedAt = nil
            PrivacyShield.shared.hide()
        @unknown default:
            break
        }
    }
}

/// Full blue launch screen with the brand mark.
struct SplashView: View {
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.gBrand.ignoresSafeArea()
            GBrandMark(size: 88)
                .scaleEffect(appeared ? 1 : 0.88)
                .opacity(appeared ? 1 : 0.6)
        }
        .onAppear { withAnimation(.easeOut(duration: 0.5)) { appeared = true } }
        .accessibilityLabel("George")
    }
}

/// Window above everything (sheets included) that hides balances while the app is in the app switcher.
@MainActor
final class PrivacyShield {
    static let shared = PrivacyShield()
    private var window: UIWindow?

    func show() {
        guard window == nil else { return }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }) ?? scenes.first
        else { return }
        let w = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: PrivacyCover())
        host.view.backgroundColor = .clear
        w.rootViewController = host
        w.backgroundColor = .clear
        w.windowLevel = .alert + 1
        w.isHidden = false
        window = w
    }

    func hide() {
        guard let w = window else { return }
        window = nil
        UIView.animate(withDuration: 0.2, animations: { w.alpha = 0 }, completion: { _ in w.isHidden = true })
    }
}

private struct PrivacyCover: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThickMaterial)
            Color.gBrand.opacity(0.55)
            GBrandMark(size: 72)
        }
        .ignoresSafeArea()
    }
}
