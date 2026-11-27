import SwiftUI

extension KontaktyStore {
    /// "Petra Horáková, vaše bankéřka" becomes "Petra Horáková".
    func threadTitle(_ thread: String) -> String {
        thread.split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? thread
    }

    func threadSubtitle(_ thread: String) -> String {
        thread == banker.sender ? banker.role : "Oznámení banky"
    }
}

/// Avatar for a thread: banker initials, or a bank icon for notices.
struct KontaktyThreadAvatar: View {
    var thread: String
    var size: CGFloat = GSize.avatar
    private var kontakty: KontaktyStore { .shared }

    var body: some View {
        if thread == kontakty.banker.sender {
            KontaktyAvatar(initials: kontakty.banker.initials, size: size, online: true)
        } else {
            GIconCircle(icon: "building.columns.fill", accent: .gBrand, size: size)
        }
    }
}

/// One conversation in the "Zprávy s bankéřem" list.
struct KontaktyThreadRow: View {
    var thread: String
    @Environment(BankStore.self) private var store
    private var kontakty: KontaktyStore { .shared }

    var body: some View {
        let last = kontakty.items(thread: thread, in: store).last
        let unread = store.unreadCount(from: thread)
        HStack(spacing: GSpacing.m) {
            KontaktyThreadAvatar(thread: thread, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(kontakty.threadTitle(thread))
                        .font(unread > 0 ? .gHeadline : .gBodyMedium)
                        .foregroundStyle(Color.gTextPrimary)
                        .lineLimit(1)
                    Spacer(minLength: GSpacing.s)
                    if let last {
                        Text(KontaktyCalendar.chatStamp(last.date))
                            .font(.gSmall)
                            .foregroundStyle(unread > 0 ? Color.gInteractive : Color.gTextSecondary)
                    }
                }
                HStack(alignment: .top) {
                    Text(preview(last))
                        .font(.gCaption)
                        .foregroundStyle(unread > 0 ? Color.gTextPrimary : Color.gTextSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: GSpacing.s)
                    if kontakty.typingThreads.contains(thread) {
                        Image(systemName: "ellipsis").foregroundStyle(Color.gInteractive)
                    } else if unread > 0 {
                        KontaktyUnreadBadge(count: unread)
                    }
                }
            }
        }
        .padding(.vertical, GSpacing.m)
        .contentShape(Rectangle())
    }

    private func preview(_ item: KontaktyChatItem?) -> String {
        guard let item else { return "Napište své bankéřce" }
        if kontakty.typingThreads.contains(thread) { return "píše…" }
        let body = item.text.isEmpty ? "Příloha: \(item.attachment ?? "")" : item.text
        return item.outgoing ? "Vy: \(body)" : body
    }
}

