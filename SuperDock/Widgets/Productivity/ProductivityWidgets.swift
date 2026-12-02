import SwiftUI

/// Reads the shared end time and ticks once a second only until it is reached; idle and done tiles don't tick. The
/// "done" alert comes from `CountdownAlerts`, which follows the shared file, so a desktop widget's start alerts too.
private struct CountdownTile: View {
    let id: String
    let label: String
    let minutes: Double
    let tint: Color

    private var end: Date? { SharedStore.shared.trackers.countdownEnds[id] }

    var body: some View {
        Button {
            // A finished countdown stays on its check until tapped, so a tap there only clears it.
            SharedStore.shared.updateTrackers { $0.toggleCountdown(id, minutes: minutes, at: .now) }
        } label: {
            if let end, end > .now {
                TimelineView(.explicit(Self.ticks(until: end.timeIntervalSince1970))) { face(at: $0.date) }
            } else {
                face(at: .now)
            }
        }
        .buttonStyle(.plain)
    }

    private func face(at date: Date) -> CountdownFace {
        CountdownFace(label: label, total: minutes * 60, phase: CountdownPhase(end: end, at: date), tint: tint)
    }

    /// Whole-second marks counting down to `end`, landing exactly on it so the done state appears on time.
    private static func ticks(until end: Double) -> [Date] {
        let start = end - (end - Date().timeIntervalSince1970).rounded(.up)
        return stride(from: start, through: end, by: 1).map { Date(timeIntervalSince1970: $0) }
    }
}

struct PomodoroWidget: SuperWidget {
    struct Settings: Codable, Equatable { var minutes = 25.0 }
    static let id = "productivity.pomodoro"
    static var name: String { String(localized: "Pomodoro") }
    static let category = WidgetCategory.productivity
    static let symbol = "timer"
    static let supportedSizes: [TileSize] = [.compact]
    static var defaultSettings: Settings { Settings() }

    static func view(size: TileSize, settings: Settings) -> some View {
        CountdownTile(id: id, label: String(localized: "Focus"), minutes: settings.minutes, tint: Palette.coral)
    }

    static func settingsView(_ settings: Binding<Settings>) -> AnyView? {
        AnyView(Stepper("Focus length: \(Int(settings.wrappedValue.minutes)) min", value: settings.minutes, in: 5...90, step: 5))
    }
}

struct TimerWidget: SuperWidget {
    struct Settings: Codable, Equatable { var minutes = 10.0 }
    static let id = "productivity.timer"
    static var name: String { String(localized: "Timer") }
    static let category = WidgetCategory.productivity
    static let symbol = "hourglass.bottomhalf.filled"
    static let supportedSizes: [TileSize] = [.compact]
    static var defaultSettings: Settings { Settings() }

    static func view(size: TileSize, settings: Settings) -> some View {
        CountdownTile(id: id, label: String(localized: "Timer"), minutes: settings.minutes, tint: Palette.progress)
    }

    static func settingsView(_ settings: Binding<Settings>) -> AnyView? {
        AnyView(Stepper("Length: \(Int(settings.wrappedValue.minutes)) min", value: settings.minutes, in: 1...180))
    }
}

struct StopwatchWidget: SuperWidget {
    typealias Settings = NoSettings
    static let id = "productivity.stopwatch"
    static var name: String { String(localized: "Stopwatch") }
    static let category = WidgetCategory.productivity
    static let symbol = "stopwatch"
    static let supportedSizes: [TileSize] = [.compact, .medium]

    static func view(size: TileSize, settings: Settings) -> some View {
        StopwatchTile()
    }
}

private struct StopwatchTile: View {
    private var store: SharedStore { .shared }
    private var watch: TrackerState.Stopwatch { store.trackers.stopwatch }

    var body: some View {
        if watch.start != nil {
            // Tenths tick only while running; a paused stopwatch is static.
            TimelineView(.periodic(from: .now, by: 0.1)) { face(at: $0.date) }
        } else {
            face(at: .now)
        }
    }

