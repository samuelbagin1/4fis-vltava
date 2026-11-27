import SwiftUI

struct OsobniUdajeView: View {
    @Environment(BankStore.self) private var store
    @Environment(ProfilStore.self) private var profil
    @State private var editing: ProfilContactField?
    @State private var toast: String?

    var body: some View {
        ProfilPage(title: "Osobní údaje") {
            VStack(spacing: GSpacing.s) {
                Text(store.customer.initials)
                    .font(.inter(30, .bold)).foregroundStyle(.white)
                    .frame(width: 84, height: 84)
                    .background(Color.gBrand, in: Circle())
                Text(store.customer.fullName).font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text("Klientské číslo \(profil.data.clientNumber)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, GSpacing.s)

            ProfilCard(title: "Základní údaje") {
                GInfoRow(label: "Jméno", value: store.customer.firstName)
                ProfilDivider()
                GInfoRow(label: "Příjmení", value: store.customer.lastName)
                ProfilDivider()
                GInfoRow(label: "Klientské číslo", value: profil.data.clientNumber, copyable: true)
            }

            ProfilCard(title: "Kontakty", footer: "Na e-mail a telefon vám posíláme informační zprávy a potvrzení plateb.") {
                contactRow(.email, value: store.customer.email)
                ProfilDivider()
                contactRow(.phone, value: store.customer.phone)
            }

            ProfilCard(title: "Adresa", footer: "Pro změnu adresy napište svému bankéři v Kontaktech.") {
                HStack(alignment: .top, spacing: GSpacing.m) {
                    Image(systemName: "house.fill").foregroundStyle(Color.gInteractive).frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Trvalá adresa").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        Text(profil.data.address).font(.gBody).foregroundStyle(Color.gTextPrimary)
                    }
                    Spacer()
                }
                .padding(.vertical, GSpacing.m)
            }
        }
        .sheet(item: $editing) { field in
            ContactEditSheet(field: field, current: field == .email ? store.customer.email : store.customer.phone) { value in
                if field == .email {
                    profil.data.email = value
                    store.customer.email = value
                    toast = "E-mail byl změněn"
                } else {
                    profil.data.phone = value
                    store.customer.phone = value
                    toast = "Telefon byl změněn"
                }
                profil.addInbox(kind: .security, title: "Změna kontaktních údajů",
                                body: field == .email ? "Váš e-mail byl změněn na \(value)." : "Vaše telefonní číslo bylo změněno na \(value).")
            }
        }
        .profilToast($toast)
    }

    private func contactRow(_ field: ProfilContactField, value: String) -> some View {
        HStack(spacing: GSpacing.m) {
            Image(systemName: field.icon).foregroundStyle(Color.gInteractive).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(field.title).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Text(value).font(.gBody).foregroundStyle(Color.gTextPrimary)
            }
            Spacer()
            Button("Změnit") { editing = field }
                .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                .padding(.horizontal, GSpacing.m).frame(height: 30)
                .background(Color.gInteractiveWeak, in: Capsule())
        }
        .padding(.vertical, GSpacing.m)
    }
}

enum ProfilContactField: String, Identifiable {
    case email, phone
    var id: String { rawValue }
    var title: String { self == .email ? "E-mail" : "Mobilní telefon" }
    var icon: String { self == .email ? "envelope.fill" : "phone.fill" }
}

enum ProfilValidation {
    static func email(_ s: String) -> String? {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return "Zadejte e-mail." }
        let pattern = #"^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$"#
        return t.range(of: pattern, options: .regularExpression) == nil ? "Zadejte e-mail ve tvaru jmeno@domena.cz." : nil
    }

    /// Accepts "777123456", "+420777123456", "+420 777 123 456", "00420 ...". Returns nil when valid.
    static func phone(_ s: String) -> String? {
        let digits = s.filter(\.isNumber)
        if digits.isEmpty { return "Zadejte telefonní číslo." }
        let national = nationalDigits(s)
        if let national, national.count == 9, let first = national.first, "6789".contains(first) { return nil }
        if s.hasPrefix("+") && !s.hasPrefix("+420") && (8...15).contains(digits.count) { return nil }
        return "Zadejte platné číslo, například +420 777 123 456."
    }

    static func formatPhone(_ s: String) -> String {
        guard let n = nationalDigits(s), n.count == 9 else { return s.trimmingCharacters(in: .whitespaces) }
        let a = Array(n)
        return "+420 \(String(a[0..<3])) \(String(a[3..<6])) \(String(a[6..<9]))"
    }

    private static func nationalDigits(_ s: String) -> String? {
        var d = s.filter(\.isNumber)
        if s.trimmingCharacters(in: .whitespaces).hasPrefix("+") {
            guard d.hasPrefix("420") else { return nil }
            d.removeFirst(3)
        } else if d.hasPrefix("00420") {
            d.removeFirst(5)
        }
        return d
    }
}

/// Edit e-mail or phone, validate, then confirm with PIN.
struct ContactEditSheet: View {
    var field: ProfilContactField
    var current: String
    var onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var error: String?
    @State private var showPin = false
    @State private var confirmed = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: GSpacing.l) {
                Text(field == .email ? "Nový e-mail" : "Nové telefonní číslo")
                    .font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text("Současně: \(current)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                ProfilField(label: field.title, text: $text,
                            placeholder: field == .email ? "jmeno@domena.cz" : "+420 777 123 456",
                            keyboard: field == .email ? .emailAddress : .phonePad, error: error)
                    .onChange(of: text) { _, _ in error = nil }
                Text("Změnu potvrdíte PINem. Pošleme vám o ní potvrzení.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Spacer()
                GPrimaryButton(title: "Pokračovat", disabled: text.trimmingCharacters(in: .whitespaces).isEmpty) { proceed() }
            }
            .padding(GSpacing.l)
            .background(Color.gBackground.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .sheet(isPresented: $showPin, onDismiss: {
            if confirmed {
                onSave(normalized)
                dismiss()
            }
        }) {
            ProfilPinSheet(subtitle: "Pro změnu kontaktu zadejte svůj PIN.") { _ in confirmed = true }
        }
    }

    private var normalized: String {
        field == .email ? text.trimmingCharacters(in: .whitespaces).lowercased() : ProfilValidation.formatPhone(text)
    }

    private func proceed() {
        let problem = field == .email ? ProfilValidation.email(text) : ProfilValidation.phone(text)
        if let problem {
            ProfilHaptics.error()
            error = problem
            return
        }
        if normalized == current {
            error = "Tento údaj už máte nastavený."
            return
        }
        showPin = true
    }
}
