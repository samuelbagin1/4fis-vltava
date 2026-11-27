import SwiftUI

// MARK: List

struct FitEnvelopesView: View {
    @Environment(BankStore.self) private var store
    private let envelopes = FitEnvelopeStore.shared
    @State private var showEditor = false

    var body: some View {
        let savings = store.fitSavingsAccount?.balance ?? 0
        let unassigned = max(savings - envelopes.totalSaved, 0)
        FitBlueScreen(title: "Spořicí obálky", subtitle: "Spoření s cílem na Spořicím účtu") {
            VStack(alignment: .leading, spacing: GSpacing.xs) {
                Text("V obálkách celkem").font(.gCaption).foregroundStyle(.white.opacity(0.85))
                GAmountText(value: envelopes.totalSaved, size: 30, color: .white)
                Text("Nepřiřazeno na spořicím účtu: \(FitFormat.kc(unassigned))")
                    .font(.gCaption).foregroundStyle(.white.opacity(0.85))
            }
            .padding(.top, GSpacing.s)
        } content: {
            if envelopes.envelopes.isEmpty {
                VStack(spacing: GSpacing.m) {
                    Image(systemName: "envelope.open").font(.system(size: 34)).foregroundStyle(Color.gInteractive)
                    Text("Zatím nemáte žádnou obálku").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text("Založte si obálku na dovolenou, rezervu nebo novou věc a sledujte, jak se blížíte k cíli.")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .gCard(padding: GSpacing.xl)
            }
            ForEach(envelopes.envelopes) { e in
                NavigationLink(value: FitRoute.envelope(e.id)) {
                    FitEnvelopeCard(envelope: e)
                }
                .buttonStyle(GPressStyle())
            }
            GPrimaryButton(title: "Nová obálka", icon: "plus") { showEditor = true }
            VStack(alignment: .leading, spacing: GSpacing.s) {
                Label("Jak obálky fungují", systemImage: "info.circle")
                    .font(.gSection).foregroundStyle(Color.gTextPrimary)
                Text("Peníze v obálkách zůstávají na vašem Spořicím účtu a úročí se. Obálky vám jen pomáhají rozdělit úspory podle cílů. Vkládáte z účtu \(store.mainAccount.name) a vybrat si je můžete kdykoliv zpět.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            .gCard()
        }
        .sheet(isPresented: $showEditor) { FitEnvelopeEditor(existing: nil) }
    }
}

struct FitEnvelopeCard: View {
    var envelope: FitEnvelope
    var compact = false

    var body: some View {
        let accent = Color.gAccent(envelope.accent)
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(spacing: GSpacing.m) {
                GIconCircle(icon: envelope.icon, accent: accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(envelope.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text(envelope.isDone ? "Cíl splněn" : "Do \(envelope.targetDate.gShort)")
                        .font(.gCaption).foregroundStyle(envelope.isDone ? Color.gSuccess : Color.gTextSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(FitFormat.kc(envelope.saved)).font(.inter(16, .semibold)).foregroundStyle(Color.gTextPrimary)
                    Text("z \(FitFormat.kc(envelope.goal))").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                if !compact {
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
                }
            }
            FitProgressBar(progress: envelope.progress, color: accent)
        }
        .gCard(padding: compact ? GSpacing.m : GSpacing.l)
    }
}

// MARK: Detail

struct FitEnvelopeDetailView: View {
    var envelopeId: String
    private let envelopes = FitEnvelopeStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var move: FitMoveMode?
    @State private var showEditor = false
    @State private var confirmDelete = false

    var body: some View {
        if let e = envelopes.envelope(envelopeId) {
            content(e)
        } else {
            FitBlueScreen(title: "Obálka") {
                Text("Obálka byla smazána.").font(.gBody).foregroundStyle(Color.gTextSecondary)
            }
        }
    }

    private func content(_ e: FitEnvelope) -> some View {
        let accent = Color.gAccent(e.accent)
        return FitBlueScreen(title: e.name, subtitle: e.isDone ? "Cíl splněn" : "Cíl do \(e.targetDate.gShort)", color: accent) {
            HStack(spacing: GSpacing.l) {
                ZStack {
                    FitProgressRing(progress: e.progress, color: .white, track: .white.opacity(0.25), lineWidth: 8)
                    Image(systemName: e.icon).font(.system(size: 24, weight: .semibold)).foregroundStyle(.white)
                }
                .frame(width: 76, height: 76)
                VStack(alignment: .leading, spacing: 2) {
                    GAmountText(value: e.saved, size: 28, color: .white)
                    Text("z \(FitFormat.kc(e.goal)) · \(Int((e.progress * 100).rounded())) %")
                        .font(.gCaption).foregroundStyle(.white.opacity(0.85))
                }
            }
            .padding(.top, GSpacing.s)
        } content: {
            HStack {
                Spacer()
                GRoundAction(title: "Vložit", icon: "plus") { move = .deposit }
                Spacer()
                GRoundAction(title: "Vybrat", icon: "minus") { move = .withdraw }
                Spacer()
                GRoundAction(title: "Upravit", icon: "pencil") { showEditor = true }
                Spacer()
            }
            .padding(.vertical, GSpacing.s)

            VStack(spacing: 0) {
                GInfoRow(label: "Cílová částka", value: FitFormat.kc(e.goal))
                GInfoRow(label: "Naspořeno", value: FitFormat.kc(e.saved))
                GInfoRow(label: "Zbývá naspořit", value: FitFormat.kc(e.remaining))
                GInfoRow(label: "Termín", value: e.targetDate.gShort)
                if !e.isDone {
                    GInfoRow(label: "Měsíčně odkládejte", value: FitFormat.kc(e.monthlyNeeded))
                }
            }
            .gCard()

            GSectionHeader(title: "Pohyby v obálce")
            VStack(spacing: 0) {
                if e.history.isEmpty {
                    Text("Zatím žádné pohyby.").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, GSpacing.s)
                }
                ForEach(Array(e.history.enumerated()), id: \.element.id) { index, m in
                    if index > 0 { FitDivider(inset: 52) }
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: m.amount > 0 ? "arrow.down.left" : "arrow.up.right",
                                    accent: m.amount > 0 ? .gSuccess : .gInteractive)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.amount > 0 ? "Vklad do obálky" : "Výběr z obálky")
                                .font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                            Text(m.date.gDayTitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        }
                        Spacer()
                        Text(Money.format(m.amount, signed: true))
                            .font(.inter(16, .semibold))
                            .foregroundStyle(m.amount > 0 ? Color.gSuccess : Color.gTextPrimary)
                    }
                    .padding(.vertical, GSpacing.s)
                }
            }
            .gCard()

            Button(role: .destructive) { confirmDelete = true } label: {
                Text("Smazat obálku").font(.gButton).foregroundStyle(Color.gError)
                    .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
            }
        }
        .sheet(item: $move) { mode in FitEnvelopeMoveSheet(envelopeId: e.id, mode: mode) }
        .sheet(isPresented: $showEditor) { FitEnvelopeEditor(existing: e) }
        .confirmationDialog("Smazat obálku \(e.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Smazat", role: .destructive) {
                envelopes.delete(e.id)
                dismiss()
            }
            Button("Zrušit", role: .cancel) {}
        } message: {
            Text("Naspořené peníze zůstanou na Spořicím účtu jako nepřiřazené.")
        }
    }
}

