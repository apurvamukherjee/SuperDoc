import SwiftUI
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-system")

// System widgets. Battery, Disk, Uptime and Thermal read the Mac in the widget's own process; SuperDock reloads Battery
// on plug and unplug and Thermal when the state changes. CPU, Memory and Network are app-fed.

struct BatteryDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.battery, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: SystemReads.sampleBattery, read: SystemReads.battery)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.battery) { battery, _ in BatteryTileView(battery: battery) }
        }
        .configurationDisplayName("Battery")
        .description("Charge, and the time left or the time to full.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct DiskDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("system.disk"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: SystemReads.sampleDisk, read: SystemReads.disk)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("system.disk")) { disk, _ in DiskTileView(disk: disk) }
        }
        .configurationDisplayName("Disk")
        .description("Free space on your startup disk.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct UptimeDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("system.uptime"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.minutes)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("system.uptime")) { date, _ in
                UptimeTileView(boot: UptimeWidget.bootDate, now: date)
            }
        }
        .configurationDisplayName("Uptime")
        .description("How long since your Mac started.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct ThermalDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.thermal, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: ProcessInfo.ThermalState.nominal, read: SystemReads.thermal)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.thermal) { state, _ in ThermalTileView(state: state) }
        }
        .configurationDisplayName("Thermal")
        .description("Whether your Mac is running cool or hot.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

enum SystemReads {
    static var sampleBattery: SystemStatsService.Battery? {
        SystemStatsService.Battery(level: 0.72, isCharging: false, isOnPower: false, minutesRemaining: 312, minutesToFull: nil)
    }

    static var sampleDisk: SystemStatsService.Disk? {
        SystemStatsService.Disk(available: 212_000_000_000, total: 494_000_000_000, purgeable: 18_000_000_000, name: "Macintosh HD")
    }

    static func battery(now: Date) -> [(date: Date, value: SystemStatsService.Battery?)] {
        let battery = SystemStatsService.currentBattery()
        return EntryDates.refresh(from: now, after: 30).map { ($0, battery) }
    }

    static func disk(now: Date) -> [(date: Date, value: SystemStatsService.Disk?)] {
        let disk: SystemStatsService.Disk?
        do {
            disk = try SystemStatsService.currentDisk()
        } catch {
            log.error("Disk capacity unavailable: \(error)")
            disk = nil
        }
        return EntryDates.refresh(from: now, after: 30).map { ($0, disk) }
    }

    static func thermal(now: Date) -> [(date: Date, value: ProcessInfo.ThermalState)] {
        let state = ProcessInfo.processInfo.thermalState
        return EntryDates.refresh(from: now, after: 30).map { ($0, state) }
    }
}

struct CPUDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.cpu, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: AppFed.ready(SystemHistory.sample), read: SystemReads.history)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.cpu) { data, _ in
                AppFedView(data: data) { history in
                    CPUTileView(usage: history.cpu.last, history: history.cpu, clusters: nil)
                }
            }
        }
        .configurationDisplayName("CPU")
        .description("CPU load over the last hour. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct MemoryDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.memory, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: AppFed.ready(SystemHistory.sample), read: SystemReads.history)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.memory) { data, _ in
                AppFedView(data: data) { history in MemoryTileView(memory: history.memory) }
            }
        }
        .configurationDisplayName("Memory")
        .description("Memory in use and memory pressure. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct NetworkDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.network, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: AppFed.ready(SystemHistory.sample), read: SystemReads.history)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.network) { data, _ in
                AppFedView(data: data) { history in
                    NetworkTileView(download: history.download.last, upload: history.upload.last,
                                    downloadHistory: history.download, uploadHistory: history.upload)
                }
            }
        }
        .configurationDisplayName("Network")
        .description("Download and upload over the last hour. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

extension SystemReads {
    static func history(now: Date) -> [(date: Date, value: AppFed<SystemHistory>)] {
        AppFed.read(.systemHistory, as: SystemHistory.self, now: now).entries(from: now, after: 60)
    }
}
