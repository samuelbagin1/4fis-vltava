import SwiftUI

/// "Funkce" tab: standing orders, direct debits, statements, settings, round-ups.
struct AccountFunctionsTab: View {
    var account: Account
    @Environment(BankStore.self) private var store
    private let features = AccountFeaturesStore.shared

    var body: some View {
        let orders = features.orders(for: account.id)
        let debits = features.debits(for: account.id)
        let roundUp = features.roundUp(for: account.id)

        VStack(alignment: .leading, spacing: GSpacing.l) {
            GSectionHeader(title: "Platby")
            AccountCardList {
                NavigationLink { StandingOrdersView(account: account) } label: {
                    GListRow(icon: "arrow.triangle.2.circlepath", title: "Trvalé příkazy",
                             subtitle: orders.isEmpty ? "Žádné trvalé příkazy" : "\(orders.filter(\.active).count) aktivní",
                             value: orders.isEmpty ? nil : "\(orders.count)")
                }
                .buttonStyle(.plain)
                Divider().overlay(Color.gDivider)
                NavigationLink { DirectDebitsView(account: account) } label: {
                    GListRow(icon: "arrow.down.doc", title: "Inkasa a SIPO",
                             subtitle: debits.isEmpty ? "Žádná povolení" : "\(debits.filter(\.enabled).count) povoleno")
                }
                .buttonStyle(.plain)
            }

            GSectionHeader(title: "Účet")
            AccountCardList {
                NavigationLink { StatementsView(account: account) } label: {
                    GListRow(icon: "doc.text", title: "Výpisy",
                             subtitle: features.statementFrequency[account.id] ?? "Měsíčně, elektronicky")
                }
                .buttonStyle(.plain)
                Divider().overlay(Color.gDivider)
                NavigationLink { AccountSettingsView(accountId: account.id) } label: {
                    GListRow(icon: "slider.horizontal.3", title: "Nastavení účtu", subtitle: "Název, barva, povolený debet")
                }
                .buttonStyle(.plain)
                if account.kind == .current {
                    Divider().overlay(Color.gDivider)
                    NavigationLink { RoundUpsView(account: account) } label: {
                        GListRow(icon: "dollarsign.arrow.circlepath", title: "Platím a spořím",
                                 subtitle: roundUp.enabled ? "Zapnuto, zaokrouhlení na \(Money.format(roundUp.step))" : "Vypnuto",
                                 tint: roundUp.enabled ? .gSuccess : .gInteractive)
                    }
                    .buttonStyle(.plain)
                }
            }

            if account.kind == .current {
                let total = features.roundUpTotal(for: account.id, in: store.transactions(for: account.id))
                if total > 0 {
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: "leaf.fill", accent: .gSuccess)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tento měsíc jste odložili").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            Text(Money.format(total)).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        }
                        Spacer()
                    }
                    .gCard()
                }
            }
        }
    }
}

// MARK: Standing orders

struct StandingOrdersView: View {
    var account: Account
    private let features = AccountFeaturesStore.shared
    @State private var editing: StandingOrder?

    var body: some View {
        let orders = features.orders(for: account.id)
        List {
            if orders.isEmpty {
                Section {
                    VStack(spacing: GSpacing.m) {
                        GIconCircle(icon: "arrow.triangle.2.circlepath", size: 56)
                        Text("Zatím nemáte žádný trvalý příkaz").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        Text("Pravidelné platby jako nájem nebo spoření nastavíte jednou a George je bude posílat za vás.")
                            .font(.gCaption).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, GSpacing.l)
                }
            } else {
                Section {
                    ForEach(orders) { order in
                        Button { editing = order } label: { row(order) }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button(role: .destructive) { withAnimation { features.delete(order.id) } } label: {
                                    Label("Smazat", systemImage: "trash")
                                }
                                Button {
                                    var o = order; o.active.toggle(); features.save(o)
                                } label: {
                                    Label(order.active ? "Pozastavit" : "Obnovit", systemImage: order.active ? "pause" : "play")
                                }
                                .tint(Color.gWarning)
                            }
                    }
                } footer: {
                    Text("Přejetím doleva příkaz pozastavíte nebo smažete.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.gBackground)
        .navigationTitle("Trvalé příkazy")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    editing = StandingOrder(accountId: account.id, name: "", counterparty: "", amount: 0, frequency: .monthly,
                                            nextDate: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date(),
                                            variableSymbol: "", message: "")
                } label: { Image(systemName: "plus") }
                .accessibilityLabel("Nový trvalý příkaz")
            }
        }
        .sheet(item: $editing) { order in
            StandingOrderForm(order: order, isNew: !features.standingOrders.contains { $0.id == order.id })
        }
    }

