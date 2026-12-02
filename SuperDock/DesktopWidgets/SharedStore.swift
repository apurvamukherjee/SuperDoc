import Foundation
import Observation

/// The app's live copy of the files it shares with the desktop widgets. Bar tiles read and write through it, and it
/// reloads when a widget changes a file, so the bar and the desktop always agree.
@MainActor @Observable
final class SharedStore {
    static let shared = SharedStore()

    private(set) var trackers: TrackerState
    private(set) var note: NoteState
    private(set) var todos: TodoState
    @ObservationIgnored private let folder: URL
    @ObservationIgnored private var watcher: FolderWatcher?
    /// Told after every change: `byWidget` is true when a desktop widget wrote the file, false for the bar's own saves.
    @ObservationIgnored var onChange: ((SharedFiles.Name, _ byWidget: Bool) -> Void)?

    init(folder: URL = SharedFiles.folder) {
        self.folder = folder
        trackers = Self.load(.trackers, in: folder) ?? TrackerState()
        note = Self.load(.note, in: folder) ?? NoteState()
        todos = Self.load(.todos, in: folder) ?? TodoState()
    }

    func watch() throws {
        watcher = try FolderWatcher(folder) { [weak self] in
            MainActor.assumeIsolated { self?.reload() }
        }
    }

    func updateTrackers(_ change: (inout TrackerState) -> Void) {
        change(&trackers)
        JSONFile.save(trackers, to: SharedFiles.url(.trackers, in: folder))
        onChange?(.trackers, false)
    }

    func updateNote(_ change: (inout NoteState) -> Void) {
        change(&note)
        JSONFile.save(note, to: SharedFiles.url(.note, in: folder))
        onChange?(.note, false)
    }

    func updateTodos(_ change: (inout TodoState) -> Void) {
        change(&todos)
        JSONFile.save(todos, to: SharedFiles.url(.todos, in: folder))
        onChange?(.todos, false)
    }

    /// Only assigns what changed: our own saves come back through the watcher too, and an equal value must not
    /// redraw the bar.
    private func reload() {
        if let new: TrackerState = Self.load(.trackers, in: folder), new != trackers {
            trackers = new
            onChange?(.trackers, true)
        }
        if let new: NoteState = Self.load(.note, in: folder), new != note {
            note = new
            onChange?(.note, true)
        }
        if let new: TodoState = Self.load(.todos, in: folder), new != todos {
            todos = new
            onChange?(.todos, true)
        }
    }

    private static func load<Value: Decodable>(_ name: SharedFiles.Name, in folder: URL) -> Value? {
        JSONFile.load(Value.self, from: SharedFiles.url(name, in: folder))
    }
}
