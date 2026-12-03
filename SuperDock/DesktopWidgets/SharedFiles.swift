import Foundation

/// The files the app and the desktop widgets share. The sandboxed widget extension may write only inside `folder`
/// (`SuperDockWidgets.entitlements`), so this is where anything a widget changes lives. Spelled from the real home
/// folder for the same reason as `DesktopWidgetFiles`.
enum SharedFiles {
    enum Name: String, CaseIterable {
        case trackers = "trackers.json"
        case note = "notes.json"
        case todos = "todos.json"
        case toys = "toys.json"
        case prefs = "widget-settings.json"
        case weather = "weather.json"
        // Written by the app for app-fed widgets (AppFedFiles.swift), except stack-wants, which widgets write.
        case alive = "alive.json"
        case systemHistory = "system-history.json"
        case nowPlaying = "now-playing.json"
        case wifi = "wifi.json"
        case stack = "stack.json"
        case stackWants = "stack-wants.json"
        case apps = "apps.json"
        case ports = "ports.json"
        case git = "git.json"
        // Part 3. Written by the app, except mood, habits, top3 and breaks, which widgets write too.
        case permissions = "permissions.json"
        case calendar = "calendar.json"
        case reminders = "reminders.json"
        case birthdays = "birthdays.json"
        case contacts = "contacts.json"
        case mood = "mood.json"
        case habits = "habits.json"
        case top3 = "top3.json"
        case breaks = "breaks.json"
        case appTime = "app-time.json"
        case shortcuts = "shortcuts.json"
        case healthExport = "health.json"
        case healthManual = "health-manual.json"
        case photos = "photos.json"
        case devices = "devices.json"
        case keys = "keys.json"
        case fetchCache = "fetch-cache.json"
    }

    static let folder = DesktopWidgetFiles.support.appending(path: "Widgets", directoryHint: .isDirectory)
    static let commands = folder.appending(path: "Commands", directoryHint: .isDirectory)
    /// Artwork, file thumbnails and app icons for app-fed widgets.
    static let images = folder.appending(path: "Images", directoryHint: .isDirectory)

    static func url(_ name: Name, in base: URL = SharedFiles.folder) -> URL {
        base.appending(path: name.rawValue)
    }

    /// Load (or start from `empty`), change, save: how the app and the widgets both change a shared file.
    /// ponytail: last writer wins on a simultaneous bar and widget tap; use NSFileCoordinator if that ever loses a tap.
    @discardableResult
    static func update<Value: Codable>(_ name: Name, empty: Value, in base: URL = SharedFiles.folder,
                                       _ change: (inout Value) -> Void) -> Value {
        let file = url(name, in: base)
        var value = JSONFile.load(Value.self, from: file) ?? empty
        change(&value)
        JSONFile.save(value, to: file)
        return value
    }
}

extension Dictionary where Key == String {
    /// The `limit` newest entries of a log keyed by `TrackerState.dayKey` (day keys sort as dates).
    func keepingNewest(_ limit: Int) -> Self {
        guard count > limit else { return self }
        let keep = Set(keys.sorted().suffix(limit))
        return filter { keep.contains($0.key) }
    }
}

/// Water, stopwatch and countdowns, shared by the bar tiles and the desktop widgets.
struct TrackerState: Codable, Equatable, Sendable {
    struct Water: Codable, Equatable, Sendable {
        /// `TrackerState.dayKey` of the day `count` belongs to.
        var day = ""
        var count = 0
        /// Earlier days' counts, the last 14 (Water's medium size shows a week).
        var history: [String: Int] = [:]

        func glasses(on key: String) -> Int { key == day ? count : history[key] ?? 0 }

        mutating func add(on today: String) {
            if day != today, !day.isEmpty {
                history[day] = count
                history = history.keepingNewest(14)
            }
            count = glasses(on: today) + 1
            day = today
        }
    }

    struct Stopwatch: Codable, Equatable, Sendable {
        /// nil while stopped.
        var start: Date?
        /// Seconds from earlier runs.
        var banked: TimeInterval = 0
        /// Elapsed time when the current lap began.
        var lapMark: TimeInterval = 0
        var lastLap: TimeInterval = 0
        var laps = 0

