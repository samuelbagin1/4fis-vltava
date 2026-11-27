import SwiftUI

/// "Rychlé volby": four round shortcuts in the user's order.
struct PrehledQuickActionsRow: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    var prefs: PrehledPreferences
    @Binding var sheet: PrehledSheet?

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(prefs.quickActions) { action in
                if action == .cards {
                    NavigationLink(value: Route.cards) { label(action) }
                        .buttonStyle(GPressStyle())
                        .frame(maxWidth: .infinity)
                } else {
                    Button { run(action) } label: { label(action) }
                        .buttonStyle(GPressStyle())
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .contextMenu {
            Button { sheet = .edit } label: { Label("Upravit rychlé volby", systemImage: "arrow.up.arrow.down") }
        }
    }

    private func label(_ action: PrehledQuickAction) -> some View {
        VStack(spacing: GSpacing.s) {
            Image(systemName: action.icon)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color.gInteractive)
                .frame(width: GSize.roundButton, height: GSize.roundButton)
                .background(Color.gSurface, in: Circle())
                .gCardShadow()
            Text(action.title)
                .font(.gSmall)
                .foregroundStyle(Color.gTextPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 84)
    }

    private func run(_ action: PrehledQuickAction) {
        switch action {
        case .newPayment: router.sheet = .newPayment(accountId: store.mainAccount.id)
        case .scanAndPay: sheet = .scan
        case .cards: break
        case .envelopes: sheet = .envelopes
        }
    }
}

// MARK: Vyfotit a poslat

/// Mock QR scanner. Finds a SPAYD code after a moment, shows what it read, then hands off to Nová platba.
struct PrehledScanSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(BankStore.self) private var store
    var onContinue: (String) -> Void

    @State private var found = false
    @State private var sweep = false
    @State private var torch = false

    static let spayd = "SPD*1.0*ACC:CZ6508000000192000145399*AM:249.00*CC:CZK*X-VS:2026001*MSG:Obed*"

    private var fields: [(String, String)] {
        var map: [String: String] = [:]
        for part in Self.spayd.split(separator: "*") {
            let kv = part.split(separator: ":", maxSplits: 1)
            if kv.count == 2 { map[String(kv[0])] = String(kv[1]) }
        }
        let amount = Decimal(string: map["AM"] ?? "0") ?? 0
        return [
            ("Účet příjemce", map["ACC"].map(formatIban) ?? ""),
            ("Částka", Money.format(amount, currency: map["CC"] ?? "CZK")),
            ("Variabilní symbol", map["X-VS"] ?? ""),
            ("Zpráva pro příjemce", map["MSG"] ?? ""),
        ]
    }

    private func formatIban(_ s: String) -> String {
        stride(from: 0, to: s.count, by: 4).map { i -> String in
            let start = s.index(s.startIndex, offsetBy: i)
            let end = s.index(start, offsetBy: min(4, s.count - i))
            return String(s[start..<end])
        }.joined(separator: " ")
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x1B1F2A), Color(hex: 0x0B0D12)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: GSpacing.xl) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 40, height: 40).background(.white.opacity(0.15), in: Circle())
                    }
                    Spacer()
                    Text("Vyfotit a poslat").font(.gHeadline).foregroundStyle(.white)
                    Spacer()
                    Button { torch.toggle() } label: {
                        Image(systemName: torch ? "flashlight.on.fill" : "flashlight.off.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(torch ? Color.gHoney : .white)
                            .frame(width: 40, height: 40).background(.white.opacity(0.15), in: Circle())
                    }
                    .accessibilityLabel("Svítilna")
                }
                .padding(.horizontal, GSpacing.l)
                .padding(.top, GSpacing.l)

                Text(found ? "QR kód rozpoznán" : "Namiřte fotoaparát na QR kód platby nebo na fakturu")
                    .font(.gCallout).foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, GSpacing.xxl)

                viewfinder

                Spacer(minLength: 0)

                if found {
                    result
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    Button("Vložit z galerie") { detect() }
                        .font(.gButton).foregroundStyle(.white)
                        .padding(.horizontal, GSpacing.xl).frame(height: GSize.buttonLarge)
                        .background(.white.opacity(0.15), in: Capsule())
                        .padding(.bottom, GSpacing.xxl)
                }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { sweep = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { detect() }
        }
    }

    private var viewfinder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.white.opacity(torch ? 0.12 : 0.05))
            if found {
                Image(systemName: "qrcode")
                    .font(.system(size: 120, weight: .light))
                    .foregroundStyle(.white.opacity(0.9))
                    .transition(.scale.combined(with: .opacity))
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 44)).foregroundStyle(Color.gSuccess, .white)
                    .offset(x: 70, y: 70)
            } else {
                Rectangle()
                    .fill(LinearGradient(colors: [.clear, Color.gBrand.opacity(0.8), .clear], startPoint: .top, endPoint: .bottom))
                    .frame(height: 3)
                    .offset(y: sweep ? 105 : -105)
            }
            ScanCorners()
                .stroke(found ? Color.gSuccess : .white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
        .frame(width: 240, height: 240)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            Text("Platba z QR kódu").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
            VStack(spacing: 0) {
                ForEach(fields, id: \.0) { f in GInfoRow(label: f.0, value: f.1) }
            }
            GPrimaryButton(title: "Pokračovat k platbě") {
                dismiss()
                onContinue(store.mainAccount.id)
            }
            Button("Skenovat znovu") {
                withAnimation(.snappy) { found = false }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { detect() }
            }
            .font(.gButton).foregroundStyle(Color.gInteractive)
            .frame(maxWidth: .infinity, minHeight: GSize.button)
        }
        .padding(GSpacing.xl)
        .background(Color.gSurface, in: UnevenRoundedRectangle(topLeadingRadius: GRadius.card, topTrailingRadius: GRadius.card, style: .continuous))
        .ignoresSafeArea(edges: .bottom)
    }

    private func detect() {
        guard !found else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { found = true }
    }
}

