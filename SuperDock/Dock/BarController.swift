import AppKit

/// Bar settings in UserDefaults, shared by the Settings UI (@AppStorage) and BarController.
enum BarPrefs {
    static let positionKey = "bar.position"
    static let gapKey = "bar.gap"
    static let defaultPosition = BarPosition.trailing
    static let defaultGap = 8.0

    static var position: BarPosition {
        UserDefaults.standard.string(forKey: positionKey).flatMap(BarPosition.init) ?? defaultPosition
    }
    static var gap: Double {
        UserDefaults.standard.object(forKey: gapKey) as? Double ?? defaultGap
    }
}

/// Keeps the bar panel next to the native Dock.
@MainActor
final class BarController {
    private let store = LayoutStore.shared
    private let bar = BarModel()
    private let panel: BarPanel
    private let tracker: NativeDockTracker
    private var defaultsObserver: NSObjectProtocol?
    private let limo: LimoController
    private var limoIsListening = false
    private var screenUnavailable = false   // locked or displays asleep
    private var powerObservers: [NSObjectProtocol] = []
    /// With auto-hide, moving from the Dock onto the bar makes macOS hide the Dock. The bar stays put while the
    /// pointer, its right-click menu or one of its popovers is on it, and tucks away once all three are gone.
    private var isHovered = false
    private var menuIsOpen = false
    private var holdObservers: [NSObjectProtocol] = []
    private var releaseTask: Task<Void, Never>?
    /// Where the Dock rests when all the way out: the bar's place while held, and half of the hold zone.
    private var dockRest: DockRest?
    /// The bar's frame when last placed beside the resting Dock; nil while it slides in or out. The hold zone uses this
    /// rather than the bar's current frame, which `layout` itself keeps moving.
    private var restingBar: CGRect?
    private var isTucking = false
    /// Polls the pointer (10 Hz) only while the bar is held with the Dock hiding or hidden, to notice it leaving the
    /// hold zone without ever entering the bar, which no tracking area reports.
    private var reachTimer: Timer?
    private var isHeld: Bool { isHovered || menuIsOpen || !(panel.childWindows ?? []).isEmpty || pointerInReach }

    private var pointerInReach: Bool {
        guard panel.isVisible, let dockRest, let restingBar else { return false }
        let screen = NSScreen.screens.first { $0.visibleFrame == dockRest.bounds }?.frame ?? panel.screen?.frame
        return BarPlacement.holdZone(bar: restingBar, dock: dockRest.frame, orientation: dockRest.orientation, screen: screen)
            .contains(NSEvent.mouseLocation)
    }

