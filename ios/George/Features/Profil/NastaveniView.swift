import SwiftUI

struct NastaveniView: View {
    @Environment(ProfilStore.self) private var profil
    @AppStorage(ProfilKeys.appearance) private var appearance = AppAppearance.system.rawValue
    @AppStorage(ProfilKeys.language) private var language = "cs"
    @AppStorage(ProfilKeys.hideBalances) private var hideBalances = false
    @AppStorage(ProfilKeys.haptics) private var haptics = true
    @State private var showPinChange = false
    @State private var confirmFaceID = false
    @State private var toast: String?

    var body: some View {
        ProfilPage(title: "Nastavení") {
            ProfilCard(title: "Vzhled") {
                HStack(spacing: GSpacing.s) {
                    ForEach(AppAppearance.allCases) { mode in
                        Button {
                            ProfilHaptics.tap()
                            appearance = mode.rawValue
                            mode.applyToWindows()
                        } label: {
                            VStack(spacing: GSpacing.s) {
                                Image(systemName: mode.icon).font(.system(size: 20, weight: .medium))
                                Text(mode.title).font(.gCaptionMedium).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .foregroundStyle(appearance == mode.rawValue ? Color.white : Color.gInteractive)
                            .frame(maxWidth: .infinity, minHeight: 72)
                            .background(appearance == mode.rawValue ? Color.gInteractive : Color.gInteractiveWeak,
                                        in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                        }
                        .buttonStyle(GPressStyle())
                        .accessibilityAddTraits(appearance == mode.rawValue ? .isSelected : [])
                    }
                }
                .padding(.vertical, GSpacing.m)
            }

            ProfilCard(title: "Jazyk", footer: "Jazyk aplikace George.") {
                Picker(selection: $language) {
                    Text("Čeština").tag("cs")
                    Text("English").tag("en")
                    Text("Slovenčina").tag("sk")
                } label: {
                    HStack(spacing: GSpacing.m) {
                        Image(systemName: "globe").foregroundStyle(Color.gInteractive).frame(width: 28)
                        Text("Jazyk").font(.gBody).foregroundStyle(Color.gTextPrimary)
                    }
                }
                .pickerStyle(.menu)
                .tint(.gInteractive)
                .padding(.vertical, GSpacing.s)
            }

            ProfilCard(title: "Přihlašování") {
                ProfilToggleRow(icon: "faceid", title: "Přihlášení pomocí Face ID",
                                subtitle: "Místo PINu stačí pohled do telefonu",
                                isOn: Binding(get: { profil.data.faceID }, set: { new in
                                    if new { confirmFaceID = true } else { profil.data.faceID = false }
                                }))
                ProfilDivider()
                Button { showPinChange = true } label: {
                    GListRow(icon: "circle.grid.3x3.fill", title: "Změnit PIN", subtitle: "PIN pro přihlášení a potvrzování")
                }
                .buttonStyle(.plain)
            }

            ProfilCard(title: "Bezpečnost") {
                NavigationLink(value: ProfilRoute.zarizeni) {
                    GListRow(icon: "laptopcomputer.and.iphone", title: "Přihlášená zařízení",
                             value: "\(profil.data.devices.count)")
                }
                .buttonStyle(.plain)
                ProfilDivider()
                NavigationLink(value: ProfilRoute.historie) {
                    GListRow(icon: "clock.arrow.circlepath", title: "Historie přihlášení")
                }
                .buttonStyle(.plain)
                ProfilDivider()
                NavigationLink(value: ProfilRoute.limity) {
                    GListRow(icon: "slider.horizontal.3", title: "Limity pro internetové bankovnictví",
                             subtitle: "Denně \(Money.format(profil.data.dailyLimit))")
                }
                .buttonStyle(.plain)
            }

            ProfilCard(title: "Aplikace") {
                ProfilToggleRow(icon: "eye.slash.fill", title: "Skrýt zůstatky",
                                subtitle: "Na Přehledu uvidíte místo částek tečky", isOn: $hideBalances)
                ProfilDivider()
                ProfilToggleRow(icon: "hand.tap.fill", title: "Haptika", subtitle: "Jemné vibrace při ovládání", isOn: $haptics)
                ProfilDivider()
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                } label: {
                    GListRow(icon: "bell.fill", title: "Notifikace v systému iOS", subtitle: "Otevře Nastavení iPhonu")
                }
                .buttonStyle(.plain)
            }
        }
        .sheet(isPresented: $showPinChange) {
            ZmenitPinSheet { toast = "PIN byl změněn" }
        }
        .sheet(isPresented: $confirmFaceID) {
            ProfilPinSheet(subtitle: "Pro zapnutí Face ID zadejte svůj PIN.") { _ in
                profil.data.faceID = true
                toast = "Face ID je zapnuté"
            }
        }
        .profilToast($toast)
    }
}

// MARK: - Změnit PIN

struct ZmenitPinSheet: View {
    var onDone: () -> Void
    @Environment(ProfilStore.self) private var profil
    @Environment(\.dismiss) private var dismiss