        func elapsed(at date: Date) -> TimeInterval {
            banked + (start.map { date.timeIntervalSince($0) } ?? 0)
        }

        mutating func toggle(at date: Date) {
            if let start {
                banked += date.timeIntervalSince(start)
                self.start = nil
            } else {
                start = date
            }
        }

        mutating func takeLap(at date: Date) {
            let now = elapsed(at: date)
            lastLap = now - lapMark
            lapMark = now
            laps += 1
        }
    }

    var water = Water()
    var stopwatch = Stopwatch()
    /// Bar widget id ("productivity.pomodoro") → when its countdown ends.
    var countdownEnds: [String: Date] = [:]
    /// When each finished Pomodoro ended, the last 60 days (Focus Stats). Logged by whoever sees it finish first: the
    /// tap that clears it, or the app's minute beat.
    var focusSessions: [Date] = []

    static let pomodoroID = "productivity.pomodoro"

    mutating func recordFinishedPomodoro(at now: Date) {
        guard let end = countdownEnds[Self.pomodoroID], end <= now, !focusSessions.contains(end) else { return }
        focusSessions = focusSessions.filter { now.timeIntervalSince($0) < 60 * 86_400 } + [end]
    }

    /// The bar's tap rule: idle starts the countdown; running or finished clears it.
    mutating func toggleCountdown(_ id: String, minutes: Double, at now: Date) {
        recordFinishedPomodoro(at: now)
        countdownEnds[id] = countdownEnds[id] == nil ? now.addingTimeInterval(minutes * 60) : nil
    }

    /// "2026-12-01" in the user's time zone. The bar used UTC before 1.2, which rolled water over at 05:30 in India.
    static func dayKey(for date: Date, timeZone: TimeZone = .current) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day())
    }
}

struct NoteState: Codable, Equatable, Sendable {
    var text = ""
    var edited: Date?
}

struct TodoState: Codable, Equatable, Sendable {
    /// Same shape as the bar's pre-1.2 `[{id, title}]`, so migrated lists decode unchanged.
    struct Todo: Codable, Equatable, Identifiable, Sendable {
        var id = UUID()
        var title: String
    }

    var items: [Todo] = []

    mutating func complete(_ id: UUID) {
        items.removeAll { $0.id == id }
    }
}

/// The widgets that throw or generate something.
enum Toy: String, Codable, Sendable {
    case dice, coin, eightBall, uuid, password
}

/// The last throw and the last copy, so a widget redraw shows the same result. Passwords are never written down.
struct ToyState: Codable, Equatable, Sendable {
    struct Copied: Codable, Equatable, Sendable {
        var toy: Toy
        var date: Date
    }

    var die: Int?
    var heads: Bool?
    /// Index into `EightBallWidget.answers`.
    var answer: Int?
    var rolls = 0
    /// The UUID last copied, shown on the medium UUID widget.
    var uuid: String?
    var copied: Copied?

    mutating func roll(_ toy: Toy, sides: Int, answers: Int, using generator: inout some RandomNumberGenerator) {
        switch toy {
        case .dice: die = Int.random(in: 1...max(sides, 2), using: &generator)
        case .coin: heads = Bool.random(using: &generator)
        case .eightBall: answer = Int.random(in: 0..<max(answers, 1), using: &generator)
        case .uuid, .password: return   // copied, not thrown
        }
        rolls += 1
    }
}

/// What desktop widgets can't ask for themselves (WidgetKit has no text input or folder picker), set in Settings →
/// Appearance → Desktop widget data.
struct DesktopWidgetPrefs: Codable, Equatable, Sendable {
    static var defaultUnit: WeatherService.Unit { Locale.current.measurementSystem == .us ? .fahrenheit : .celsius }

    var place: WeatherService.Place?
    var unit = DesktopWidgetPrefs.defaultUnit
    /// The repositories Git Status widgets pick from (Edit Widget); the first is the default.
    var gitRepositories: [String] = []
    /// Contact identifiers for Favorite Contacts, in order.
    var favoriteContacts: [String] = []
    var stepGoal = 10_000
    /// The folders Photo Frame widgets pick from (Edit Widget); the first is the default.
    var photoFolders: [String] = []

