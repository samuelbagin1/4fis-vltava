import SwiftUI

/// Floating George asistent button. RootView places it bottom right above the tab bar.
struct AssistantButton: View {
    @Environment(Router.self) private var router
    @State private var glowing = false
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            router.sheet = .assistant
        } label: {
            ZStack {
                // Soft pink and purple glow that breathes behind the button.
                Circle()
                    .fill(AngularGradient(colors: [.gRose, .gLavender, .gLila, .gRose], center: .center))
                    .frame(width: GSize.roundButton, height: GSize.roundButton)
                    .blur(radius: glowing ? 14 : 9)
                    .scaleEffect(glowing ? 1.25 : 1.0)
                    .opacity(glowing ? 0.8 : 0.45)

                Circle()
                    .fill(Color.gInteractive)
                    .frame(width: GSize.roundButton, height: GSize.roundButton)
                    .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 1))
                    .shadow(color: Color.gLila.opacity(0.35), radius: 10, x: 0, y: 4)

                Image(systemName: "sparkles")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .scaleEffect(glowing ? 1.06 : 0.96)
            }
            .frame(width: GSize.roundButton + GSpacing.l, height: GSize.roundButton + GSpacing.l)
            .contentShape(Circle())
        }
        .buttonStyle(GPressStyle())
        .sensoryFeedback(.impact(weight: .medium), trigger: taps)
        .accessibilityLabel("George asistent")
        .accessibilityHint("Otevře chat s asistentem")
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { glowing = true }
        }
    }
}

#Preview {
    AssistantButton()
        .environment(Router())
        .padding()
        .background(Color.gBackground)
}
