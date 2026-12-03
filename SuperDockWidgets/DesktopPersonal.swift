import AppIntents
import SwiftUI
import WidgetKit

// Mood, Habits, Top 3, Focus Stats and Break Reminder: no app needed. Taps write the shared files (SharedFiles.update).

private func todayKey() -> String { TrackerState.dayKey(for: .now) }

struct SetMoodIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Today's Mood"
    static let isDiscoverable = false
    @Parameter(title: "Mood") var mood: Int

    init() {}
    init(_ mood: Int) { self.mood = mood }

    func perform() async throws -> some IntentResult {
        SharedFiles.update(.mood, empty: MoodLog()) { $0.set(mood, on: todayKey()) }
        return .result()
    }
}

struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Tick a Habit"
    static let isDiscoverable = false
    @Parameter(title: "Habit") var habit: String

    init() {}
    init(_ habit: String) { self.habit = habit }

    func perform() async throws -> some IntentResult {
        SharedFiles.update(.habits, empty: HabitLog()) { $0.toggle(habit, on: todayKey()) }
        return .result()
    }
}

struct MoodDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.mood, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: MoodLog(days: [TrackerState.dayKey(for: .now): 4])) { now in
                                   let log = JSONFile.load(MoodLog.self, from: SharedFiles.url(.mood)) ?? MoodLog()
                                   return EntryDates.untilMidnight(from: now).map { ($0, log) }
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.mood) { log, date in
                MoodView(log: log, now: date, pick: { .intent(SetMoodIntent($0)) })
            }
        }
        .configurationDisplayName("Mood")
        .description("Tap how you feel today. Medium shows your week.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct HabitsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Habits"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Habit 1", default: "Read") var habit1: String
    @Parameter(title: "Habit 2", default: "Exercise") var habit2: String
    @Parameter(title: "Habit 3", default: "") var habit3: String
    @Parameter(title: "Habit 4", default: "") var habit4: String
}

struct HabitsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.habits, intent: HabitsWidgetIntent.self,
                               provider: ThemedProvider(sample: PersonalReads.habitRows(["Read", "Exercise"], log: HabitLog(),
                                                                                        now: .now)) { intent, now in
                                   PersonalReads.habits([intent.habit1, intent.habit2, intent.habit3, intent.habit4], now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.habits) { rows, _ in
                HabitsView(rows: rows, toggle: { .intent(ToggleHabitIntent($0)) })
            }
        }
        .configurationDisplayName("Habits")
        .description("Up to four daily habits with streaks. Name them in Edit Widget.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

enum PersonalReads {
    static var sampleAppTime: AppFed<AppTimeLog> {
        .ready(AppTimeLog(days: [TrackerState.dayKey(for: .now): ["Xcode": 142, "Safari": 64, "Slack": 31, "Figma": 18]]))
    }

    static var sampleContacts: AppFed<Gated<ContactsFile>> {
        .ready(.ready(ContactsFile(people: [ContactsFile.Person(id: "1", name: "Maya Patel", phone: "+15550100"),
                                            ContactsFile.Person(id: "2", name: "Sam Lee", phone: "+15550101"),
                                            ContactsFile.Person(id: "3", name: "Ana Ruiz", email: "ana@example.com")])))
    }

    static func appTime(now: Date) -> [(date: Date, value: AppFed<AppTimeLog>)] {
        AppFed.read(.appTime, as: AppTimeLog.self, now: now).entries(from: now, after: 30)
    }

    /// Edit Widget's picks, or the first six when none are picked.
    static func shortcuts(chosen: [String]?, now: Date) -> [(date: Date, value: AppFed<[String]>)] {
        AppFed.read(.shortcuts, as: ShortcutsFile.self, now: now)
            .map { file in chosen.flatMap { $0.isEmpty ? nil : $0 } ?? Array(file.names.prefix(6)) }
            .entries(from: now, after: 30)
    }

    static func contacts(_ intent: ContactsWidgetIntent, now: Date) -> [(date: Date, value: AppFed<Gated<ContactsFile>>)] {
        // None picked means everyone, so a widget placed before 1.3 keeps showing all the favorites.
        let picked = Set((intent.people ?? []).map(\.id))
        return Gated.read(.contacts, as: ContactsFile.self, needing: .contacts, now: now)
            .map { gated in
                gated.map { file in
                    picked.isEmpty ? file : ContactsFile(people: file.people.filter { picked.contains($0.id) })
                }
            }
            .entries(from: now, after: 60)
    }

    static var sampleFocus: [FocusDay] {
        TrackerState(focusSessions: (0..<9).map { Date.now - Double($0) * 40_000 }).focusWeek(endingOn: .now)
    }

    /// While on: an entry now and at the next break, when the countdown starts over. Off: a daily re-read.
    static func breaks(interval: Int, kind: BreakKind, now: Date) -> [(date: Date, value: BreakValue)] {
        let state = JSONFile.load(BreakState.self, from: SharedFiles.url(.breaks)) ?? BreakState()
        let value = BreakValue(state: state, interval: interval, kind: kind)
        guard let next = state.next(after: now) else { return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, value) } }
        return [(now, value), (next, value)]
    }

    static func habits(_ names: [String], now: Date) -> [(date: Date, value: [HabitRow])] {
        let log = JSONFile.load(HabitLog.self, from: SharedFiles.url(.habits)) ?? HabitLog()
        return EntryDates.untilMidnight(from: now).map { date in (date, habitRows(names, log: log, now: date)) }
    }

    static func habitRows(_ names: [String], log: HabitLog, now: Date) -> [HabitRow] {
        let keys = WeekDays.keys(endingOn: now)
        return names.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.map { name in
            HabitRow(name: name, week: keys.map { log.isDone(name, on: $0) }, streak: log.streak(name, endingOn: now))
        }
    }
}

