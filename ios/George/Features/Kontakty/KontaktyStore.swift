import Foundation
import CoreLocation
import Observation

/// State of the Kontakty tab: banker, branches, appointments, sent chat messages and banker replies.
/// Incoming messages live in BankStore.messages so unread counts stay in one place.
@MainActor
@Observable
final class KontaktyStore {
    static let shared = KontaktyStore()

    let banker: KontaktyBanker
    let places: [KontaktyPlace]
    let faq: [KontaktyFAQ]
    /// Fallback position when location is off or outside Prague (Muzeum, Praha 1).
    let mockOrigin = CLLocation(latitude: 50.0794, longitude: 14.4302)

    var sent: [KontaktyChatItem]
    var appointments: [KontaktyAppointment] = []
    var typingThreads: Set<String> = []
    var openThread: String?

    init() {
        banker = KontaktyBanker(name: "Petra Horáková", role: "Osobní bankéřka",
                                sender: "Petra Horáková, vaše bankéřka",
                                phone: "+420 956 712 345", email: "petra.horakova@example.cz",
                                branchId: "b-1", availability: "Dostupná Po–Pá 9:00–17:00")
        places = Self.seedPlaces
        faq = Self.seedFAQ
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let twoDaysAgo = cal.date(byAdding: .hour, value: 18, to: cal.date(byAdding: .day, value: -2, to: today) ?? today) ?? today
        sent = [
            KontaktyChatItem(id: "s-seed-1", thread: banker.sender,
                             text: "Dobrý den, paní Horáková, chtěla bych začít spořit na dovolenou. Co byste mi doporučila?",
                             date: twoDaysAgo, outgoing: true, attachment: nil)
        ]
    }

    // MARK: Places

    var bankerBranch: KontaktyPlace? { place(banker.branchId) }
    var branches: [KontaktyPlace] { places.filter { $0.kind == .branch } }

    func place(_ id: String?) -> KontaktyPlace? { places.first { $0.id == id } }

    /// Real position when it is in Prague, otherwise the mock one (so distances always look sensible).
    func origin(_ userLocation: CLLocation?) -> CLLocation {
        if let userLocation, userLocation.distance(from: mockOrigin) < 40_000 { return userLocation }
        return mockOrigin
    }

    func sorted(_ items: [KontaktyPlace], from origin: CLLocation) -> [KontaktyPlace] {
        items.sorted { $0.location.distance(from: origin) < $1.location.distance(from: origin) }
    }

    // MARK: Chat

    /// Thread ids are BankerMessage.from values. The banker thread is always first, even when empty.
    func threads(in store: BankStore) -> [String] {
        var result = [banker.sender]
        for m in store.messages.sorted(by: { $0.date > $1.date }) where !result.contains(m.from) {
            result.append(m.from)
        }
        return result
    }

    func items(thread: String, in store: BankStore) -> [KontaktyChatItem] {
        let incoming = store.messages.filter { $0.from == thread }.map {
            KontaktyChatItem(id: $0.id, thread: thread, text: $0.text, date: $0.date, outgoing: false, attachment: nil)
        }
        return (incoming + sent.filter { $0.thread == thread }).sorted { $0.date < $1.date }
    }

    func canReply(thread: String) -> Bool { thread == banker.sender }