private struct ScanCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let l: CGFloat = 36, i: CGFloat = 2
        var p = Path()
        let r = rect.insetBy(dx: i, dy: i)
        p.move(to: CGPoint(x: r.minX, y: r.minY + l)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + l, y: r.minY))
        p.move(to: CGPoint(x: r.maxX - l, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + l))
        p.move(to: CGPoint(x: r.maxX, y: r.maxY - l)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX - l, y: r.maxY))
        p.move(to: CGPoint(x: r.minX + l, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY - l))
        return p
    }
}

// MARK: Spořicí obálky

/// Savings envelopes inside the savings account. Money stays in the account, envelopes split it by goal.
struct PrehledEnvelopesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(BankStore.self) private var store
    var prefs: PrehledPreferences

    @State private var depositTo: PrehledEnvelope?
    @State private var showNew = false

    private var savings: Account? { store.accounts.first { $0.kind == .savings } }
    private var allocated: Decimal { prefs.envelopes.reduce(0) { $0 + $1.saved } }
    private var free: Decimal { max((savings?.balance ?? 0) - allocated, 0) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.xl) {
                    VStack(alignment: .leading, spacing: GSpacing.xs) {
                        Text("Nerozděleno na \(savings.map { prefs.displayName($0) } ?? "spořicím účtu")")
                            .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        GAmountText(value: free, size: 30, color: .gTextPrimary)
                        Text("V obálkách \(Money.format(allocated))").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                    .gCard()

                    VStack(spacing: GSpacing.m) {
                        ForEach(prefs.envelopes) { e in envelopeCard(e) }
                    }

                    Button { showNew = true } label: {
                        Label("Nová obálka", systemImage: "plus")
                            .font(.gButton).foregroundStyle(Color.gInteractive)
                            .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                            .background(Color.gInteractiveWeak, in: Capsule())
                    }
                    .buttonStyle(GPressStyle())
                }
                .padding(GSpacing.l)
            }
            .background(Color.gBackground)
            .navigationTitle("Spořicí obálky")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } } }
            .sheet(item: $depositTo) { e in
                PrehledEnvelopeDeposit(envelope: e, free: free) { amount in
                    if let i = prefs.envelopes.firstIndex(where: { $0.id == e.id }) {
                        withAnimation(.snappy) { prefs.envelopes[i].saved += amount }
                    }
                }
                .presentationDetents([.height(380)])
            }
            .sheet(isPresented: $showNew) {
                PrehledNewEnvelope { e in withAnimation(.snappy) { prefs.envelopes.append(e) } }
                    .presentationDetents([.medium])
            }
        }
    }

    private func envelopeCard(_ e: PrehledEnvelope) -> some View {
        let progress = e.target > 0 ? min(NSDecimalNumber(decimal: e.saved / e.target).doubleValue, 1) : 0
        return VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: e.icon, accent: .gAccent(e.accent))
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text("Cíl \(Money.format(e.target))").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                Spacer()
                Menu {
                    Button { depositTo = e } label: { Label("Vložit peníze", systemImage: "plus.circle") }
                    Button(role: .destructive) {
                        withAnimation(.snappy) { prefs.envelopes.removeAll { $0.id == e.id } }
                    } label: { Label("Zrušit obálku", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 17, weight: .bold)).foregroundStyle(Color.gInteractive)
                        .frame(width: 36, height: 36).contentShape(Rectangle())
                }
            }
            ProgressView(value: progress).tint(Color.gAccent(e.accent))
            HStack {
                GAmountText(value: e.saved, size: 17, color: .gTextPrimary)
                Text("\(Int(progress * 100)) %").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Spacer()
                GPillButton(title: "Vložit", icon: "plus") { depositTo = e }
            }
        }
        .gCard()
    }
}

