import SwiftUI
import MapKit

/// Kontakty tab: my banker, appointments, messages, branches and ATMs, contact lines and FAQ.
struct KontaktyView: View {
    @Environment(BankStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.openURL) private var openURL

    @State private var openThread: String?
    @State private var booking = false
    @State private var callBanker = false
    @State private var cancelling: KontaktyAppointment?
    @State private var calendarFor: KontaktyAppointment?
    @State private var expandedFAQ: Set<String> = []
    @State private var toast: String?

    private var kontakty: KontaktyStore { .shared }

    var body: some View {
        GScreen {
            GHeader(title: "Kontakty") {
                GHeaderIconButton(icon: "magnifyingglass") { router.sheet = .search }
                GHeaderIconButton(icon: "person.fill") { router.sheet = .profil }
            }
        } content: {
            GSectionHeader(title: "Můj bankéř")
            bankerCard

            if !kontakty.appointments.isEmpty {
                GSectionHeader(title: "Naplánované schůzky")
                ForEach(kontakty.appointments) { appointmentCard($0) }
            }

            messagesSection
            placesSection
            linesSection
            faqSection
        }
        .toolbar(.hidden, for: .navigationBar)
        .kontaktyToast($toast)
        .navigationDestination(item: $openThread) { KontaktyChatView(thread: $0) }
        .sheet(isPresented: $booking) { KontaktyAppointmentFlow() }
        .sheet(item: $calendarFor) { a in
            KontaktyCalendarSheet(title: a.calendarTitle, start: a.date, end: a.endDate,
                                  location: a.placeDetail ?? a.placeTitle,
                                  notes: a.note.isEmpty ? nil : a.note) { saved in
                calendarFor = nil
                if saved {
                    kontakty.markAddedToCalendar(a.id)
                    toast = "Přidáno do kalendáře"
                }
            }
            .ignoresSafeArea()
        }
        .confirmationDialog("Zavolat bankéřce", isPresented: $callBanker, titleVisibility: .visible) {
            Button("Zavolat \(kontakty.banker.phone)") { KontaktyLines.call(kontakty.banker.phone, openURL) }
            Button("Napsat zprávu") { openThread = kontakty.banker.sender }
            Button("Zrušit", role: .cancel) {}
        } message: {
            Text(kontakty.banker.availability)
        }
        .confirmationDialog("Opravdu chcete schůzku zrušit?",
                            isPresented: Binding(get: { cancelling != nil }, set: { if !$0 { cancelling = nil } }),
                            titleVisibility: .visible, presenting: cancelling) { a in
            Button("Zrušit schůzku", role: .destructive) {
                withAnimation { kontakty.cancel(a.id) }
                toast = "Schůzka byla zrušena"
            }
            Button("Ponechat", role: .cancel) {}
        } message: { a in
            Text("\(a.topic.title), \(KontaktyCalendar.dateTime(a.date))")
        }
    }

    // MARK: Můj bankéř

