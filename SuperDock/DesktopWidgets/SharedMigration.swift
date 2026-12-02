import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "shared-files")

/// Before 1.2 the bar kept its trackers in UserDefaults, where the sandboxed desktop widgets can't see them. Copies
/// them into the shared folder once. The old keys stay, so an older SuperDock still finds them.
enum SharedMigration {
    static func run(defaults: UserDefaults = .standard, folder: URL = SharedFiles.folder) {
        saveIfMissing(trackers(from: defaults), as: .trackers, in: folder)
        saveIfMissing(note(from: defaults), as: .note, in: folder)
        saveIfMissing(todos(from: defaults), as: .todos, in: folder)
    }

    private static func saveIfMissing(_ value: some Encodable, as name: SharedFiles.Name, in folder: URL) {
        let url = SharedFiles.url(name, in: folder)
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        JSONFile.save(value, to: url)
    }

    private static func date(_ key: String, in defaults: UserDefaults) -> Date? {
        let seconds = defaults.double(forKey: key)
        return seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil
    }

    private static func trackers(from defaults: UserDefaults) -> TrackerState {
        var state = TrackerState()
        state.water = TrackerState.Water(day: defaults.string(forKey: "productivity.water.day") ?? "",
                                         count: defaults.integer(forKey: "productivity.water.count"))
        state.stopwatch = TrackerState.Stopwatch(start: date("productivity.stopwatch.start", in: defaults),
                                                 banked: defaults.double(forKey: "productivity.stopwatch.banked"),
                                                 lapMark: defaults.double(forKey: "productivity.stopwatch.lapMark"),
                                                 lastLap: defaults.double(forKey: "productivity.stopwatch.lastLap"),
                                                 laps: defaults.integer(forKey: "productivity.stopwatch.laps"))
        for id in ["productivity.pomodoro", "productivity.timer"] {
            state.countdownEnds[id] = date("\(id).end", in: defaults)
        }
        return state
    }

    private static func note(from defaults: UserDefaults) -> NoteState {
        NoteState(text: defaults.string(forKey: "productivity.note.text") ?? "",
                  edited: date("productivity.note.edited", in: defaults))
    }

    private static func todos(from defaults: UserDefaults) -> TodoState {
        guard let data = defaults.data(forKey: "productivity.todo.items"), !data.isEmpty else { return TodoState() }
        do {
            return TodoState(items: try JSONDecoder().decode([TodoState.Todo].self, from: data))
        } catch {
            log.error("Couldn't migrate the to-do list: \(error)")
            return TodoState()
        }
    }
}