/// Chat thread with the banker. Sending appends right away, the banker answers after a short delay.
struct KontaktyChatView: View {
    var thread: String
    @Environment(BankStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var draft = ""
    @State private var attachment: String?
    @State private var showAttachments = false
    @FocusState private var focused: Bool
    private var kontakty: KontaktyStore { .shared }

    private let suggestions = ["Ztratila jsem kartu", "Zájem o hypotéku", "Dotaz k účtu", "Chci investovat"]

    var body: some View {
        let items = kontakty.items(thread: thread, in: store)
        let typing = kontakty.typingThreads.contains(thread)
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: GSpacing.s) {
                    header
                    ForEach(groups(items), id: \.day) { group in
                        Text(group.day.gDayTitle)
                            .font(.gSmall)
                            .foregroundStyle(Color.gTextSecondary)
                            .padding(.horizontal, GSpacing.m)
                            .padding(.vertical, GSpacing.xs)
                            .background(Color.gSurface.opacity(0.7), in: Capsule())
                            .padding(.vertical, GSpacing.s)
                        ForEach(group.items) { item in
                            KontaktyBubble(item: item).id(item.id)
                        }
                    }
                    if typing {
                        KontaktyTypingBubble().id("typing")
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.horizontal, GSpacing.l)
                .padding(.bottom, GSpacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
            .onChange(of: items.count) { withAnimation { proxy.scrollTo("bottom", anchor: .bottom) } }
            .onChange(of: typing) { withAnimation { proxy.scrollTo("bottom", anchor: .bottom) } }
            .onChange(of: focused) {
                Task {
                    try? await Task.sleep(for: .milliseconds(300))
                    withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                }
            }
        }
        .background(Color.gBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            if kontakty.canReply(thread: thread) { composer } else { readOnlyNote }
        }
        .navigationTitle(kontakty.threadTitle(thread))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if kontakty.canReply(thread: thread) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { call() } label: { Image(systemName: "phone.fill") }
                        .accessibilityLabel("Zavolat bankéřce")
                }
            }
        }
        .onAppear {
            kontakty.openThread = thread
            store.markMessagesRead(from: thread)
        }
        .onDisappear {
            if kontakty.openThread == thread { kontakty.openThread = nil }
        }
        .onChange(of: store.unreadCount(from: thread)) {
            if kontakty.openThread == thread { store.markMessagesRead(from: thread) }
        }
    }

    private var header: some View {
        VStack(spacing: GSpacing.s) {
            KontaktyThreadAvatar(thread: thread, size: 64)
            Text(kontakty.threadTitle(thread)).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
            Text(kontakty.canReply(thread: thread)
                 ? "\(kontakty.banker.role) · obvykle odpovídá do hodiny"
                 : kontakty.threadSubtitle(thread))
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                .multilineTextAlignment(.center)
            HStack(spacing: GSpacing.xs) {
                Image(systemName: "lock.fill").font(.system(size: 11))
                Text("Zabezpečená komunikace v aplikaci")
            }
            .font(.gSmall).foregroundStyle(Color.gTextSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, GSpacing.l)
    }

    private var composer: some View {
        VStack(spacing: GSpacing.s) {
            if showAttachments {
                attachmentsRow
            } else if draft.isEmpty && attachment == nil {
                ScrollView(.horizontal) {
                    HStack(spacing: GSpacing.s) {
                        ForEach(suggestions, id: \.self) { s in
                            KontaktyChip(title: s, selected: false) { send(text: s) }
                        }
                    }
                    .padding(.horizontal, GSpacing.l)
                }
                .scrollIndicators(.hidden)
            }
            if let attachment {
                HStack(spacing: GSpacing.s) {
                    Image(systemName: attachment.hasSuffix(".pdf") ? "doc.fill" : "photo.fill")
                        .foregroundStyle(Color.gInteractive)
                    Text(attachment).font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                    Spacer()
                    Button { withAnimation { self.attachment = nil } } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Color.gBorder)
                    }
                    .accessibilityLabel("Odebrat přílohu")
                }
                .padding(GSpacing.m)
                .background(Color.gInteractiveWeak, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                .padding(.horizontal, GSpacing.l)
            }
            HStack(alignment: .bottom, spacing: GSpacing.s) {
                Button {
                    withAnimation(.spring(duration: 0.3)) { showAttachments.toggle() }
                } label: {
                    Image(systemName: showAttachments ? "xmark" : "paperclip")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.gInteractive)
                        .frame(width: GSize.button + 4, height: GSize.button + 4)
                        .background(Color.gInteractiveWeak, in: Circle())
                }
                .accessibilityLabel("Přiložit soubor")
                TextField("Napište zprávu", text: $draft, axis: .vertical)
                    .font(.gBody)
                    .foregroundStyle(Color.gTextPrimary)
                    .lineLimit(1...5)
                    .focused($focused)
                    .padding(.horizontal, GSpacing.m)
                    .padding(.vertical, 10)
                    .background(Color.gBackground, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
                let canSend = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attachment != nil
                Button { send(text: draft) } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: GSize.button + 4, height: GSize.button + 4)
                        .background(canSend ? Color.gInteractive : Color.gBorder, in: Circle())
                }
                .disabled(!canSend)
                .accessibilityLabel("Odeslat")
            }
            .padding(.horizontal, GSpacing.l)
        }
        .padding(.top, GSpacing.s)
        .padding(.bottom, GSpacing.s)
        .background(Color.gSurface.shadow(.drop(color: Color.gBorder.opacity(0.25), radius: 6, y: -2)))
    }

    private var attachmentsRow: some View {
        let options: [(String, String, String)] = [
            ("Fotografie", "photo.on.rectangle", "IMG_2041.jpg"),
            ("Fotoaparát", "camera.fill", "foto_doklad.jpg"),
            ("Dokument", "doc.fill", "smlouva_podepsana.pdf"),
            ("Výpis z účtu", "doc.text.fill", "vypis_\(Date().gMonthName)_\(Calendar.current.component(.year, from: Date())).pdf")
        ]
        return HStack(spacing: GSpacing.s) {
            ForEach(options, id: \.0) { option in
                Button {
                    withAnimation(.spring(duration: 0.3)) {
                        attachment = option.2
                        showAttachments = false
                    }
                } label: {
                    VStack(spacing: GSpacing.xs) {
                        Image(systemName: option.1)
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(Color.gInteractive)
                            .frame(width: 48, height: 48)
                            .background(Color.gInteractiveWeak, in: Circle())
                        Text(option.0).font(.gSmall).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(GPressStyle())
            }
        }
        .padding(.horizontal, GSpacing.l)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var readOnlyNote: some View {
        HStack(spacing: GSpacing.s) {
            Image(systemName: "info.circle").foregroundStyle(Color.gTextSecondary)
            Text("Na oznámení banky nelze odpovídat. Napište své bankéřce.")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
        }
        .padding(GSpacing.l)
        .frame(maxWidth: .infinity)
        .background(Color.gSurface.ignoresSafeArea())
    }

    private func send(text: String) {
        let file = attachment
        kontakty.send(text, attachment: file, thread: thread, store: store)
        draft = ""
        attachment = nil
        showAttachments = false
    }

    private func call() {
        let digits = kontakty.banker.phone.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "tel:\(digits)") { openURL(url) }
    }

    private func groups(_ items: [KontaktyChatItem]) -> [(day: Date, items: [KontaktyChatItem])] {
        let cal = Calendar.current
        var result: [(day: Date, items: [KontaktyChatItem])] = []
        for item in items {
            let day = cal.startOfDay(for: item.date)
            if let i = result.firstIndex(where: { $0.day == day }) { result[i].items.append(item) }
            else { result.append((day, [item])) }
        }
        return result
    }
}

struct KontaktyBubble: View {
    var item: KontaktyChatItem

    var body: some View {
        HStack {
            if item.outgoing { Spacer(minLength: GSpacing.xxxl) }
            VStack(alignment: item.outgoing ? .trailing : .leading, spacing: GSpacing.xs) {
                VStack(alignment: .leading, spacing: GSpacing.s) {
                    if let file = item.attachment {
                        HStack(spacing: GSpacing.s) {
                            Image(systemName: file.hasSuffix(".pdf") ? "doc.fill" : "photo.fill")
                            Text(file).font(.gCaptionMedium).lineLimit(1)
                        }
                        .padding(GSpacing.s)
                        .background((item.outgoing ? Color.white.opacity(0.18) : Color.gInteractiveWeak),
                                    in: RoundedRectangle(cornerRadius: GRadius.medium, style: .continuous))
                    }
                    if !item.text.isEmpty {
                        Text(item.text).font(.gBody)
                    }
                }
                .foregroundStyle(item.outgoing ? Color.white : Color.gTextPrimary)
                .padding(.horizontal, GSpacing.m + 2)
                .padding(.vertical, GSpacing.m - 2)
                .background(item.outgoing ? Color.gInteractive : Color.gSurface,
                            in: UnevenRoundedRectangle(topLeadingRadius: GRadius.card,
                                                       bottomLeadingRadius: item.outgoing ? GRadius.card : GRadius.small,
                                                       bottomTrailingRadius: item.outgoing ? GRadius.small : GRadius.card,
                                                       topTrailingRadius: GRadius.card, style: .continuous))
                .gCardShadow()
                HStack(spacing: GSpacing.xs) {
                    Text(item.date.gTime)
                    if item.outgoing { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)) }
                }
                .font(.gSmall)
                .foregroundStyle(Color.gTextSecondary)
                .padding(.horizontal, GSpacing.xs)
            }
            if !item.outgoing { Spacer(minLength: GSpacing.xxxl) }
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

struct KontaktyTypingBubble: View {
    var body: some View {
        HStack {
            PhaseAnimator([0, 1, 2]) { phase in
                HStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { i in
                        Circle().fill(Color.gTextSecondary)
                            .frame(width: 7, height: 7)
                            .opacity(phase == i ? 1 : 0.3)
                    }
                }
            } animation: { _ in .easeInOut(duration: 0.3) }
            .padding(.horizontal, GSpacing.l)
            .padding(.vertical, GSpacing.m + 2)
            .background(Color.gSurface, in: Capsule())
            .gCardShadow()
            Spacer()
        }
        .accessibilityLabel("Bankéřka píše")
    }
}
