import SwiftUI

/// Zadat platbu: the domestic payment form.
struct PaymentFormView: View {
    @Environment(PaymentFlow.self) private var flow
    @Environment(BankStore.self) private var store

    enum Field: Hashable { case account, bankCode, iban, name, vs, ks, ss, message, note, templateName }

    @FocusState private var focus: Field?
    @FocusState private var amountFocused: Bool
    @State private var submitted = false
    @State private var showContacts = false
    @State private var showInstantInfo = false
    @State private var shake = 0

    private var draft: PaymentDraft { flow.draft }
    private var fromAccount: Account? { store.account(draft.fromAccountId) }
    private var isKnownRecipient: Bool { store.knownRecipientAccounts.contains(draft.counterparty) }

    // MARK: Validation

    private var accountIssue: AccountIssue? {
        guard draft.mode == .account else { return nil }
        if isKnownRecipient && AccountValidation.bankCodeIssue(draft.bankCode) == nil { return nil }
        return AccountValidation.accountPartIssue(draft.accountPart)
    }
    private var bankIssue: AccountIssue? {
        guard draft.mode == .account else { return nil }
        if draft.bankCode.isEmpty { return .bankCodeFormat }
        return AccountValidation.bankCodeIssue(draft.bankCode)
    }
    private var ibanIssue: AccountIssue? {
        guard draft.mode == .iban else { return nil }
        return AccountValidation.ibanIssue(draft.iban)
    }
    private var bankErrorVisible: Bool { bankIssue != nil && (submitted || draft.bankCode.count == 4) }
    private var recipientValid: Bool { accountIssue == nil && bankIssue == nil && ibanIssue == nil }

    private var amountIssue: String? {
        guard let amount = draft.amount else { return "Zadejte částku" }
        if let acc = fromAccount, amount > acc.balance {
            return "Na účtu nemáte dostatek peněz. Disponibilní zůstatek je \(Money.format(acc.balance))."
        }
        return nil
    }
    private var isValid: Bool { recipientValid && amountIssue == nil }

    /// Errors show once the user leaves the field, or after tapping Pokračovat.
    private func visible(_ issue: AccountIssue?, field: Field, text: String) -> String? {
        guard let issue else { return nil }
        if submitted { return issue.message }
        if text.isEmpty || focus == field { return nil }
        return issue.message
    }

    // MARK: Body

