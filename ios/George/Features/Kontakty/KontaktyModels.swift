import Foundation
import CoreLocation

// Models used only by the Kontakty tab. All values are fake mock data.

struct KontaktyBanker: Hashable {
    var name: String
    var role: String
    var sender: String            // matches BankerMessage.from in MockData.json
    var phone: String
    var email: String
    var branchId: String
    var availability: String

    var initials: String {
        name.split(separator: " ").compactMap { $0.first }.prefix(2).map(String.init).joined()
    }
}

/// Opening hours of one weekday, in minutes after midnight.
struct KontaktyDayHours: Hashable {
    var open: Int
    var close: Int

    static func h(_ open: Int, _ close: Int) -> KontaktyDayHours { KontaktyDayHours(open: open * 60, close: close * 60) }

    var text: String { "\(Self.clock(open))–\(Self.clock(close))" }

    static func clock(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }
}

struct KontaktyPlace: Identifiable, Hashable {
    enum Kind: String, Hashable { case branch, atm }

    let id: String
    var name: String
    var kind: Kind
    var street: String
    var city: String
    var latitude: Double
    var longitude: Double
    /// Keyed by Calendar weekday (1 = neděle, 2 = pondělí ... 7 = sobota). Missing day = closed. Empty = nonstop.
    var hours: [Int: KontaktyDayHours]
    var services: [String]

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
    var isNonstop: Bool { hours.isEmpty }
    var address: String { "\(street), \(city)" }
    var icon: String { kind == .branch ? "building.columns.fill" : "banknote.fill" }
    var kindTitle: String { kind == .branch ? "Pobočka" : "Bankomat" }

    func isOpen(at date: Date = Date()) -> Bool {
        if isNonstop { return true }
        let cal = Calendar.current
        guard let day = hours[cal.component(.weekday, from: date)] else { return false }
        let minute = cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
        return minute >= day.open && minute < day.close
    }

    /// "Otevřeno do 17:00", "Zavřeno, otevře zítra v 9:00", "Nonstop".
    func status(at date: Date = Date()) -> String {
        if isNonstop { return "Nonstop" }
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: date)
        let minute = cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
        if let today = hours[weekday] {
            if minute >= today.open && minute < today.close { return "Otevřeno do \(KontaktyDayHours.clock(today.close))" }
            if minute < today.open { return "Zavřeno, otevře dnes v \(KontaktyDayHours.clock(today.open))" }
        }
        for offset in 1...7 {
            let wd = (weekday - 1 + offset) % 7 + 1
            if let next = hours[wd] {
                let when = offset == 1 ? "zítra" : KontaktyCalendar.weekdayLong[wd - 1]
                return "Zavřeno, otevře \(when) v \(KontaktyDayHours.clock(next.open))"
            }
        }
        return "Zavřeno"
    }

    /// Mon..Sun rows for the detail screen.
    var weekRows: [(day: String, hours: String)] {
        [2, 3, 4, 5, 6, 7, 1].map { wd in
            (KontaktyCalendar.weekdayTitle[wd - 1], isNonstop ? "Nonstop" : (hours[wd]?.text ?? "Zavřeno"))
        }
    }
}

enum KontaktyMeetingTopic: String, CaseIterable, Identifiable, Hashable {
    case hypoteka, investice, ucet, jine
    var id: String { rawValue }

    var title: String {
        switch self {
        case .hypoteka: return "Hypotéka"
        case .investice: return "Investice"
        case .ucet: return "Účet"
        case .jine: return "Jiné"
        }
    }

    var subtitle: String {
        switch self {
        case .hypoteka: return "Nová hypotéka, refinancování, fixace"
        case .investice: return "Fondy, pravidelné investování, penze"
        case .ucet: return "Tarif účtu, karty, spoření"
        case .jine: return "Cokoli dalšího, s čím potřebujete pomoct"
        }
    }

    var icon: String {
        switch self {
        case .hypoteka: return "house.fill"
        case .investice: return "chart.line.uptrend.xyaxis"
        case .ucet: return "creditcard.fill"
        case .jine: return "ellipsis.bubble.fill"
        }
    }

    var accent: String {
        switch self {
        case .hypoteka: return "stone"
        case .investice: return "forest"
        case .ucet: return "indigo"
        case .jine: return "lila"
        }
    }
}

enum KontaktyMeetingMode: String, Hashable {
    case branch, video

    var title: String { self == .branch ? "Na pobočce" : "Videohovor" }
    var icon: String { self == .branch ? "building.columns.fill" : "video.fill" }
}

struct KontaktyAppointment: Identifiable, Hashable {
    let id: String
    var topic: KontaktyMeetingTopic
    var mode: KontaktyMeetingMode
    var branchId: String?
    var date: Date
    var durationMinutes: Int = 30
    var note: String
    var addedToCalendar = false

    var endDate: Date { date.addingTimeInterval(TimeInterval(durationMinutes * 60)) }
}

struct KontaktyChatItem: Identifiable, Hashable {
    let id: String
    var thread: String
    var text: String
    var date: Date
    var outgoing: Bool
    var attachment: String?
}

struct KontaktyFAQ: Identifiable, Hashable {
    let id: String
    var question: String
    var answer: String
}

/// Czech calendar helpers (no locale guessing, George style).
enum KontaktyCalendar {
    static let weekdayShort = ["Ne", "Po", "Út", "St", "Čt", "Pá", "So"]
    static let weekdayTitle = ["Neděle", "Pondělí", "Úterý", "Středa", "Čtvrtek", "Pátek", "Sobota"]
    static let weekdayLong = ["v neděli", "v pondělí", "v úterý", "ve středu", "ve čtvrtek", "v pátek", "v sobotu"]
    static let monthGenitive = ["ledna", "února", "března", "dubna", "května", "června",
                                "července", "srpna", "září", "října", "listopadu", "prosince"]

    /// "pondělí 30. listopadu"
    static func dayTitle(_ date: Date) -> String {
        let cal = Calendar.current
        let wd = cal.component(.weekday, from: date)
        let d = cal.component(.day, from: date)
        let m = cal.component(.month, from: date)
        return "\(weekdayTitle[wd - 1].lowercased()) \(d). \(monthGenitive[m - 1])"
    }

    /// "pondělí 30. listopadu v 10:30"
    static func dateTime(_ date: Date) -> String { "\(dayTitle(date)) v \(date.gTime)" }

    /// The next `count` working days, starting tomorrow.
    static func nextWeekdays(_ count: Int, from now: Date = Date()) -> [Date] {
        let cal = Calendar.current
        var result: [Date] = []
        var day = cal.startOfDay(for: now)
        while result.count < count {
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
            let wd = cal.component(.weekday, from: day)
            if wd != 1 && wd != 7 { result.append(day) }
        }
        return result
    }

    /// Chat timestamp: "14:05" today, "Včera", otherwise "25. 11.".
    static func chatStamp(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return date.gTime }
        if cal.isDateInYesterday(date) { return "Včera" }
        return "\(cal.component(.day, from: date)). \(cal.component(.month, from: date))."
    }
}

/// "350 m", "1,2 km"
enum KontaktyDistance {
    static func format(_ meters: CLLocationDistance) -> String {
        if meters < 1000 { return "\(Int((meters / 10).rounded()) * 10) m" }
        let km = meters / 1000
        let text = km < 10 ? String(format: "%.1f", km) : String(format: "%.0f", km)
        return text.replacingOccurrences(of: ".", with: ",") + " km"
    }
}
