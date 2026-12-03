import AppIntents
import SwiftUI
import WidgetKit

// Productivity widgets: the bar's faces (ProductivityTiles.swift) over the shared tracker files. Taps run intents in the
// widget's process, which write the same files the bar's tiles do; SuperDock sends the "done" alert (CountdownAlerts).

// MARK: - Intents (hidden from Shortcuts: they only make sense as widget buttons)

struct AddWaterIntent: AppIntent {
    static let title: LocalizedStringResource = "Add a Glass of Water"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let today = TrackerState.dayKey(for: .now)
        SharedFiles.update(.trackers, empty: TrackerState()) { $0.water.add(on: today) }
        return .result()
    }
}

struct ToggleCountdownIntent: AppIntent {
    static let title: LocalizedStringResource = "Start or Clear a Countdown"
    static let isDiscoverable = false

    @Parameter(title: "Widget") var id: String
    @Parameter(title: "Minutes") var minutes: Double

    init() {}

    init(id: String, minutes: Double) {
        self.id = id
        self.minutes = minutes
    }

    func perform() async throws -> some IntentResult {
        SharedFiles.update(.trackers, empty: TrackerState()) { $0.toggleCountdown(id, minutes: minutes, at: .now) }
        return .result()
    }
}

enum StopwatchStep: String {
    case toggle, lap, reset
}

struct StopwatchIntent: AppIntent {
    static let title: LocalizedStringResource = "Stopwatch"
    static let isDiscoverable = false

    @Parameter(title: "Step") var step: String

    init() {}

    init(_ step: StopwatchStep) {
        self.step = step.rawValue
    }

    func perform() async throws -> some IntentResult {
        let step = StopwatchStep(rawValue: step)
        SharedFiles.update(.trackers, empty: TrackerState()) { state in
            switch step {
            case .toggle: state.stopwatch.toggle(at: .now)
            case .lap: state.stopwatch.takeLap(at: .now)
            case .reset: state.stopwatch = TrackerState.Stopwatch()
            case nil: break
            }
        }
        return .result()
    }
}

struct CompleteTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "Complete a To-Do"
    static let isDiscoverable = false

    @Parameter(title: "To-do") var id: String

    init() {}

    init(id: UUID) {
        self.id = id.uuidString
    }

    func perform() async throws -> some IntentResult {
        guard let todo = UUID(uuidString: id) else { return .result() }
        SharedFiles.update(.todos, empty: TodoState()) { $0.complete(todo) }
        return .result()
    }
}

// MARK: - Configuration

struct PomodoroWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Pomodoro"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Focus minutes", default: 25, inclusiveRange: (5, 90)) var minutes: Int
}

struct TimerWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Timer"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Minutes", default: 10, inclusiveRange: (1, 180)) var minutes: Int
}

struct WaterWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Water"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Daily goal", default: 8, inclusiveRange: (1, 20)) var goal: Int
}

// MARK: - Widgets

struct CountdownValue {
    var end: Date?
    var minutes: Int
}

struct WaterValue {
    var glasses: Int
    var goal: Int
    var week: [WaterDay] = []
}

/// Pomodoro and Timer: the bar's ring. A tap starts it, or clears it once running or done.
private struct CountdownButton: View {
    let id: String
    let label: String
    let tint: Color
    let value: CountdownValue
    let date: Date

    var body: some View {
        Button(intent: ToggleCountdownIntent(id: id, minutes: Double(value.minutes))) {
            CountdownFace(label: label, total: Double(value.minutes) * 60, phase: CountdownPhase(end: value.end, at: date),
                          tint: tint, liveEnd: value.end)
        }
        .buttonStyle(.plain)
    }
}

