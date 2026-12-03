import SwiftUI
import WidgetKit

// Health widgets read the imported export and the manual entries, so they work with SuperDock closed.

struct HealthValue {
    var snapshot: HealthSnapshot
    var stepGoal: Int
}

/// Not set up yet: no export and nothing typed.
private struct HealthBody<Content: View>: View {
    let value: HealthValue
    @ViewBuilder let content: () -> Content

    var body: some View {
        if value.snapshot.isEmpty {
            TileStateView(state: .empty(title: String(localized: "No health data"),
                                        detail: String(localized: "Set it up in SuperDock Settings → Appearance → Health")))
        } else {
            content()
        }
    }
}

@MainActor
private func healthWidget<Content: View>(_ kind: String, _ name: LocalizedStringKey, _ description: LocalizedStringKey,
                                         _ families: [WidgetFamily],
                                         @ViewBuilder content: @escaping (HealthValue, Date) -> Content) -> some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: ThemedWidgetIntent.self,
                           provider: ThemedProvider(sample: HealthReads.sample) { HealthReads.read(goal: nil, now: $0) }) { entry in
        ThemedWidgetView(entry: entry, kind: kind) { value, date in HealthBody(value: value) { content(value, date) } }
    }
    .configurationDisplayName(name)
    .description(description)
    .supportedFamilies(families)
    .contentMarginsDisabled()
}

/// Steps alone has its own intent: a daily goal picked in Edit Widget.
struct StepsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.steps, intent: StepsWidgetIntent.self,
                               provider: ThemedProvider(sample: HealthReads.sample) { intent, now in
                                   HealthReads.read(goal: intent.goal, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.steps) { value, date in
                HealthBody(value: value) { StepsView(snapshot: value.snapshot, goal: value.stepGoal, now: date) }
            }
        }
        .configurationDisplayName("Steps")
        .description("Today's steps against your goal, from your iPhone.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct SleepDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        healthWidget(DesktopWidgetKind.sleep, "Sleep", "Last night, and your week.",
                     [.systemSmall, .systemMedium]) { value, date in
            SleepView(snapshot: value.snapshot, now: date)
        }
    }
}

struct HeartRateDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        healthWidget(DesktopWidgetKind.heartRate, "Heart Rate", "Resting heart rate and its week.",
                     [.systemSmall]) { value, date in
            HeartRateView(snapshot: value.snapshot, now: date)
        }
    }
}

struct ActivityDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        healthWidget(DesktopWidgetKind.activity, "Activity", "Move, exercise and stand.",
                     [.systemSmall, .systemMedium]) { value, date in
            ActivityView(snapshot: value.snapshot, now: date)
        }
    }
}

struct WeightDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        healthWidget(DesktopWidgetKind.weight, "Weight", "Your latest weight and 30-day trend.",
                     [.systemSmall, .systemMedium]) { value, date in
            WeightView(snapshot: value.snapshot, now: date)
        }
    }
}

enum HealthReads {
    static var sample: HealthValue {
        let export = HealthExport(version: 1, exportedAt: .now - 1800, stepsToday: 6_840, activeEnergyKcalToday: 320,
                                  exerciseMinutesToday: 22, standHoursToday: 8,
                                  sleepHoursLast7: [7, 6.5, 8, 7.2, 5.9, 7.8, 7.4],
                                  restingHeartRateLast7: [58, 57, 59, 60, 58, 57, 56],
                                  weightKgLast30: [72.8, 72.6, 72.7, 72.4, 72.3, 72.5, 72.1])
        return HealthValue(snapshot: HealthSnapshot.make(export: export, manual: HealthManual()), stepGoal: 10_000)
    }

    /// Re-read hourly (an import lands at most every 15 minutes) and at midnight.
    /// `goal`: the Steps widget's own goal from Edit Widget; nil means the one in Settings.
    static func read(goal: Int?, now: Date) -> [(date: Date, value: HealthValue)] {
        let export = JSONFile.load(HealthExport.self, from: SharedFiles.url(.healthExport))
        let manual = JSONFile.load(HealthManual.self, from: SharedFiles.url(.healthManual)) ?? HealthManual()
        let goal = goal ?? (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()).stepGoal
        let value = HealthValue(snapshot: HealthSnapshot.make(export: export, manual: manual), stepGoal: goal)
        let midnight = Calendar.current.startOfDay(for: now).addingTimeInterval(86_400)
        return [(now, value), (min(now.addingTimeInterval(3600), midnight), value)]
    }
}
