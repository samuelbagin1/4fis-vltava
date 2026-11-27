import SwiftUI

/// Šablony: saved payments. Tap fills the form, swipe to edit or delete.
struct PaymentTemplatesView: View {
    @Environment(PaymentFlow.self) private var flow
    @State private var templates = PaymentTemplateStore.shared
    @State private var editing: PaymentTemplate?
    @State private var query = ""

    private var filtered: [PaymentTemplate] {
        guard !query.isEmpty else { return templates.templates }
        return templates.templates.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.recipientName.localizedCaseInsensitiveContains(query)
                || $0.account.contains(query)
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(filtered) { t in
                    Button { use(t) } label: { row(t) }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { templates.delete(t.id) } label: {
                                Label("Smazat", systemImage: "trash")
                            }
                            Button { editing = t } label: {
                                Label("Upravit", systemImage: "pencil")
                            }
                            .tint(.gInteractive)
                        }
                        .contextMenu {
                            Button { use(t) } label: { Label("Zadat platbu", systemImage: "paperplane") }
                            Button { editing = t } label: { Label("Upravit", systemImage: "pencil") }
                            Button(role: .destructive) { templates.delete(t.id) } label: { Label("Smazat", systemImage: "trash") }
                        }
                }
                .onDelete { offsets in
                    let ids = offsets.map { filtered[$0].id }
                    ids.forEach(templates.delete)
                }
            } footer: {
                if !templates.templates.isEmpty {
                    Text("Šablonu upravíte nebo smažete přejetím prstem doleva.")
                        .font(.gSmall)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .payBackground()
        .overlay {
            if templates.templates.isEmpty {
                ContentUnavailableView {
                    Label("Zatím nemáte žádné šablony", systemImage: "list.bullet.rectangle")
                } description: {
                    Text("Šablonu vytvoříte tlačítkem + nebo při zadání platby.")
                } actions: {
                    Button("Vytvořit šablonu") { editing = newTemplate() }
                }
            } else if filtered.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, prompt: "Hledat v šablonách")
        .navigationTitle("Šablony")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { editing = newTemplate() } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Nová šablona")
            }
        }
        .sheet(item: $editing) { t in
            TemplateEditView(template: t, isNew: !templates.templates.contains { $0.id == t.id }) { saved in
                templates.update(saved)
            }
        }
    }

    private func row(_ t: PaymentTemplate) -> some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: t.icon, accent: .gInteractive)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text(t.recipientName.isEmpty ? t.account : "\(t.recipientName) · \(t.account)")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(1)
            }
            Spacer(minLength: GSpacing.s)
            if let a = t.amount {
                Text(Money.format(a)).font(.inter(15, .semibold)).foregroundStyle(Color.gTextPrimary)
            }
        }
        .padding(.vertical, GSpacing.xs)
        .contentShape(Rectangle())
    }

    private func newTemplate() -> PaymentTemplate {
        PaymentTemplate(name: "", account: "", recipientName: "")
    }

    private func use(_ t: PaymentTemplate) {
        flow.startPayment { $0.apply(t) }
    }
}

/// Create or edit a template.
struct TemplateEditView: View {
    @State var template: PaymentTemplate
    var isNew: Bool
    var onSave: (PaymentTemplate) -> Void

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var amountText = ""
    @State private var accountText = ""
    @FocusState private var amountFocused: Bool
    @State private var submitted = false

    private static let icons = ["doc.text", "house.fill", "heart.fill", "building.2.fill", "bolt.fill", "wifi",
                                "phone.fill", "car.fill", "graduationcap.fill", "gift.fill"]

    private var accountIssue: AccountIssue? {
        let s = accountText.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .empty }
        let n = IBAN.normalize(s)
        if n.first?.isLetter == true { return AccountValidation.ibanIssue(n) }
        guard let acc = CzechAccountNumber.parse(s) else { return .format }
        if store.knownRecipientAccounts.contains(acc.formatted) { return AccountValidation.bankCodeIssue(acc.bankCode) }
        return AccountValidation.issue(accountPart: acc.accountPart, bankCode: acc.bankCode)
    }
    private var nameIssue: String? { template.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Zadejte název šablony" : nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    PayCard {
                        PayField(label: "Název šablony", error: submitted ? nameIssue : nil) {
                            TextField("Např. Nájem", text: $template.name)
                        }
                        Text("Ikona").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        ScrollView(.horizontal) {
                            HStack(spacing: GSpacing.s) {
                                ForEach(Self.icons, id: \.self) { icon in
                                    Button { template.icon = icon } label: {
                                        GIconCircle(icon: icon, accent: template.icon == icon ? .gInteractive : .gTextSecondary, size: 40)
                                            .overlay(Circle().stroke(template.icon == icon ? Color.gInteractive : .clear, lineWidth: 2))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(2)
                        }
                        .scrollIndicators(.hidden)
                    }

                    PayCard(title: "Příjemce") {
                        PayField(label: "Číslo účtu nebo IBAN",
                                 error: (submitted || accountText.count > 8) ? accountIssue?.message : nil,
                                 hint: bankHint) {
                            TextField("19-2000145399/0800", text: $accountText)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                        }
                        PayField(label: "Název příjemce") {
                            TextField("Jméno nebo firma", text: $template.recipientName)
                        }
                    }

                    PayCard(title: "Částka") {
                        PayAmountField(text: $amountText, focus: $amountFocused)
                        Text("Nepovinné. Bez částky ji zadáte při platbě.")
                            .font(.gSmall).foregroundStyle(Color.gTextSecondary)
                            .frame(maxWidth: .infinity)
                    }

                    PayCard(title: "Platební údaje") {
                        HStack(alignment: .top, spacing: GSpacing.s) {
                            digitsField("Variabilní", $template.variableSymbol)
                            digitsField("Konstantní", $template.constantSymbol)
                            digitsField("Specifický", $template.specificSymbol)
                        }
                        PayField(label: "Zpráva pro příjemce", counter: "\(template.message.count)/\(PaymentLimits.message)") {
                            TextField("Zpráva", text: $template.message)
                                .onChange(of: template.message) { _, v in
                                    if v.count > PaymentLimits.message { template.message = String(v.prefix(PaymentLimits.message)) }
                                }
                        }
                    }
                }
                .padding(GSpacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .payBackground()
            .navigationTitle(isNew ? "Nová šablona" : "Upravit šablonu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Uložit") { save() }.fontWeight(.semibold)
                }
            }
            .onAppear {
                accountText = template.account
                amountText = template.amount.map(AmountInput.text) ?? ""
            }
        }
    }

    private var bankHint: String? {
        if let acc = CzechAccountNumber.parse(accountText) { return CzechBanks.name(for: acc.bankCode) }
        if let acc = IBAN.toCzechAccount(accountText) { return CzechBanks.name(for: acc.bankCode) }
        return nil
    }

    private func digitsField(_ label: String, _ text: Binding<String>) -> some View {
        PayField(label: label) {
            TextField("", text: text)
                .keyboardType(.numberPad)
                .onChange(of: text.wrappedValue) { _, v in
                    let d = String(v.filter(\.isPayDigit).prefix(PaymentLimits.symbol))
                    if d != v { text.wrappedValue = d }
                }
        }
    }

    private func save() {
        submitted = true
        guard accountIssue == nil, nameIssue == nil else {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            return
        }
        var d = PaymentDraft(fromAccountId: "")
        d.setRecipient(accountText)
        template.account = d.counterparty
        template.amount = AmountInput.parse(amountText)
        template.name = template.name.trimmingCharacters(in: .whitespaces)
        onSave(template)
        dismiss()
    }
}
