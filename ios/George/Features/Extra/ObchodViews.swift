import SwiftUI

/// Two-column product grid on the Extra tab.
struct ObchodGrid: View {
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: GSpacing.m), GridItem(.flexible(), spacing: GSpacing.m)], spacing: GSpacing.m) {
            ForEach(ShopCatalog.all) { product in
                NavigationLink { ProductDetailView(productId: product.id) } label: {
                    ShopTile(product: product)
                }
                .buttonStyle(GPressStyle())
            }
        }
    }
}

struct ShopTile: View {
    @Environment(BankStore.self) private var store
    var product: ShopProduct

    var body: some View {
        let accent = Color.gAccent(product.accent)
        VStack(alignment: .leading, spacing: GSpacing.s) {
            HStack(alignment: .top) {
                GIconCircle(icon: product.icon, accent: accent, size: 40)
                Spacer()
                ShopStatusBadge(product: product)
            }
            Spacer(minLength: GSpacing.xs)
            Text(product.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(2).multilineTextAlignment(.leading)
            Text(product.claim).font(.gSmall).foregroundStyle(Color.gTextSecondary).lineLimit(2).multilineTextAlignment(.leading)
        }
        .padding(GSpacing.m)
        .frame(maxWidth: .infinity, minHeight: 138, alignment: .topLeading)
        .background(alignment: .top) {
            accent.frame(height: 4)
        }
        .background(Color.gSurface)
        .clipShape(RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
        .gCardShadow()
    }
}

struct ShopStatusBadge: View {
    @Environment(BankStore.self) private var store
    var product: ShopProduct

    var body: some View {
        if ExtraStore.shared.applications[product.id] != nil {
            GStatusBadge(text: "Zpracováváme", kind: .warning)
        } else if let kind = product.ownedKind, store.accounts.contains(where: { $0.kind == kind }) {
            GStatusBadge(text: "Máte", kind: .ok)
        }
    }
}

struct ProductDetailView: View {
    @Environment(BankStore.self) private var store
    var productId: String
    @State private var showFlow = false
    @State private var showTravel = false
    @State private var confirmCancel = false

    var body: some View {
        if let product = ShopCatalog.product(productId) {
            let application = ExtraStore.shared.applications[product.id]
            let owned = product.ownedKind.map { kind in store.accounts.contains { $0.kind == kind } } ?? false
            ExtraScreen(title: product.name, subtitle: product.claim, color: .gAccent(product.accent)) {
                if let application {
                    VStack(alignment: .leading, spacing: GSpacing.m) {
                        HStack(spacing: GSpacing.m) {
                            GIconCircle(icon: "hourglass", accent: Color(hex: 0xAD5700), size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Zpracováváme vaši žádost").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                                Text("Číslo žádosti \(application.reference) · \(application.date.gDayTitle)")
                                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                        }
                        Text("Ozveme se vám do 2 pracovních dnů. Na nic dalšího čekat nemusíte.")
                            .font(.gCallout).foregroundStyle(Color.gTextSecondary)
                        Button("Zrušit žádost") { confirmCancel = true }
                            .font(.gCaptionMedium).foregroundStyle(Color.gError)
                    }
                    .gCard()
                } else if owned {
                    HStack(spacing: GSpacing.m) {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.gSuccess).font(.system(size: 22))
                        Text("Tento produkt už máte. Můžete si sjednat další.")
                            .font(.gCallout).foregroundStyle(Color.gTextPrimary)
                    }
                    .gCard()
                }

                VStack(alignment: .leading, spacing: GSpacing.m) {
                    Text(product.intro).font(.gBody).foregroundStyle(Color.gTextPrimary)
                    ForEach(product.benefits, id: \.self) { benefit in
                        HStack(alignment: .top, spacing: GSpacing.s) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.gSuccess).font(.system(size: 17))
                            Text(benefit).font(.gCallout).foregroundStyle(Color.gTextPrimary)
                        }
                    }
                }
                .gCard()

                ExtraDetailCard(title: "Parametry", details: product.params)

                if product.id == "loan" {
                    NavigationLink { LoanCalculatorView() } label: {
                        GListRow(icon: "function", title: "Spočítat splátku", subtitle: "Kalkulačka půjčky s RPSN")
                    }
                    .buttonStyle(.plain)
                    .gCard(padding: GSpacing.m)
                }

                GPrimaryButton(title: application == nil ? product.cta : "Žádost se zpracovává", disabled: application != nil) {
                    if product.action == .travelQuickBuy { showTravel = true } else { showFlow = true }
                }

                Text("Uvedené sazby a ceny jsou ilustrační.")
                    .font(.gSmall).foregroundStyle(Color.gTextSecondary).frame(maxWidth: .infinity)
            }
            .sheet(isPresented: $showFlow) { ProductApplicationFlow(product: product) }
            .sheet(isPresented: $showTravel) { TravelInsuranceFlow() }
            .confirmationDialog("Zrušit žádost o \(product.name.lowercased())?", isPresented: $confirmCancel, titleVisibility: .visible) {
                Button("Zrušit žádost", role: .destructive) { withAnimation { ExtraStore.shared.cancelApplication(productId: product.id) } }
                Button("Ponechat", role: .cancel) {}
            }
        }
    }
}

