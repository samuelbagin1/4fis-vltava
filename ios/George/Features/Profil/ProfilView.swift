import SwiftUI

/// Pushed screens inside the Profil sheet.
enum ProfilRoute: Hashable {
    case osobniUdaje
    case informacniZpravy
    case alert(ProfilAlertKind)
    case oznameni
    case dokumenty
    case dokument(ProfilDocument)
    case nastaveni
    case zarizeni
    case historie
    case limity
    case zpetnaVazba
    case oAplikaci
    case licence
}

/// Profile sheet opened from the avatar on Přehled (router.sheet = .profil).
struct ProfilView: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @State private var profil = ProfilStore.shared
    @State private var path = NavigationPath()
    @State private var confirmLogout = false

    var body: some View {
        NavigationStack(path: $path) {
            GScreen {
                header
            } content: {
                menu
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: ProfilRoute.self) { destination($0) }
        }
        .environment(profil)
        .profilAppearance()
        .onAppear {
            profil.seedInboxIfNeeded(from: store)
            store.applyProfilOverrides(profil.data)
        }
        .confirmationDialog("Opravdu se chcete odhlásit?", isPresented: $confirmLogout, titleVisibility: .visible) {
            Button("Odhlásit se", role: .destructive) { logout() }
            Button("Zrušit", role: .cancel) {}
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            HStack {
                Text("Profil").font(.gLargeTitle).foregroundStyle(.white)
                Spacer()
                Button { dismiss() } label: {
                    Text("Zavřít").font(.gButton).foregroundStyle(.white)
                        .padding(.horizontal, GSpacing.l).frame(height: GSize.button)
                        .background(.white.opacity(0.18), in: Capsule())
                }
                .buttonStyle(GPressStyle())
            }
            Button { path.append(ProfilRoute.osobniUdaje) } label: {
                HStack(spacing: GSpacing.m) {
                    Text(store.customer.initials)
                        .font(.inter(22, .bold))
                        .foregroundStyle(Color.gBrand)
                        .frame(width: 60, height: 60)
                        .background(.white, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.customer.fullName).font(.gTitle).foregroundStyle(.white)
                        Text("Klientské číslo \(profil.data.clientNumber)")
                            .font(.gCaption).foregroundStyle(.white.opacity(0.85))
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .buttonStyle(GPressStyle())
            .accessibilityHint("Otevře osobní údaje")
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.l)
        .padding(.bottom, GSpacing.xxl)
    }

    // MARK: Menu

    private var menu: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            ProfilCard {
                link(.osobniUdaje) {
                    ProfilIconRow(icon: "person.fill", accent: .gInteractive, title: "Osobní údaje",
                                  subtitle: "Jméno, kontakty a adresa")
                }
                ProfilDivider()
                link(.informacniZpravy) {
                    ProfilIconRow(icon: "bell.badge.fill", accent: .gCarrot, title: "Informační zprávy",
                                  subtitle: "Aktivní: \(profil.activeAlertCount) z \(ProfilAlertKind.allCases.count)")
                }
                ProfilDivider()
                link(.oznameni) {
                    ProfilIconRow(icon: "tray.full.fill", accent: .gTeal, title: "Oznámení",
                                  subtitle: profil.unreadCount == 0 ? "Vše přečteno" : "Nepřečtené: \(profil.unreadCount)") {
                        HStack(spacing: GSpacing.s) {
                            if profil.unreadCount > 0 {
                                Text("\(profil.unreadCount)").font(.gSmall).foregroundStyle(.white)
                                    .frame(minWidth: 22, minHeight: 22)
                                    .background(Color.gError, in: Capsule())
                            }
                            ProfilChevron()
                        }
                    }
                }
                ProfilDivider()
                link(.dokumenty) {
                    ProfilIconRow(icon: "doc.text.fill", accent: .gIndigo, title: "Smlouvy a dokumenty",
                                  subtitle: "Smlouvy, podmínky, sazebník a výpisy")
                }
            }

            ProfilCard {
                link(.nastaveni) {
                    ProfilIconRow(icon: "gearshape.fill", accent: .gStone, title: "Nastavení",
                                  subtitle: "Vzhled, jazyk, přihlašování a bezpečnost")
                }
                ProfilDivider()
                link(.limity) {
                    ProfilIconRow(icon: "slider.horizontal.3", accent: .gForest, title: "Limity pro internetové bankovnictví",
                                  subtitle: "Denně až \(Money.format(profil.data.dailyLimit))")
                }
            }

            ProfilCard {
                link(.zpetnaVazba) {
                    ProfilIconRow(icon: "star.bubble.fill", accent: .gHoney, title: "Zpětná vazba",
                                  subtitle: "Řekněte nám, jak se vám George líbí")
                }
                ProfilDivider()
                link(.oAplikaci) {
                    ProfilIconRow(icon: "info.circle.fill", accent: .gLavender, title: "O aplikaci",
                                  subtitle: "Verze \(ProfilAppInfo.version)")
                }
            }

            Button { confirmLogout = true } label: {
                HStack(spacing: GSpacing.s) {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                    Text("Odhlásit se")
                }
                .font(.gButton)
                .foregroundStyle(Color.gError)
                .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                .background(Color.gSurface, in: Capsule())
                .overlay(Capsule().stroke(Color.gError.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(GPressStyle())
            .padding(.top, GSpacing.s)
        }
    }

    private func link<Label: View>(_ route: ProfilRoute, @ViewBuilder label: () -> Label) -> some View {
        NavigationLink(value: route) { label() }.buttonStyle(.plain)
    }

    @ViewBuilder
    private func destination(_ route: ProfilRoute) -> some View {
        switch route {
        case .osobniUdaje: OsobniUdajeView()
        case .informacniZpravy: InformacniZpravyView()
        case .alert(let kind): AlertDetailView(kind: kind)
        case .oznameni: OznameniView()
        case .dokumenty: DokumentyView()
        case .dokument(let doc): DokumentDetailView(document: doc)
        case .nastaveni: NastaveniView()
        case .zarizeni: ZarizeniView()
        case .historie: HistoriePrihlaseniView()
        case .limity: LimityView()
        case .zpetnaVazba: ZpetnaVazbaView()
        case .oAplikaci: OAplikaciView()
        case .licence: LicenceView()
        }
    }

    private func logout() {
        ProfilHaptics.tap(.medium)
        dismiss()
        router.sheet = nil
        withAnimation(.easeInOut(duration: 0.3)) { router.isUnlocked = false }
    }
}
