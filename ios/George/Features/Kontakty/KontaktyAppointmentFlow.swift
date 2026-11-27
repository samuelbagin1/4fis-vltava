import SwiftUI

@MainActor
extension KontaktyAppointment {
    var placeTitle: String {
        mode == .video ? "Videohovor v aplikaci" : (KontaktyStore.shared.place(branchId)?.name ?? "Pobočka")
    }

    var placeDetail: String? {
        mode == .video ? "Odkaz přijde do Zpráv 15 minut předem" : KontaktyStore.shared.place(branchId)?.address
    }

    var calendarTitle: String { "Schůzka s bankéřkou: \(topic.title)" }
}

/// Sjednat schůzku: topic, branch or video call, date and slot, summary, confirmation.
struct KontaktyAppointmentFlow: View {
    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum Step: Int { case topic = 1, mode, date, summary, done }

    @State private var step: Step = .topic
    @State private var topic: KontaktyMeetingTopic?
    @State private var mode: KontaktyMeetingMode
    @State private var branchId: String
    @State private var day: Date?
    @State private var minutes: Int?
    @State private var note = ""
    @State private var booked: KontaktyAppointment?
    @State private var showCalendar = false
    @State private var toast: String?

    private var kontakty: KontaktyStore { .shared }
    private let days = KontaktyCalendar.nextWeekdays(14)

    init(branchId: String? = nil, topic: KontaktyMeetingTopic? = nil) {
        _branchId = State(initialValue: branchId ?? KontaktyStore.shared.banker.branchId)
        _mode = State(initialValue: .branch)
        _topic = State(initialValue: topic)
    }

    var body: some View {
        KontaktySheet(title: step == .done ? "Hotovo" : "Sjednat schůzku",
                      step: step == .done ? nil : "Krok \(step.rawValue) ze 4",
                      onBack: backAction) {
            switch step {
            case .topic: topicStep
            case .mode: modeStep
            case .date: dateStep
            case .summary: summaryStep
            case .done: doneStep
            }
        } footer: {
            footer
        }
        .kontaktyToast($toast)
        .sheet(isPresented: $showCalendar) {
            if let booked {
                KontaktyCalendarSheet(title: booked.calendarTitle, start: booked.date, end: booked.endDate,
                                      location: booked.placeDetail ?? booked.placeTitle,
                                      notes: booked.note.isEmpty ? nil : booked.note) { saved in
                    showCalendar = false
                    if saved {
                        kontakty.markAddedToCalendar(booked.id)
                        self.booked?.addedToCalendar = true
                        toast = "Přidáno do kalendáře"
                    }
                }
                .ignoresSafeArea()
            }
        }
        .interactiveDismissDisabled(step != .topic && step != .done)
    }

    private var backAction: (() -> Void)? {
        guard step != .topic && step != .done, let prev = Step(rawValue: step.rawValue - 1) else { return nil }
        return { withAnimation { step = prev } }
    }

    // MARK: Steps

