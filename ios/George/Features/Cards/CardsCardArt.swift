import SwiftUI

/// Our own card artwork: accent gradient, chip, contactless mark, masked number, holder, expiry, brand mark and network wordmark.
struct CardsCardArt: View {
    var card: PaymentCard
    var status: CardsStatus = .active
    var oneTime = false
    /// Shows the full number instead of "•••• 4821".
    var revealedNumber: String? = nil

    private var accent: Color { .gAccent(card.accent) }
    private var blocked: Bool { status != .active }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                background(w: w)
                content(w: w)
            }
            .clipShape(RoundedRectangle(cornerRadius: w * 0.055, style: .continuous))
            .saturation(blocked ? 0 : 1)
            .overlay {
                if blocked {
                    RoundedRectangle(cornerRadius: w * 0.055, style: .continuous).fill(.black.opacity(0.25))
                }
            }
            .overlay { if blocked { lockBadge(w: w) } }
        }
        .aspectRatio(1.586, contentMode: .fit)
        .shadow(color: accent.opacity(blocked ? 0.15 : 0.35), radius: 14, x: 0, y: 8)
        .animation(.easeInOut(duration: 0.45), value: blocked)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.name), \(CardsFormat.masked(card)), \(status.title)")
    }

    private func background(w: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: [accent, accent.mix(.black, 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(.white.opacity(0.10)).frame(width: w * 0.9).offset(x: w * 0.42, y: -w * 0.28)
            Circle().fill(.white.opacity(0.06)).frame(width: w * 0.7).offset(x: -w * 0.45, y: w * 0.35)
            Circle().stroke(.white.opacity(0.10), lineWidth: w * 0.012).frame(width: w * 0.5).offset(x: w * 0.3, y: w * 0.22)
        }
    }

    private func content(w: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                GBrandMark(size: w * 0.09)
                if card.kind == .virtual {
                    Text(oneTime ? "JEDNORÁZOVÁ" : "VIRTUÁLNÍ")
                        .font(.inter(w * 0.032, .semibold)).tracking(1)
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, w * 0.025).padding(.vertical, w * 0.01)
                        .background(.white.opacity(0.18), in: Capsule())
                        .padding(.leading, w * 0.02)
                }
                Spacer()
                Image(systemName: "wave.3.right")
                    .font(.system(size: w * 0.06, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            Spacer(minLength: 0)
            if card.kind != .virtual { chip(w: w).padding(.bottom, w * 0.04) }
            Text(revealedNumber ?? CardsFormat.masked(card))
                .font(.inter(w * (revealedNumber == nil ? 0.068 : 0.06), .semibold))
                .tracking(revealedNumber == nil ? 2 : 1)
                .foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.7)
                .contentTransition(.opacity)
            Spacer(minLength: 0).frame(maxHeight: w * 0.05)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.holder).font(.inter(w * 0.036, .medium)).foregroundStyle(.white.opacity(0.92)).lineLimit(1)
                    Text("PLATNOST \(card.expiry)").font(.inter(w * 0.03, .medium)).foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
                networkMark(w: w)
            }
        }
        .padding(w * 0.065)
    }

    private func chip(w: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: w * 0.018, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: 0xF3DC9B), Color(hex: 0xC9A457)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: w * 0.13, height: w * 0.1)
            .overlay {
                VStack(spacing: w * 0.022) {
                    ForEach(0..<3, id: \.self) { _ in Rectangle().fill(.black.opacity(0.18)).frame(height: 1) }
                }
                .padding(.horizontal, w * 0.015)
            }
            .overlay { Rectangle().fill(.black.opacity(0.18)).frame(width: 1).padding(.vertical, w * 0.015) }
    }

    @ViewBuilder
    private func networkMark(w: CGFloat) -> some View {
        if CardsFormat.network(card) == "VISA" {
            Text("VISA").font(.inter(w * 0.075, .bold)).italic().foregroundStyle(.white)
        } else {
            Text("mastercard").font(.inter(w * 0.045, .semibold)).foregroundStyle(.white)
        }
    }

    private func lockBadge(w: CGFloat) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill").font(.system(size: max(11, w * 0.035), weight: .bold))
            Text(status.title).font(.inter(max(12, w * 0.04), .semibold))
        }
        .foregroundStyle(Color.gNavy)
        .padding(.horizontal, w * 0.04).padding(.vertical, w * 0.022)
        .background(.white, in: Capsule())
        .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
        .transition(.scale.combined(with: .opacity))
    }
}

private extension Color {
    func mix(_ other: Color, _ amount: Double) -> Color {
        let a = UIColor(self), b = UIColor(other)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let t = CGFloat(amount)
        return Color(.sRGB, red: Double(r1 + (r2 - r1) * t), green: Double(g1 + (g2 - g1) * t),
                     blue: Double(b1 + (b2 - b1) * t), opacity: 1)
    }
}
