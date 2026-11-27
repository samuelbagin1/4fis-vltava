import Charts
import SwiftUI

/// Renders one rich card below an assistant bubble. Taps that need the chat go back through `onAction`.
struct AssistantCardView: View {
    var card: AssistantCard
    var onAction: (AssistantQuickAction) -> Void

    var body: some View {
        switch card {
        case .balances(let accounts, let total):
            AssistantBalancesCard(accounts: accounts, total: total)
        case .transactions(let title, let items):
            AssistantTransactionsCard(title: title, items: items)
        case .spending(let title, let total, let slices):
            AssistantSpendingCard(title: title, total: total, slices: slices, onAction: onAction)
        case .cards(let ids):
            AssistantPaymentCardsCard(cardIds: ids, onAction: onAction)
        case .investments(let items):
            AssistantInvestmentsCard(items: items)
        case .confirmation(let confirmation):
            AssistantConfirmationCard(confirmation: confirmation)
        case .actions(let buttons):
            AssistantActionsRow(buttons: buttons, onAction: onAction)
        }
    }
}

// MARK: - Balances

private struct AssistantBalancesCard: View {
    @Environment(BankStore.self) private var store
    var accounts: [Account]
    var total: Decimal?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let total {
                Text("Běžný a spořicí účet celkem").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                GAmountText(value: total, size: 26)
                    .padding(.bottom, GSpacing.s)
                Divider().overlay(Color.gDivider)
            }
            ForEach(accounts) { snapshot in
                // Read the live account so balances update after a payment.
                let account = store.account(snapshot.id) ?? snapshot
                NavigationLink(value: Route.account(account.id)) {
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: Self.icon(account.kind), accent: .gAccent(account.accent), size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(account.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                            Text(account.number).font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(1)
                        }
                        Spacer(minLength: GSpacing.s)
                        Text(Money.format(account.balance, currency: account.currency))
                            .font(.gBodyMedium)
                            .foregroundStyle(account.balance < 0 ? Color.gError : Color.gTextPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.vertical, GSpacing.s)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if account.id != accounts.last?.id { Divider().overlay(Color.gDivider) }
            }
        }
        .gCard(padding: GSpacing.m)
    }

    static func icon(_ kind: Account.Kind) -> String {
        switch kind {
        case .current: return "creditcard"
        case .savings: return "banknote"
        case .credit: return "creditcard.trianglebadge.exclamationmark"
        case .pension: return "sun.max"
        case .investment: return "chart.line.uptrend.xyaxis"
        }
    }
}

// MARK: - Transactions

private struct AssistantTransactionsCard: View {
    var title: String
    var items: [Transaction]
    @State private var expanded = false

    private let collapsedCount = 5

    var body: some View {
        let shown = expanded ? items : Array(items.prefix(collapsedCount))
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary).padding(.bottom, GSpacing.xs)
            ForEach(shown) { tx in
                NavigationLink(value: Route.transaction(tx.id)) {
                    GTransactionRow(transaction: tx, subtitle: "\(tx.date.gDayTitle) · \(tx.category.title)")
                }
                .buttonStyle(.plain)
                if tx.id != shown.last?.id { Divider().overlay(Color.gDivider) }
            }
            if items.count > collapsedCount {
                Button {
                    withAnimation(.snappy) { expanded.toggle() }
                } label: {
                    Text(expanded ? "Zobrazit méně" : "Zobrazit vše (\(items.count))")
                        .font(.gCaptionMedium)
                        .foregroundStyle(Color.gInteractive)
                        .frame(maxWidth: .infinity)
                        .padding(.top, GSpacing.s)
                }
                .buttonStyle(.plain)
            }
        }
        .gCard(padding: GSpacing.m)
    }
}

// MARK: - Spending donut

private struct AssistantSpendingCard: View {
    var title: String
    var total: Decimal
    var slices: [AssistantSpendingSlice]
    var onAction: (AssistantQuickAction) -> Void