    private func watchReach() {
        guard reachTimer == nil else { return }
        reachTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.isHeld else { return }
                self.reachTimer?.invalidate()
                self.reachTimer = nil
                self.holdChanged()
            }
        }
    }

    /// The bar's frame while it's on screen, for anchoring alerts.
    var visibleFrame: NSRect? { panel.isVisible ? panel.frame : nil }

    init(tracker: NativeDockTracker, limo: LimoController) {
        self.tracker = tracker
        self.limo = limo
        panel = BarPanel(content: WidgetHost(store: store, bar: bar))
        StickySpace.add(panel)
        tracker.onChange = { [weak self] _ in self?.layout() }
        store.onChange = { [weak self] in self?.layout() }
        AgentSessionService.shared.onAlert = { [weak self] session in
            guard let self else { return }
            limo.show(session, above: panel.isVisible ? panel.frame : nil)
        }
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.panel.applyAppearance()
                self?.layout()
                self?.updateLimo()
            }
        }
        updateLimo()
        observeLockAndSleep()
        observeHold()
        // Wait one run-loop turn: sizing the bar's hosting view inside applicationDidFinishLaunching trips a SwiftUI
        // exclusivity crash (macOS 26) whenever the Dock is already visible at launch.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.tracker.start()
            // The tracker only reports changes; in replacement mode the Dock starts (and stays) hidden, so lay out once now.
            self.layout()
        }
    }

    private func observeHold() {
        panel.onHoverChange = { [weak self] hovering in
            self?.isHovered = hovering
            self?.holdChanged()
        }
        let center = NotificationCenter.default
        let watch = { [weak self] (name: Notification.Name, change: @escaping @MainActor (BarController) -> Void) in
            guard let self else { return }
            holdObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    change(self)
                    self.holdChanged()
                }
            })
        }
        watch(NSMenu.didBeginTrackingNotification) { $0.menuIsOpen = true }
        watch(NSMenu.didEndTrackingNotification) { $0.menuIsOpen = false }
        watch(NSPopover.didCloseNotification) { _ in }
    }

    /// Releasing waits a beat: crossing the gap between Dock and bar, or a popover closing as the pointer comes back,
    /// shouldn't make the bar dip.
    private func holdChanged() {
        releaseTask?.cancel()
        guard !isHeld else { return }
        releaseTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }   // cancelled by a newer change
            self?.layout()
        }
    }

    /// Slides the bar off the screen edge it shares with the hidden Dock, then hides it.
    private func tuckAway() {
        guard panel.isVisible, !isTucking else { return }
        isTucking = true
        restingBar = nil
        let screen = (panel.screen ?? NSScreen.main)?.frame ?? panel.frame
        var away = panel.frame
        if bar.isVertical {
            away.origin.x += panel.frame.midX < screen.midX ? -(away.width + 12) : away.width + 12
        } else {
            away.origin.y -= away.height + 12
        }
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = reduceMotion ? 0.15 : 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            if reduceMotion { panel.animator().alphaValue = 0 } else { panel.animator().setFrame(away, display: true) }
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.isTucking = false
                // The Dock reappeared mid-slide: put the bar back beside it. Otherwise finish hiding even if the pointer
                // came back; with no Dock to sit beside, a bar left on screen would be parked off its edge.
                guard self.tracker.dock == nil else { return self.layout() }
                self.panel.orderOut(nil)
                self.panel.alphaValue = 1
                self.updateActivity()
            }
        })
    }

    /// Nothing on the bar should tick while nobody can see it (SUPERDOCK.md §10).
    private func observeLockAndSleep() {
        let distributed = DistributedNotificationCenter.default()
        let workspace = NSWorkspace.shared.notificationCenter
        watch(distributed, .init("com.apple.screenIsLocked"), unavailable: true)
        watch(distributed, .init("com.apple.screenIsUnlocked"), unavailable: false)
        watch(workspace, NSWorkspace.screensDidSleepNotification, unavailable: true)
        watch(workspace, NSWorkspace.screensDidWakeNotification, unavailable: false)
    }

    private func watch(_ center: NotificationCenter, _ name: Notification.Name, unavailable: Bool) {
        powerObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.screenUnavailable = unavailable
                self?.updateActivity()
            }
        })
    }

    private func updateActivity() {
        let active = panel.isVisible && !screenUnavailable
        if bar.isActive != active { bar.isActive = active }
    }

    /// Limo needs agent status even when no board tile is on the bar, so it holds its own subscription.
    private func updateLimo() {
        let enabled = UserDefaults.standard.object(forKey: LimoController.enabledKey) as? Bool ?? true
        guard enabled != limoIsListening else { return }
        limoIsListening = enabled
        if enabled { AgentSessionService.shared.subscribe() } else { AgentSessionService.shared.unsubscribe() }
    }

    /// An empty bar still shows its two-column "Add widgets" invitation.
    private var tileColumns: Int { store.tiles.isEmpty ? TileSize.medium.columns : store.totalColumns }

    private func layout() {
        guard BarVisibility.isVisible() else { return hideBar() }
        if DockReplacement.isEnabled { return layoutAsDock() }
        if bar.showsAppStrip { bar.showsAppStrip = false }
        guard let dock = tracker.dock else {
            // Held means the pointer is on its way from the Dock to the bar, or on it: the bar keeps its place.
            return isHeld && panel.isVisible ? watchReach() : tuckAway()
        }
        let rest = DockRest.updated(dockRest, dock: dock.frame, bounds: dock.visibleFrame)
        dockRest = rest
        // A resting bar that's held stays where it is while auto-hide slides the Dock away. One still sliding in
        // with a revealing Dock isn't held back.
        let isPinned = isHeld && panel.isVisible && restingBar != nil && !rest.isAtRest(dock.frame)
        let placedDock = isPinned ? rest.frame : dock.frame
        if isPinned { watchReach() }
        // Built-in and external displays each have their own active profile.
        let screen = NSScreen.screens.first { $0.visibleFrame == dock.visibleFrame }
        let displayID = screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        let kind: DisplayKind = displayID.map { CGDisplayIsBuiltin($0) != 0 } ?? true ? .builtIn : .external
        if store.display != kind { store.display = kind }

        let isVertical = rest.orientation != .bottom
        let thickness = isVertical ? placedDock.width : placedDock.height
        // Only assign on change: layout runs at 60 Hz while the Dock animates, and each assignment re-renders the tiles.
        if bar.isVertical != isVertical { bar.isVertical = isVertical }
        if bar.thickness != thickness { bar.thickness = thickness }

        let frame = BarPlacement.barFrame(
            dock: placedDock, bounds: dock.visibleFrame,
            position: BarPrefs.position, gap: BarPrefs.gap,
            length: BarPlacement.barLength(columns: tileColumns, thickness: thickness)
        )
        restingBar = isPinned || rest.isAtRest(dock.frame) ? frame : nil
        panel.alphaValue = 1
        panel.setFrame(frame, display: true)
        if !panel.isVisible { panel.orderFrontRegardless() }
        updateActivity()
    }

    /// Widgets-only mode. `bar.isActive` going false unmounts every tile and so stops the services behind them. It's
    /// set even when the panel was never shown: `isActive` starts true, and a widgets-only launch never shows it.
    private func hideBar() {
        restingBar = nil
        if panel.isVisible { panel.orderOut(nil) }
        updateActivity()
    }

    // ponytail: bottom of the main screen only; side positions and multi-display placement come later if wanted.
    /// Replacement mode: the system Dock is hidden, so the bar takes its place, centred at the bottom of the main
    /// screen with the app strip first.
    private func layoutAsDock() {
        guard let screen = NSScreen.screens.first else { return }
        AppStrip.shared.onChange = { [weak self] in self?.layout() }
        let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        let kind: DisplayKind = displayID.map { CGDisplayIsBuiltin($0) != 0 } ?? true ? .builtIn : .external
        if store.display != kind { store.display = kind }

        // Icons match the size the user chose for the system Dock.
        let iconSize = (SystemDockPrefs().value("tilesize") as? Double).map { CGFloat($0) } ?? 48
        let thickness = iconSize + 2 * BarPlacement.tileSpacing
        if bar.isVertical { bar.isVertical = false }
        if bar.thickness != thickness { bar.thickness = thickness }
        if !bar.showsAppStrip { bar.showsAppStrip = true }

        let separator: CGFloat = 1 + BarPlacement.tileSpacing
        let columns = tileColumns + AppStrip.shared.items.count + 1   // + Trash
        let length = BarPlacement.barLength(columns: columns, thickness: thickness) + separator
        panel.setFrame(NSRect(x: screen.frame.midX - length / 2, y: screen.frame.minY + 4, width: length, height: thickness),
                       display: true)
        if !panel.isVisible { panel.orderFrontRegardless() }
        updateActivity()
    }
}