    private func face(at date: Date) -> StopwatchFace {
        let lap = StopwatchText.format(watch.lastLap)
        return StopwatchFace(elapsed: watch.elapsed(at: date), isRunning: watch.start != nil,
                             lastLap: watch.laps > 0 ? String(localized: "Lap \(watch.laps) · \(lap.main)\(lap.fraction)") : nil,
                             onToggle: .run { store.updateTrackers { $0.stopwatch.toggle(at: .now) } },
                             onLap: .run { store.updateTrackers { $0.stopwatch.takeLap(at: .now) } },
                             onReset: .run { store.updateTrackers { $0.stopwatch = TrackerState.Stopwatch() } })
    }
}

struct WaterWidget: SuperWidget {
    struct Settings: Codable, Equatable { var goal = 8 }
    static let id = "productivity.water"
    static var name: String { String(localized: "Water Tracker") }
    static let category = WidgetCategory.productivity
    static let symbol = "drop"
    static let supportedSizes: [TileSize] = [.compact]
    static var defaultSettings: Settings { Settings() }

    static func view(size: TileSize, settings: Settings) -> some View {
        WaterTile(goal: settings.goal)
    }

    static func settingsView(_ settings: Binding<Settings>) -> AnyView? {
        AnyView(Stepper("Daily goal: \(settings.wrappedValue.goal) glasses", value: settings.goal, in: 1...20))
    }
}

private struct WaterTile: View {
    let goal: Int
    private var store: SharedStore { .shared }

    var body: some View {
        let today = TrackerState.dayKey(for: .now)
        Button {
            store.updateTrackers { $0.water.add(on: today) }
        } label: {
            WaterFace(glasses: store.trackers.water.glasses(on: today), goal: goal)
        }
        .buttonStyle(.plain)
    }
}

struct NoteWidget: SuperWidget {
    typealias Settings = NoSettings
    static let id = "productivity.note"
    static var name: String { String(localized: "Quick Note") }
    static let category = WidgetCategory.productivity
    static let symbol = "note.text"
    static let supportedSizes: [TileSize] = [.medium, .wide, .large]

    static func view(size: TileSize, settings: Settings) -> some View {
        QuickNoteTile()
    }
}

private struct QuickNoteTile: View {
    @Environment(\.tile) private var tile
    private var store: SharedStore { .shared }

    var body: some View {
        Group {
            // Only L shows the edit age, so only L wakes once a minute to refresh it.
            if tile.size == .large, let edited = store.note.edited {
                TimelineView(.everyMinute) { note(age: ShortAge.text(since: edited, now: $0.date)) }
            } else {
                note(age: nil)
            }
        }
        .accessibilityLabel("Quick note")
    }

    private func note(age: String?) -> NoteTile {
        NoteTile(text: Binding(get: { store.note.text },
                               set: { text in store.updateNote { $0 = NoteState(text: text, edited: .now) } }),
                 edited: age)
    }
}

struct TodoWidget: SuperWidget {
    typealias Settings = NoSettings
    static let id = "productivity.todo"
    static var name: String { String(localized: "To-Do") }
    static let category = WidgetCategory.productivity
    static let symbol = "checklist"
    static let supportedSizes: [TileSize] = [.medium, .wide, .large]

    static func view(size: TileSize, settings: Settings) -> some View {
        TodoWidgetTile()
    }
}

private struct TodoWidgetTile: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Ticked items stay a moment, showing the tick, before they leave the list. Tapping again in that moment undoes.
    @State private var checked: Set<UUID> = []
    private var store: SharedStore { .shared }

    var body: some View {
        TodoListTile(items: store.todos.items.map { TodoItem(id: $0.id, title: $0.title, isDone: checked.contains($0.id)) },
                     action: { id in .run { toggle(id) } },
                     onAdd: { title in store.updateTodos { $0.items.append(TodoState.Todo(title: title)) } })
    }

    private func toggle(_ id: UUID) {
        guard checked.insert(id).inserted else {
            checked.remove(id)
            return
        }
        Task {
            do {
                try await Task.sleep(for: .seconds(1.1))
            } catch {
                return   // the tile went away mid-tick; the item stays on the list
            }
            guard checked.contains(id) else { return }
            withAnimation(reduceMotion ? Motion.reduced : Motion.settle) {
                store.updateTodos { state in state.items.removeAll { $0.id == id } }
                checked.remove(id)
            }
        }
    }
}