/// Form → Shrnutí → PIN → Žádost odeslána.
struct ProductApplicationFlow: View {
    var product: ShopProduct
    var prefill: [String: String] = [:]

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    enum Step { case form, summary, pin, done }
    @State private var step = Step.form
    @State private var values: [String: String] = [:]
    @State private var showErrors = false
    @State private var agreed = false
    @State private var application: ProductApplication?

    var body: some View {
        ExtraSheet(title: product.name, step: stepLabel, onBack: backAction) {
            switch step {
            case .form: form
            case .summary: summary
            case .pin: ExtraPinPad(title: "Potvrďte žádost") { submit() }
            case .done:
                ExtraSuccessView(title: "Žádost odeslána",
                                 message: "Děkujeme. Vaši žádost zpracováváme a do 2 pracovních dnů se vám ozveme. Stav uvidíte v Obchodu.",
                                 details: [ExtraDetail(label: "Číslo žádosti", value: application?.reference ?? ""),
                                           ExtraDetail(label: "Produkt", value: product.name),
                                           ExtraDetail(label: "Stav", value: "Zpracováváme")])
            }
        } footer: {
            switch step {
            case .form:
                GPrimaryButton(title: "Pokračovat") {
                    showErrors = true
                    if product.fields.allSatisfy({ error(for: $0) == nil }) {
                        withAnimation { step = .summary }
                    }
                }
            case .summary:
                GPrimaryButton(title: "Odeslat žádost", disabled: !agreed) { withAnimation { step = .pin } }
            case .pin:
                EmptyView()
            case .done:
                GPrimaryButton(title: "Hotovo") { dismiss() }
            }
        }
        .interactiveDismissDisabled(step == .pin)
        .onAppear(perform: seed)
    }

    private var stepLabel: String? {
        switch step {
        case .form: return "Krok 1 ze 3 · Údaje"
        case .summary: return "Krok 2 ze 3 · Shrnutí"
        case .pin: return "Krok 3 ze 3 · Potvrzení"
        case .done: return nil
        }
    }

    private var backAction: (() -> Void)? {
        switch step {
        case .summary: return { withAnimation { step = .form } }
        case .pin: return { withAnimation { step = .summary } }
        default: return nil
        }
    }

    // MARK: Steps