private struct PrehledEnvelopeDeposit: View {
    @Environment(\.dismiss) private var dismiss
    var envelope: PrehledEnvelope
    var free: Decimal
    var onDeposit: (Decimal) -> Void
    @State private var text = ""

    private var amount: Decimal? { Decimal(string: text.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: " ", with: "")) }
    private var error: String? {
        guard let a = amount, !text.isEmpty else { return nil }
        if a <= 0 { return "Zadejte kladnou částku." }
        if a > free { return "Na spořicím účtu je volných jen \(Money.format(free))." }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            Text("Vložit do obálky \(envelope.name)").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
            HStack {
                TextField("0", text: $text).keyboardType(.decimalPad).font(.inter(28, .semibold))
                Text("Kč").font(.inter(28, .semibold)).foregroundStyle(Color.gTextSecondary)
            }
            .padding(GSpacing.l)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
            if let error { Text(error).font(.gCaption).foregroundStyle(Color.gError) }
            HStack(spacing: GSpacing.s) {
                ForEach([500, 1000, 2000], id: \.self) { v in
                    Button("\(v) Kč") { text = "\(v)" }
                        .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                        .padding(.horizontal, GSpacing.m).frame(height: GSize.button)
                        .background(Color.gInteractiveWeak, in: Capsule())
                }
            }
            Spacer(minLength: 0)
            GPrimaryButton(title: "Vložit", disabled: amount == nil || (amount ?? 0) <= 0 || error != nil) {
                if let a = amount { onDeposit(a); dismiss() }
            }
        }
        .padding(GSpacing.xl)
        .background(Color.gBackground)
    }
}

private struct PrehledNewEnvelope: View {
    @Environment(\.dismiss) private var dismiss
    var onCreate: (PrehledEnvelope) -> Void
    @State private var name = ""
    @State private var target = ""
    @State private var icon = "gift.fill"

    private let icons = ["gift.fill", "airplane", "car.fill", "house.fill", "graduationcap.fill", "pawprint.fill"]
    private var targetValue: Decimal? { Decimal(string: target.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: " ", with: "")) }
    private var valid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && (targetValue ?? 0) > 0 }

    var body: some View {
        NavigationStack {
            Form {
                Section("Název") { TextField("Např. Nové kolo", text: $name) }
                Section("Cílová částka") { TextField("0 Kč", text: $target).keyboardType(.decimalPad) }
                Section("Ikona") {
                    HStack {
                        ForEach(icons, id: \.self) { i in
                            Button { icon = i } label: {
                                GIconCircle(icon: i, accent: icon == i ? .gInteractive : .gBorder, size: 38)
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .navigationTitle("Nová obálka")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Vytvořit") {
                        onCreate(PrehledEnvelope(name: name.trimmingCharacters(in: .whitespaces), icon: icon,
                                                 accent: ["indigo", "rose", "teal", "carrot", "lila"].randomElement() ?? "indigo",
                                                 saved: 0, target: targetValue ?? 0))
                        dismiss()
                    }
                    .disabled(!valid)
                }
            }
        }
    }
}
