import AppKit
import Carbon.HIToolbox
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "app")

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var barController: BarController?
    private var windowFeatures: WindowFeatures?
    private var clipboardFeatures: ClipboardFeatures?
    private var wallpaper: LiveWallpaper?
    private var termSignal: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        GalleryRenderer.runIfRequested()
        #endif
        // Before anything else: if SuperDock crashed while hiding the system Dock, put the user's settings back and
        // turn the mode off. Hard rule 9.
        let replaces = DockReplacement.standard.reconcile(enabled: DockReplacement.isEnabled && BarVisibility.isVisible())
        UserDefaults.standard.set(replaces, forKey: DockReplacement.enabledKey)
        // Before any tile draws: the bar's trackers now live where the desktop widgets can see them.
        SharedMigration.run()
        do {
            try SharedStore.shared.watch()
        } catch {
            log.error("Desktop widget changes won't reach the bar: \(error)")
        }
        SharedStore.shared.onChange = { name, byWidget in
            if name == .trackers { CountdownAlerts.sync(SharedStore.shared.trackers.countdownEnds) }
            if !byWidget { DesktopWidgetReloads.sharedFileChanged(name) }
        }
        // A countdown started from a widget while SuperDock was closed gets its alert now.
        CountdownAlerts.sync(SharedStore.shared.trackers.countdownEnds)
        quitCleanlyOnSIGTERM()

        // First launch gets the full welcome flow (which includes Accessibility); later launches only re-ask if access was lost.
        // Widgets-only mode needs no Accessibility at launch; features that use it ask on first use.
        if Onboarding.isNeeded {
            Onboarding.show()
        } else if BarVisibility.isVisible() {
            Onboarding.showAccessibilityIfNeeded()
        }
        // Created even without access: the tracker keeps retrying, so the bar appears as soon as access is granted.
        let tracker = NativeDockTracker()
        let limo = LimoController()
        let bar = BarController(tracker: tracker, limo: limo)
        barController = bar
        DesktopWidgetFeeds.say = { [weak bar] message in
            limo.show(message: message, symbol: "exclamationmark.triangle", color: Palette.amber, action: nil,
                      above: bar?.visibleFrame)
        }
        windowFeatures = WindowFeatures(tracker: tracker, alerts: limo) { [weak bar] in bar?.visibleFrame }
        clipboardFeatures = ClipboardFeatures()
        wallpaper = LiveWallpaper()
        DesktopWidgetReloads.watchPlacedWidgets()

        HotKeys.shared.register(.init(keyCode: kVK_ANSI_L, modifiers: controlKey | optionKey | cmdKey)) { Launchpad.shared.toggle() }
        HotKeys.shared.register(.init(keyCode: kVK_ANSI_P, modifiers: controlKey | optionKey | cmdKey)) {
            LayoutStore.shared.activateNext()
        }
        DesktopWidgetFeeds.registerCommands()
        // Last, so every feature has registered its command handlers first.
        do {
            try CommandInbox.shared.start()
        } catch {
            log.error("Desktop widget buttons won't reach SuperDock: \(error)")
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            switch SuperDockLink(url) {
            case .app:
                continue   // launching SuperDock was the point, and it's running now
            case let .open(target):
                NSWorkspace.shared.open(target)
            case .note:
                TileEditor.show("productivity.note")
            case .todo:
                TileEditor.show("productivity.todo")
            case .top3:
                Top3Editor.show()
            case let .openPath(path):
                DesktopWidgetFeeds.open(path)
            case let .grant(permission):
                PermissionCenter.ask(permission)
            case let .tap(kind, path):
                WidgetTaps.open(kind: kind, path: path)
            case nil:
                log.error("Ignored a link SuperDock doesn't open: \(url.absoluteString, privacy: .private)")
            }
        }
    }

    /// `kill`, `launchctl` and some updaters send SIGTERM, which AppKit doesn't turn into a normal quit, so
    /// applicationWillTerminate (and the Dock restore) would be skipped. Route it through NSApp.terminate instead.
    private func quitCleanlyOnSIGTERM() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { MainActor.assumeIsolated { NSApp.terminate(nil) } }
        source.resume()
        termSignal = source
    }

    /// The system Dock comes back whenever SuperDock isn't running; the next launch hides it again if the mode is on.
    func applicationWillTerminate(_ notification: Notification) {
        DockReplacement.standard.restore()
        DesktopWidgetFeeds.appWillQuit()
    }
}