    private var bankerCard: some View {
        let banker = kontakty.banker
        let available = Self.bankerAvailableNow
        return VStack(alignment: .leading, spacing: GSpacing.l) {
            HStack(spacing: GSpacing.m) {
                KontaktyAvatar(initials: banker.initials, size: 64, online: available)
                VStack(alignment: .leading, spacing: 3) {
                    Text(banker.name).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text(banker.role).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    if let branch = kontakty.bankerBranch {
                        Label(branch.name, systemImage: "building.columns")
                            .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            .labelStyle(KontaktyCompactLabel())
                    }
                    HStack(spacing: GSpacing.xs) {
                        Circle().fill(available ? Color.gSuccess : Color.gBorder).frame(width: 7, height: 7)
                        Text(available ? "Dostupná dnes do 17:00" : "Ozve se v pracovní den")
                            .font(.gSmall)
                            .foregroundStyle(available ? Color.gSuccess : Color.gTextSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            KontaktyDivider()
            HStack(alignment: .top) {
                GRoundAction(title: "Napsat", icon: "bubble.left.fill") { openThread = banker.sender }
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .topTrailing) {
                        let unread = store.unreadCount(from: banker.sender)
                        if unread > 0 { KontaktyUnreadBadge(count: unread).offset(x: -18, y: -4) }
                    }
                GRoundAction(title: "Zavolat", icon: "phone.fill") { callBanker = true }
                    .frame(maxWidth: .infinity)
                GRoundAction(title: "Sjednat schůzku", icon: "calendar.badge.plus") { booking = true }
                    .frame(maxWidth: .infinity)
            }
        }
        .gCard()
    }

    private static var bankerAvailableNow: Bool {
        let cal = Calendar.current
        let now = Date()
        let wd = cal.component(.weekday, from: now)
        let hour = cal.component(.hour, from: now)
        return wd != 1 && wd != 7 && hour >= 9 && hour < 17
    }

    // MARK: Schůzky

    private func appointmentCard(_ a: KontaktyAppointment) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            HStack(alignment: .top, spacing: GSpacing.m) {
                GIconCircle(icon: a.mode.icon, accent: .gAccent(a.topic.accent), size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Schůzka: \(a.topic.title)").font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                    Text(KontaktyCalendar.dateTime(a.date).kontaktyCapitalized)
                        .font(.gBodyMedium).foregroundStyle(Color.gInteractive)
                    Text(a.placeTitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    if let detail = a.placeDetail {
                        Text(detail).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: GSpacing.s) {
                if a.addedToCalendar {
                    GStatusBadge(text: "V kalendáři", kind: .ok)
                } else {
                    GPillButton(title: "Přidat do kalendáře", icon: "calendar.badge.plus") { calendarFor = a }
                }
                Spacer()
                Button("Zrušit") { cancelling = a }
                    .font(.gCaptionMedium)
                    .foregroundStyle(Color.gError)
                    .padding(.horizontal, GSpacing.m)
                    .frame(height: GSize.button)
            }
        }
        .gCard()
        .transition(.scale(scale: 0.95).combined(with: .opacity))
    }

    // MARK: Zprávy

    private var messagesSection: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            HStack {
                GSectionHeader(title: "Zprávy s bankéřem")
                if store.unreadMessagesCount > 0 { KontaktyUnreadBadge(count: store.unreadMessagesCount) }
                Spacer()
                Button("Nová zpráva") { openThread = kontakty.banker.sender }
                    .font(.gCaptionMedium).foregroundStyle(Color.gInteractive)
                    .padding(.horizontal, GSpacing.xs)
            }
            KontaktyCard {
                let threads = kontakty.threads(in: store)
                ForEach(Array(threads.enumerated()), id: \.element) { index, thread in
                    if index > 0 { KontaktyDivider() }
                    Button { openThread = thread } label: { KontaktyThreadRow(thread: thread) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Pobočky a bankomaty

    private var placesSection: some View {
        let origin = kontakty.origin(KontaktyLocation.shared.location)
        let sorted = kontakty.sorted(kontakty.places, from: origin)
        let nearestBranch = sorted.first { $0.kind == .branch }
        let nearestATM = sorted.first { $0.kind == .atm }
        return VStack(alignment: .leading, spacing: GSpacing.l) {
            GSectionHeader(title: "Pobočky a bankomaty")
            VStack(spacing: 0) {
                NavigationLink { KontaktyBranchesView() } label: {
                    Map(initialPosition: .region(MKCoordinateRegion(center: origin.coordinate,
                                                                   span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03))),
                        interactionModes: []) {
                        Annotation("", coordinate: origin.coordinate) {
                            Circle().fill(Color.gInteractive).frame(width: 12, height: 12)
                                .overlay(Circle().stroke(.white, lineWidth: 2.5))
                        }
                        ForEach(sorted.prefix(10)) { p in
                            Marker(p.name, systemImage: p.icon, coordinate: p.coordinate)
                                .tint(p.kind == .branch ? Color.gInteractive : Color.gTeal)
                        }
                    }
                    .mapStyle(.standard(pointsOfInterest: .excludingAll))
                    .frame(height: 150)
                    .allowsHitTesting(false)
                    .overlay { Color.clear.contentShape(Rectangle()) }
                }
                .buttonStyle(.plain)

                VStack(spacing: 0) {
                    if let nearestBranch {
                        NavigationLink { KontaktyBranchesView(initialFilter: .branch) } label: {
                            KontaktyPlaceRow(place: nearestBranch, origin: origin)
                        }
                        .buttonStyle(.plain)
                        KontaktyDivider()
                    }
                    if let nearestATM {
                        NavigationLink { KontaktyBranchesView(initialFilter: .atm) } label: {
                            KontaktyPlaceRow(place: nearestATM, origin: origin)
                        }
                        .buttonStyle(.plain)
                        KontaktyDivider()
                    }
                    NavigationLink { KontaktyBranchesView() } label: {
                        GListRow(icon: "map.fill", title: "Všechny pobočky a bankomaty",
                                 value: "\(kontakty.places.count)")
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, GSpacing.l)
            }
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
            .gCardShadow()
        }
    }

    // MARK: Kontaktní linky

    private var linesSection: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            GSectionHeader(title: "Kontaktní linky")
            KontaktyCard {
                ForEach(Array(KontaktyLines.all.enumerated()), id: \.element.id) { index, line in
                    if index > 0 { KontaktyDivider() }
                    Button { line.open(openURL) } label: { KontaktyLineRow(line: line) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Časté dotazy

    private var faqSection: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            GSectionHeader(title: "Časté dotazy")
            KontaktyCard {
                ForEach(Array(kontakty.faq.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { KontaktyDivider() }
                    let open = expandedFAQ.contains(item.id)
                    Button {
                        withAnimation(.snappy) {
                            if open { expandedFAQ.remove(item.id) } else { expandedFAQ.insert(item.id) }
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: GSpacing.s) {
                            HStack(alignment: .top, spacing: GSpacing.m) {
                                Text(item.question).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: GSpacing.s)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color.gInteractive)
                                    .rotationEffect(.degrees(open ? 180 : 0))
                                    .padding(.top, 4)
                            }
                            if open {
                                Text(item.answer).font(.gCallout).foregroundStyle(Color.gTextSecondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .transition(.opacity)
                            }
                        }
                        .padding(.vertical, GSpacing.m)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(open ? "Sbalit odpověď" : "Zobrazit odpověď")
                }
            }
        }
    }
}

// MARK: Contact lines

struct KontaktyLine: Identifiable {
    enum Kind { case phone, mail }
    let id: String
    var title: String
    var subtitle: String
    var value: String
    var icon: String
    var accent: Color
    var kind: Kind = .phone

    func open(_ openURL: OpenURLAction) {
        switch kind {
        case .phone: KontaktyLines.call(value, openURL)
        case .mail: if let url = URL(string: "mailto:\(value)") { openURL(url) }
        }
    }
}

enum KontaktyLines {
    static let all: [KontaktyLine] = [
        KontaktyLine(id: "l-1", title: "Klientská linka", subtitle: "Nonstop, z ČR zdarma", value: "800 207 207",
                     icon: "phone.fill", accent: .gInteractive),
        KontaktyLine(id: "l-2", title: "Ztráta nebo odcizení karty", subtitle: "Nonstop, kartu zablokujeme ihned",
                     value: "+420 956 777 956", icon: "exclamationmark.shield.fill", accent: .gError),
        KontaktyLine(id: "l-3", title: "Volání ze zahraničí", subtitle: "Nonstop, hovor podle tarifu operátora",
                     value: "+420 956 777 956", icon: "globe.europe.africa.fill", accent: .gTeal),
        KontaktyLine(id: "l-4", title: "E-mail", subtitle: "Odpovíme do 2 pracovních dnů",
                     value: "podpora@example.cz", icon: "envelope.fill", accent: .gLila, kind: .mail)
    ]

    static func call(_ number: String, _ openURL: OpenURLAction) {
        let digits = number.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "tel:\(digits)") { openURL(url) }
    }
}

struct KontaktyLineRow: View {
    var line: KontaktyLine
    var body: some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: line.icon, accent: line.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(line.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                Text(line.subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            }
            Spacer(minLength: GSpacing.s)
            Text(line.value).font(.gCaptionMedium).foregroundStyle(Color.gInteractive).lineLimit(1)
        }
        .padding(.vertical, GSpacing.m)
        .contentShape(Rectangle())
    }
}

/// Small icon + text label with tight spacing.
struct KontaktyCompactLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: GSpacing.xs) {
            configuration.icon.font(.system(size: 11))
            configuration.title
        }
    }
}