// MARK: Move money

enum FitMoveMode: String, Identifiable {
    case deposit, withdraw
    var id: String { rawValue }
}

struct FitEnvelopeMoveSheet: View {
    var envelopeId: String
    var mode: FitMoveMode
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    private let envelopes = FitEnvelopeStore.shared
    @State private var amountText = ""
    @State private var error: String?
    @State private var done: Decimal?

    var body: some View {
        NavigationStack {
            Group {
                if let done { success(done) } else { form }
            }
            .background(Color.gBackground.ignoresSafeArea())
            .navigationTitle(mode == .deposit ? "Vložit do obálky" : "Vybrat z obálky")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(done == nil ? "Zrušit" : "Zavřít") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }

    private var form: some View {
        let e = envelopes.envelope(envelopeId)
        let main = store.mainAccount
        let savings = store.fitSavingsAccount
        return ScrollView {
            VStack(alignment: .leading, spacing: GSpacing.l) {
                VStack(spacing: 0) {
                    GInfoRow(label: "Z účtu", value: mode == .deposit ? main.name : "\(savings?.name ?? "Spořicí účet") · obálka \(e?.name ?? "")")
                    GInfoRow(label: "Na účet", value: mode == .deposit ? "\(savings?.name ?? "Spořicí účet") · obálka \(e?.name ?? "")" : main.name)
                    GInfoRow(label: "K dispozici", value: FitFormat.kc(mode == .deposit ? main.balance : (e?.saved ?? 0)))
                }
                .gCard()
                FitAmountField(title: "Částka", text: $amountText, error: error, quickAmounts: [500, 1_000, 2_000])
                    .gCard()
                    .onChange(of: amountText) { _, _ in error = nil }
                GPrimaryButton(title: mode == .deposit ? "Vložit" : "Vybrat",
                               disabled: FitAmountField.parse(amountText) == nil) { submit() }
            }
            .padding(GSpacing.l)
        }
    }

    private func success(_ amount: Decimal) -> some View {
        VStack(spacing: GSpacing.l) {
            Spacer()
            FitStatusIcon(status: .ok, size: 72)
            Text(mode == .deposit ? "Vloženo do obálky" : "Vybráno z obálky")
                .font(.gTitle).foregroundStyle(Color.gTextPrimary)
            Text(FitFormat.kc(amount)).font(.gBalance).foregroundStyle(Color.gTextPrimary)
            Text(mode == .deposit ? "Peníze jsme převedli na Spořicí účet." : "Peníze jsme převedli na \(store.mainAccount.name).")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            Spacer()
            GPrimaryButton(title: "Hotovo") { dismiss() }
        }
        .padding(GSpacing.l)
    }

    private func submit() {
        guard let amount = FitAmountField.parse(amountText), amount > 0 else { error = "Zadejte částku větší než 0 Kč."; return }
        let result = mode == .deposit
            ? envelopes.deposit(amount, into: envelopeId, store: store)
            : envelopes.withdraw(amount, from: envelopeId, store: store)
        if let result { error = result } else {
            withAnimation { done = amount }
        }
    }
}

// MARK: Create / edit

struct FitEnvelopeEditor: View {
    var existing: FitEnvelope?
    @Environment(\.dismiss) private var dismiss
    private let envelopes = FitEnvelopeStore.shared
    @State private var name = ""
    @State private var icon = FitEnvelopeStore.icons[0]
    @State private var accent = FitEnvelopeStore.accents[0]
    @State private var goalText = ""
    @State private var date = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
    @State private var showErrors = false

