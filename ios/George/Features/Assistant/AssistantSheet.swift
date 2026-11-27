import SwiftUI

/// George asistent chat. Answers come from the local engine over BankStore, actions run only after Potvrdit.
struct AssistantSheet: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var input = ""
    @State private var speech = AssistantSpeech()
    @State private var sentCount = 0
    @FocusState private var inputFocused: Bool

    private var conversation: AssistantConversation { .shared }
    private var showsWelcome: Bool { conversation.messages.count <= 1 }

    var body: some View {
        @Bindable var conversation = conversation
        NavigationStack {
            VStack(spacing: 0) {
                chat
                if !showsWelcome && !conversation.isThinking { chips }
                inputBar
            }
            .background(Color.gBackground)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.gSurface, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: GSpacing.xs) {
                        Image(systemName: "sparkles").foregroundStyle(Color.gInteractive)
                        Text("George asistent").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        speech.stop()
                        input = ""
                        conversation.reset(customer: store.customer)
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                    .disabled(showsWelcome)
                    .accessibilityLabel("Nová konverzace")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { close() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Zavřít")
                }
            }
            .gRouteDestinations()
        }
        .sheet(item: $conversation.pinRequest) { request in
            AssistantPinSheet(confirmation: request) { conversation.pinAccepted(store: store) }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: sentCount)
        .task { conversation.startIfNeeded(customer: store.customer) }
        .onChange(of: speech.transcript) { _, text in
            if speech.isRecording { input = text }
        }
        .onDisappear { speech.stop() }
    }

    // MARK: Chat

    private var chat: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: GSpacing.m) {
                    if showsWelcome { welcomeHeader }
                    ForEach(conversation.messages) { message in
                        AssistantMessageView(message: message, onAction: handle)
                            .id(message.id)
                            .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                    }
                    if showsWelcome { welcomeSuggestions }
                    if conversation.isThinking {
                        AssistantTypingIndicator().transition(.opacity)
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.horizontal, GSpacing.l)
                .padding(.vertical, GSpacing.l)
                .animation(.snappy, value: conversation.messages.count)
                .animation(.easeOut(duration: 0.2), value: conversation.isThinking)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: conversation.messages.count) { _, _ in scrollToBottom(proxy) }
            .onChange(of: conversation.isThinking) { _, _ in scrollToBottom(proxy) }
            .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.snappy) { proxy.scrollTo("bottom", anchor: .bottom) }
    }

    private var welcomeHeader: some View {
        VStack(spacing: GSpacing.s) {
            ZStack {
                Circle()
                    .fill(AngularGradient(colors: [.gRose, .gLavender, .gLila, .gRose], center: .center))
                    .frame(width: 64, height: 64)
                    .blur(radius: 14)
                    .opacity(0.6)
                Image(systemName: "sparkles")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .background(Color.gInteractive, in: Circle())
            }
            Text("George asistent").font(.gTitle).foregroundStyle(Color.gTextPrimary)
            Text("Zeptejte se na zůstatek, výdaje nebo platby. Platbu nebo blokaci karty provedu až po vašem potvrzení.")
                .font(.gCaption)
                .foregroundStyle(Color.gTextSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, GSpacing.m)
    }

    private var welcomeSuggestions: some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            Text("Zkuste třeba").font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
                .padding(.leading, GSpacing.xs)
            ForEach(conversation.suggestions, id: \.self) { suggestion in
                Button { send(suggestion) } label: {
                    HStack(spacing: GSpacing.s) {
                        Image(systemName: Self.icon(for: suggestion))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.gInteractive)
                            .frame(width: 28)
                        Text(suggestion).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: GSpacing.s)
                        Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.gBorder)
                    }
                    .padding(.horizontal, GSpacing.m)
                    .padding(.vertical, GSpacing.m)
                    .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                    .gCardShadow()
                }
                .buttonStyle(GPressStyle())
            }
        }
        .padding(.top, GSpacing.xs)
    }

    // MARK: Chips and input

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: GSpacing.s) {
                ForEach(conversation.suggestions, id: \.self) { suggestion in
                    Button { send(suggestion) } label: {
                        Text(suggestion)
                            .font(.gCaptionMedium)
                            .foregroundStyle(Color.gInteractive)
                            .padding(.horizontal, GSpacing.m)
                            .frame(height: GSize.button)
                            .background(Color.gInteractiveWeak, in: Capsule())
                    }
                    .buttonStyle(GPressStyle())
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.s)
        }
        .scrollIndicators(.hidden)
        .transition(.opacity)
    }

    private var inputBar: some View {
        VStack(spacing: GSpacing.xs) {
            if let problem = speech.problem {
                Text(problem).font(.gSmall).foregroundStyle(Color.gError)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if speech.isRecording {
                Text("Poslouchám… klepněte znovu pro odeslání").font(.gSmall).foregroundStyle(Color.gTextSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(alignment: .bottom, spacing: GSpacing.s) {
                TextField("Napište zprávu…", text: $input, axis: .vertical)
                    .font(.gBody)
                    .foregroundStyle(Color.gTextPrimary)
                    .lineLimit(1...4)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit { send(input) }
                    .padding(.horizontal, GSpacing.l)
                    .padding(.vertical, GSpacing.m - GSpacing.xxs)
                    .background(Color.gBackground, in: RoundedRectangle(cornerRadius: GSize.buttonLarge / 2, style: .continuous))

                if AssistantSpeech.isSupported && input.isEmpty || speech.isRecording {
                    micButton
                } else {
                    sendButton
                }
            }
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.top, GSpacing.s)
        .padding(.bottom, GSpacing.s)
        .background(Color.gSurface)
        .overlay(alignment: .top) { Divider().overlay(Color.gDivider) }
    }

    private var sendButton: some View {
        let disabled = input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || conversation.isThinking
        return Button { send(input) } label: {
            Image(systemName: "arrow.up")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: GSize.buttonLarge, height: GSize.buttonLarge)
                .background(disabled ? Color.gBorder : Color.gInteractive, in: Circle())
        }
        .buttonStyle(GPressStyle())
        .disabled(disabled)
        .accessibilityLabel("Odeslat")
    }

    private var micButton: some View {
        Button {
            Task { await toggleDictation() }
        } label: {
            Image(systemName: speech.isRecording ? "stop.fill" : "mic.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(speech.isRecording ? .white : Color.gInteractive)
                .frame(width: GSize.buttonLarge, height: GSize.buttonLarge)
                .background(speech.isRecording ? Color.gError : Color.gInteractiveWeak, in: Circle())
                .symbolEffect(.pulse, isActive: speech.isRecording)
        }
        .buttonStyle(GPressStyle())
        .disabled(conversation.isThinking)
        .accessibilityLabel(speech.isRecording ? "Ukončit diktování" : "Diktovat")
    }

    // MARK: Actions

    private func toggleDictation() async {
        if speech.isRecording {
            speech.stop()
            let text = input
            send(text)
        } else {
            inputFocused = false
            await speech.start()
        }
    }

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !conversation.isThinking else { return }
        input = ""
        sentCount += 1
        Task { await conversation.send(trimmed, store: store) }
    }

    private func handle(_ action: AssistantQuickAction) {
        switch action {
        case .prompt(let text):
            send(text)
        case .tab(let tab):
            router.tab = tab
            close()
        case .sheet(let next):
            close()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { router.sheet = next }
        case .call(let number):
            if let url = URL(string: "tel://\(number)") { openURL(url) }
        }
    }

    private func close() {
        speech.stop()
        dismiss()
    }

    static func icon(for suggestion: String) -> String {
        let q = AssistantQuery(suggestion)
        switch LocalAssistantBrain.keywordIntent(q) {
        case .payment, .newPaymentForm: return "arrow.up.right"
        case .blockCard, .unblockCard, .cardsOverview: return "creditcard"
        case .balance: return "banknote"
        case .spending, .topCategory, .largestExpense: return "chart.pie"
        case .transactions: return "list.bullet"
        case .subscriptions: return "repeat"
        default: return "sparkles"
        }
    }
}

// MARK: - Message bubble

private struct AssistantMessageView: View {
    var message: AssistantMessage
    var onAction: (AssistantQuickAction) -> Void

    var body: some View {
        switch message.role {
        case .user:
            HStack {
                Spacer(minLength: GSpacing.xxxl)
                Text(message.text)
                    .font(.gBody)
                    .foregroundStyle(.white)
                    .padding(.horizontal, GSpacing.l)
                    .padding(.vertical, GSpacing.m - GSpacing.xxs)
                    .background(Color.gInteractive, in: BubbleShape(fromUser: true))
            }
        case .assistant:
            VStack(alignment: .leading, spacing: GSpacing.s) {
                HStack(alignment: .bottom, spacing: GSpacing.s) {
                    AssistantAvatar()
                    Text(message.text)
                        .font(.gBody)
                        .foregroundStyle(Color.gTextPrimary)
                        .textSelection(.enabled)
                        .padding(.horizontal, GSpacing.l)
                        .padding(.vertical, GSpacing.m - GSpacing.xxs)
                        .background(Color.gSurface, in: BubbleShape(fromUser: false))
                        .gCardShadow()
                    Spacer(minLength: GSpacing.xl)
                }
                ForEach(Array(message.cards.enumerated()), id: \.offset) { _, card in
                    AssistantCardView(card: card, onAction: onAction)
                }
            }
        }
    }
}

private struct AssistantAvatar: View {
    var body: some View {
        Image(systemName: "sparkles")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(Color.gInteractive, in: Circle())
    }
}

/// Rounded bubble with a smaller corner on the sender's side.
private struct BubbleShape: Shape {
    var fromUser: Bool

    func path(in rect: CGRect) -> Path {
        let big = GRadius.card - GSpacing.xs
        let small = GRadius.small
        return UnevenRoundedRectangle(
            topLeadingRadius: big,
            bottomLeadingRadius: fromUser ? big : small,
            bottomTrailingRadius: fromUser ? small : big,
            topTrailingRadius: big,
            style: .continuous
        ).path(in: rect)
    }
}

// MARK: - Typing indicator

private struct AssistantTypingIndicator: View {
    var body: some View {
        HStack(alignment: .bottom, spacing: GSpacing.s) {
            AssistantAvatar()
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                HStack(spacing: GSpacing.xs + GSpacing.xxs) {
                    ForEach(0..<3, id: \.self) { i in
                        let phase = max(0, sin(t * 5 - Double(i) * 0.9))
                        Circle()
                            .fill(Color.gTextSecondary)
                            .frame(width: 8, height: 8)
                            .opacity(0.35 + 0.65 * phase)
                            .offset(y: -3 * phase)
                    }
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.m + GSpacing.xxs)
            .background(Color.gSurface, in: BubbleShape(fromUser: false))
            .gCardShadow()
            Spacer()
        }
        .accessibilityLabel("Asistent píše")
    }
}

#Preview {
    AssistantSheet()
        .environment(BankStore())
        .environment(Router())
}
