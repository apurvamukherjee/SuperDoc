import AppKit
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// The app's half of the app-fed widgets (spec §3.2, §3.3): the heartbeat they look for, the files they show and the
/// commands their buttons send. Each feed starts the first time its widget is found placed and runs until quit.
@MainActor
enum DesktopWidgetFeeds {
    /// What an app-fed kind needs: `start` once when it's first placed, then `poll` every minute (nil: event-driven).
    private struct Feed {
        var start: @MainActor () -> Void = {}
        var poll: (@MainActor () -> Void)?
    }

    /// App-fed kinds.
    private static let feeds: [String: Feed] = [
        DesktopWidgetKind.cpu: Feed(poll: { SystemHistoryRecorder.sample() }),
        DesktopWidgetKind.memory: Feed(poll: { SystemHistoryRecorder.sample() }),
        DesktopWidgetKind.network: Feed(poll: { SystemHistoryRecorder.sample() }),
        DesktopWidgetKind.nowPlaying: Feed(start: { NowPlayingFeed.start() }),
        DesktopWidgetKind.wifi: Feed(poll: { writeWiFi() }),
        DesktopWidgetKind.stack: Feed(poll: { FilesFeed.writeStacks() }),
        DesktopWidgetKind.apps: Feed(poll: { FilesFeed.writeApps() }),
        DesktopWidgetKind.ports: Feed(poll: { DevFeed.writePorts() }),
        DesktopWidgetKind.git: Feed(poll: { DevFeed.writeGit() }),
        DesktopWidgetKind.upNext: Feed(start: { CalendarFeed.start(.calendars) }, poll: { CalendarFeed.writeCalendar() }),
        DesktopWidgetKind.agenda: Feed(start: { CalendarFeed.start(.calendars) }, poll: { CalendarFeed.writeCalendar() }),
        DesktopWidgetKind.reminders: Feed(start: { CalendarFeed.start(.reminders) }, poll: { CalendarFeed.writeReminders() }),
        DesktopWidgetKind.birthdays: Feed(start: { PermissionCenter.askOnce(.contacts) }, poll: { CalendarFeed.writeBirthdays() }),
        DesktopWidgetKind.appTime: Feed(start: { AppTimeFeed.start() }, poll: { AppTimeFeed.sample() }),
        DesktopWidgetKind.shortcuts: Feed(poll: { ShortcutsFeed.write() }),
        DesktopWidgetKind.contacts: Feed(start: { PermissionCenter.askOnce(.contacts) }, poll: { ContactsFeed.write() }),
        DesktopWidgetKind.steps: Feed(poll: { HealthFeed.importExport() }),
        DesktopWidgetKind.sleep: Feed(poll: { HealthFeed.importExport() }),
        DesktopWidgetKind.heartRate: Feed(poll: { HealthFeed.importExport() }),
        DesktopWidgetKind.activity: Feed(poll: { HealthFeed.importExport() }),
        DesktopWidgetKind.weight: Feed(poll: { HealthFeed.importExport() }),
        DesktopWidgetKind.photos: Feed(poll: { PhotosFeed.write() }),
        DesktopWidgetKind.devices: Feed(poll: { DevicesFeed.write() })
    ]
    private static var placed: Set<String> = []
    /// Limo's speech bubble, for failures you caused directly (spec §7), e.g. a Shortcut that's gone. Set at launch.
    static var say: (@MainActor (String) -> Void)?
    private static var lastWiFi: WiFiFile?

    /// Every minute: the heartbeat, then each polled feed.
    static func beat(now: Date = .now) {
        JSONFile.save(AppAlive(date: now), to: SharedFiles.url(.alive))
        PermissionCenter.publish()
        // Write only when there's something new: every write reloads the tracker widgets.
        var trackers = SharedStore.shared.trackers
        trackers.recordFinishedPomodoro(at: now)
        if trackers != SharedStore.shared.trackers { SharedStore.shared.updateTrackers { $0.recordFinishedPomodoro(at: now) } }
        BreakAlerts.sync(isPlaced: DesktopWidgetReloads.placedKinds.contains(DesktopWidgetKind.breaks), now: now)
        for kind in placed { feeds[kind]?.poll?() }
    }

    /// Starts `kind`'s feed once; false for kinds that aren't app-fed.
    static func start(_ kind: String) -> Bool {
        guard let feed = feeds[kind] else { return false }
        guard placed.insert(kind).inserted else { return true }
        feed.start()
        feed.poll?()
        return true
    }

    /// Handlers for desktop-widget buttons. AppDelegate calls this before `CommandInbox.shared.start()`.
    static func registerCommands() {
        let inbox = CommandInbox.shared
        inbox.handle("nowPlaying") { command in
            guard let media = MediaCommand(rawValue: command.args["value"] ?? "") else { return }
            NowPlayingService.shared.send(media)
        }
        inbox.handle("quickAction") { command in
            QuickAction(rawValue: command.args["value"] ?? "")?.run()
        }
        inbox.handle("wifi.toggle") { _ in
            if let isOn = WiFiControl.isOn { WiFiControl.setPower(!isOn) }
            writeWiFi()
        }
        inbox.handle("reminders.complete") { command in
            CalendarFeed.complete(command.args["value"] ?? "")
        }
        inbox.handle("shortcuts.run") { command in
            ShortcutsFeed.run(command.args["value"] ?? "")
        }
    }

    /// Wi-Fi on or off, polled each minute and straight after a widget toggle.
    private static func writeWiFi() {
        let file = WiFiFile(isOn: WiFiControl.isOn)
        guard file != lastWiFi else { return }
        lastWiFi = file
        JSONFile.save(file, to: SharedFiles.url(.wifi))
        DesktopWidgetReloads.reload(DesktopWidgetKind.wifi, minimumGap: 600)
    }

    /// Quitting: app-fed widgets switch to "Open SuperDock" now rather than at their next refresh.
    static func appWillQuit() {
        do {
            try FileManager.default.removeItem(at: SharedFiles.url(.alive))
        } catch {
            log.error("Couldn't remove the heartbeat: \(error)")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// `superdock://open?path=`: only paths a widget was shown.
    static func open(_ path: String) {
        let stack = JSONFile.load(StackFile.self, from: SharedFiles.url(.stack))
        let apps = JSONFile.load(AppsFile.self, from: SharedFiles.url(.apps))
        let prefs = JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()
        guard OpenablePaths.contains(path, stack: stack, apps: apps, folders: prefs.gitRepositories + prefs.photoFolders) else {
            return log.error("Ignored an open link for a path no widget showed: \(path, privacy: .private)")
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }
}
