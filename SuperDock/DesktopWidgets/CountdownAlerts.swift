import Foundation
import UserNotifications
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "productivity")

/// The "done" alert for Pomodoro and Timer, wherever the countdown was started (bar or desktop widget): the app keeps
/// the pending notifications in step with `TrackerState.countdownEnds`. It alerts while SuperDock runs (spec §5).
enum CountdownAlerts {
    /// Bar widget id → alert title.
    static let titles = [
        "productivity.pomodoro": String(localized: "Focus session done. Take a break."),
        "productivity.timer": String(localized: "Timer finished")
    ]

    struct Plan: Equatable {
        /// Id → seconds from now.
        var schedule: [String: TimeInterval] = [:]
        var cancel: Set<String> = []
    }

    static func plan(_ ends: [String: Date], now: Date) -> Plan {
        var plan = Plan()
        for id in titles.keys {
            if let end = ends[id], end > now {
                plan.schedule[id] = end.timeIntervalSince(now)
            } else {
                plan.cancel.insert(id)
            }
        }
        return plan
    }

    /// Asks for Notifications permission the first time there's something to schedule, which is the first timer
    /// start (SUPERDOCK.md §8). Re-adding a pending request with the same id replaces it.
    static func sync(_ ends: [String: Date], now: Date = .now) {
        let plan = plan(ends, now: now)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Array(plan.cancel))
        guard !plan.schedule.isEmpty else { return }
        // `@Sendable`: the handler runs on a background queue.
        center.requestAuthorization(options: [.alert, .sound]) { @Sendable granted, error in
            if let error { log.error("Notification permission failed: \(error)") }
            guard granted else { return }
            for (id, seconds) in plan.schedule {
                let content = UNMutableNotificationContent()
                content.title = titles[id] ?? ""
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
                UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
        }
    }
}
