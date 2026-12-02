import Foundation
import ImageIO
import UniformTypeIdentifiers
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

enum DesktopWidgetKind {
    static let aiLimits = "dev.superdock.ai-limits"
    static let agents = "dev.superdock.agents"
    static let date = "dev.superdock.date"

    /// A ported bar widget's kind: its bar id under SuperDock's prefix (spec §3.5).
    static func bar(_ id: String) -> String { "dev.superdock.\(id)" }

    // Kinds the app reloads or feeds. Kinds only the extension names are spelled with `bar(_:)` there.
    static let pomodoro = bar("productivity.pomodoro")
    static let timer = bar("productivity.timer")
    static let stopwatch = bar("productivity.stopwatch")
    static let water = bar("productivity.water")
    static let note = bar("productivity.note")
    static let todo = bar("productivity.todo")
    static let uuid = bar("dev.uuid")
    static let password = bar("dev.password")
    static let battery = bar("system.battery")
    static let thermal = bar("system.thermal")
    static let cpu = bar("system.cpu")
    static let memory = bar("system.memory")
    static let network = bar("system.network")
    static let nowPlaying = bar("media.nowPlaying")
    static let quickActions = bar("controls.quickActions")
    static let wifi = bar("controls.wifi")
    static let stack = bar("files.stack")
    static let apps = "dev.superdock.files.apps"
    static let ports = bar("dev.ports")
    static let git = bar("dev.gitStatus")

    // Part 3: new widgets, named `dev.superdock.<area>.<name>`.
    static let upNext = "dev.superdock.calendar.upNext"
    static let agenda = "dev.superdock.calendar.agenda"
    static let reminders = "dev.superdock.calendar.reminders"
    static let birthdays = "dev.superdock.calendar.birthdays"
    static let countdown = "dev.superdock.calendar.countdown"
    static let timeZones = "dev.superdock.calendar.timeZones"
    static let mood = "dev.superdock.habits.mood"
    static let habits = "dev.superdock.habits.habits"
    static let breaks = "dev.superdock.habits.breaks"
    static let top3 = "dev.superdock.focus.top3"
    static let focusStats = "dev.superdock.focus.stats"
    static let appTime = "dev.superdock.focus.appTime"
    static let shortcuts = "dev.superdock.focus.shortcuts"
    static let contacts = "dev.superdock.focus.contacts"
    static let headlines = "dev.superdock.info.headlines"
    static let rates = "dev.superdock.info.rates"
    static let airQuality = "dev.superdock.info.airQuality"
    static let quote = "dev.superdock.info.quote"
    static let markets = "dev.superdock.info.markets"
    static let photos = "dev.superdock.info.photos"
    static let steps = "dev.superdock.health.steps"
    static let sleep = "dev.superdock.health.sleep"
    static let heartRate = "dev.superdock.health.heartRate"
    static let activity = "dev.superdock.health.activity"
    static let weight = "dev.superdock.health.weight"
    static let devices = "dev.superdock.devices.batteries"
    /// Reloaded together when an iPhone export or a manual entry arrives.
    static let health = [steps, sleep, heartRate, activity, weight]
}

// ponytail: read-only sandbox exceptions instead of an App Group, because ad-hoc builds have no Team ID; move to a
// TEAMID-prefixed group container once SuperDock is Developer ID signed.

/// Where the app and the widget extension meet. The extension is sandboxed and can read only these paths
/// (`SuperDockWidgets.entitlements`), so they're spelled from the real home folder: inside the sandbox,
/// `URL.applicationSupportDirectory` and `homeDirectoryForCurrentUser` point into the extension's container.
enum DesktopWidgetFiles {
    static let home: URL = {
        guard let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir else { return URL.homeDirectory }
        return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
    }()

    static let support = home.appending(path: "Library/Application Support/SuperDock", directoryHint: .isDirectory)
    /// Themes and their pictures.
    static let folder = support.appending(path: "Desktop Widgets", directoryHint: .isDirectory)
    /// Same file as `ClaudeStatusLineBridge.limitsFile`.
    static let claudeLimits = support.appending(path: "claude-limits.json")
    static let codexSessions = home.appending(path: ".codex/sessions", directoryHint: .isDirectory)
    static let claudeSessions = home.appending(path: ".claude/sessions", directoryHint: .isDirectory)
}

enum DesktopWidgetThemeError: Error {
    case unreadableImage(URL)
    case writeFailed(URL)
}

/// A look for a desktop widget, chosen per widget in its Edit Widget menu. The built-ins are always there; the
/// user's own (pictures and colours) are made in Settings → Appearance.
struct DesktopWidgetTheme: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    /// Text, track and fill colours. nil follows the system's light/dark mode.
    var surface: SurfaceStyle?
    /// "#RRGGBB": one is a flat fill, two a diagonal gradient. Empty means the surface's own fill.
    var colors: [String] = []
    /// A picture in `DesktopWidgetFiles.folder`, drawn instead of `colors`.
    var image: String?
    /// Darkens (light text) or lightens (dark text) the background so text stays readable on a busy picture.
    var dim: Double = 0

    static let automatic = Self(id: "auto", name: String(localized: "Automatic"))
    static let builtIn: [Self] = [
        automatic,
        Self(id: "dark", name: String(localized: "Dark"), surface: .solidDark),
        Self(id: "light", name: String(localized: "Light"), surface: .solidLight),
        Self(id: "paper", name: String(localized: "Paper"), surface: .paper)
    ]

    func surface(isDark: Bool) -> SurfaceStyle { surface ?? (isDark ? .solidDark : .solidLight) }

    func imageURL(in folder: URL = DesktopWidgetFiles.folder) -> URL? {
        image.map { folder.appending(path: $0) }
    }
}

// MARK: - Storage

extension DesktopWidgetTheme {
    private static func file(in folder: URL) -> URL { folder.appending(path: "themes.json") }

    static func custom(in folder: URL = DesktopWidgetFiles.folder) -> [Self] {
        JSONFile.load([Self].self, from: file(in: folder)) ?? []
    }

    static func saveCustom(_ themes: [Self], in folder: URL = DesktopWidgetFiles.folder) {
        JSONFile.save(themes, to: file(in: folder))
    }

    static func all(in folder: URL = DesktopWidgetFiles.folder) -> [Self] {
        builtIn + custom(in: folder)
    }

    /// The theme a widget was set to; Automatic when it was deleted since.
    static func named(_ id: String?, in folder: URL = DesktopWidgetFiles.folder) -> Self {
        all(in: folder).first { $0.id == id } ?? automatic
    }

    /// Copies a picture into the widgets folder, scaled down so the widget (which has a small memory limit) never
    /// decodes a full-size photo. Returns the new file's name for `image`.
    static func importImage(_ source: URL, into folder: URL = DesktopWidgetFiles.folder, maxPixels: Int = 1600) throws -> String {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels
        ]
        guard let imageSource = CGImageSourceCreateWithURL(source as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            throw DesktopWidgetThemeError.unreadableImage(source)
        }
        let name = UUID().uuidString + ".jpg"
        let destination = folder.appending(path: name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let writer = CGImageDestinationCreateWithURL(destination as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw DesktopWidgetThemeError.writeFailed(destination)
        }
        CGImageDestinationAddImage(writer, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(writer) else { throw DesktopWidgetThemeError.writeFailed(destination) }
        return name
    }

    func deleteImage(in folder: URL = DesktopWidgetFiles.folder) {
        guard let url = imageURL(in: folder), FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            // Only an orphaned picture is left behind; the theme itself is already gone.
            log.error("Couldn't delete \(url.lastPathComponent): \(error)")
        }
    }
}
