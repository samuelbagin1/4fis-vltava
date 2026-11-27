import SwiftUI

// Sheets of the Investice tab: one-off buy, sell, recurring plan and the investment questionnaire.

enum InvestSheet: Identifiable, Hashable {
    case buy(String?)
    case sell(String?)
    case plan(String?)
    case questionnaire

    var id: String {
        switch self {
        case .buy(let p): return "buy-\(p ?? "")"
        case .sell(let p): return "sell-\(p ?? "")"
        case .plan(let p): return "plan-\(p ?? "")"
        case .questionnaire: return "questionnaire"
        }
    }
}

struct InvestPushRoute: Hashable { let productId: String }

/// Resolves a sheet route to its view. Picks a sensible product when none was given.
struct InvestSheetView: View {
    var route: InvestSheet
    @Environment(BankStore.self) private var store

    var body: some View {
        let invest = store.investice
        Group {
            switch route {
            case .buy(let id):
                InvestTradeSheet(mode: .buy, productId: id ?? invest.products.first?.id ?? "")
            case .sell(let id):
                InvestTradeSheet(mode: .sell, productId: id ?? invest.products.first { $0.canSell }?.id ?? "")
            case .plan(let id):
                InvestPlanSheet(productId: id ?? invest.products.first?.id ?? "")
            case .questionnaire:
                InvestQuestionnaireSheet()
            }
        }
        .tint(.gInteractive)
    }
}

/// Sheet chrome: grey background, inline title, close button.
private struct InvestSheetChrome<Content: View>: View {
    var title: String
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.l) { content() }
                    .padding(GSpacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.gBackground)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Zavřít") { dismiss() }.font(.gBodyMedium)
                }
            }
        }
    }
}

/// Success state shared by every flow.
private struct InvestDoneView: View {
    var title: String
    var text: String
    var onClose: () -> Void

