import AppIntents
import SwiftUI
import WidgetKit

// Time widgets: the bar's own views (TimeTiles.swift, CalendarTiles.swift, MoonTile.swift). Clocks get an entry a
// minute for the next hour; date-only widgets get one per midnight for a week.

struct ClockDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.clock"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.minutes)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("time.clock")) { date, _ in ClockWidgetView(date: date) }
        }
        .configurationDisplayName("Clock")
        .description("The time, following your 12/24-hour setting.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WorldClockWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "World Clock"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "City", optionsProvider: TimeZoneOptions()) var timeZone: String?
}

struct TimeZoneOptions: DynamicOptionsProvider {
    func results() async throws -> [String] { TimeZone.knownTimeZoneIdentifiers }
}

struct WorldClockDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.worldClock"), intent: WorldClockWidgetIntent.self,
                               provider: ThemedProvider(sample: "Europe/London", read: TimeReads.worldClock)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("time.worldClock")) { identifier, date in
                WorldClockView(date: date, zone: TimeZone(identifier: identifier) ?? .current,
                               city: WorldClockWidget.city(identifier))
            }
        }
        .configurationDisplayName("World Clock")
        .description("Another city's time on its own sky. Pick the city in Edit Widget.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct AnalogClockDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.analog"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.minutes)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("time.analog")) { date, _ in
                AnalogClockView(date: date, showsSeconds: false)
            }
        }
        .configurationDisplayName("Analog Clock")
        .description("A clock face.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

extension ProgressWidget.Period: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Period"
    static let caseDisplayRepresentations: [ProgressWidget.Period: DisplayRepresentation] = [
        .day: "Day", .week: "Week", .month: "Month", .year: "Year"
    ]
}

struct ProgressWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Progress"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Period", default: .year) var period: ProgressWidget.Period
}

struct ProgressDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.progress"), intent: ProgressWidgetIntent.self,
                               provider: ThemedProvider(sample: ProgressWidget.Period.year, read: TimeReads.progress)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("time.progress")) { period, date in
                PeriodProgressView(period: period, date: date)
            }
        }
        .configurationDisplayName("Progress")
        .description("How far through the day, week, month or year you are.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WeekNumberDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.weekNumber"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.days)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("time.weekNumber")) { date, _ in
                let iso = TimeMath.isoWeek(of: date)
                WeekNumberView(week: iso.week, weeksInYear: iso.weeksInYear)
            }
        }
        .configurationDisplayName("Week Number")
        .description("The ISO week of the year.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct MoonDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.moon"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.days)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("time.moon")) { date, _ in
                MoonPhaseView(phase: MoonPhase(date: date))
            }
        }
        .configurationDisplayName("Moon Phase")
        .description("Tonight's moon and the next full or new moon.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct MonthCalendarDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.monthCalendar"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.days)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("time.monthCalendar"), mediumSize: .wide) { date, _ in
                MonthCalendarView(date: date)
            }
        }
        .configurationDisplayName("Month Calendar")
        .description("This week and next, with today marked.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

enum TimeReads {
    nonisolated static func minutes(now: Date) -> [(date: Date, value: Date)] {
        EntryDates.minutes(from: now, count: 60).map { ($0, $0) }
    }

    nonisolated static func days(now: Date) -> [(date: Date, value: Date)] {
        EntryDates.days(from: now, count: 7).map { ($0, $0) }
    }

    nonisolated static func worldClock(_ intent: WorldClockWidgetIntent, now: Date) -> [(date: Date, value: String)] {
        let zone = intent.timeZone ?? "Europe/London"
        return EntryDates.minutes(from: now, count: 60).map { ($0, zone) }
    }

    nonisolated static func progress(_ intent: ProgressWidgetIntent, now: Date) -> [(date: Date, value: ProgressWidget.Period)] {
        EntryDates.minutes(from: now, count: 60).map { ($0, intent.period) }
    }
}
