import Foundation

// What the app writes for app-fed widgets (spec §3.2). These files are rewritten whenever their data changes, and a
// file from an older version that fails to decode is simply rewritten, so they have no tolerant decoders.

/// SuperDock's heartbeat, written every minute.
struct AppAlive: Codable, Equatable, Sendable {
    static let interval: TimeInterval = 60

    var date: Date

    /// Two missed beats means SuperDock has quit or hung.
    static func isRunning(at now: Date, in folder: URL = SharedFiles.folder) -> Bool {
        guard let alive = JSONFile.load(AppAlive.self, from: SharedFiles.url(.alive, in: folder)) else { return false }
        return now.timeIntervalSince(alive.date) <= 2 * interval
    }
}

/// An app-fed widget's data as its timeline sees it.
enum AppFed<Value> {
    /// SuperDock isn't running: the widget draws "Open SuperDock", never buttons that would do nothing (spec §3.3).
    case closed
    /// Running, but its file isn't written yet (the widget was just placed): a skeleton for up to a minute.
    case waiting
    case ready(Value)

    static func read(_ name: SharedFiles.Name, as type: Value.Type, now: Date,
                     in folder: URL = SharedFiles.folder) -> AppFed<Value> where Value: Decodable {
        guard AppAlive.isRunning(at: now, in: folder) else { return .closed }
        return JSONFile.load(type, from: SharedFiles.url(name, in: folder)).map(AppFed.ready) ?? .waiting
    }

    func map<New>(_ transform: (Value) -> New) -> AppFed<New> {
        switch self {
        case .closed: .closed
        case .waiting: .waiting
        case let .ready(value): .ready(transform(value))
        }
    }

    /// Entries for data that doesn't move with the clock: read again in `minutes`, or in two while waiting for the
    /// first write.
    func entries(from now: Date, after minutes: Double) -> [(date: Date, value: AppFed<Value>)] {
        let wait: Double = switch self {
        case .waiting: 2
        default: minutes
        }
        return EntryDates.refresh(from: now, after: wait).map { ($0, self) }
    }
}

extension AppFed: Equatable where Value: Equatable {}

/// The last hour of CPU, network and memory, one sample a minute (spec §5: the last hour plus the latest value).
struct SystemHistory: Codable, Equatable, Sendable {
    static let length = 60

    var cpu: [Double] = []
    var download: [Double] = []
    var upload: [Double] = []
    var memoryUsed: UInt64?
    var memoryTotal: UInt64?
    /// A `SystemStatsService.MemoryPressure` raw value.
    var memoryPressure: String?

    mutating func append(cpu: Double?, download: Double?, upload: Double?) {
        func push(_ value: Double?, to series: inout [Double]) {
            guard let value else { return }
            series.append(value)
            series.removeFirst(max(series.count - Self.length, 0))
        }
        push(cpu, to: &self.cpu)
        push(download, to: &self.download)
        push(upload, to: &self.upload)
    }

    /// A calm hour, for the widget gallery and previews.
    static var sample: SystemHistory {
        var history = SystemHistory(memoryUsed: 12_025_000_000, memoryTotal: 17_179_869_184, memoryPressure: "normal")
        for minute in 0..<length {
            let wave = sin(Double(minute) / 6)
            history.append(cpu: 0.22 + 0.14 * wave, download: 900_000 + 600_000 * wave, upload: 120_000 + 60_000 * wave)
        }
        return history
    }
}

struct NowPlayingFile: Codable, Equatable, Sendable {
    struct Track: Codable, Equatable, Sendable {
        var title: String
        var artist: String
        var album: String
        var isPlaying: Bool
        var duration: Double?
        /// Where playback was at `positionDate`; the widget runs it forward.
        var position: Double?
        var positionDate: Date?
        /// "#RRGGBB" pair sampled from the artwork, for the tile tint.
        var art: [String]
        /// `SharedFiles.images/artwork.jpg` holds this track's cover.
        var hasArtwork: Bool
    }

    var track: Track?
}

struct WiFiFile: Codable, Equatable, Sendable {
    /// nil on a Mac without Wi-Fi.
    var isOn: Bool?
}

struct StackFile: Codable, Equatable, Sendable {
    enum Source: String, Codable, CaseIterable, Sendable {
        case downloads, screenshots, recent
    }

    struct Stack: Codable, Equatable, Sendable {
        var title: String
        /// What a click opens; nil for Recent Files, which has no folder.
        var folder: String?
        var total: Int
        var newestDate: Date?
        /// Newest first, at most three; thumbnails are `SharedFiles.images/stack-<source>-<index>.png`.
        var newest: [String]
        /// SuperDock was refused the folder (Files & Folders privacy) or it's gone.
        var unreadable = false
    }

    /// `Source` raw value → stack. Only the sources a widget asked for (`StackWants`).
    var stacks: [String: Stack] = [:]
}

/// `Source` raw value → when a placed widget last asked for it. Widgets write this, so the app only reads folders
/// someone asked for: each folder can cost a privacy prompt (hard rule 7).
typealias StackWants = [String: Date]

struct AppsFile: Codable, Equatable, Sendable {
    struct App: Codable, Equatable, Sendable {
        var name: String
        var path: String
        /// File name in `SharedFiles.images`.
        var icon: String
    }

    var apps: [App] = []
}

struct PortsFile: Codable, Equatable, Sendable {
    var ports: [DevParsing.ListeningPort] = []
}

/// What `superdock://open?path=` may open: only what the app itself put on a widget, so a web page can't use the link to
/// open arbitrary files (spec §3.3).
enum OpenablePaths {
    /// `folders`: the Git repositories and photo folders added in Settings, which those widgets open on a click.
    static func contains(_ path: String, stack: StackFile?, apps: AppsFile?, folders: [String] = []) -> Bool {
        let shown = (stack?.stacks.values.flatMap { $0.newest + [$0.folder].compactMap(\.self) } ?? [])
            + (apps?.apps.map(\.path) ?? []) + folders
        return shown.contains(path)
    }
}