    var body: some View {
        VStack(spacing: GSpacing.l) {
            Image(systemName: "checkmark")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .background(Color.gSuccess, in: Circle())
                .padding(.top, GSpacing.xxl)
            Text(title).font(.gTitle).foregroundStyle(Color.gTextPrimary).multilineTextAlignment(.center)
            Text(text).font(.gBody).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
            GPrimaryButton(title: "Hotovo", action: onClose).padding(.top, GSpacing.l)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: Buy and sell

struct InvestTradeSheet: View {
    enum Mode { case buy, sell }
    enum Step { case form, summary, done }

    var mode: Mode
    @State private var productId: String
    @State private var amountText = ""
    @State private var step: Step = .form
    @FocusState private var amountFocused: Bool
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    init(mode: Mode, productId: String) {
        self.mode = mode
        _productId = State(initialValue: productId)
    }

    var body: some View {
        let invest = store.investice
        let product = invest.product(productId)
        InvestSheetChrome(title: title(product)) {
            if let product {
                switch step {
                case .form: form(invest, product)
                case .summary: summary(invest, product)
                case .done: done(invest, product)
                }
            } else {
                Text("Nemáte žádný produkt, který lze prodat.").font(.gBody).foregroundStyle(Color.gTextSecondary)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: step)
    }

    private var amount: Decimal? { InvestFormat.parseAmount(amountText) }

    private func title(_ p: InvestProduct?) -> String {
        mode == .sell ? "Prodat" : (p?.buyTitle ?? "Investovat")
    }

    private func error(_ invest: InvesticeStore) -> String? {
        if !amountText.isEmpty && amount == nil { return "Zadejte částku ve tvaru 1500 nebo 1500,50." }
        return mode == .buy ? invest.buyError(amount) : invest.sellError(amount, productId: productId)
    }

    private func isValid(_ invest: InvesticeStore) -> Bool {
        guard let amount, amount > 0 else { return false }
        return error(invest) == nil
    }

    @ViewBuilder
    private func form(_ invest: InvesticeStore, _ product: InvestProduct) -> some View {
        let eligible = mode == .sell ? invest.products.filter(\.canSell) : invest.products
        Text(mode == .buy ? "Do produktu" : "Z produktu").font(.gSection).foregroundStyle(Color.gTextPrimary)
        InvestProductPicker(products: eligible, productId: $productId)
        InvestAccountRow(label: mode == .buy ? "Z účtu" : "Peníze pošleme na účet", account: invest.sourceAccount)
        InvestAmountField(title: mode == .buy ? "Kolik chcete investovat" : "Kolik chcete prodat",
                          text: $amountText, chips: chips(product), error: error(invest), focused: $amountFocused)
        Label(mode == .buy
              ? "Pokyn zpracujeme do 2 pracovních dnů. Podílové listy nakoupíme za cenu platnou v den vypořádání."
              : "Peníze připíšeme na účet do 3 pracovních dnů. Prodej je bez poplatku.",
              systemImage: "info.circle")
            .font(.gCaption).foregroundStyle(Color.gTextSecondary)
        GPrimaryButton(title: "Pokračovat", disabled: !isValid(invest)) {
            amountFocused = false
            step = .summary
        }
        .onAppear { amountFocused = true }
    }

    private func chips(_ product: InvestProduct) -> [(String, String)] {
        if mode == .buy {
            return [("500 Kč", "500"), ("1 000 Kč", "1000"), ("5 000 Kč", "5000"), ("10 000 Kč", "10000")]
        }
        let v = product.value
        return [("25 %", InvestFormat.inputText(v / 4)), ("50 %", InvestFormat.inputText(v / 2)),
                ("Vše", InvestFormat.inputText(v))]
    }

    @ViewBuilder
    private func summary(_ invest: InvesticeStore, _ product: InvestProduct) -> some View {
        let value = amount ?? 0
        let account = invest.sourceAccount
        VStack(spacing: GSpacing.xs) {
            Text(mode == .buy ? "Investujete" : "Prodáváte").font(.gCaption).foregroundStyle(Color.gTextSecondary)
            GAmountText(value: value, size: 36, weight: .bold)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, GSpacing.l)
        VStack(spacing: 0) {
            GInfoRow(label: "Produkt", value: product.name)
            Divider().overlay(Color.gDivider)
            GInfoRow(label: mode == .buy ? "Z účtu" : "Na účet", value: "\(account.name)\n\(account.number)")
            Divider().overlay(Color.gDivider)
            GInfoRow(label: "Poplatek", value: Money.format(0))
            Divider().overlay(Color.gDivider)
            GInfoRow(label: "Datum pokynu", value: Date().gShort)
            Divider().overlay(Color.gDivider)
            GInfoRow(label: mode == .buy ? "Zůstatek po odepsání" : "Zůstatek po připsání",
                     value: Money.format(mode == .buy ? account.balance - value : account.balance + value))
        }
        .gCard()
        GPrimaryButton(title: mode == .buy ? "Potvrdit nákup" : "Potvrdit prodej", icon: "faceid") {
            if mode == .buy { invest.buy(productId: productId, amount: value) }
            else { invest.sell(productId: productId, amount: value) }
            step = .done
        }
        GSecondaryButton(title: "Upravit") { step = .form }
    }

    private func done(_ invest: InvesticeStore, _ product: InvestProduct) -> some View {
        let value = Money.format(amount ?? 0)
        let account = invest.sourceAccount.name
        return InvestDoneView(
            title: mode == .buy ? "Pokyn k nákupu jsme přijali" : "Pokyn k prodeji jsme přijali",
            text: mode == .buy
                ? "Z účtu \(account) jsme odepsali \(value). Hodnota produktu \(product.name) je nyní \(Money.format(product.value))."
                : "Částku \(value) připíšeme na \(account). Hodnota produktu \(product.name) je nyní \(Money.format(product.value)).",
            onClose: { dismiss() })
    }
}

// MARK: Recurring plan

struct InvestPlanSheet: View {
    @State private var productId: String
    @State private var amountText = ""
    @State private var day = 15
    @State private var done = false
    @State private var removed = false
    @FocusState private var amountFocused: Bool
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    init(productId: String) {
        _productId = State(initialValue: productId)
    }

    private var amount: Decimal? { InvestFormat.parseAmount(amountText) }

    var body: some View {
        let invest = store.investice
        let product = invest.product(productId)
        InvestSheetChrome(title: product?.planTitle ?? "Pravidelná investice") {
            if done {
                InvestDoneView(title: removed ? "Pravidelnou investici jsme zrušili" : "Pravidelná investice je nastavená",
                               text: removed
                               ? "Z účtu už nebudeme strhávat žádné další platby."
                               : "Každý měsíc \(day). den pošleme \(Money.format(amount ?? 0)) do produktu \(product?.name ?? ""). První platba proběhne \(InvestDates.next(day: day).gShort).",
                               onClose: { dismiss() })
            } else if let product {
                form(invest, product)
            }
        }
        .onAppear { load(invest) }
        .onChange(of: productId) { _, _ in load(invest) }
    }

    private func load(_ invest: InvesticeStore) {
        guard let plan = invest.product(productId)?.plan else { amountText = ""; day = 15; return }
        amountText = InvestFormat.inputText(plan.amount)
        day = plan.day
    }

    private func error(_ invest: InvesticeStore) -> String? {
        if !amountText.isEmpty && amount == nil { return "Zadejte částku ve tvaru 1500 nebo 1500,50." }
        return invest.planError(amount)
    }

    @ViewBuilder
    private func form(_ invest: InvesticeStore, _ product: InvestProduct) -> some View {
        let valid = (amount ?? 0) > 0 && error(invest) == nil
        Text("Do produktu").font(.gSection).foregroundStyle(Color.gTextPrimary)
        InvestProductPicker(products: invest.products, productId: $productId)
        InvestAccountRow(label: "Z účtu", account: invest.sourceAccount)
        InvestAmountField(title: "Měsíční částka", text: $amountText,
                          chips: [("500 Kč", "500"), ("1 000 Kč", "1000"), ("1 500 Kč", "1500"), ("3 000 Kč", "3000")],
                          error: error(invest), focused: $amountFocused)
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack {
                Text("Den v měsíci").font(.gBody).foregroundStyle(Color.gTextPrimary)
                Spacer()
                Picker("Den v měsíci", selection: $day) {
                    ForEach(1...28, id: \.self) { d in Text("\(d).").tag(d) }
                }
                .pickerStyle(.menu)
            }
            Text("Další platba proběhne \(InvestDates.next(day: day).gShort).")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
        }
        .gCard()
        GPrimaryButton(title: product.plan == nil ? "Nastavit" : "Uložit změny", disabled: !valid) {
            guard let amount else { return }
            amountFocused = false
            invest.setPlan(productId: productId, amount: amount, day: day)
            removed = false
            done = true
        }
        if product.plan != nil {
            Button {
                invest.removePlan(productId: productId)
                removed = true
                done = true
            } label: {
                Text("Zrušit pravidelnou investici").font(.gButton).foregroundStyle(Color.gError)
                    .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
            }
            .buttonStyle(GPressStyle())
        }
    }
}

// MARK: Questionnaire

struct InvestQuestionnaireSheet: View {
    private struct Question {
        let text: String
        let answers: [String]
    }

    private let questions = [
        Question(text: "Jak dlouho plánujete peníze nechat investované?",
                 answers: ["Méně než 2 roky", "2 až 5 let", "Více než 5 let"]),
        Question(text: "Hodnota vaší investice za měsíc klesne o 20 %. Co uděláte?",
                 answers: ["Všechno prodám", "Počkám, až se hodnota vrátí", "Přikoupím, je to sleva"]),
        Question(text: "Jaké máte zkušenosti s investováním?",
                 answers: ["Zatím žádné", "Spořím v podílových fondech", "Obchoduji s akciemi nebo ETF"]),
    ]

    @State private var index = 0
    @State private var score = 0
    @State private var result: RiskProfile?
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        InvestSheetChrome(title: "Investiční dotazník") {
            if let result {
                resultView(result)
            } else {
                questionView
            }
        }
        .animation(.easeInOut(duration: 0.2), value: index)
    }

    private var questionView: some View {
        let q = questions[index]
        return VStack(alignment: .leading, spacing: GSpacing.l) {
            ProgressView(value: Double(index), total: Double(questions.count))
                .tint(.gInteractive)
            Text("Otázka \(index + 1) ze \(questions.count)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
            Text(q.text).font(.gTitle).foregroundStyle(Color.gTextPrimary)
            ForEach(Array(q.answers.enumerated()), id: \.offset) { n, answer in
                Button {
                    score += n + 1
                    if index + 1 < questions.count { index += 1 } else { result = profile(for: score) }
                } label: {
                    HStack {
                        Text(answer).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.gBorder)
                    }
                    .gCard()
                }
                .buttonStyle(GPressStyle())
            }
        }
    }

    private func resultView(_ profile: RiskProfile) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            VStack(alignment: .leading, spacing: GSpacing.s) {
                Text("Váš investiční profil").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Text(profile.rawValue).font(.gTitle).foregroundStyle(Color.gTextPrimary)
                Text(profile.text).font(.gBody).foregroundStyle(Color.gTextSecondary)
            }
            .gCard()
            GPrimaryButton(title: "Uložit profil") {
                store.investice.saveRiskProfile(profile)
                dismiss()
            }
            GSecondaryButton(title: "Vyplnit znovu") {
                index = 0
                score = 0
                result = nil
            }
        }
    }

    private func profile(for score: Int) -> RiskProfile {
        switch score {
        case ...4: return .konzervativni
        case 5...7: return .vyvazeny
        default: return .dynamicky
        }
    }
}
