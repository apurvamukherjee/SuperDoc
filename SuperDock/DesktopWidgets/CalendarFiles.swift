import Foundation

/// The next two days of events (Up Next, Agenda), written by the app from EventKit.
struct CalendarFile: Codable, Equatable, Sendable {
    struct Event: Codable, Equatable, Identifiable, Sendable {
        var id: String
        var title: String
        var start: Date
        var end: Date
        var isAllDay: Bool
        var location: String?
        /// A Zoom, Meet or Teams link found in the event (`JoinLink`).
        var join: URL?
        /// "#RRGGBB" of the event's calendar.
        var color: String
    }

    /// Sorted by start: events that haven't ended, up to 48 hours ahead.
    var events: [Event] = []

    /// What's on now, or next. All-day events are left out: they'd always be "now".
    func upNext(at now: Date) -> Event? {
        events.first { !$0.isAllDay && $0.end > now }
    }

    /// Events still to come or under way on `now`'s day and the `extraDays` after it.
    func agenda(at now: Date, extraDays: Int, calendar: Calendar = .current) -> [Event] {
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: extraDays + 1, to: start) else { return [] }
        return events.filter { $0.end > now && $0.start < end }
    }
}

/// Finds the link a "Join" button opens.
enum JoinLink {
    private static let patterns = [
        #"https://[A-Za-z0-9.-]*zoom\.us/j/[^\s<>"]+"#,
        #"https://meet\.google\.com/[a-z]{3}-[a-z]{4}-[a-z]{3}"#,
        #"https://teams\.microsoft\.com/l/meetup-join/[^\s<>"]+"#
    ]

    /// The first Zoom, Meet or Teams link in the event's URL, location or notes, in that order.
    static func find(in texts: [String?]) -> URL? {
        for text in texts.compactMap(\.self) {
            for pattern in patterns {
                if let range = text.range(of: pattern, options: .regularExpression) {
                    return URL(string: String(text[range]))
                }
            }
        }
        return nil
    }
}

struct RemindersFile: Codable, Equatable, Sendable {
    struct List: Codable, Equatable, Identifiable, Sendable {
        var id: String
        var title: String
        var color: String
    }

    struct Item: Codable, Equatable, Identifiable, Sendable {
        var id: String
        var listID: String
        var title: String
        var due: Date?
    }

    var lists: [List] = []
    /// Incomplete reminders, dated ones first, soonest due first.
    var items: [Item] = []

    /// One list's items, or every list's when none is chosen.
    func items(in listID: String?) -> [Item] {
        guard let listID else { return items }
        return items.filter { $0.listID == listID }
    }
}

/// Only names and month/day are kept (spec §6.1).
struct BirthdaysFile: Codable, Equatable, Sendable {
    struct Person: Codable, Equatable, Sendable {
        var name: String
        var month: Int
        var day: Int
    }

    var people: [Person] = []

    /// The next `limit` birthdays from `now`'s day (today's included), with the day each falls on.
    func upcoming(from now: Date, limit: Int, calendar: Calendar = .current) -> [(person: Person, date: Date)] {
        let today = calendar.startOfDay(for: now)
        let dated = people.compactMap { person -> (person: Person, date: Date)? in
            let birthday = DateComponents(month: person.month, day: person.day)
            return calendar.nextDate(after: today.addingTimeInterval(-1), matching: birthday, matchingPolicy: .nextTime)
                .map { (person, $0) }
        }
        return Array(dated.sorted { $0.date < $1.date }.prefix(limit))
    }
}

enum DayCount {
    /// Midnights between `now`'s day and `date`'s: 1 for tomorrow, negative once it's past.
    static func days(until date: Date, from now: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
    }
}

/// The Time-Zone Planner's bars: each city's working hours, drawn on the user's own day (0–24 h).
enum TimeZonePlanner {
    /// Spans of `home`'s day (hours from its midnight) when it's between `startHour` and `endHour` in `zone`. A city far
    /// enough away has two: the end of one working day and the start of the next.
    static func workingSpans(in zone: TimeZone, home: TimeZone, at now: Date, startHour: Double = 9,
                             endHour: Double = 18) -> [Range<Double>] {
        var homeCalendar = Calendar(identifier: .gregorian)
        homeCalendar.timeZone = home
        var zoneCalendar = Calendar(identifier: .gregorian)
        zoneCalendar.timeZone = zone
        let dayStart = homeCalendar.startOfDay(for: now)
        return (-1...1).compactMap { offset -> Range<Double>? in
            guard let day = zoneCalendar.date(byAdding: .day, value: offset, to: zoneCalendar.startOfDay(for: dayStart)) else {
                return nil
            }
            let start = day.addingTimeInterval(startHour * 3600).timeIntervalSince(dayStart) / 3600
            let end = day.addingTimeInterval(endHour * 3600).timeIntervalSince(dayStart) / 3600
            let lower = max(start, 0)
            let upper = min(end, 24)
            return lower < upper ? lower..<upper : nil
        }
    }

    /// Where `date` falls on `home`'s day, in hours.
    static func hour(of date: Date, home: TimeZone) -> Double {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = home
        return date.timeIntervalSince(calendar.startOfDay(for: date)) / 3600
    }
}