    private var goal: Decimal? { FitAmountField.parse(goalText) }
    private var nameError: String? { name.trimmingCharacters(in: .whitespaces).isEmpty ? "Zadejte název obálky." : nil }
    private var goalError: String? { (goal ?? 0) <= 0 ? "Zadejte cílovou částku." : nil }
    private var tomorrow: Date { Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) ?? Date() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Název obálky").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        TextField("Např. Dovolená u moře", text: $name)
                            .font(.gBody).foregroundStyle(Color.gTextPrimary)
                            .textInputAutocapitalization(.sentences)
                        Rectangle().fill(showErrors && nameError != nil ? Color.gError : Color.gDivider).frame(height: 1)
                        if showErrors, let nameError { Text(nameError).font(.gSmall).foregroundStyle(Color.gError) }
                    }
                    .gCard()

                    VStack(alignment: .leading, spacing: GSpacing.m) {
                        Text("Ikona").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: GSpacing.s), count: 6), spacing: GSpacing.s) {
                            ForEach(FitEnvelopeStore.icons, id: \.self) { symbol in
                                Button { icon = symbol } label: {
                                    Image(systemName: symbol)
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(icon == symbol ? .white : Color.gAccent(accent))
                                        .frame(width: 44, height: 44)
                                        .background(icon == symbol ? Color.gAccent(accent) : Color.gAccent(accent).opacity(0.12), in: Circle())
                                }
                                .buttonStyle(GPressStyle())
                                .accessibilityLabel(symbol)
                            }
                        }
                        Text("Barva").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        HStack(spacing: GSpacing.s) {
                            ForEach(FitEnvelopeStore.accents, id: \.self) { a in
                                Button { accent = a } label: {
                                    Circle().fill(Color.gAccent(a)).frame(width: 30, height: 30)
                                        .overlay(Circle().stroke(Color.gTextPrimary, lineWidth: accent == a ? 2.5 : 0).padding(-4))
                                }
                                .buttonStyle(GPressStyle())
                            }
                        }
                        .padding(.leading, 4)
                    }
                    .gCard()

                    FitAmountField(title: "Cílová částka", text: $goalText, error: showErrors ? goalError : nil)
                        .gCard()

                    DatePicker("Termín", selection: $date, in: tomorrow..., displayedComponents: .date)
                        .font(.gBody).foregroundStyle(Color.gTextPrimary)
                        .environment(\.locale, Locale(identifier: "cs_CZ"))
                        .gCard()

                    GPrimaryButton(title: existing == nil ? "Založit obálku" : "Uložit změny") { save() }
                }
                .padding(GSpacing.l)
            }
            .background(Color.gBackground.ignoresSafeArea())
            .navigationTitle(existing == nil ? "Nová obálka" : "Upravit obálku")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
            }
            .onAppear {
                guard let e = existing else { return }
                name = e.name
                icon = e.icon
                accent = e.accent
                goalText = "\(e.goal)"
                date = e.targetDate
            }
        }
    }

    private func save() {
        showErrors = true
        guard nameError == nil, goalError == nil, let goal else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if var e = existing {
            e.name = trimmed
            e.icon = icon
            e.accent = accent
            e.goal = goal
            e.targetDate = date
            envelopes.update(e)
        } else {
            _ = envelopes.create(name: trimmed, icon: icon, accent: accent, goal: goal, targetDate: date)
        }
        dismiss()
    }
}