    var body: some View {
        let colors = Self.colors(for: slices)
        VStack(alignment: .leading, spacing: GSpacing.m) {
            Text(title).font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
            Chart(slices) { slice in
                SectorMark(angle: .value("Částka", slice.amount.assistantDouble),
                           innerRadius: .ratio(0.62),
                           angularInset: 1.5)
                    .cornerRadius(GRadius.small)
                    .foregroundStyle(colors[slice.category] ?? .gBrand)
            }
            .chartLegend(.hidden)
            .frame(height: 190)
            .overlay {
                VStack(spacing: 0) {
                    Text("Celkem").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                    Text(Money.format(total)).font(.gSection).foregroundStyle(Color.gTextPrimary)
                        .lineLimit(1).minimumScaleFactor(0.5)
                }
                .frame(width: 92)
            }

            VStack(spacing: 0) {
                ForEach(slices) { slice in
                    Button {
                        if let prompt = slice.prompt { onAction(.prompt(prompt)) }
                    } label: {
                        HStack(spacing: GSpacing.s) {
                            Circle().fill(colors[slice.category] ?? .gBrand).frame(width: 10, height: 10)
                            Text(slice.category.title).font(.gCallout).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                            Spacer(minLength: GSpacing.s)
                            Text(Self.percent(slice.amount, of: total)).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            Text(Money.format(slice.amount)).font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary)
                            if slice.prompt != nil {
                                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.gBorder)
                            }
                        }
                        .padding(.vertical, GSpacing.s)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(slice.prompt == nil)
                }
            }
        }
        .gCard(padding: GSpacing.m)
    }

    /// Category accent, but two categories never share a color in one chart (some accents repeat).
    static func colors(for slices: [AssistantSpendingSlice]) -> [Category: Color] {
        var used = Set<String>()
        var spare = ["indigo", "teal", "honey", "lime", "lavender", "carrot", "brand"]
        var out: [Category: Color] = [:]
        for slice in slices {
            var name = slice.category.accent
            if used.contains(name) {
                spare.removeAll { used.contains($0) }
                name = spare.isEmpty ? "brand" : spare.removeFirst()
            }
            used.insert(name)
            out[slice.category] = .gAccent(name)
        }
        return out
    }

    static func percent(_ part: Decimal, of total: Decimal) -> String {
        guard total > 0 else { return "" }
        let value = Int((part / total * 100).assistantDouble.rounded())
        return "\(value) %"
    }
}

// MARK: - Payment cards

private struct AssistantPaymentCardsCard: View {
    @Environment(BankStore.self) private var store
    var cardIds: [String]
    var onAction: (AssistantQuickAction) -> Void

    var body: some View {
        let cards = cardIds.compactMap(store.card)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(cards) { card in
                HStack(spacing: GSpacing.m) {
                    NavigationLink(value: Route.card(card.id)) {
                        HStack(spacing: GSpacing.m) {
                            GIconCircle(icon: card.blocked ? "lock.fill" : "creditcard.fill",
                                        accent: card.blocked ? .gError : .gAccent(card.accent), size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(card.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                                Text("•••• \(card.last4)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                            Spacer(minLength: GSpacing.xs)
                            GStatusBadge(text: card.blocked ? "Zablokovaná" : "Aktivní", kind: card.blocked ? .alert : .ok)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    // Shortcut goes through the chat, so the user still gets a confirm card.
                    Button {
                        onAction(.prompt(card.blocked ? "Odblokuj kartu \(card.last4)" : "Zablokuj kartu \(card.last4)"))
                    } label: {
                        Image(systemName: card.blocked ? "lock.open.fill" : "lock.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.gInteractive)
                            .frame(width: GSize.button, height: GSize.button)
                            .background(Color.gInteractiveWeak, in: Circle())
                    }
                    .buttonStyle(GPressStyle())
                    .accessibilityLabel(card.blocked ? "Odblokovat kartu" : "Zablokovat kartu")
                }
                .padding(.vertical, GSpacing.s)
                if card.id != cards.last?.id { Divider().overlay(Color.gDivider) }
            }
        }
        .gCard(padding: GSpacing.m)
        .animation(.snappy, value: cards.map(\.blocked))
    }
}

// MARK: - Investments

private struct AssistantInvestmentsCard: View {
    var items: [Investment]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                HStack(spacing: GSpacing.m) {
                    GIconCircle(icon: "chart.pie.fill", accent: .gAccent(item.accent), size: 36)
                    Text(item.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(2)
                    Spacer(minLength: GSpacing.s)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Money.format(item.value)).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Text(Self.change(item.change)).font(.gCaptionMedium)
                            .foregroundStyle(item.change >= 0 ? Color.gSuccess : Color.gError)
                    }
                }
                .padding(.vertical, GSpacing.s)
                if item.id != items.last?.id { Divider().overlay(Color.gDivider) }
            }
        }
        .gCard(padding: GSpacing.m)
    }

    static func change(_ value: Decimal) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "cs_CZ")
        f.minimumFractionDigits = 1
        f.maximumFractionDigits = 1
        let text = f.string(from: value as NSDecimalNumber) ?? "\(value)"
        return (value > 0 ? "+" : "") + text + " %"
    }
}

