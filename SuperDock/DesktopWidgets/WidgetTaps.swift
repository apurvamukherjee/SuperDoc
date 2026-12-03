import Foundation

/// What a click on a desktop widget opens (`superdock://tap`). Widgets can only open SuperDock, so the choice lives here;
/// a kind missing from the table, or an app that isn't installed, opens SuperDock itself. Opening is in WidgetTapsOpen.swift
/// so this table compiles into the tests.
enum WidgetTaps {
    enum Target: Equatable {
        case app(String)
        case settings(String)
        case note, todo, top3
        /// Stack's folder, or the folder a Git Status or Photo Frame widget passed along.
        case folder
        case superDock
    }

    private typealias Kind = DesktopWidgetKind

    private static let table: [String: Target] = {
        var table: [String: Target] = [:]
        func set(_ target: Target, _ kinds: [String]) { for kind in kinds { table[kind] = target } }
        set(.app("com.apple.iCal"), [Kind.bar("time.clock"), Kind.bar("time.analog"), Kind.date, Kind.bar("time.weekNumber"),
                                     Kind.bar("time.monthCalendar"), Kind.bar("time.progress"), Kind.upNext, Kind.agenda,
                                     Kind.birthdays, Kind.countdown])
        set(.app("com.apple.clock"), [Kind.bar("time.worldClock"), Kind.timeZones])
        set(.app("com.apple.weather"), [Kind.bar("weather.current"), Kind.bar("weather.sevenDay"), Kind.bar("weather.sun"),
                                        Kind.bar("weather.detail"), Kind.airQuality, Kind.bar("time.moon")])
        set(.app("com.apple.reminders"), [Kind.reminders])
        set(.app("com.apple.ActivityMonitor"), [Kind.cpu, Kind.memory, Kind.network, Kind.thermal, Kind.bar("system.uptime"),
                                                Kind.ports])
        set(.app("com.apple.DiskUtility"), [Kind.bar("system.disk")])
        set(.settings("com.apple.Battery-Settings.extension"), [Kind.battery])
        set(.settings("com.apple.wifi-settings-extension"), [Kind.wifi])
        set(.settings("com.apple.BluetoothSettings"), [Kind.devices])
        set(.settings("com.apple.Screen-Time-Settings.extension"), [Kind.appTime])
        set(.app("com.apple.Music"), [Kind.nowPlaying])
        set(.app("com.apple.stocks"), [Kind.rates, Kind.markets])
        set(.app("com.apple.shortcuts"), [Kind.shortcuts])
        set(.app("com.apple.AddressBook"), [Kind.contacts])
        set(.folder, [Kind.stack, Kind.git, Kind.photos])
        set(.note, [Kind.note])
        set(.todo, [Kind.todo])
        set(.top3, [Kind.top3])
        return table
    }()

    static func target(for kind: String) -> Target { table[kind] ?? .superDock }
}