    /// Appends the message right away, then the banker starts typing and answers after a short delay.
    func send(_ text: String, attachment: String? = nil, thread: String, store: BankStore) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || attachment != nil else { return }
        sent.append(KontaktyChatItem(id: "s-\(UUID().uuidString.prefix(8))", thread: thread, text: trimmed,
                                     date: Date(), outgoing: true, attachment: attachment))
        let answer = Self.reply(to: trimmed, hasAttachment: attachment != nil)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            typingThreads.insert(thread)
            try? await Task.sleep(for: .milliseconds(1800))
            typingThreads.remove(thread)
            store.receiveKontaktyMessage(from: thread, text: answer, unread: openThread != thread)
        }
    }

    static func reply(to text: String, hasAttachment: Bool) -> String {
        let t = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ"))
        func has(_ keys: String...) -> Bool { keys.contains { t.contains($0) } }

        if has("kart") {
            return "Rozumím. Kartu si můžete hned dočasně zablokovat v sekci Karty, zablokování je okamžité. Pokud jste ji ztratila, zavolejte prosím na 800 207 207, linka funguje nonstop. Mám vám rovnou objednat novou kartu?"
        }
        if has("hypot", "nemovit", "byt ", "refinanc") {
            return "S hypotékou vám ráda pomůžu. Pro nabídku budu potřebovat orientační cenu nemovitosti a výši vlastních zdrojů. Nejrychlejší bude krátká schůzka, termín si vyberete přes Sjednat schůzku."
        }
        if has("ucet", "uctu", "uctem", "vypis", "tarif") {
            return "K účtu: výpisy najdete v detailu účtu v sekci Výpisy. Pokud chcete změnit tarif nebo založit další účet, připravím vám to a vy to jen potvrdíte v aplikaci."
        }
        if has("spor", "obalk") {
            return "Na dovolenou doporučuji spořicí obálku s pravidelným převodem po výplatě. Peníze máte stále k dispozici a vidíte, kolik vám chybí do cíle. Mám vám ji připravit?"
        }
        if has("invest", "fond", "akci") {
            return "Investovat můžete už od 500 Kč měsíčně. Ráda s vámi projdu váš investiční profil a podle něj vybereme vhodný fond. Hodí se vám krátký videohovor?"
        }
        if has("schuz", "termin", "sejit", "potkat") {
            return "Určitě, ráda se s vámi sejdu. Volný termín si vyberte přes Sjednat schůzku na stránce Kontakty, potvrzení vám přijde sem do zpráv."
        }
        if has("dekuj", "diky", "dik") {
            return "Rádo se stalo. Kdybyste cokoli potřebovala, jsem tu pro vás."
        }
        if hasAttachment {
            return "Děkuji, dokument jsem obdržela. Projdu ho a do konce dne se vám ozvu."
        }
        if has("dobry den", "ahoj", "zdravim") {
            return "Dobrý den, děkuji za zprávu. S čím vám mohu pomoci?"
        }
        return "Děkuji za zprávu. Podívám se na to a do konce dne se vám ozvu. Pokud spěcháte, zavolejte mi na +420 956 712 345."
    }

    // MARK: Appointments

    func book(_ appointment: KontaktyAppointment, store: BankStore) {
        appointments.append(appointment)
        appointments.sort { $0.date < $1.date }
        let place = appointment.mode == .branch ? (self.place(appointment.branchId)?.name ?? "na pobočce") : "videohovor"
        let text = appointment.mode == .branch
            ? "Dobrý den, potvrzuji naši schůzku (\(appointment.topic.title)) \(KontaktyCalendar.dateTime(appointment.date)), \(place). Těším se na vás."
            : "Dobrý den, potvrzuji náš videohovor (\(appointment.topic.title)) \(KontaktyCalendar.dateTime(appointment.date)). Odkaz na připojení vám pošlu 15 minut předem sem do zpráv."
        let thread = banker.sender
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            store.receiveKontaktyMessage(from: thread, text: text, unread: openThread != thread)
        }
    }

    func cancel(_ id: String) { appointments.removeAll { $0.id == id } }

    func markAddedToCalendar(_ id: String) {
        if let i = appointments.firstIndex(where: { $0.id == id }) { appointments[i].addedToCalendar = true }
    }

    /// Deterministic fake availability: about every fourth slot is already taken.
    func isTaken(day: Date, minutes: Int) -> Bool {
        let cal = Calendar.current
        let seed = cal.component(.day, from: day) * 31 + cal.component(.month, from: day) * 7 + minutes / 30
        if appointments.contains(where: { cal.isDate($0.date, inSameDayAs: day) &&
            cal.component(.hour, from: $0.date) * 60 + cal.component(.minute, from: $0.date) == minutes }) { return true }
        return seed % 4 == 1
    }

    static let slotMinutes: [Int] = Array(stride(from: 9 * 60, through: 16 * 60 + 30, by: 30))

    // MARK: Seed data (fake)

    private static let weekdays: [Int: KontaktyDayHours] = [2: .h(9, 17), 3: .h(9, 17), 4: .h(9, 18), 5: .h(9, 17), 6: .h(9, 16)]
    private static let withSaturday: [Int: KontaktyDayHours] = weekdays.merging([7: .h(9, 12)]) { a, _ in a }
    private static let branchServices = ["Hotovostní vklady a výběry", "Hypotéky a úvěry", "Investiční poradenství", "Bezbariérový přístup"]

    private static let seedPlaces: [KontaktyPlace] = [
        KontaktyPlace(id: "b-1", name: "Praha 1, Václavské náměstí", kind: .branch, street: "Václavské náměstí 16",
                      city: "110 00 Praha 1", latitude: 50.0817, longitude: 14.4262, hours: weekdays, services: branchServices),
        KontaktyPlace(id: "b-2", name: "Praha 2, náměstí Míru", kind: .branch, street: "náměstí Míru 9",
                      city: "120 00 Praha 2", latitude: 50.0753, longitude: 14.4374, hours: weekdays,
                      services: ["Hotovostní vklady a výběry", "Hypotéky a úvěry", "Bezbariérový přístup"]),
        KontaktyPlace(id: "b-3", name: "Praha 3, Jiřího z Poděbrad", kind: .branch, street: "Vinohradská 98",
                      city: "130 00 Praha 3", latitude: 50.0776, longitude: 14.4497, hours: weekdays,
                      services: ["Hotovostní vklady a výběry", "Investiční poradenství"]),
        KontaktyPlace(id: "b-4", name: "Praha 5, Anděl", kind: .branch, street: "Nádražní 23",
                      city: "150 00 Praha 5", latitude: 50.0706, longitude: 14.4039, hours: withSaturday,
                      services: branchServices + ["Otevřeno i v sobotu"]),
        KontaktyPlace(id: "b-5", name: "Praha 7, Holešovice", kind: .branch, street: "Dukelských hrdinů 12",
                      city: "170 00 Praha 7", latitude: 50.1006, longitude: 14.4322, hours: weekdays,
                      services: ["Hotovostní vklady a výběry", "Hypotéky a úvěry"]),
        KontaktyPlace(id: "b-6", name: "Praha 6, Dejvická", kind: .branch, street: "Dejvická 30",
                      city: "160 00 Praha 6", latitude: 50.1004, longitude: 14.3924, hours: weekdays,
                      services: ["Hotovostní vklady a výběry", "Investiční poradenství", "Bezbariérový přístup"]),
        KontaktyPlace(id: "b-7", name: "Praha 8, Karlín", kind: .branch, street: "Křižíkova 40",
                      city: "186 00 Praha 8", latitude: 50.0925, longitude: 14.4508, hours: weekdays,
                      services: ["Hotovostní vklady a výběry", "Hypotéky a úvěry", "Firemní klienti"]),
        KontaktyPlace(id: "b-8", name: "Praha 4, Budějovická", kind: .branch, street: "Budějovická 5",
                      city: "140 00 Praha 4", latitude: 50.0443, longitude: 14.4486, hours: withSaturday,
                      services: branchServices + ["Otevřeno i v sobotu"]),
        KontaktyPlace(id: "a-1", name: "Bankomat Muzeum", kind: .atm, street: "Václavské náměstí 68",
                      city: "110 00 Praha 1", latitude: 50.0796, longitude: 14.4298, hours: [:],
                      services: ["Výběr hotovosti", "Bezkontaktní výběr"]),
        KontaktyPlace(id: "a-2", name: "Bankomat Hlavní nádraží", kind: .atm, street: "Wilsonova 8",
                      city: "120 00 Praha 2", latitude: 50.0831, longitude: 14.4352, hours: [:],
                      services: ["Výběr hotovosti", "Bezkontaktní výběr", "Výběr v EUR"]),
        KontaktyPlace(id: "a-3", name: "Vkladomat náměstí Republiky", kind: .atm, street: "náměstí Republiky 1",
                      city: "110 00 Praha 1", latitude: 50.0891, longitude: 14.4290, hours: [:],
                      services: ["Výběr hotovosti", "Vklad hotovosti", "Bezkontaktní výběr"]),
        KontaktyPlace(id: "a-4", name: "Bankomat Florenc", kind: .atm, street: "Křižíkova 2",
                      city: "186 00 Praha 8", latitude: 50.0903, longitude: 14.4395, hours: [:],
                      services: ["Výběr hotovosti"]),
        KontaktyPlace(id: "a-5", name: "Vkladomat Karlovo náměstí", kind: .atm, street: "Karlovo náměstí 10",
                      city: "120 00 Praha 2", latitude: 50.0755, longitude: 14.4189, hours: [:],
                      services: ["Výběr hotovosti", "Vklad hotovosti"]),
        KontaktyPlace(id: "a-6", name: "Bankomat Smíchovské nádraží", kind: .atm, street: "Nádražní 1",
                      city: "150 00 Praha 5", latitude: 50.0615, longitude: 14.4089, hours: [:],
                      services: ["Výběr hotovosti", "Bezkontaktní výběr"]),
        KontaktyPlace(id: "a-7", name: "Bankomat Nádraží Holešovice", kind: .atm, street: "Partyzánská 1",
                      city: "170 00 Praha 7", latitude: 50.1094, longitude: 14.4401, hours: [:],
                      services: ["Výběr hotovosti"]),
        KontaktyPlace(id: "a-8", name: "Bankomat Letiště, Terminál 2", kind: .atm, street: "Aviatická 1",
                      city: "161 00 Praha 6", latitude: 50.1071, longitude: 14.2701, hours: [:],
                      services: ["Výběr hotovosti", "Výběr v EUR", "Bezkontaktní výběr"])
    ]

    private static let seedFAQ: [KontaktyFAQ] = [
        KontaktyFAQ(id: "f-1", question: "Ztratila jsem kartu. Co mám udělat?",
                    answer: "Kartu hned dočasně zablokujte v aplikaci v sekci Karty. Pokud ji nenajdete, zavolejte na linku pro ztrátu karty, která funguje nonstop, a kartu zablokujeme trvale. Novou kartu vám pošleme poštou."),
        KontaktyFAQ(id: "f-2", question: "Jak si sjednám schůzku s bankéřem?",
                    answer: "Na této stránce klepněte na Sjednat schůzku, vyberte téma, pobočku nebo videohovor a volný termín. Potvrzení vám přijde do Zpráv s bankéřem."),
        KontaktyFAQ(id: "f-3", question: "Kde najdu výpis z účtu?",
                    answer: "Otevřete detail účtu na Přehledu a přejděte do sekce Výpisy. Výpisy si můžete stáhnout jako PDF."),
        KontaktyFAQ(id: "f-4", question: "Jak změním limit karty?",
                    answer: "V detailu karty zvolte Limity. Denní limit pro výběry a platby změníte posuvníkem a změna platí okamžitě."),
        KontaktyFAQ(id: "f-5", question: "Přišla mi podezřelá SMS nebo e-mail. Co s tím?",
                    answer: "Na odkazy neklikejte a nikomu nesdělujte PIN ani přihlašovací údaje. Banka po vás tyto údaje nikdy nechce. Zprávu nahlaste na klientské lince."),
        KontaktyFAQ(id: "f-6", question: "Mohu bankéři poslat dokument?",
                    answer: "Ano. Ve Zprávách s bankéřem klepněte na sponku a přiložte fotografii nebo dokument. Bankéř ho uvidí hned po odeslání.")
    ]
}
