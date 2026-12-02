import Foundation

/// Timeline entry dates. WidgetKit reloads a timeline once its last entry's date has passed (`.atEnd`), so the last
/// date returned is also when the widget next reads its data.
enum EntryDates {
    /// `count` dates a minute apart, from the start of the current minute.
    static func minutes(from now: Date, count: Int) -> [Date] {
        let start = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        return (0..<count).map { start.addingTimeInterval(Double($0) * 60) }
    }

    /// Now, then the next `count` midnights.
    static func days(from now: Date, count: Int, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return [now] + (1...count).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    /// Now and `minutes` later: for data that doesn't move with the clock.
    static func refresh(from now: Date, after minutes: Double) -> [Date] {
        [now, now.addingTimeInterval(minutes * 60)]
    }

    /// Now and the next midnight, when daily counts start again.
    static func untilMidnight(from now: Date, calendar: Calendar = .current) -> [Date] {
        days(from: now, count: 1, calendar: calendar)
    }

    /// A running countdown: each minute until `end` (the ring moves; the system draws the seconds), `end` itself for
    /// the done state, then a day later. Idle or finished: now and a day later.
    static func countdown(from now: Date, until end: Date?) -> [Date] {
        guard let end, end > now else { return refresh(from: now, after: 24 * 60) }
        let steps = minutes(from: now, count: Int(end.timeIntervalSince(now) / 60) + 1).filter { $0 < end }
        return [now] + steps.dropFirst() + [end, end.addingTimeInterval(86_400)]
    }
}
