import AppIntents
import SwiftUI
import WidgetKit

// Calendar widgets. Up Next, Agenda, Reminders and Birthdays are app-fed and need a permission (Gated). Countdown and
// the Time-Zone Planner compute from the clock (Task 4).

struct UpNextDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.upNext, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: CalendarReads.sampleCalendar, read: CalendarReads.calendar)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.upNext) { data, date in
                GatedView(data: data) { file in
                    let event = file.upNext(at: date)
                    UpNextView(event: event, now: date,
                               join: event?.join.flatMap { SuperDockLink.open($0).url }.map(TileAction.link))
                }
            }
        }
        .configurationDisplayName("Up Next")
        .description("Your next event, a live countdown, and Join for Zoom, Meet and Teams.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct AgendaDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.agenda, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: CalendarReads.sampleCalendar, read: CalendarReads.calendar)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.agenda) { data, date in
                GatedView(data: data) { file in AgendaView(file: file, now: date) }
            }
        }
        .configurationDisplayName("Agenda")
        .description("The rest of today; large adds tomorrow.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

/// A Reminders list as Edit Widget offers it, read from the app's `reminders.json`.
struct ReminderListEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "List"
    static let defaultQuery = ReminderListQuery()

    let id: String
    let title: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }
}

struct ReminderListQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ReminderListEntity] {
        lists().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [ReminderListEntity] {
        lists()
    }

    private func lists() -> [ReminderListEntity] {
        (JSONFile.load(RemindersFile.self, from: SharedFiles.url(.reminders))?.lists ?? [])
            .map { ReminderListEntity(id: $0.id, title: $0.title) }
    }
}

struct RemindersWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Reminders"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "List") var list: ReminderListEntity?
}

struct RemindersValue {
    var file: RemindersFile
    var listID: String?
}

struct RemindersDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.reminders, intent: RemindersWidgetIntent.self,
                               provider: ThemedProvider(sample: CalendarReads.sampleReminders, read: CalendarReads.reminders)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.reminders) { data, _ in
                GatedView(data: data) { value in
                    let list = value.file.lists.first { $0.id == value.listID }
                    RemindersListView(title: list?.title ?? String(localized: "Reminders"),
                                      color: list.flatMap { Color(hex: $0.color) } ?? Palette.progress,
                                      items: value.file.items(in: value.listID),
                                      tick: { .intent(SendCommandIntent("reminders.complete", value: $0.id, result: .reminders)) })
                }
            }
        }
        .configurationDisplayName("Reminders")
        .description("A Reminders list; tick to complete. Pick the list in Edit Widget.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct BirthdaysDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.birthdays, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: CalendarReads.sampleBirthdays, read: CalendarReads.birthdays)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.birthdays) { data, date in
                GatedView(data: data) { file in BirthdaysView(upcoming: file.upcoming(from: date, limit: 5), now: date) }
            }
        }
        .configurationDisplayName("Birthdays")
        .description("Upcoming birthdays from your contacts.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

enum CalendarReads {
    static var sampleCalendar: AppFed<Gated<CalendarFile>> {
        let now = Date.now
        return .ready(.ready(CalendarFile(events: [
            CalendarFile.Event(id: "1", title: "Design review", start: now + 12 * 60, end: now + 57 * 60, isAllDay: false,
                               location: "Studio", join: URL(string: "https://meet.google.com/abc-defg-hij"), color: "#5AA2FF"),
            CalendarFile.Event(id: "2", title: "Lunch with Sam", start: now + 3 * 3600, end: now + 4 * 3600, isAllDay: false,
                               color: "#34C77B")
        ])))
    }

    static var sampleReminders: AppFed<Gated<RemindersValue>> {
        .ready(.ready(RemindersValue(file: RemindersFile(
            lists: [RemindersFile.List(id: "home", title: "Home", color: "#FFB340")],
            items: [RemindersFile.Item(id: "1", listID: "home", title: "Book the plumber", due: .now),
                    RemindersFile.Item(id: "2", listID: "home", title: "Renew passport")]), listID: "home")))
    }

    static var sampleBirthdays: AppFed<Gated<BirthdaysFile>> {
        let today = Calendar.current.dateComponents([.month, .day], from: .now)
        return .ready(.ready(BirthdaysFile(people: [
            BirthdaysFile.Person(name: "Maya Patel", month: today.month ?? 1, day: today.day ?? 1)
        ])))
    }

    /// An entry at each event start and end in the next half hour, so "now" and "next" switch on time; then a re-read.
    static func calendar(now: Date) -> [(date: Date, value: AppFed<Gated<CalendarFile>>)] {
        let data = Gated.read(.calendar, as: CalendarFile.self, needing: .calendars, now: now)
        guard case let .ready(.ready(file)) = data else { return data.entries(from: now, after: 30) }
        let horizon = now.addingTimeInterval(30 * 60)
        let boundaries = file.events.flatMap { [$0.start, $0.end] }.filter { $0 > now && $0 < horizon }
        return ([now] + boundaries.sorted() + [horizon]).map { ($0, data) }
    }

    static func reminders(_ intent: RemindersWidgetIntent, now: Date) -> [(date: Date, value: AppFed<Gated<RemindersValue>>)] {
        let listID = intent.list?.id
        return Gated.read(.reminders, as: RemindersFile.self, needing: .reminders, now: now)
            .map { gated in gated.map { RemindersValue(file: $0, listID: listID) } }
            .entries(from: now, after: 30)
    }

    /// "Today" turns into a date at midnight.
    static func birthdays(now: Date) -> [(date: Date, value: AppFed<Gated<BirthdaysFile>>)] {
        let data = Gated.read(.birthdays, as: BirthdaysFile.self, needing: .contacts, now: now)
        guard case .ready = data else { return data.entries(from: now, after: 30) }
        return EntryDates.days(from: now, count: 2).map { ($0, data) }
    }
}

struct CountdownWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Countdown"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Name", default: "Holiday") var name: String
    @Parameter(title: "Date") var date: Date?
}