    private var form: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: product.icon, accent: .gAccent(product.accent), size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(product.name).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text(product.claim).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
            }
            ForEach(product.fields, id: \.key) { field in
                fieldView(field)
            }
        }
    }

    @ViewBuilder private func fieldView(_ field: ShopProduct.Field) -> some View {
        let binding = Binding(get: { values[field.key] ?? "" }, set: { values[field.key] = $0 })
        let err = showErrors ? error(for: field) : nil
        switch field {
        case .text(_, let label, let placeholder):
            ExtraField(label: label, text: binding, placeholder: placeholder, error: err, capitalization: .words)
        case .email(_, let label):
            ExtraField(label: label, text: binding, placeholder: "jmeno@email.cz", keyboard: .emailAddress, error: err, capitalization: .never)
        case .phone(_, let label):
            ExtraField(label: label, text: binding, placeholder: "+420", keyboard: .phonePad, error: err)
        case .amount(let key, let label, _, _, _):
            ExtraField(label: label, text: binding, keyboard: .numberPad, suffix: unit(key), error: err)
        case .choice(let key, let label, let options):
            VStack(alignment: .leading, spacing: GSpacing.xs) {
                Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                ScrollView(.horizontal) {
                    HStack(spacing: GSpacing.s) {
                        ForEach(options, id: \.self) { option in
                            ExtraChip(title: option, selected: values[key] == option) { values[key] = option }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            ExtraDetailCard(title: "Shrnutí žádosti", details: summaryDetails)
            if product.id == "loan", let amount = Double((values["amount"] ?? "").filter(\.isNumber)), let months = Int((values["months"] ?? "").filter(\.isNumber)) {
                let calc = LoanMath(amount: amount, months: months)
                ExtraDetailCard(title: "Splácení", details: [
                    ExtraDetail(label: "Měsíční splátka", value: ExtraFormat.kc(calc.monthly)),
                    ExtraDetail(label: "Úroková sazba", value: "\(ExtraFormat.percent(calc.ratePercent, digits: 2)) p.a."),
                    ExtraDetail(label: "RPSN", value: ExtraFormat.percent(calc.rpsn, digits: 2)),
                    ExtraDetail(label: "Celkem zaplatíte", value: ExtraFormat.kc(calc.total)),
                ])
            }
            Toggle(isOn: $agreed) {
                Text("Souhlasím s obchodními podmínkami a se zpracováním osobních údajů pro účely žádosti.")
                    .font(.gCaption).foregroundStyle(Color.gTextPrimary)
            }
            .tint(.gInteractive)
            .gCard()
        }
    }

    private var summaryDetails: [ExtraDetail] {
        product.fields.map { field in
            let raw = values[field.key] ?? ""
            if case .amount(let key, _, _, _, _) = field, let d = Double(raw.filter(\.isNumber)) {
                let shown = key == "months" ? "\(Int(d)) měsíců" : ExtraFormat.kc(d)
                return ExtraDetail(label: field.label, value: shown)
            }
            return ExtraDetail(label: field.label, value: raw)
        }
    }

    // MARK: Logic

    private func unit(_ key: String) -> String { key == "months" ? "měs." : "Kč" }

    private func seed() {
        guard values.isEmpty else { return }
        for field in product.fields {
            if let p = prefill[field.key] { values[field.key] = p; continue }
            switch field {
            case .text(let key, _, _): values[key] = key == "name" ? store.customer.fullName : ""
            case .email(let key, _): values[key] = store.customer.email
            case .phone(let key, _): values[key] = store.customer.phone
            case .amount(let key, _, _, _, let def): values[key] = "\(def)"
            case .choice(let key, _, let options): values[key] = options.first ?? ""
            }
        }
    }

    private func error(for field: ShopProduct.Field) -> String? {
        let raw = (values[field.key] ?? "").trimmingCharacters(in: .whitespaces)
        switch field {
        case .text:
            return raw.count < 2 ? "Vyplňte prosím tento údaj." : nil
        case .email:
            let ok = raw.contains("@") && raw.split(separator: "@").last?.contains(".") == true
            return ok ? nil : "Zadejte platný e-mail."
        case .phone:
            return raw.filter(\.isNumber).count >= 9 ? nil : "Zadejte telefon alespoň s 9 číslicemi."
        case .amount(let key, _, let min, let max, _):
            guard let value = Int(raw.filter(\.isNumber)), value >= min, value <= max else {
                let u = unit(key)
                return "Zadejte hodnotu od \(min.formatted(.number.grouping(.automatic))) do \(max.formatted(.number.grouping(.automatic))) \(u)."
            }
            return nil
        case .choice:
            return raw.isEmpty ? "Vyberte jednu možnost." : nil
        }
    }

    private func submit() {
        application = ExtraStore.shared.submitApplication(productId: product.id, values: summaryDetails)
        withAnimation { step = .done }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
