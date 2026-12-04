import Foundation
import Observation
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// The app's side of the desktop widgets: keeps the data services running while their widgets are on the desktop,
/// and tells WidgetKit when there's news. Reloads come out of a daily budget (roughly 40–70), so routine changes are
/// passed on at most every 10 minutes; agent status changes go through within a minute.
@MainActor
enum DesktopWidgetReloads {
    private static var lastReload: [String: Date] = [:]
    private static var watched: Set<String> = []
    private(set) static var placedKinds: Set<String> = []
    private static var timer: Timer?
    private static var settling: [String: Task<Void, Never>] = [:]
    private static var deferred: [String: Task<Void, Never>] = [:]
    private static var lastOnPower: Bool?
    private static var thermalObserver: NSObjectProtocol?

    // ponytail: never unsubscribes after a widget is removed; the services and feeds it started run until quit.

    /// Every minute: SuperDock's heartbeat and app-fed data (DesktopWidgetFeeds), then which widgets are placed, so a
    /// newly placed widget's service or feed starts within a minute.
    static func watchPlacedWidgets() {
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: AppAlive.interval, repeats: true) { _ in
            MainActor.assumeIsolated { tick() }
        }
    }

    private static func tick() {
        DesktopWidgetFeeds.beat()
        checkPlacedWidgets()
    }

    static func limitsChanged() {
        reload(DesktopWidgetKind.aiLimits, minimumGap: 600)
    }

    // macOS logs agents reloads as budget-exempt ("free"), so the board can afford to track every status change.
    static func agentsChanged() {
        reload(DesktopWidgetKind.agents, minimumGap: 60)
    }

    static func themesChanged() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The city or repository changed in Settings; every widget that reads `widget-settings.json` reads it again.
    static func prefsChanged() {
        WidgetCenter.shared.reloadAllTimelines()
        DevFeed.writeGit(gap: 0)
        ContactsFeed.write()
        PhotosFeed.write()
    }

    /// The bar changed a file desktop widgets show. Waits for the edit to settle (typing a note), then reloads; a
    /// widget's own taps reload it without this.
    static func sharedFileChanged(_ name: SharedFiles.Name) {
        let kinds: [String] = switch name {
        case .trackers: [DesktopWidgetKind.pomodoro, DesktopWidgetKind.timer, DesktopWidgetKind.stopwatch, DesktopWidgetKind.water,
                         DesktopWidgetKind.focusStats]
        case .note: [DesktopWidgetKind.note]
        case .todos: [DesktopWidgetKind.todo]
        default: []
        }
        for kind in kinds {
            settling[kind]?.cancel()
            settling[kind] = Task {
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    return   // a newer edit reloads instead
                }
                WidgetCenter.shared.reloadTimelines(ofKind: kind)
            }
        }
    }

    /// At most one reload per `minimumGap`; a change inside the gap reloads once at its end, carrying every change made
    /// meanwhile.
    static func reload(_ kind: String, minimumGap: TimeInterval, now: Date = .now) {
        let wait = (lastReload[kind] ?? .distantPast).addingTimeInterval(minimumGap).timeIntervalSince(now)
        guard wait > 0 else {
            deferred[kind]?.cancel()
            deferred[kind] = nil
            lastReload[kind] = now
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
            return
        }
        guard deferred[kind] == nil else { return }
        deferred[kind] = Task {
            do {
                try await Task.sleep(for: .seconds(wait))
            } catch {
                return   // superseded by a reload outside the gap
            }
            deferred[kind] = nil
            reload(kind, minimumGap: minimumGap)
        }
    }

    /// Plugging in or out shows at once; the level creeping down waits for the widget's own half-hourly refresh, so
    /// battery reloads stay well inside the daily budget.
    private static func watchBattery() {
        SystemStatsService.shared.subscribe(.battery)
        keepObserving({ SystemStatsService.shared.battery?.isOnPower }, onChange: { onPower in
            guard onPower != lastOnPower else { return }
            lastOnPower = onPower
            reload(DesktopWidgetKind.battery, minimumGap: 60)
        })
    }

    private static func watchThermal() {
        thermalObserver = NotificationCenter.default.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification,
                                                                 object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { reload(DesktopWidgetKind.thermal, minimumGap: 60) }
        }
    }

    private static func checkPlacedWidgets() {
        // The callback form: the async one needs macOS 15.
        WidgetCenter.shared.getCurrentConfigurations { result in
            switch result {
            case let .success(widgets):
                let kinds = Set(widgets.map(\.kind))
                Task { @MainActor in subscribe(to: kinds) }
            case let .failure(error):
                log.error("Couldn't list placed widgets: \(error)")
            }
        }
    }

    private static func subscribe(to kinds: Set<String>) {
        placedKinds = kinds
        for kind in kinds.subtracting(watched) {
            switch kind {
            case DesktopWidgetKind.aiLimits: AIUsageService.shared.subscribe()
            case DesktopWidgetKind.agents: AgentSessionService.shared.subscribe()
            case DesktopWidgetKind.battery: watchBattery()
            case DesktopWidgetKind.thermal: watchThermal()
            default: guard DesktopWidgetFeeds.start(kind) else { continue }
            }
            watched.insert(kind)
        }
    }
}

/// Calls `onChange` with what `read` returns now and again after every change to the observable state it reads, for
/// as long as the app runs. `withObservationTracking` fires once per registration, so each change registers again.
@MainActor
func keepObserving<Value>(_ read: @escaping @MainActor @Sendable () -> Value,
                          onChange: @escaping @MainActor @Sendable (Value) -> Void) {
    let value = withObservationTracking(read) {
        Task { @MainActor in keepObserving(read, onChange: onChange) }
    }
    onChange(value)
}