    private func row(_ order: StandingOrder) -> some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: "arrow.triangle.2.circlepath", accent: order.active ? .gInteractive : .gBorder)
            VStack(alignment: .leading, spacing: 2) {
                Text(order.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text("\(order.frequency.title) · další \(order.nextDate.gShort)")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                if !order.active { GStatusBadge(text: "Pozastaveno", kind: .warning) }
            }
            Spacer()
            Text(Money.format(-order.amount)).font(.inter(16, .semibold)).foregroundStyle(Color.gTextPrimary)
        }
        .padding(.vertical, GSpacing.xs)
        .contentShape(Rectangle())
    }
}

struct StandingOrderForm: View {
    @State var order: StandingOrder
    var isNew: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var amountText = ""
    @State private var confirmDelete = false
    private let features = AccountFeaturesStore.shared

    private var amount: Decimal? { FormAmount.parse(amountText) }
    private var accountValid: Bool { FormAccount.isValid(order.counterparty) }
    private var isValid: Bool {
        !order.name.trimmingCharacters(in: .whitespaces).isEmpty && accountValid && (amount ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Příjemce") {
                    TextField("Název příkazu", text: $order.name)
                    TextField("Číslo účtu nebo IBAN", text: $order.counterparty)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.characters)
                    if !order.counterparty.isEmpty && !accountValid {
                        Text("Zadejte číslo účtu ve tvaru 123456789/0800").font(.gCaption).foregroundStyle(Color.gError)
                    }
                }
                Section("Platba") {
                    HStack {
                        TextField("Částka", text: $amountText).keyboardType(.decimalPad)
                        Text("Kč").foregroundStyle(Color.gTextSecondary)
                    }
                    Picker("Frekvence", selection: $order.frequency) {
                        ForEach(StandingOrder.Frequency.allCases) { Text($0.title).tag($0) }
                    }
                    DatePicker("Další platba", selection: $order.nextDate, in: Date()..., displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "cs_CZ"))
                    Toggle("Aktivní", isOn: $order.active)
                }
                Section("Doplňující údaje") {
                    TextField("Variabilní symbol", text: $order.variableSymbol).keyboardType(.numberPad)
                    TextField("Zpráva pro příjemce", text: $order.message)
                }
                if !isNew {
                    Section {
                        Button("Smazat trvalý příkaz", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(isNew ? "Nový trvalý příkaz" : "Upravit příkaz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        order.amount = amount ?? 0
                        order.variableSymbol = order.variableSymbol.filter(\.isNumber)
                        features.save(order)
                        dismiss()
                    }
                    .disabled(!isValid)
                    .fontWeight(.semibold)
                }
            }
            .confirmationDialog("Opravdu smazat trvalý příkaz?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Smazat", role: .destructive) { features.delete(order.id); dismiss() }
            }
            .onAppear { if order.amount > 0 { amountText = Money.number(order.amount) } }
        }
    }
}

// MARK: Direct debits and SIPO

struct DirectDebitsView: View {
    var account: Account
    private let features = AccountFeaturesStore.shared
    @State private var adding: DirectDebitPermission?

    var body: some View {
        List {
            ForEach(DirectDebitPermission.Kind.allCases) { kind in
                let items = features.debits(for: account.id).filter { $0.kind == kind }
                Section {
                    if items.isEmpty {
                        Text(kind == .inkaso ? "Nemáte povolené žádné inkaso." : "Nemáte povolené SIPO.")
                            .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                    ForEach(items) { item in
                        DirectDebitRow(item: item)
                            .swipeActions {
                                Button(role: .destructive) { withAnimation { features.deleteDebit(item.id) } } label: {
                                    Label("Zrušit", systemImage: "trash")
                                }
                            }
                    }
                } header: {
                    Text(kind == .inkaso ? "Povolení inkasa" : "SIPO")
                } footer: {
                    if kind == .sipo {
                        Text("SIPO slouží k placení pravidelných plateb přes Českou poštu, například za energie nebo poplatky za rozhlas a televizi.")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.gBackground)
        .navigationTitle("Inkasa a SIPO")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Povolit inkaso") { adding = DirectDebitPermission(accountId: account.id, kind: .inkaso, name: "", counterparty: "", limit: nil) }
                    Button("Povolit SIPO") { adding = DirectDebitPermission(accountId: account.id, kind: .sipo, name: "SIPO Česká pošta", counterparty: "", limit: nil) }
                } label: { Image(systemName: "plus") }
                .accessibilityLabel("Nové povolení")
            }
        }
        .sheet(item: $adding) { DirectDebitForm(item: $0) }
    }
}

private struct DirectDebitRow: View {
    var item: DirectDebitPermission
    private let features = AccountFeaturesStore.shared