    private var topicStep: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            Text("O čem si chcete promluvit?").font(.gTitle).foregroundStyle(Color.gTextPrimary)
            ForEach(KontaktyMeetingTopic.allCases) { t in
                KontaktyOptionRow(title: t.title, subtitle: t.subtitle, icon: t.icon, accent: .gAccent(t.accent),
                                  selected: topic == t) { topic = t }
            }
        }
    }

    private var modeStep: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            Text("Jak se chcete sejít?").font(.gTitle).foregroundStyle(Color.gTextPrimary)
            KontaktyOptionRow(title: "Na pobočce", subtitle: "Osobně s vaší bankéřkou", icon: "building.columns.fill",
                              selected: mode == .branch) { withAnimation { mode = .branch } }
            KontaktyOptionRow(title: "Videohovor", subtitle: "Z pohodlí domova, přímo v aplikaci", icon: "video.fill",
                              accent: .gTeal, selected: mode == .video) { withAnimation { mode = .video } }
            if mode == .branch {
                GSectionHeader(title: "Vyberte pobočku").padding(.top, GSpacing.s)
                ForEach(kontakty.sorted(kontakty.branches, from: kontakty.mockOrigin)) { b in
                    KontaktyOptionRow(title: b.name, subtitle: b.address,
                                      trailing: b.id == kontakty.banker.branchId ? "Vaše bankéřka" : nil,
                                      selected: branchId == b.id) { branchId = b.id }
                }
            }
        }
    }

    private var dateStep: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            Text("Vyberte termín").font(.gTitle).foregroundStyle(Color.gTextPrimary)
            ScrollView(.horizontal) {
                HStack(spacing: GSpacing.s) {
                    ForEach(days, id: \.self) { d in dayChip(d) }
                }
                .padding(.vertical, GSpacing.xs)
                .padding(.horizontal, GSpacing.xxs)
            }
            .scrollIndicators(.hidden)

            if let day {
                GSectionHeader(title: KontaktyCalendar.dayTitle(day).kontaktyCapitalized)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: GSpacing.s), count: 4), spacing: GSpacing.s) {
                    ForEach(KontaktyStore.slotMinutes, id: \.self) { m in slotButton(day: day, minutes: m) }
                }
                HStack(spacing: GSpacing.xs) {
                    Image(systemName: "clock")
                    Text("Schůzka trvá 30 minut. Přeškrtnuté časy jsou obsazené.")
                }
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            } else {
                Text("Nejdřív vyberte den.").font(.gCallout).foregroundStyle(Color.gTextSecondary)
            }
        }
    }

    private func dayChip(_ d: Date) -> some View {
        let cal = Calendar.current
        let selected = day.map { cal.isDate($0, inSameDayAs: d) } ?? false
        return Button {
            withAnimation(.snappy) {
                day = d
                minutes = nil
            }
        } label: {
            VStack(spacing: 2) {
                Text(KontaktyCalendar.weekdayShort[cal.component(.weekday, from: d) - 1]).font(.gSmall)
                Text("\(cal.component(.day, from: d))").font(.gHeadline)
                Text("\(cal.component(.month, from: d)).").font(.gSmall)
            }
            .foregroundStyle(selected ? Color.white : Color.gTextPrimary)
            .frame(width: 54, height: 72)
            .background(selected ? Color.gInteractive : Color.gSurface,
                        in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
            .gCardShadow()
        }
        .buttonStyle(GPressStyle())
        .accessibilityLabel(KontaktyCalendar.dayTitle(d))
    }

    private func slotButton(day: Date, minutes m: Int) -> some View {
        let taken = kontakty.isTaken(day: day, minutes: m)
        let selected = minutes == m
        return Button { minutes = m } label: {
            Text(KontaktyDayHours.clock(m))
                .font(.gCaptionMedium)
                .strikethrough(taken)
                .foregroundStyle(taken ? Color.gBorder : (selected ? Color.white : Color.gInteractive))
                .frame(maxWidth: .infinity, minHeight: GSize.button + 4)
                .background(selected ? Color.gInteractive : (taken ? Color.gBackground : Color.gSurface),
                            in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: GRadius.large, style: .continuous)
                    .stroke(taken || selected ? Color.clear : Color.gDivider, lineWidth: 1))
        }
        .buttonStyle(GPressStyle())
        .disabled(taken)
        .accessibilityLabel(taken ? "\(KontaktyDayHours.clock(m)), obsazeno" : KontaktyDayHours.clock(m))
    }

    private var summaryStep: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            Text("Zkontrolujte schůzku").font(.gTitle).foregroundStyle(Color.gTextPrimary)
            if let draft = draftAppointment {
                KontaktyCard {
                    GInfoRow(label: "Téma", value: draft.topic.title)
                    KontaktyDivider()
                    GInfoRow(label: "Forma", value: draft.mode.title)
                    KontaktyDivider()
                    GInfoRow(label: draft.mode == .video ? "Kde" : "Pobočka",
                             value: [draft.placeTitle, draft.placeDetail].compactMap { $0 }.joined(separator: "\n"))
                    KontaktyDivider()
                    GInfoRow(label: "Termín", value: KontaktyCalendar.dateTime(draft.date))
                    KontaktyDivider()
                    GInfoRow(label: "Délka", value: "30 minut")
                    KontaktyDivider()
                    GInfoRow(label: "Bankéřka", value: kontakty.banker.name)
                }
            }
            VStack(alignment: .leading, spacing: GSpacing.xs) {
                Text("Poznámka pro bankéřku (nepovinné)").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                TextField("Např. co si máte připravit", text: $note, axis: .vertical)
                    .font(.gBody)
                    .foregroundStyle(Color.gTextPrimary)
                    .lineLimit(2...5)
                    .padding(GSpacing.m)
                    .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: GRadius.large, style: .continuous)
                        .stroke(Color.gDivider, lineWidth: 1))
            }
            HStack(alignment: .top, spacing: GSpacing.s) {
                Image(systemName: "bubble.left.fill").foregroundStyle(Color.gInteractive)
                Text("Potvrzení vám bankéřka pošle do Zpráv s bankéřem. Schůzku můžete kdykoli zrušit.")
                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
        }
    }

    private var doneStep: some View {
        VStack(spacing: GSpacing.l) {
            Image(systemName: "checkmark")
                .font(.system(size: 36, weight: .bold))
                .foregroundStyle(Color.gSuccess)
                .frame(width: 88, height: 88)
                .background(Color.gSuccessWeak, in: Circle())
                .padding(.top, GSpacing.xxl)
            Text("Schůzka je sjednaná").font(.gTitle).foregroundStyle(Color.gTextPrimary)
            if let booked {
                VStack(spacing: GSpacing.xs) {
                    Text(KontaktyCalendar.dateTime(booked.date).kontaktyCapitalized)
                        .font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text(booked.placeTitle).font(.gCallout).foregroundStyle(Color.gTextSecondary)
                    if booked.addedToCalendar {
                        GStatusBadge(text: "V kalendáři", kind: .ok).padding(.top, GSpacing.s)
                    }
                }
                .multilineTextAlignment(.center)
            }
            Text("Najdete ji na stránce Kontakty. Bankéřka vám za chvíli napíše potvrzení.")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Footer

    @ViewBuilder private var footer: some View {
        switch step {
        case .topic:
            GPrimaryButton(title: "Pokračovat", disabled: topic == nil) { withAnimation { step = .mode } }
        case .mode:
            GPrimaryButton(title: "Pokračovat") { withAnimation { step = .date } }
        case .date:
            GPrimaryButton(title: "Pokračovat", disabled: draftAppointment == nil) { withAnimation { step = .summary } }
        case .summary:
            GPrimaryButton(title: "Potvrdit schůzku", icon: "checkmark") { confirm() }
        case .done:
            VStack(spacing: GSpacing.s) {
                if booked?.addedToCalendar != true {
                    GSecondaryButton(title: "Přidat do kalendáře") { showCalendar = true }
                }
                GPrimaryButton(title: "Hotovo") { dismiss() }
            }
        }
    }

    private var draftAppointment: KontaktyAppointment? {
        guard let topic, let day, let minutes,
              let date = Calendar.current.date(byAdding: .minute, value: minutes, to: day) else { return nil }
        return KontaktyAppointment(id: "ap-\(UUID().uuidString.prefix(8))", topic: topic, mode: mode,
                                   branchId: mode == .branch ? branchId : nil, date: date,
                                   note: note.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func confirm() {
        guard let appointment = draftAppointment else { return }
        kontakty.book(appointment, store: store)
        booked = appointment
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation { step = .done }
    }
}

extension String {
    /// "pondělí 30. listopadu" becomes "Pondělí 30. listopadu".
    var kontaktyCapitalized: String { prefix(1).uppercased() + dropFirst() }
}
