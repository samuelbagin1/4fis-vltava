import SwiftUI

enum ProfilAppInfo {
    static var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(v) (\(b))"
    }
}

// MARK: - Zpětná vazba

struct ZpetnaVazbaView: View {
    @Environment(ProfilStore.self) private var profil
    @State private var rating = 0
    @State private var text = ""
    @State private var sent = false
    @FocusState private var focused: Bool

    private let labels = ["", "Vůbec ne", "Spíš ne", "Ujde to", "Líbí se mi", "Skvělé"]

    var body: some View {
        ProfilPage(title: "Zpětná vazba") {
            if sent {
                VStack(spacing: GSpacing.l) {
                    Image(systemName: "heart.circle.fill").font(.system(size: 64)).foregroundStyle(Color.gRose)
                    Text("Děkujeme!").font(.gTitle).foregroundStyle(Color.gTextPrimary)
                    Text("Vaši zpětnou vazbu jsme přijali. Pomáhá nám dělat George lepším.")
                        .font(.gCallout).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
                    HStack(spacing: 4) {
                        ForEach(1...5, id: \.self) { i in
                            Image(systemName: i <= rating ? "star.fill" : "star").foregroundStyle(Color.gHoney)
                        }
                    }
                    GSecondaryButton(title: "Napsat další") {
                        withAnimation { sent = false; rating = 0; text = "" }
                    }
                }
                .frame(maxWidth: .infinity)
                .gCard(padding: GSpacing.xl)
                .transition(.scale.combined(with: .opacity))
            } else {
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    Text("Jak jste spokojeni s Georgem?").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    HStack(spacing: GSpacing.m) {
                        ForEach(1...5, id: \.self) { i in
                            Button {
                                ProfilHaptics.tap()
                                rating = i
                            } label: {
                                Image(systemName: i <= rating ? "star.fill" : "star")
                                    .font(.system(size: 34))
                                    .foregroundStyle(i <= rating ? Color.gHoney : Color.gBorder)
                            }
                            .buttonStyle(GPressStyle())
                            .accessibilityLabel("\(i) z 5")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    Text(labels[rating]).font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
                        .frame(maxWidth: .infinity)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Co bychom mohli zlepšit? (nepovinné)").font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
                        TextEditor(text: $text)
                            .focused($focused)
                            .font(.gBody)
                            .foregroundStyle(Color.gTextPrimary)
                            .scrollContentBackground(.hidden)
                            .padding(GSpacing.s)
                            .frame(minHeight: 120)
                            .background(Color.gBackground, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                            .onChange(of: text) { _, new in if new.count > 500 { text = String(new.prefix(500)) } }
                        Text("\(text.count)/500").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    GPrimaryButton(title: "Odeslat", disabled: rating == 0) {
                        focused = false
                        profil.data.lastRating = rating
                        ProfilHaptics.success()
                        withAnimation(.spring(duration: 0.35)) { sent = true }
                    }
                }
                .gCard()
            }
        }
    }
}

// MARK: - O aplikaci

struct OAplikaciView: View {
    var body: some View {
        ProfilPage(title: "O aplikaci") {
            VStack(spacing: GSpacing.s) {
                GBrandMark(size: 72)
                    .padding(8)
                    .background(Color.gBrand, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                Text("George").font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text("Verze \(ProfilAppInfo.version)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, GSpacing.m)

            ProfilCard {
                GInfoRow(label: "Verze", value: ProfilAppInfo.version)
                ProfilDivider()
                GInfoRow(label: "Systém", value: "iOS \(UIDevice.current.systemVersion)")
                ProfilDivider()
                GInfoRow(label: "Zákaznická linka", value: "800 207 207")
            }

            ProfilCard {
                NavigationLink(value: ProfilRoute.licence) {
                    GListRow(icon: "doc.text.magnifyingglass", title: "Licence")
                }
                .buttonStyle(.plain)
            }

            Text("Neoficiální ukázková aplikace vytvořená na hackathonu. Není produktem České spořitelny a pracuje jen se smyšlenými daty.")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }
}

struct LicenceView: View {
    private let items: [(String, String, String)] = [
        ("Inter", "SIL Open Font License 1.1",
         "Copyright (c) 2016 The Inter Project Authors (https://github.com/rsms/inter). This Font Software is licensed under the SIL Open Font License, Version 1.1. The license is available with a FAQ at https://openfontlicense.org. The fonts may be used, studied, modified and redistributed freely as long as they are not sold by themselves."),
        ("SF Symbols", "Apple",
         "Symboly jsou použity podle licenčních podmínek Apple pro vývojáře a slouží jen jako ikony v uživatelském rozhraní."),
        ("SwiftUI, PDFKit, UserNotifications", "Apple SDK",
         "Systémové knihovny iOS. Nejsou součástí balíčku aplikace."),
    ]

    var body: some View {
        ProfilPage(title: "Licence") {
            ForEach(items, id: \.0) { item in
                VStack(alignment: .leading, spacing: GSpacing.s) {
                    Text(item.0).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    GStatusBadge(text: item.1, kind: .info)
                    Text(item.2).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .textSelection(.enabled)
                }
                .gCard()
            }
        }
    }
}
