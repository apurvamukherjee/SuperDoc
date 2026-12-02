import Foundation

enum WeekDays {
    /// `TrackerState.dayKey`s of the `count` days ending on `now`'s day, oldest first.
    static func keys(endingOn now: Date, count: Int = 7, calendar: Calendar = .current) -> [String] {
        let today = calendar.startOfDay(for: now)
        return (0..<count).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: today).map { TrackerState.dayKey(for: $0, timeZone: calendar.timeZone) }
        }
    }
}

/// Mood, 1 (low) to 5, per day.
struct MoodLog: Codable, Equatable, Sendable {
    var days: [String: Int] = [:]

    func mood(on day: String) -> Int? { days[day] }

    mutating func set(_ mood: Int, on day: String) {
        days[day] = min(max(mood, 1), 5)
        days = days.keepingNewest(60)
    }
}

/// Habit names done, per day. Names come from Edit Widget, so renaming a habit starts it afresh.
struct HabitLog: Codable, Equatable, Sendable {
    var days: [String: [String]] = [:]

    func isDone(_ habit: String, on day: String) -> Bool { days[day]?.contains(habit) ?? false }

    mutating func toggle(_ habit: String, on day: String) {
        var done = days[day] ?? []
        if let index = done.firstIndex(of: habit) { done.remove(at: index) } else { done.append(habit) }
        days[day] = done.isEmpty ? nil : done
        days = days.keepingNewest(60)
    }

    /// Days in a row up to today, or up to yesterday while today isn't done yet (so a streak doesn't vanish at midnight).
    func streak(_ habit: String, endingOn now: Date, calendar: Calendar = .current) -> Int {
        let keys = WeekDays.keys(endingOn: now, count: 60, calendar: calendar).reversed()
        let counted = isDone(habit, on: keys.first ?? "") ? Array(keys) : Array(keys.dropFirst())
        return counted.prefix { isDone(habit, on: $0) }.count
    }
}

/// Today's three priorities. Typed in the app (Top3Editor); ticked on the widget. A new day starts empty.
struct Top3State: Codable, Equatable, Sendable {
    struct Item: Codable, Equatable, Sendable {
        var title: String
        var done = false
    }

    var day = ""
    var items: [Item] = []

    func today(_ key: String) -> [Item] { day == key ? items : [] }

    /// Keeps the tick of any title that was already there.
    mutating func set(_ titles: [String], on key: String) {
        let before = today(key)
        items = titles.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.prefix(3).map { title in
            Item(title: title, done: before.first { $0.title == title }?.done ?? false)
        }
        day = key
    }

    mutating func toggle(_ index: Int, on key: String) {
        guard day == key, items.indices.contains(index) else { return }
        items[index].done.toggle()
    }
}

struct FocusDay: Identifiable, Equatable, Sendable {
    var day: Date
    var sessions: Int

    var id: Date { day }
}

extension TrackerState {
    /// Pomodoros finished on each of the 7 days ending on `now`'s day, oldest first.
    func focusWeek(endingOn now: Date, calendar: Calendar = .current) -> [FocusDay] {
        let today = calendar.startOfDay(for: now)
        return (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map { day in
            FocusDay(day: day, sessions: focusSessions.filter { calendar.isDate($0, inSameDayAs: day) }.count)
        }
    }
}

enum BreakKind: String, Codable, Sendable, CaseIterable {
    case stretch, eyes, walk

    var title: String {
        switch self {
        case .stretch: String(localized: "Stretch")
        case .eyes: String(localized: "Eye rest")
        case .walk: String(localized: "Walk")
        }
    }

    var prompt: String {
        switch self {
        case .stretch: String(localized: "Time to stand up and stretch.")
        case .eyes: String(localized: "Look at something 20 feet away for 20 seconds.")
        case .walk: String(localized: "Time for a short walk.")
        }
    }

    var symbol: String {
        switch self {
        case .stretch: "figure.flexibility"
        case .eyes: "eye"
        case .walk: "figure.walk"
        }
    }
}

/// Break Reminder: on while `anchor` is set; a break every `interval` minutes from it. Skip moves the anchor to now.
struct BreakState: Codable, Equatable, Sendable {
    var interval: Double = 50
    var anchor: Date?
    var kind = BreakKind.stretch

    func next(after now: Date) -> Date? {
        guard let anchor else { return nil }
        let step = max(interval, 1) * 60
        let passed = max(0, (now.timeIntervalSince(anchor) / step).rounded(.down))
        return anchor.addingTimeInterval((passed + 1) * step)
    }
}

/// Minutes per app per day, the last 30 days. Stays on this Mac (spec §6.1).
struct AppTimeLog: Codable, Equatable, Sendable {
    var days: [String: [String: Int]] = [:]

    mutating func add(_ app: String, on day: String) {
        days[day, default: [:]][app, default: 0] += 1
        days = days.keepingNewest(30)
    }

    func top(on day: String, limit: Int) -> [(app: String, minutes: Int)] {
        (days[day] ?? [:]).sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(limit).map { ($0.key, $0.value) }
    }

    func total(on day: String) -> Int { (days[day] ?? [:]).values.reduce(0, +) }
}

/// The Shortcuts the user has, from `shortcuts list` (the widget can't run that).
struct ShortcutsFile: Codable, Equatable, Sendable {
    var names: [String] = []

    static func parse(_ output: String) -> Self {
        Self(names: output.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    }
}

/// Favorite Contacts, picked in Settings. `image` is a file name in the widgets' Images folder.
struct ContactsFile: Codable, Equatable, Sendable {
    struct Person: Codable, Equatable, Identifiable, Sendable {
        var id: String
        var name: String
        var phone: String?
        var email: String?
        var image: String?
    }

    var people: [Person] = []

    struct Links {
        var call: URL?
        var video: URL?
        var message: URL?
    }

    /// Call and Message need a number; FaceTime takes a number or an email.
    static func links(for person: Person) -> Links {
        let number = person.phone.map { $0.filter { "+0123456789".contains($0) } }.flatMap { $0.isEmpty ? nil : $0 }
        let handle = number ?? person.email
        return Links(call: number.flatMap { URL(string: "tel:\($0)") }, video: handle.flatMap { URL(string: "facetime:\($0)") },
                     message: number.flatMap { URL(string: "sms:\($0)") })
    }
}
