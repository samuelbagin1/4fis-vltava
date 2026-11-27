import SwiftUI

/// "Výpisy": monthly statements rendered to PDF on tap, plus statement settings.
struct StatementsView: View {
    var account: Account
    @Environment(BankStore.self) private var store
    private let features = AccountFeaturesStore.shared

    struct PreviewItem: Identifiable { let id = UUID(); let url: URL; let title: String }
    @State private var preview: PreviewItem?
    @State private var failed = false

    private var months: [Date] {
        let cal = Calendar.current
        let now = Date()
        let current = cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now
        let opened = cal.date(from: cal.dateComponents([.year, .month], from: account.openedDate)) ?? current
        return (0..<12).compactMap { cal.date(byAdding: .month, value: -$0, to: current) }.filter { $0 >= opened }
    }

    var body: some View {
        let frequency = Binding<String>(get: { features.statementFrequency[account.id] ?? "Měsíčně, elektronicky" },
                                        set: { features.statementFrequency[account.id] = $0 })
        let paper = Binding<Bool>(get: { features.paperStatements[account.id] ?? false },
                                  set: { features.paperStatements[account.id] = $0 })
        List {
            Section {
                ForEach(Array(months.enumerated()), id: \.element) { index, month in
                    Button { open(month, number: months.count - index) } label: {
                        HStack(spacing: GSpacing.m) {
                            GIconCircle(icon: "doc.richtext", accent: account.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(title(month)).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                                Text(index == 0 ? "Průběžný výpis k \(Date().gShort)" : "Výpis č. \(months.count - index), PDF")
                                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                            Spacer()
                            Image(systemName: "arrow.down.circle").foregroundStyle(Color.gInteractive)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Výpisy z účtu")
            }
            Section {
                Picker("Frekvence", selection: frequency) {
                    ForEach(["Měsíčně, elektronicky", "Týdně, elektronicky", "Denně, elektronicky"], id: \.self) { Text($0).tag($0) }
                }
                Toggle("Zasílat také poštou", isOn: paper).tint(Color.gInteractive)
            } header: {
                Text("Nastavení výpisů")
            } footer: {
                if paper.wrappedValue { Text("Papírový výpis posíláme na adresu trvalého bydliště. Může být zpoplatněn podle ceníku.") }
            }
        }
        .font(.gBody)
        .scrollContentBackground(.hidden)
        .background(Color.gBackground)
        .navigationTitle("Výpisy")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $preview) { PDFPreviewSheet(url: $0.url, title: $0.title) }
        .alert("Výpis se nepodařilo vytvořit", isPresented: $failed) { Button("OK", role: .cancel) {} }
    }

    private func title(_ month: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.dateFormat = "LLLL yyyy"
        let s = f.string(from: month)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    private func open(_ month: Date, number: Int) {
        if let url = StatementPDF.render(account: account, month: month, number: number,
                                         transactions: store.transactions(for: account.id),
                                         blocked: store.blockedAmount(for: account.id)) {
            preview = PreviewItem(url: url, title: title(month))
        } else {
            failed = true
        }
    }
}

enum StatementPDF {
    static func render(account: Account, month: Date, number: Int, transactions: [Transaction], blocked: Decimal) -> URL? {
        let cal = Calendar.current
        guard let monthEnd = cal.date(byAdding: .month, value: 1, to: month) else { return nil }
        let booked = transactions.filter { !$0.pending }
        let inMonth = booked.filter { $0.date >= month && $0.date < monthEnd }.sorted { $0.date < $1.date }
        let after = booked.filter { $0.date >= monthEnd }.reduce(Decimal(0)) { $0 + $1.amount }
        let bookedNow = account.balance + blocked
        let closing = bookedNow - after
        let income = inMonth.filter { $0.amount > 0 }.reduce(Decimal(0)) { $0 + $1.amount }
        let spend = inMonth.filter { $0.amount < 0 }.reduce(Decimal(0)) { $0 + $1.amount }
        let opening = closing - income - spend
        let lastDay = min(cal.date(byAdding: .day, value: -1, to: monthEnd) ?? monthEnd, Date())

        let f = DateFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.dateFormat = "yyyy-MM"
        let fileName = "Vypis-\(account.number.filter { $0.isNumber })-\(f.string(from: month))"

        return PDFComposer.write(fileName: fileName,
                                 footer: "Ukázkový dokument z aplikace George. Smyšlená data, bez právní platnosti.") { pdf in
            pdf.text("Výpis z účtu", size: 22, weight: .bold)
            pdf.space(4)
            pdf.text("Výpis č. \(number) za období \(month.gShort) až \(lastDay.gShort)", size: 11, color: PDFComposer.grey)
            pdf.space(18)

            pdf.row("Majitel účtu", account.owner)
            pdf.row("Produkt", account.product)
            pdf.row("Číslo účtu", account.number)
            if account.hasIBAN { pdf.row("IBAN", account.iban) }
            pdf.row("BIC", account.bic)
            pdf.row("Měna", account.currency)
            pdf.divider()
            pdf.row("Počáteční zůstatek", Money.format(opening, currency: account.currency))
            pdf.row("Připsáno celkem", Money.format(income, currency: account.currency, signed: true), valueColor: PDFComposer.green)
            pdf.row("Odepsáno celkem", Money.format(spend, currency: account.currency))
            pdf.row("Konečný zůstatek", Money.format(closing, currency: account.currency), valueWeight: .bold)
            pdf.space(18)

            pdf.text("Pohyby na účtu", size: 14, weight: .semibold)
            pdf.space(8)
            header(pdf)
            if inMonth.isEmpty {
                pdf.space(6)
                pdf.text("V tomto období nejsou žádné pohyby.", size: 10, color: PDFComposer.grey)
            }
            for t in inMonth {
                pdf.ensureSpace(34)
                if pdf.y < pdf.margin + 4 { header(pdf) }
                let rowY = pdf.y
                let w = pdf.width
                pdf.text(t.date.gShort, size: 9, color: PDFComposer.grey, width: w * 0.16, advance: false)
                pdf.text(t.title, size: 9, weight: .medium, x: pdf.margin + w * 0.16, width: w * 0.44, advance: false)
                pdf.text(t.kind.title, size: 9, color: PDFComposer.grey, x: pdf.margin + w * 0.60, width: w * 0.18, advance: false)
                pdf.text(Money.format(t.amount, currency: t.currency, signed: true), size: 9, weight: .semibold,
                         color: t.amount > 0 ? PDFComposer.green : PDFComposer.navy,
                         x: pdf.margin + w * 0.78, width: w * 0.22, align: .right)
                var details: [String] = []
                if let c = t.counterpartyAccount { details.append(c) }
                if let vs = t.variableSymbol { details.append("VS \(vs)") }
                if let m = t.message { details.append(m) }
                if !details.isEmpty {
                    pdf.text(details.joined(separator: " · "), size: 8, color: PDFComposer.grey,
                             x: pdf.margin + w * 0.16, width: w * 0.62)
                }
                pdf.space(max(0, rowY + 16 - pdf.y))
                pdf.divider()
            }
            pdf.space(16)
            pdf.text("Vytvořeno \(Date().gShort) v \(Date().gTime) v aplikaci George.", size: 8, color: PDFComposer.grey)
        }
    }

    private static func header(_ pdf: PDFComposer) {
        let w = pdf.width
        pdf.text("Datum", size: 8, weight: .semibold, color: PDFComposer.grey, width: w * 0.16, advance: false)
        pdf.text("Protistrana", size: 8, weight: .semibold, color: PDFComposer.grey, x: pdf.margin + w * 0.16, width: w * 0.44, advance: false)
        pdf.text("Typ", size: 8, weight: .semibold, color: PDFComposer.grey, x: pdf.margin + w * 0.60, width: w * 0.18, advance: false)
        pdf.text("Částka", size: 8, weight: .semibold, color: PDFComposer.grey, x: pdf.margin + w * 0.78, width: w * 0.22, align: .right)
        pdf.divider()
    }
}

// MARK: Account settings

struct AccountSettingsView: View {
    var accountId: String
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var accent = ""
    @State private var overdraftRequested = false
    @State private var showOverdraftConfirm = false
    @State private var saved = false

    private let accents = ["indigo", "lila", "lavender", "rose", "carrot", "honey", "lime", "forest", "teal", "stone"]

    var body: some View {
        if let account = store.account(accountId) {
            Form {
                Section {
                    TextField("Název účtu", text: $name)
                        .onSubmit(save)
                    Button("Obnovit původní název") { name = account.product }
                        .disabled(name == account.product)
                } header: {
                    Text("Vlastní název")
                } footer: {
                    Text("Název uvidíte jen vy, v přehledu a v detailu účtu.")
                }
                Section("Barva produktu") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: GSpacing.m), count: 5), spacing: GSpacing.m) {
                        ForEach(accents, id: \.self) { key in
                            Button { accent = key } label: {
                                Circle()
                                    .fill(Color.gAccent(key))
                                    .frame(width: 44, height: 44)
                                    .overlay {
                                        if accent == key {
                                            Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                                        }
                                    }
                                    .overlay(Circle().stroke(Color.gTextPrimary.opacity(accent == key ? 0.35 : 0), lineWidth: 3).padding(-4))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(key)
                        }
                    }
                    .padding(.vertical, GSpacing.s)
                    HStack(spacing: GSpacing.m) {
                        RoundedRectangle(cornerRadius: 2).fill(Color.gAccent(accent)).frame(width: 4, height: 32)
                        Text(name.isEmpty ? account.name : name).font(.gBodyMedium)
                        Spacer()
                        Text(Money.format(account.balance, currency: account.currency)).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                }
                Section {
                    LabeledContent("Povolený debet", value: overdraftRequested ? "Žádost odeslána" : account.overdraftInfo)
                    if account.kind == .current && !overdraftRequested {
                        Button("Sjednat povolený debet") { showOverdraftConfirm = true }
                    }
                } header: {
                    Text("Povolené přečerpání")
                } footer: {
                    if account.kind == .current {
                        Text("Povolený debet vám umožní jít do mínusu až do schváleného limitu. O žádosti rozhodneme do 2 pracovních dnů.")
                    }
                }
            }
            .font(.gBody)
            .scrollContentBackground(.hidden)
            .background(Color.gBackground)
            .navigationTitle("Nastavení účtu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || (name == account.name && accent == account.accent))
                        .fontWeight(.semibold)
                }
            }
            .onAppear {
                if name.isEmpty { name = account.name }
                if accent.isEmpty { accent = account.accent }
            }
            .alert("Sjednat povolený debet?", isPresented: $showOverdraftConfirm) {
                Button("Zrušit", role: .cancel) {}
                Button("Odeslat žádost") { overdraftRequested = true }
            } message: {
                Text("Pošleme žádost o povolený debet do 10 000 Kč. Výsledek najdete ve zprávách.")
            }
            .alert("Uloženo", isPresented: $saved) {
                Button("OK") { dismiss() }
            } message: {
                Text("Změny se projeví v přehledu i v detailu účtu.")
            }
        }
    }

    private func save() {
        store.renameAccount(accountId, to: name)
        store.setAccent(accent, accountId: accountId)
        saved = true
    }
}
