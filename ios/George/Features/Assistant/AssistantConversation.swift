import Foundation
import Observation

/// Chat state. One shared instance so the conversation survives closing and reopening the sheet.
@Observable
final class AssistantConversation {
    static let shared = AssistantConversation()

    private(set) var messages: [AssistantMessage] = []
    private(set) var suggestions: [String] = AssistantConfig.defaultSuggestions
    private(set) var isThinking = false
    private(set) var confirmationStates: [UUID: AssistantConfirmationState] = [:]
    /// Set while a payment waits for the PIN. The sheet presents AssistantPinSheet for it.
    var pinRequest: AssistantConfirmation?

    /// Created lazily on the main actor (see AssistantConfig.makeBrain).
    @ObservationIgnored private var brainStorage: AssistantBrain?
    /// Minimum time the typing indicator stays visible, so instant local replies still feel natural.
    @ObservationIgnored var minimumThinking: Duration = .milliseconds(650)

    @MainActor
    private var brain: AssistantBrain {
        if let brainStorage { return brainStorage }
        let b = AssistantConfig.makeBrain()
        brainStorage = b
        return b
    }

    /// Inject a custom brain (tests, previews, a different backend).
    @MainActor
    func use(brain: AssistantBrain) {
        brainStorage = brain
    }

    @MainActor
    func startIfNeeded(customer: Customer) {
        guard messages.isEmpty else { return }
        messages = [AssistantMessage(role: .assistant, text: "Dobrý den, \(customer.firstName). S čím vám mohu pomoci?")]
        suggestions = AssistantConfig.defaultSuggestions
    }

    @MainActor
    func reset(customer: Customer) {
        brain.reset()
        messages = []
        confirmationStates = [:]
        pinRequest = nil
        isThinking = false
        startIfNeeded(customer: customer)
    }

    @MainActor
    func send(_ text: String, store: BankStore) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isThinking else { return }
        messages.append(AssistantMessage(role: .user, text: trimmed))
        isThinking = true
        let started = ContinuousClock.now
        let reply = await brain.reply(to: trimmed, store: store)
        let elapsed = ContinuousClock.now - started
        if elapsed < minimumThinking { try? await Task.sleep(for: minimumThinking - elapsed) }
        append(reply)
        isThinking = false
    }

    func state(of confirmation: AssistantConfirmation) -> AssistantConfirmationState {
        confirmationStates[confirmation.id] ?? .pending
    }

    /// Potvrdit. Payments go through the PIN sheet first, everything else runs right away.
    @MainActor
    func confirm(_ confirmation: AssistantConfirmation, store: BankStore) {
        guard state(of: confirmation) == .pending else { return }
        if confirmation.requiresPIN {
            pinRequest = confirmation
        } else {
            execute(confirmation, store: store)
        }
    }

    /// Called by the PIN sheet after a valid PIN.
    @MainActor
    func pinAccepted(store: BankStore) {
        guard let confirmation = pinRequest else { return }
        pinRequest = nil
        execute(confirmation, store: store)
    }

    @MainActor
    func cancel(_ confirmation: AssistantConfirmation) {
        guard state(of: confirmation) == .pending else { return }
        confirmationStates[confirmation.id] = .cancelled
        append(AssistantReply(text: "Dobře, akci jsem zrušil. Můžu pomoct s něčím jiným?"))
    }

    @MainActor
    private func execute(_ confirmation: AssistantConfirmation, store: BankStore) {
        confirmationStates[confirmation.id] = .confirmed
        append(AssistantOperations.perform(confirmation.operation, store: store))
    }

    @MainActor
    private func append(_ reply: AssistantReply) {
        messages.append(AssistantMessage(role: .assistant, text: reply.text, cards: reply.cards))
        suggestions = reply.suggestions.isEmpty ? AssistantConfig.defaultSuggestions : reply.suggestions
    }
}
