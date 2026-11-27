import SwiftUI
import UIKit

/// "Informační zprávy": which events we tell you about and through which channel.
struct InformacniZpravyView: View {
    @Environment(ProfilStore.self) private var profil
    @Environment(BankStore.self) private var store
    @State private var tester = ProfilNotificationTester()

    var body: some View {
        ProfilPage(title: "Informační zprávy") {
            Text("Vyberte, o čem vás má George informovat a jakým kanálem.")
                .font(.gCallout).foregroundStyle(Color.gTextSecondary)

            ProfilCard {
                ForEach(Array(ProfilAlertKind.allCases.enumerated()), id: \.element) { index, kind in
                    if index > 0 { ProfilDivider() }
                    NavigationLink(value: ProfilRoute.alert(kind)) {
                        let pref = profil.preference(kind)
                        ProfilIconRow(icon: kind.icon, accent: kind.accent, title: kind.title,
                                      subtitle: pref.isActive ? pref.channelsText : "Neaktivní") {
                            HStack(spacing: GSpacing.s) {
                                GStatusBadge(text: pref.isActive ? "Aktivní" : "Aktivovat", kind: pref.isActive ? .ok : .info)
                                ProfilChevron()
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            ProfilCard(title: "Vyzkoušejte si to",
                       footer: "Notifikace dorazí za pár vteřin, i když budete mít George otevřený.") {
                VStack(alignment: .leading, spacing: GSpacing.m) {
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: "bell.and.waves.left.and.right.fill", accent: .gInteractive, size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Příchozí platba").font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                            Text("+\(Money.format(3000)) od Máma").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        }
                    }
                    GPillButton(title: "Zkusit notifikaci", icon: "paperplane.fill") {
                        tester.send(kind: .incoming, profil: profil, store: store)
                    }
                }
                .padding(.vertical, GSpacing.m)
            }
        }
        .modifier(ProfilNotificationAlerts(tester: tester))
    }
}

/// Detail of one alert type: account or card, channels, threshold, test.
struct AlertDetailView: View {
    var kind: ProfilAlertKind
    @Environment(ProfilStore.self) private var profil
    @Environment(BankStore.self) private var store
    @State private var tester = ProfilNotificationTester()
    @State private var thresholdText = ""
    @State private var thresholdError: String?

    var body: some View {
        let pref = profil.binding(kind)
        ProfilPage(title: kind.title) {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: kind.icon, accent: kind.accent, size: 48)
                VStack(alignment: .leading, spacing: 4) {
                    GStatusBadge(text: pref.wrappedValue.isActive ? "Aktivní" : "Neaktivní",
                                 kind: pref.wrappedValue.isActive ? .ok : .warning)
                    Text(kind.subtitle).font(.gCallout).foregroundStyle(Color.gTextSecondary)
                }
            }

            if kind.usesAccount {
                ProfilCard(title: "Účet") {
                    Picker("Účet", selection: Binding(get: { pref.wrappedValue.accountId ?? store.mainAccount.id },
                                                      set: { pref.wrappedValue.accountId = $0 })) {
                        ForEach(store.accounts.filter { $0.kind == .current || $0.kind == .savings || $0.kind == .credit }) { a in
                            Text("\(a.name) · \(a.number)").tag(a.id)
                        }
                    }
                    .pickerStyle(.navigationLink)
                    .font(.gBody)
                    .foregroundStyle(Color.gTextPrimary)
                    .padding(.vertical, GSpacing.m)
                }
            }

            if kind.usesCard, !store.cards.isEmpty {
                ProfilCard(title: "Karta") {
                    Picker("Karta", selection: Binding(get: { pref.wrappedValue.cardId ?? "all" },
                                                       set: { pref.wrappedValue.cardId = $0 == "all" ? nil : $0 })) {
                        Text("Všechny karty").tag("all")
                        ForEach(store.cards) { c in Text("\(c.name) •••• \(c.last4)").tag(c.id) }
                    }
                    .pickerStyle(.navigationLink)
                    .font(.gBody)
                    .foregroundStyle(Color.gTextPrimary)
                    .padding(.vertical, GSpacing.m)
                }
            }

            if kind == .lowBalance {
                ProfilCard(title: "Hranice zůstatku", footer: "Zprávu pošleme, jakmile zůstatek klesne pod tuto částku.") {
                    VStack(alignment: .leading, spacing: GSpacing.s) {
                        HStack {
                            TextField("2 000", text: $thresholdText)
                                .keyboardType(.numberPad)
                                .font(.inter(22, .semibold))
                                .foregroundStyle(Color.gTextPrimary)
                                .onChange(of: thresholdText) { _, new in applyThreshold(new) }
                            Text("Kč").font(.inter(22, .semibold)).foregroundStyle(Color.gTextSecondary)
                        }
                        if let thresholdError {
                            Text(thresholdError).font(.gCaption).foregroundStyle(Color.gError)
                        }
                        HStack(spacing: GSpacing.s) {
                            ForEach([500, 1000, 2000, 5000], id: \.self) { v in
                                Button(Money.number(Decimal(v)).replacingOccurrences(of: ",00", with: "")) {
                                    thresholdText = "\(v)"
                                }
                                .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                                .padding(.horizontal, GSpacing.m).frame(height: 30)
                                .background(Color.gInteractiveWeak, in: Capsule())
                            }
                        }
                    }
                    .padding(.vertical, GSpacing.m)
                }
                .onAppear { thresholdText = NSDecimalNumber(decimal: pref.wrappedValue.threshold).stringValue }
            }

            ProfilCard(title: "Jak vás máme informovat") {
                ProfilToggleRow(icon: "iphone.radiowaves.left.and.right", title: "Push notifikace",
                                subtitle: "Přímo do aplikace George", isOn: pref.push)
                ProfilDivider()
                ProfilToggleRow(icon: "envelope.fill", title: "E-mail",
                                subtitle: store.customer.email, isOn: pref.email)
                ProfilDivider()
                ProfilToggleRow(icon: "message.fill", title: "SMS",
                                subtitle: "\(store.customer.phone) · podle sazebníku", isOn: pref.sms)
            }

            GPillButton(title: "Zkusit notifikaci", icon: "paperplane.fill") {
                tester.send(kind: kind, profil: profil, store: store)
            }
        }
        .modifier(ProfilNotificationAlerts(tester: tester))
    }

    private func applyThreshold(_ text: String) {
        let digits = text.filter(\.isNumber)
        guard let value = Decimal(string: digits), value > 0 else {
            thresholdError = "Zadejte částku větší než 0 Kč."
            return
        }
        if value > 1_000_000 {
            thresholdError = "Nejvyšší hranice je 1 000 000 Kč."
            return
        }
        thresholdError = nil
        profil.data.alerts[kind, default: ProfilAlertPreference()].threshold = value
    }
}

/// Runs "Zkusit notifikaci" and keeps the resulting UI state.
@Observable
final class ProfilNotificationTester {
    var toast: String?
    var showDenied = false

    func send(kind: ProfilAlertKind, profil: ProfilStore, store: BankStore) {
        ProfilHaptics.tap(.medium)
        let pref = profil.preference(kind)
        let last4 = pref.cardId.flatMap { store.card($0)?.last4 } ?? store.cards.first?.last4
        let sample = kind.sample(threshold: pref.threshold, cardLast4: last4)
        ProfilNotifications.shared.send(title: sample.title, body: sample.body) { outcome in
            switch outcome {
            case .scheduled:
                profil.addInbox(kind: kind, title: sample.title, body: sample.body)
                self.toast = "Notifikace přijde za 2 vteřiny"
            case .denied:
                self.showDenied = true
            case .failed:
                self.toast = "Notifikaci se nepodařilo naplánovat"
            }
        }
    }
}

struct ProfilNotificationAlerts: ViewModifier {
    @Bindable var tester: ProfilNotificationTester

    func body(content: Content) -> some View {
        content
            .profilToast($tester.toast)
            .alert("Notifikace jsou vypnuté", isPresented: $tester.showDenied) {
                Button("Otevřít Nastavení") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button("Zrušit", role: .cancel) {}
            } message: {
                Text("Povolte notifikace pro George v Nastavení iPhonu, ať vám nic neuteče.")
            }
    }
}