    var body: some View {
        @Bindable var flow = flow
        ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.l) {
                if let note = draft.sourceNote {
                    Label(note, systemImage: "info.circle.fill")
                        .font(.gCaption).foregroundStyle(Color.gInteractive)
                        .padding(GSpacing.m)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.gInteractiveWeak, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                }

                PayCard {
                    PayAccountPicker(label: "Z účtu", accounts: store.payableAccounts, selection: $flow.draft.fromAccountId)
                }

                recipientCard

                PayCard(title: "Částka") {
                    PayAmountField(text: $flow.draft.amountText,
                                   error: submitted || (!draft.amountText.isEmpty && draft.amount != nil) ? amountIssue : nil,
                                   focus: $amountFocused)
                    if let acc = fromAccount {
                        Text("Disponibilní zůstatek \(Money.format(acc.balance, currency: acc.currency))")
                            .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }

                PayCard(title: "Platební údaje") {
                    HStack(alignment: .top, spacing: GSpacing.s) {
                        symbolField("Variabilní", text: $flow.draft.variableSymbol, field: .vs)
                        symbolField("Konstantní", text: $flow.draft.constantSymbol, field: .ks)
                        symbolField("Specifický", text: $flow.draft.specificSymbol, field: .ss)
                    }
                    PayField(label: "Zpráva pro příjemce", counter: "\(draft.message.count)/\(PaymentLimits.message)") {
                        TextField("Např. Za oběd", text: $flow.draft.message, axis: .vertical)
                            .lineLimit(1...4)
                            .padding(.vertical, GSpacing.m)
                            .focused($focus, equals: .message)
                            .onChange(of: draft.message) { _, v in
                                if v.count > PaymentLimits.message { flow.draft.message = String(v.prefix(PaymentLimits.message)) }
                            }
                    }
                    PayField(label: "Zpráva pro mě", hint: "Uvidíte ji jen vy v historii plateb.",
                             counter: "\(draft.note.count)/\(PaymentLimits.note)") {
                        TextField("Poznámka", text: $flow.draft.note)
                            .focused($focus, equals: .note)
                            .onChange(of: draft.note) { _, v in
                                if v.count > PaymentLimits.note { flow.draft.note = String(v.prefix(PaymentLimits.note)) }
                            }
                    }
                }

                PayCard(title: "Kdy") {
                    DatePicker("Datum splatnosti", selection: $flow.draft.dueDate,
                               in: Calendar.current.startOfDay(for: Date())...,
                               displayedComponents: .date)
                        .font(.gBody).foregroundStyle(Color.gTextPrimary)
                        .environment(\.locale, Locale(identifier: "cs_CZ"))
                        .onChange(of: draft.dueDate) { _, _ in
                            if !flow.draft.isToday { flow.draft.instant = false }
                        }
                    Divider().overlay(Color.gDivider)
                    HStack {
                        Toggle(isOn: $flow.draft.instant) {
                            HStack(spacing: 6) {
                                Image(systemName: "bolt.fill").foregroundStyle(Color.gWarning)
                                Text("Okamžitá platba").font(.gBody).foregroundStyle(Color.gTextPrimary)
                            }
                        }
                        .disabled(!draft.isToday)
                        Button { showInstantInfo = true } label: {
                            Image(systemName: "info.circle").foregroundStyle(Color.gInteractive)
                        }
                        .accessibilityLabel("Co je okamžitá platba")
                    }
                    if !draft.isToday {
                        Text("Okamžitou platbu lze poslat jen s dnešním datem splatnosti.")
                            .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                    }
                }

                PayCard {
                    Toggle(isOn: $flow.draft.saveAsTemplate.animation()) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Uložit jako šablonu").font(.gBody).foregroundStyle(Color.gTextPrimary)
                            Text("Příště platbu zadáte jedním klepnutím.").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                        }
                    }
                    if draft.saveAsTemplate {
                        PayField(label: "Název šablony") {
                            TextField(draft.recipientName.isEmpty ? "Např. Nájem" : draft.recipientName,
                                      text: $flow.draft.templateName)
                                .focused($focus, equals: .templateName)
                        }
                    }
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.top, GSpacing.m)
            .padding(.bottom, GSpacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .payBackground()
        .navigationTitle("Zadat platbu")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            GPrimaryButton(title: "Pokračovat") { submit() }
                .modifier(PayShake(animatableData: CGFloat(shake)))
                .padding(.horizontal, GSpacing.l)
                .padding(.top, GSpacing.s)
                .padding(.bottom, GSpacing.s)
                .background(Color.gBackground.opacity(0.95).ignoresSafeArea())
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Hotovo") { focus = nil; amountFocused = false }
            }
        }
        .sheet(isPresented: $showContacts) {
            PaymentContactPicker { contact in
                flow.draft.setRecipient(contact.account)
                flow.draft.recipientName = contact.name
            }
        }
        .alert("Okamžitá platba", isPresented: $showInstantInfo) {
            Button("Rozumím", role: .cancel) {}
        } message: {
            Text("Peníze dorazí příjemci během několika sekund, i o víkendu a ve svátek. Platí, pokud banka příjemce okamžité platby přijímá. Okamžitou platbu nelze odvolat.")
        }
    }

    // MARK: Recipient

    private var recipientCard: some View {
        @Bindable var flow = flow
        return PayCard {
            HStack {
                Text("Příjemce").font(.gSection).foregroundStyle(Color.gTextPrimary)
                Spacer()
                Button { showContacts = true } label: {
                    Label("Kontakty", systemImage: "person.crop.circle")
                        .font(.gCaptionMedium)
                }
                .foregroundStyle(Color.gInteractive)
            }

            Picker("Typ účtu", selection: $flow.draft.mode) {
                ForEach(RecipientMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)

            if draft.mode == .account {
                HStack(alignment: .top, spacing: GSpacing.s) {
                    PayField(label: "Předčíslí-číslo účtu",
                             error: visible(accountIssue, field: .account, text: draft.accountPart)) {
                        HStack {
                            TextField("19-2000145399", text: $flow.draft.accountPart)
                                .keyboardType(.numbersAndPunctuation)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .focused($focus, equals: .account)
                                .onChange(of: draft.accountPart) { _, v in handleAccountInput(v) }
                            if accountIssue == nil && !draft.accountPart.isEmpty {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.gSuccess)
                            }
                        }
                    }
                    PayField(label: "Kód banky", error: bankErrorVisible ? "" : nil) {
                        HStack(spacing: 4) {
                            TextField("0800", text: $flow.draft.bankCode)
                                .keyboardType(.numberPad)
                                .focused($focus, equals: .bankCode)
                                .onChange(of: draft.bankCode) { _, v in
                                    let d = String(v.filter(\.isPayDigit).prefix(4))
                                    if d != v { flow.draft.bankCode = d }
                                    if d.count == 4 && focus == .bankCode { focus = .name }
                                }
                            Menu {
                                ForEach(CzechBanks.all) { bank in
                                    Button("\(bank.code) \(bank.name)") { flow.draft.bankCode = bank.code }
                                }
                            } label: {
                                Image(systemName: "chevron.down.circle.fill").foregroundStyle(Color.gInteractive)
                            }
                            .accessibilityLabel("Vybrat banku")
                        }
                    }
                    .frame(width: 118)
                }
                bankLine
            } else {
                PayField(label: "IBAN", error: visible(ibanIssue, field: .iban, text: draft.iban), hint: draft.bankName) {
                    HStack {
                        TextField("CZ65 0800 0000 1920 0014 5399", text: $flow.draft.iban)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .focused($focus, equals: .iban)
                            .onChange(of: draft.iban) { _, v in
                                let n = IBAN.normalize(v)
                                let f = IBAN.formatted(String(n.prefix(34)))
                                if f != v { flow.draft.iban = f }
                            }
                        if ibanIssue == nil && !draft.iban.isEmpty {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.gSuccess)
                        }
                    }
                }
            }

            PayField(label: "Název příjemce", hint: "Nepovinné, pomůže vám platbu v historii najít.") {
                TextField("Jméno nebo firma", text: $flow.draft.recipientName)
                    .textContentType(.name)
                    .focused($focus, equals: .name)
                    .onChange(of: draft.recipientName) { _, v in
                        if v.count > PaymentLimits.recipientName { flow.draft.recipientName = String(v.prefix(PaymentLimits.recipientName)) }
                    }
            }
        }
    }

    @ViewBuilder private var bankLine: some View {
        if bankErrorVisible, let issue = bankIssue {
            Label(issue.message, systemImage: "exclamationmark.circle.fill")
                .font(.gSmall).foregroundStyle(Color.gError)
        } else if let name = CzechBanks.name(for: draft.bankCode) {
            Label(name, systemImage: "building.columns.fill")
                .font(.gSmall).foregroundStyle(Color.gTextSecondary)
        }
    }

    private func symbolField(_ label: String, text: Binding<String>, field: Field) -> some View {
        PayField(label: label) {
            TextField("", text: text)
                .keyboardType(.numberPad)
                .focused($focus, equals: field)
                .onChange(of: text.wrappedValue) { _, v in
                    let d = String(v.filter(\.isPayDigit).prefix(PaymentLimits.symbol))
                    if d != v { text.wrappedValue = d }
                }
        }
    }

    /// Lets the user paste "19-2000145399/0800" or an IBAN straight into the number field.
    private func handleAccountInput(_ v: String) {
        if v.contains("/") || IBAN.normalize(v).first?.isLetter == true {
            if CzechAccountNumber.parse(v) != nil || IBAN.isValid(v) {
                flow.draft.setRecipient(v)
                return
            }
        }
        let allowed = v.filter { $0.isPayDigit || $0 == "-" }
        if allowed != v { flow.draft.accountPart = allowed }
    }

    private func submit() {
        focus = nil
        amountFocused = false
        submitted = true
        if isValid {
            flow.path.append(.summary)
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            withAnimation(.default) { shake += 1 }
        }
    }
}

/// Horizontal shake for invalid submit.
struct PayShake: GeometryEffect {
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(animatableData * .pi * 4), y: 0))
    }
}

/// Address book picker (store.contacts) with search.
struct PaymentContactPicker: View {
    var onPick: (Contact) -> Void
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var filtered: [Contact] {
        guard !query.isEmpty else { return store.contacts }
        return store.contacts.filter { $0.name.localizedCaseInsensitiveContains(query) || $0.account.contains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered) { c in
                    Button {
                        onPick(c)
                        dismiss()
                    } label: {
                        HStack(spacing: GSpacing.m) {
                            PayInitialsAvatar(name: c.name, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                                Text(c.account).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                            Spacer()
                            if let acc = CzechAccountNumber.parse(c.account), let bank = CzechBanks.name(for: acc.bankCode) {
                                Text(bank).font(.gSmall).foregroundStyle(Color.gTextSecondary)
                            }
                        }
                    }
                }
            }
            .overlay {
                if filtered.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, prompt: "Hledat kontakt")
            .navigationTitle("Kontakty")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Zavřít") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