    private enum CodingKeys: String, CodingKey {
        case place, unit, gitRepositories, favoriteContacts, stepGoal, photoFolders
        // 1.2's single values, read once into the lists.
        case gitRepository, photoFolder
    }
}

// Decoders that fall back to defaults, so a file written by an older or newer SuperDock still loads. They live in
// extensions to keep the memberwise initialisers.

extension TrackerState {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        water = try values.decodeIfPresent(Water.self, forKey: .water) ?? Water()
        stopwatch = try values.decodeIfPresent(Stopwatch.self, forKey: .stopwatch) ?? Stopwatch()
        countdownEnds = try values.decodeIfPresent([String: Date].self, forKey: .countdownEnds) ?? [:]
        focusSessions = try values.decodeIfPresent([Date].self, forKey: .focusSessions) ?? []
    }
}

extension TrackerState.Water {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        day = try values.decodeIfPresent(String.self, forKey: .day) ?? ""
        count = try values.decodeIfPresent(Int.self, forKey: .count) ?? 0
        history = try values.decodeIfPresent([String: Int].self, forKey: .history) ?? [:]
    }
}

extension TrackerState.Stopwatch {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        start = try values.decodeIfPresent(Date.self, forKey: .start)
        banked = try values.decodeIfPresent(TimeInterval.self, forKey: .banked) ?? 0
        lapMark = try values.decodeIfPresent(TimeInterval.self, forKey: .lapMark) ?? 0
        lastLap = try values.decodeIfPresent(TimeInterval.self, forKey: .lastLap) ?? 0
        laps = try values.decodeIfPresent(Int.self, forKey: .laps) ?? 0
    }
}

extension NoteState {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        text = try values.decodeIfPresent(String.self, forKey: .text) ?? ""
        edited = try values.decodeIfPresent(Date.self, forKey: .edited)
    }
}

extension TodoState {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        items = try values.decodeIfPresent([Todo].self, forKey: .items) ?? []
    }
}

extension TodoState.Todo {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try values.decodeIfPresent(String.self, forKey: .title) ?? ""
    }
}

extension ToyState {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        die = try values.decodeIfPresent(Int.self, forKey: .die)
        heads = try values.decodeIfPresent(Bool.self, forKey: .heads)
        answer = try values.decodeIfPresent(Int.self, forKey: .answer)
        rolls = try values.decodeIfPresent(Int.self, forKey: .rolls) ?? 0
        uuid = try values.decodeIfPresent(String.self, forKey: .uuid)
        copied = try values.decodeIfPresent(Copied.self, forKey: .copied)
    }
}

extension DesktopWidgetPrefs {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        place = try values.decodeIfPresent(WeatherService.Place.self, forKey: .place)
        unit = try values.decodeIfPresent(WeatherService.Unit.self, forKey: .unit) ?? Self.defaultUnit
        gitRepositories = try values.decodeIfPresent([String].self, forKey: .gitRepositories)
            ?? Self.list(try values.decodeIfPresent(String.self, forKey: .gitRepository))
        favoriteContacts = try values.decodeIfPresent([String].self, forKey: .favoriteContacts) ?? []
        stepGoal = try values.decodeIfPresent(Int.self, forKey: .stepGoal) ?? 10_000
        photoFolders = try values.decodeIfPresent([String].self, forKey: .photoFolders)
            ?? Self.list(try values.decodeIfPresent(String.self, forKey: .photoFolder))
    }

    func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encodeIfPresent(place, forKey: .place)
        try values.encode(unit, forKey: .unit)
        try values.encode(gitRepositories, forKey: .gitRepositories)
        try values.encode(favoriteContacts, forKey: .favoriteContacts)
        try values.encode(stepGoal, forKey: .stepGoal)
        try values.encode(photoFolders, forKey: .photoFolders)
    }

    private static func list(_ single: String?) -> [String] {
        single.map { $0.isEmpty ? [] : [$0] } ?? []
    }
}