struct PomodoroDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.pomodoro, intent: PomodoroWidgetIntent.self,
                               provider: ThemedProvider(sample: CountdownValue(end: nil, minutes: 25)) { intent, now in
                                   ProductivityReads.countdown("productivity.pomodoro", minutes: intent.minutes, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.pomodoro) { value, date in
                CountdownButton(id: "productivity.pomodoro", label: String(localized: "Focus"), tint: Palette.coral,
                                value: value, date: date)
            }
        }
        .configurationDisplayName("Pomodoro")
        .description("A focus timer. Tap to start; SuperDock tells you when it's done.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct TimerDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.timer, intent: TimerWidgetIntent.self,
                               provider: ThemedProvider(sample: CountdownValue(end: nil, minutes: 10)) { intent, now in
                                   ProductivityReads.countdown("productivity.timer", minutes: intent.minutes, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.timer) { value, date in
                CountdownButton(id: "productivity.timer", label: String(localized: "Timer"), tint: Palette.progress,
                                value: value, date: date)
            }
        }
        .configurationDisplayName("Timer")
        .description("A countdown. Set the minutes in Edit Widget.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct StopwatchDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.stopwatch, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: TrackerState.Stopwatch(), read: ProductivityReads.stopwatch)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.stopwatch) { watch, date in
                let lap = StopwatchText.format(watch.lastLap)
                StopwatchFace(elapsed: watch.elapsed(at: date), isRunning: watch.start != nil,
                              lastLap: watch.laps > 0 ? String(localized: "Lap \(watch.laps) · \(lap.main)\(lap.fraction)") : nil,
                              onToggle: .intent(StopwatchIntent(.toggle)), onLap: .intent(StopwatchIntent(.lap)),
                              onReset: .intent(StopwatchIntent(.reset)),
                              liveStart: watch.start.map { $0.addingTimeInterval(-watch.banked) })
            }
        }
        .configurationDisplayName("Stopwatch")
        .description("Start, lap and reset. The same stopwatch as the bar's.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WaterDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.water, intent: WaterWidgetIntent.self,
                               provider: ThemedProvider(sample: WaterValue(glasses: 3, goal: 8)) { intent, now in
                                   ProductivityReads.water(goal: intent.goal, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.water) { value, _ in WaterWidgetBody(value: value) }
        }
        .configurationDisplayName("Water")
        .description("Tap for each glass. Starts again at midnight; medium shows your week.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct NoteDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.note, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: NoteState(text: "Buy oat milk"), read: ProductivityReads.note)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.note) { note, _ in
                NoteTile(text: .constant(note.text), isEditable: false)
            }
        }
        .configurationDisplayName("Quick Note")
        .description("Your note from the bar. Click it to edit in SuperDock.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct TodoDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.todo, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: TodoState.sample, read: ProductivityReads.todos)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.todo) { todos, _ in
                TodoListTile(items: todos.items.map { TodoItem(id: $0.id, title: $0.title) },
                             action: { .intent(CompleteTodoIntent(id: $0)) }, allowsAdding: false)
            }
        }
        .configurationDisplayName("To-Do")
        .description("Tick things off. Click anywhere else on it to add more in SuperDock.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

extension TodoState {
    static let sample = TodoState(items: [Todo(title: "Ship 1.2"), Todo(title: "Water the plants")])
}

enum ProductivityReads {
    private static var trackers: TrackerState {
        JSONFile.load(TrackerState.self, from: SharedFiles.url(.trackers)) ?? TrackerState()
    }

    static func countdown(_ id: String, minutes: Int, now: Date) -> [(date: Date, value: CountdownValue)] {
        let end = trackers.countdownEnds[id]
        return EntryDates.countdown(from: now, until: end).map { ($0, CountdownValue(end: end, minutes: minutes)) }
    }

    static func stopwatch(now: Date) -> [(date: Date, value: TrackerState.Stopwatch)] {
        let watch = trackers.stopwatch
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, watch) }
    }

    /// The last entry is midnight, when the count starts again.
    static func water(goal: Int, now: Date) -> [(date: Date, value: WaterValue)] {
        let water = trackers.water
        let calendar = Calendar.current
        return EntryDates.untilMidnight(from: now).map { date in
            let today = calendar.startOfDay(for: date)
            let week = (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map { day in
                let key = TrackerState.dayKey(for: day)
                return WaterDay(key: key, label: TimeText.weekday(day, .narrow, calendar: calendar), glasses: water.glasses(on: key))
            }
            return (date, WaterValue(glasses: water.glasses(on: TrackerState.dayKey(for: date)), goal: goal, week: week))
        }
    }

    static func note(now: Date) -> [(date: Date, value: NoteState)] {
        let note = JSONFile.load(NoteState.self, from: SharedFiles.url(.note)) ?? NoteState()
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, note) }
    }

    static func todos(now: Date) -> [(date: Date, value: TodoState)] {
        let todos = JSONFile.load(TodoState.self, from: SharedFiles.url(.todos)) ?? TodoState()
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, todos) }
    }
}

private struct WaterWidgetBody: View {
    @Environment(\.widgetFamily) private var family
    let value: WaterValue

    var body: some View {
        if family == .systemMedium {
            WaterWeekView(days: value.week, goal: value.goal, add: .intent(AddWaterIntent()))
        } else {
            Button(intent: AddWaterIntent()) { WaterFace(glasses: value.glasses, goal: value.goal) }
                .buttonStyle(.plain)
        }
    }
}