// MARK: - Confirmation (Potvrdit / Zrušit)

struct AssistantConfirmationCard: View {
    @Environment(BankStore.self) private var store
    var confirmation: AssistantConfirmation
    private var conversation: AssistantConversation { .shared }

    var body: some View {
        let state = conversation.state(of: confirmation)
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(spacing: GSpacing.s) {
                GIconCircle(icon: Self.icon(confirmation.operation), accent: .gInteractive, size: 32)
                Text(confirmation.title).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                Spacer(minLength: 0)
            }
            if let amount = confirmation.amount {
                GAmountText(value: amount, size: 30)
            }
            VStack(spacing: 0) {
                ForEach(confirmation.rows, id: \.self) { row in
                    GInfoRow(label: row.label, value: row.value)
                }
            }
            if let note = confirmation.note, state == .pending {
                Label(note, systemImage: "info.circle")
                    .font(.gCaption)
                    .foregroundStyle(Color.gTextSecondary)
            }
            switch state {
            case .pending:
                HStack(spacing: GSpacing.m) {
                    GSecondaryButton(title: "Zrušit") { conversation.cancel(confirmation) }
                    GPrimaryButton(title: confirmation.confirmTitle) { conversation.confirm(confirmation, store: store) }
                }
            case .confirmed:
                GStatusBadge(text: "Potvrzeno", kind: .ok)
            case .cancelled:
                GStatusBadge(text: "Zrušeno", kind: .info)
            }
        }
        .gCard()
        .overlay(
            RoundedRectangle(cornerRadius: GRadius.card, style: .continuous)
                .stroke(state == .pending ? Color.gInteractive.opacity(0.35) : Color.clear, lineWidth: 1.5)
        )
        .opacity(state == .cancelled ? 0.7 : 1)
        .animation(.snappy, value: state)
        .sensoryFeedback(.success, trigger: state == .confirmed)
    }

    static func icon(_ operation: AssistantOperation) -> String {
        switch operation {
        case .blockCard: return "lock.fill"
        case .unblockCard: return "lock.open.fill"
        case .payment: return "arrow.up.right"
        }
    }
}

// MARK: - Action pills

private struct AssistantActionsRow: View {
    var buttons: [AssistantActionButton]
    var onAction: (AssistantQuickAction) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: GSpacing.s) {
                ForEach(buttons, id: \.self) { button in
                    GPillButton(title: button.title, icon: button.icon) { onAction(button.action) }
                }
            }
            .padding(.vertical, GSpacing.xxs)
        }
        .scrollIndicators(.hidden)
    }
}

extension Decimal {
    /// For charts only. Money math stays in Decimal.
    var assistantDouble: Double { NSDecimalNumber(decimal: self).doubleValue }
}