    enum Step { case old, new, repeatNew }
    @State private var step = Step.old
    @State private var input = ""
    @State private var newPin = ""
    @State private var oldPin = ""
    @State private var error: String?
    @State private var shake = 0
    private let length = 4

    var body: some View {
        VStack(spacing: GSpacing.xl) {
            HStack {
                if step != .old {
                    Button { back() } label: { Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)) }
                        .foregroundStyle(Color.gInteractive)
                        .accessibilityLabel("Zpět")
                }
                Spacer()
                Button("Zrušit") { dismiss() }.font(.gButton).foregroundStyle(Color.gInteractive)
            }
            VStack(spacing: GSpacing.s) {
                Text(stepTitle).font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text(stepSubtitle).font(.gCallout).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
                HStack(spacing: 6) {
                    ForEach(0..<3) { i in
                        Capsule().fill(i <= stepIndex ? Color.gInteractive : Color.gDivider).frame(width: 28, height: 4)
                    }
                }
                .padding(.top, GSpacing.xs)
            }
            HStack(spacing: GSpacing.l) {
                ForEach(0..<length, id: \.self) { i in
                    Circle().fill(i < input.count ? Color.gInteractive : Color.clear)
                        .overlay(Circle().stroke(Color.gInteractive, lineWidth: 1.5))
                        .frame(width: 16, height: 16)
                }
            }
            .modifier(ProfilShake(animatable: CGFloat(shake)))
            Text(error ?? " ").font(.gCaption).foregroundStyle(Color.gError).multilineTextAlignment(.center)
            Spacer(minLength: 0)
            ProfilKeypad { key in
                switch key {
                case .digit(let d):
                    guard input.count < length else { return }
                    ProfilHaptics.tap()
                    error = nil
                    input.append(d)
                    if input.count == length { submit() }
                case .delete:
                    if !input.isEmpty { input.removeLast() }
                }
            }
        }
        .padding(GSpacing.l)
        .background(Color.gBackground.ignoresSafeArea())
        .interactiveDismissDisabled(step != .old)
    }

    private var stepIndex: Int { step == .old ? 0 : (step == .new ? 1 : 2) }

    private var stepTitle: String {
        switch step {
        case .old: return "Současný PIN"
        case .new: return "Nový PIN"
        case .repeatNew: return "Zopakujte nový PIN"
        }
    }

    private var stepSubtitle: String {
        switch step {
        case .old: return "Zadejte PIN, kterým se teď přihlašujete."
        case .new: return "Zvolte 4 číslice, které nikdo neuhodne."
        case .repeatNew: return "Pro kontrolu zadejte nový PIN ještě jednou."
        }
    }

    private func fail(_ message: String) {
        ProfilHaptics.error()
        error = message
        withAnimation(.default) { shake += 1 }
        input = ""
    }

    private func back() {
        input = ""
        error = nil
        step = step == .repeatNew ? .new : .old
    }

    private func submit() {
        switch step {
        case .old:
            guard profil.checkPin(input) else { return fail("Nesprávný PIN. Zkuste to znovu.") }
            oldPin = input
            input = ""
            step = .new
        case .new:
            if input == oldPin { return fail("Nový PIN musí být jiný než současný.") }
            if Self.isWeak(input) { return fail("Tento PIN je příliš snadný. Nepoužívejte stejné ani po sobě jdoucí číslice.") }
            newPin = input
            input = ""
            step = .repeatNew
        case .repeatNew:
            guard input == newPin else {
                step = .new
                newPin = ""
                return fail("PINy se neshodují. Zadejte nový PIN znovu.")
            }
            profil.data.pin = newPin
            profil.addInbox(kind: .security, title: "PIN byl změněn", body: "Váš PIN pro přihlášení do George byl právě změněn.")
            ProfilHaptics.success()
            dismiss()
            onDone()
        }
    }

    static func isWeak(_ pin: String) -> Bool {
        let d = pin.compactMap(\.wholeNumberValue)
        guard d.count == pin.count, d.count > 1 else { return true }
        if Set(d).count == 1 { return true }
        let steps = zip(d, d.dropFirst()).map { $1 - $0 }
        return steps.allSatisfy { $0 == 1 } || steps.allSatisfy { $0 == -1 }
    }
}

// MARK: - Přihlášená zařízení

struct ZarizeniView: View {
    @Environment(ProfilStore.self) private var profil
    @State private var pending: ProfilDevice?
    @State private var toast: String?

