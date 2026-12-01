import Foundation
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// The app's side of the desktop widgets: keeps the data services running while their widgets are on the desktop,
/// and tells WidgetKit when there's news. Reloads come out of a daily budget (roughly 40–70), so routine changes are
/// passed on at most every 10 minutes; an agent newly needing you goes through within a minute.
@MainActor
enum DesktopWidgetReloads {
    private static var lastReload: [String: Date] = [:]
    private static var watched: Set<String> = []
    private static var timer: Timer?

    // ponytail: a widget added between checks waits up to 15 minutes; never unsubscribes after a widget is removed.

    /// Checks now and every 15 minutes which SuperDock widgets are placed, and subscribes their services for good.
    static func watchPlacedWidgets() {
        checkPlacedWidgets()
        timer = Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { _ in
            MainActor.assumeIsolated { checkPlacedWidgets() }
        }
    }

    static func limitsChanged() {
        reload(DesktopWidgetKind.aiLimits, minimumGap: 600)
    }

    static func agentsChanged(urgent: Bool) {
        reload(DesktopWidgetKind.agents, minimumGap: urgent ? 60 : 600)
    }

    static func themesChanged() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    // ponytail: a change inside the gap waits for the next change or the widget's own half-hourly reload.
    private static func reload(_ kind: String, minimumGap: TimeInterval, now: Date = .now) {
        guard now.timeIntervalSince(lastReload[kind] ?? .distantPast) >= minimumGap else { return }
        lastReload[kind] = now
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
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
        for kind in kinds.subtracting(watched) {
            switch kind {
            case DesktopWidgetKind.aiLimits: AIUsageService.shared.subscribe()
            case DesktopWidgetKind.agents: AgentSessionService.shared.subscribe()
            default: continue
            }
            watched.insert(kind)
        }
    }
}