struct CountdownDayValue {
    var name: String
    var date: Date?
}

struct CountdownDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.countdown, intent: CountdownWidgetIntent.self,
                               provider: ThemedProvider(sample: CountdownDayValue(name: "Holiday",
                                                                                  date: .now + 12 * 86_400)) { intent, now in
                                   let value = CountdownDayValue(name: intent.name, date: intent.date)
                                   return EntryDates.days(from: now, count: 7).map { ($0, value) }
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.countdown) { value, date in
                CountdownDayView(title: value.name, date: value.date, now: date)
            }
        }
        .configurationDisplayName("Countdown")
        .description("Days to something. Set its name and date in Edit Widget.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct TimeZonesWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Time-Zone Planner"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "City 1", optionsProvider: TimeZoneOptions()) var zone1: String?
    @Parameter(title: "City 2", optionsProvider: TimeZoneOptions()) var zone2: String?
    @Parameter(title: "City 3", optionsProvider: TimeZoneOptions()) var zone3: String?
}

struct TimeZonesDesktopWidget: Widget {
    nonisolated static let defaults = ["Europe/London", "America/New_York", "Asia/Tokyo"]

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.timeZones, intent: TimeZonesWidgetIntent.self,
                               provider: ThemedProvider(sample: Self.defaults) { intent, now in
                                   let ids = zip([intent.zone1, intent.zone2, intent.zone3], Self.defaults).map { $0 ?? $1 }
                                   return EntryDates.minutes(from: now, count: 60).map { ($0, ids) }
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.timeZones) { ids, date in
                TimeZonePlannerView(zones: ids.compactMap(TimeZone.init(identifier:)), now: date)
            }
        }
        .configurationDisplayName("Time-Zone Planner")
        .description("You and up to three cities: working hours (9–18) on your day, and now.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}