struct ToggleTop3Intent: AppIntent {
    static let title: LocalizedStringResource = "Tick a Priority"
    static let isDiscoverable = false
    @Parameter(title: "Index") var index: Int

    init() {}
    init(_ index: Int) { self.index = index }

    func perform() async throws -> some IntentResult {
        SharedFiles.update(.top3, empty: Top3State()) { $0.toggle(index, on: todayKey()) }
        return .result()
    }
}

struct Top3DesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.top3, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: [Top3State.Item(title: "Ship the beta", done: true),
                                                                 Top3State.Item(title: "Call the bank")]) { now in
                                   let state = JSONFile.load(Top3State.self, from: SharedFiles.url(.top3)) ?? Top3State()
                                   return EntryDates.untilMidnight(from: now).map { ($0, state.today(TrackerState.dayKey(for: $0))) }
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.top3) { items, _ in
                Top3View(items: items, tick: { .intent(ToggleTop3Intent($0)) })
            }
        }
        .configurationDisplayName("Top 3 Today")
        .description("Today's three priorities. Click to write them; tick them off here.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct FocusStatsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.focusStats, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: PersonalReads.sampleFocus) { now in
                                   let trackers = JSONFile.load(TrackerState.self, from: SharedFiles.url(.trackers)) ?? TrackerState()
                                   return EntryDates.untilMidnight(from: now).map { ($0, trackers.focusWeek(endingOn: $0)) }
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.focusStats) { week, _ in FocusStatsView(week: week) }
        }
        .configurationDisplayName("Focus Stats")
        .description("Pomodoros finished today and this week.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

extension BreakKind: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Break"
    static let caseDisplayRepresentations: [BreakKind: DisplayRepresentation] = [
        .stretch: "Stretch", .eyes: "Rest your eyes (20-20-20)", .walk: "Walk"
    ]
}

struct BreakWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Break Reminder"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Every (minutes)", default: 50, inclusiveRange: (10, 120)) var interval: Int
    @Parameter(title: "Break", default: .stretch) var kind: BreakKind
}

