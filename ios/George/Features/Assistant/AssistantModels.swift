import Foundation

// Data the assistant exchanges with the chat UI. Plain values only, so any brain (local rules or a remote backend) can produce them.

/// One answer from a brain: a text bubble, optional rich cards below it, and follow-up chips.
struct AssistantReply: Hashable {
    var text: String
    var cards: [AssistantCard] = []
    /// Follow-up prompts shown as chips above the input. Empty means "show the default chips".
    var suggestions: [String] = []
}

struct AssistantMessage: Identifiable, Hashable {
    enum Role: Hashable { case user, assistant }

    let id = UUID()
    var role: Role
    var text: String
    var cards: [AssistantCard] = []
    var date = Date()
}

/// Rich content rendered inside the chat (see AssistantCards.swift).
enum AssistantCard: Hashable {
    /// Account balances. `total` adds a summary line on top.
    case balances(accounts: [Account], total: Decimal?)
    /// Mini transaction list, rows expand inline to show detail.
    case transactions(title: String, items: [Transaction])
    /// Donut chart by category with a tappable legend.
    case spending(title: String, total: Decimal, slices: [AssistantSpendingSlice])
    /// Payment cards with live blocked state and a block / unblock shortcut.
    case cards(cardIds: [String])
    case investments([Investment])
    /// Potvrdit / Zrušit card. Nothing happens until the user taps Potvrdit.
    case confirmation(AssistantConfirmation)
    /// Pill buttons that switch tabs, open sheets, call or send a follow-up prompt.
    case actions([AssistantActionButton])
}

struct AssistantSpendingSlice: Hashable, Identifiable {
    var category: Category
    var amount: Decimal
    /// Prompt sent when the legend row is tapped (drill down). Nil makes the row static.
    var prompt: String?
    var id: Category { category }
}

struct AssistantDetailRow: Hashable {
    var label: String
    var value: String
}

/// An action the assistant proposes. It is executed by AssistantOperations only after the user confirms.
struct AssistantConfirmation: Hashable, Identifiable {
    let id = UUID()
    var title: String
    var rows: [AssistantDetailRow]
    var amount: Decimal?
    var note: String?
    var confirmTitle = "Potvrdit"
    var operation: AssistantOperation

    /// Payments ask for the PIN first, like the George payment flow.
    var requiresPIN: Bool {
        if case .payment = operation { return true }
        return false
    }
}

enum AssistantOperation: Hashable {
    case blockCard(cardId: String)
    case unblockCard(cardId: String)
    case payment(AssistantPayment)
}

struct AssistantPayment: Hashable {
    var fromAccountId: String
    var toAccount: String
    var recipientName: String
    var amount: Decimal
    var message: String?
}

enum AssistantConfirmationState: Hashable { case pending, confirmed, cancelled }

struct AssistantActionButton: Hashable {
    var title: String
    var icon: String
    var action: AssistantQuickAction
}

enum AssistantQuickAction: Hashable {
    /// Close the assistant and switch to a tab.
    case tab(AppTab)
    /// Replace the assistant with another sheet (e.g. .newPayment).
    case sheet(SheetRoute)
    /// Send this text as if the user typed it.
    case prompt(String)
    /// Open the phone dialer.
    case call(String)
}