    var body: some View {
        ProfilPage(title: "Přihlášená zařízení") {
            Text("Zařízení, na kterých jste přihlášení do George. Pokud některé neznáte, odhlaste ho a změňte PIN.")
                .font(.gCallout).foregroundStyle(Color.gTextSecondary)
            ProfilCard {
                ForEach(Array(profil.data.devices.enumerated()), id: \.element.id) { index, device in
                    if index > 0 { ProfilDivider() }
                    ProfilIconRow(icon: device.icon, accent: device.isCurrent ? .gSuccess : .gStone, title: device.name,
                                  subtitle: "\(device.detail)\n\(device.isCurrent ? "Aktivní teď" : "Naposledy \(device.lastActive.gDayTitle), \(device.lastActive.gTime)")") {
                        if device.isCurrent {
                            GStatusBadge(text: "Toto zařízení", kind: .ok)
                        } else {
                            Button("Odhlásit") { pending = device }
                                .font(.gCaptionMedium).foregroundStyle(Color.gError)
                                .padding(.horizontal, GSpacing.m).frame(height: 30)
                                .background(Color.gErrorWeak, in: Capsule())
                        }
                    }
                }
            }
        }
        .alert("Odhlásit zařízení?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
               presenting: pending) { device in
            Button("Odhlásit", role: .destructive) {
                withAnimation { profil.logout(device: device.id) }
                ProfilHaptics.success()
                toast = "\(device.name) odhlášeno"
            }
            Button("Zrušit", role: .cancel) {}
        } message: { device in
            Text("\(device.name) se bude muset znovu přihlásit PINem.")
        }
        .profilToast($toast)
    }
}

// MARK: - Historie přihlášení

struct HistoriePrihlaseniView: View {
    @Environment(ProfilStore.self) private var profil

    var body: some View {
        ProfilPage(title: "Historie přihlášení") {
            ProfilCard(footer: "Nepoznáváte některé přihlášení? Zavolejte nám na 800 207 207.") {
                ForEach(Array(profil.data.logins.enumerated()), id: \.element.id) { index, login in
                    if index > 0 { ProfilDivider() }
                    ProfilIconRow(icon: login.success ? "checkmark.shield.fill" : "xmark.shield.fill",
                                  accent: login.success ? .gSuccess : .gError,
                                  title: login.success ? login.device : "Neúspěšný pokus",
                                  subtitle: "\(login.date.gDayTitle), \(login.date.gTime) · \(login.method) · \(login.place)") {
                        EmptyView()
                    }
                }
            }
        }
    }
}

// MARK: - Limity

struct LimityView: View {
    @Environment(ProfilStore.self) private var profil
    @State private var daily: Double = 0
    @State private var weekly: Double = 0
    @State private var instant: Double = 0
    @State private var loaded = false
    @State private var showPin = false
    @State private var toast: String?

    private var changed: Bool {
        Decimal(daily) != profil.data.dailyLimit || Decimal(weekly) != profil.data.weeklyLimit
            || Decimal(instant) != profil.data.instantLimit
    }

    private var problem: String? {
        if weekly < daily { return "Týdenní limit nemůže být nižší než denní." }
        if instant > daily { return "Limit okamžité platby nemůže být vyšší než denní limit." }
        return nil
    }

    var body: some View {
        ProfilPage(title: "Limity") {
            Text("Kolik můžete v internetovém a mobilním bankovnictví poslat z účtů. Změnu potvrdíte PINem.")
                .font(.gCallout).foregroundStyle(Color.gTextSecondary)

            limitCard("Denní limit", value: $daily, range: 10_000...1_000_000, step: 10_000)
            limitCard("Týdenní limit", value: $weekly, range: 10_000...3_000_000, step: 50_000)
            limitCard("Okamžitá platba", value: $instant, range: 1_000...400_000, step: 1_000)

            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.gCaption).foregroundStyle(Color.gError)
            }

            GPrimaryButton(title: "Uložit limity", disabled: !changed || problem != nil) { showPin = true }
        }
        .onAppear {
            guard !loaded else { return }
            daily = NSDecimalNumber(decimal: profil.data.dailyLimit).doubleValue
            weekly = NSDecimalNumber(decimal: profil.data.weeklyLimit).doubleValue
            instant = NSDecimalNumber(decimal: profil.data.instantLimit).doubleValue
            loaded = true
        }
        .sheet(isPresented: $showPin) {
            ProfilPinSheet(subtitle: "Změnu limitů potvrďte svým PINem.") { _ in
                profil.data.dailyLimit = Decimal(daily)
                profil.data.weeklyLimit = Decimal(weekly)
                profil.data.instantLimit = Decimal(instant)
                profil.addInbox(kind: .security, title: "Limity změněny",
                                body: "Denní limit je nyní \(Money.format(Decimal(daily))).")
                toast = "Limity jsou uložené"
            }
        }
        .profilToast($toast)
    }

    private func limitCard(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            Text(title).font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
            GAmountText(value: Decimal(value.wrappedValue), size: 26)
            Slider(value: value, in: range, step: step) {
                Text(title)
            } minimumValueLabel: {
                Text(short(range.lowerBound)).font(.gSmall).foregroundStyle(Color.gTextSecondary)
            } maximumValueLabel: {
                Text(short(range.upperBound)).font(.gSmall).foregroundStyle(Color.gTextSecondary)
            }
            .tint(.gInteractive)
            .onChange(of: value.wrappedValue) { _, _ in ProfilHaptics.tap(.soft) }
        }
        .gCard()
    }

    private func short(_ v: Double) -> String {
        v >= 1_000_000 ? "\(Int(v / 1_000_000)) mil." : "\(Int(v / 1000)) tis."
    }
}