struct BreakIntent: AppIntent {
    static let title: LocalizedStringResource = "Start or Skip a Break"
    static let isDiscoverable = false
    @Parameter(title: "Minutes") var interval: Int
    @Parameter(title: "Break") var kind: String

    init() {}
    init(interval: Int, kind: BreakKind) {
        self.interval = interval
        self.kind = kind.rawValue
    }

    /// Start and Skip are the same move: the next break is a full interval from now.
    func perform() async throws -> some IntentResult {
        SharedFiles.update(.breaks, empty: BreakState()) { state in
            state = BreakState(interval: Double(interval), anchor: .now, kind: BreakKind(rawValue: kind) ?? .stretch)
        }
        return .result()
    }
}

struct BreakValue {
    var state: BreakState
    var interval: Int
    var kind: BreakKind
}

struct BreakDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.breaks, intent: BreakWidgetIntent.self,
                               provider: ThemedProvider(sample: BreakValue(state: BreakState(anchor: .now), interval: 50,
                                                                           kind: .stretch)) { intent, now in
                                   PersonalReads.breaks(interval: intent.interval, kind: intent.kind, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.breaks) { value, date in
                let action = TileAction.intent(BreakIntent(interval: value.interval, kind: value.kind))
                BreakView(state: value.state, now: date, start: action, skip: action)
            }
        }
        .configurationDisplayName("Break Reminder")
        .description("A nudge to stretch, rest your eyes or walk. SuperDock sends the alert.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct AppTimeDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.appTime, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: PersonalReads.sampleAppTime, read: PersonalReads.appTime)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.appTime) { data, date in
                AppFedView(data: data) { log in
                    let key = TrackerState.dayKey(for: date)
                    AppTimeView(top: log.top(on: key, limit: 4), total: log.total(on: key))
                }
            }
        }
        .configurationDisplayName("App Time Today")
        .description("Where today went, by app. Counted only while this widget is placed; stays on your Mac.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

/// A shortcut as Edit Widget offers it, from the app's `shortcuts.json`.
struct ShortcutEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Shortcut"
    static let defaultQuery = ShortcutQuery()

    let id: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(id)") }
}

struct ShortcutQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ShortcutEntity] {
        identifiers.map(ShortcutEntity.init(id:))
    }

    func suggestedEntities() async throws -> [ShortcutEntity] {
        (JSONFile.load(ShortcutsFile.self, from: SharedFiles.url(.shortcuts))?.names ?? []).map(ShortcutEntity.init(id:))
    }
}

struct ShortcutsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Shortcuts Launcher"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Shortcuts", size: 6) var shortcuts: [ShortcutEntity]?
}

struct ShortcutsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.shortcuts, intent: ShortcutsWidgetIntent.self,
                               provider: ThemedProvider(sample: AppFed.ready(["Morning Routine", "Log Water", "Focus",
                                                                              "Make GIF"])) { intent, now in
                                   PersonalReads.shortcuts(chosen: intent.shortcuts?.map(\.id), now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.shortcuts) { data, _ in
                AppFedView(data: data) { names in
                    ShortcutsView(names: names, run: { .intent(SendCommandIntent("shortcuts.run", value: $0)) })
                }
            }
        }
        .configurationDisplayName("Shortcuts Launcher")
        .description("Run your Shortcuts in one click. Pick them in Edit Widget.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct ContactsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.contacts, intent: ContactsWidgetIntent.self,
                               provider: ThemedProvider(sample: PersonalReads.sampleContacts, read: PersonalReads.contacts)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.contacts) { data, _ in
                GatedView(data: data) { file in
                    ContactsView(people: file.people,
                                 image: { $0.image.flatMap { NSImage(contentsOf: SharedFiles.images.appending(path: $0)) } },
                                 link: { url in url.flatMap { SuperDockLink.open($0).url }.map(TileAction.link) ?? .run {} })
                }
            }
        }
        .configurationDisplayName("Favorite Contacts")
        .description("Call, FaceTime or message your people. Add favorites in SuperDock Settings, pick who shows in Edit Widget.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