    var body: some View {
        Toggle(isOn: Binding(get: { item.enabled }, set: { var i = item; i.enabled = $0; features.save(i) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text(item.kind == .sipo ? "Spojovací číslo \(item.counterparty)" : item.counterparty)
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Text(item.limit.map { "Limit \(Money.format($0)) měsíčně" } ?? "Bez limitu")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
        }
        .tint(Color.gInteractive)
    }
}

private struct DirectDebitForm: View {
    @State var item: DirectDebitPermission
    @Environment(\.dismiss) private var dismiss
    @State private var limitText = ""
    @State private var useLimit = true
    private let features = AccountFeaturesStore.shared

    private var counterpartyValid: Bool {
        item.kind == .sipo ? item.counterparty.filter(\.isNumber).count == 10 : FormAccount.isValid(item.counterparty)
    }
    private var isValid: Bool {
        !item.name.trimmingCharacters(in: .whitespaces).isEmpty && counterpartyValid
            && (!useLimit || (FormAmount.parse(limitText) ?? 0) > 0)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(item.kind == .sipo ? "Název" : "Příjemce (např. dodavatel energií)", text: $item.name)
                    TextField(item.kind == .sipo ? "Spojovací číslo (10 číslic)" : "Číslo účtu příjemce", text: $item.counterparty)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                    if !item.counterparty.isEmpty && !counterpartyValid {
                        Text(item.kind == .sipo ? "Spojovací číslo má 10 číslic." : "Zadejte číslo účtu ve tvaru 123456789/0800")
                            .font(.gCaption).foregroundStyle(Color.gError)
                    }
                }
                Section("Limit") {
                    Toggle("Nastavit měsíční limit", isOn: $useLimit.animation())
                    if useLimit {
                        HStack {
                            TextField("Limit", text: $limitText).keyboardType(.decimalPad)
                            Text("Kč").foregroundStyle(Color.gTextSecondary)
                        }
                    }
                }
            }
            .navigationTitle(item.kind == .sipo ? "Povolit SIPO" : "Povolit inkaso")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Povolit") {
                        item.limit = useLimit ? FormAmount.parse(limitText) : nil
                        if item.kind == .sipo { item.counterparty = item.counterparty.filter(\.isNumber) }
                        features.save(item)
                        dismiss()
                    }
                    .disabled(!isValid).fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: Round-ups (Platím a spořím)

struct RoundUpsView: View {
    var account: Account
    @Environment(BankStore.self) private var store
    private let features = AccountFeaturesStore.shared

    var body: some View {
        let settings = features.roundUp(for: account.id)
        let binding = Binding<RoundUpSettings>(get: { features.roundUp(for: account.id) },
                                               set: { features.roundUps[account.id] = $0 })
        let targets = store.accounts.filter { $0.kind == .savings }
        let cardTx = store.transactions(for: account.id).filter { $0.kind == .card && $0.amount < 0 }.prefix(3)

        Form {
            Section {
                Toggle("Platím a spořím", isOn: binding.enabled.animation()).tint(Color.gSuccess)
            } footer: {
                Text("Každou platbu kartou zaokrouhlíme nahoru a rozdíl pošleme na váš spořicí účet.")
            }
            if settings.enabled {
                Section("Zaokrouhlit na") {
                    Picker("Zaokrouhlit na", selection: binding.step) {
                        ForEach([Decimal(10), 50, 100], id: \.self) { Text(Money.format($0)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                }
                Section("Spořit na") {
                    Picker("Účet", selection: binding.targetAccountId) {
                        ForEach(targets) { Text($0.name).tag(Optional($0.id)) }
                    }
                }
                Section("Ukázka") {
                    ForEach(Array(cardTx)) { t in
                        HStack {
                            Text(t.title)
                            Spacer()
                            Text(Money.format(t.amount)).foregroundStyle(Color.gTextSecondary)
                            Image(systemName: "arrow.right").font(.caption).foregroundStyle(Color.gBorder)
                            Text("+" + Money.format(AccountFeaturesStore.roundUp(-t.amount, step: settings.step)))
                                .foregroundStyle(Color.gSuccess)
                        }
                        .font(.gCaption)
                    }
                }
                Section {
                    HStack {
                        Text("Tento měsíc odloženo")
                        Spacer()
                        Text(Money.format(features.roundUpTotal(for: account.id, in: store.transactions(for: account.id))))
                            .font(.gBodyMedium)
                    }
                }
            }
        }
        .font(.gBody)
        .scrollContentBackground(.hidden)
        .background(Color.gBackground)
        .navigationTitle("Platím a spořím")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if settings.targetAccountId == nil, let first = targets.first {
                features.roundUps[account.id] = RoundUpSettings(enabled: settings.enabled, step: settings.step, targetAccountId: first.id)
            }
        }
    }
}
