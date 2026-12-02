import Foundation

/// What a desktop widget may need SuperDock to read on its behalf (spec §3.6). The app asks (explanation first, then
/// macOS's prompt) and writes each status to `permissions.json`; widgets show "Grant access" until theirs is granted.
enum WidgetPermission: String, Codable, CaseIterable, Sendable {
    case calendars, reminders, contacts

    var title: String {
        switch self {
        case .calendars: String(localized: "Calendars")
        case .reminders: String(localized: "Reminders")
        case .contacts: String(localized: "Contacts")
        }
    }

    /// Shown before macOS asks (hard rule 7).
    var reason: String {
        switch self {
        case .calendars:
            String(localized: """
                Up Next and Agenda show your events for the next two days. SuperDock reads them on this Mac and \
                nothing leaves it.
                """)
        case .reminders:
            String(localized: "The Reminders widget shows a list and lets you tick items off. Nothing leaves this Mac.")
        case .contacts:
            String(localized: """
                Birthdays shows upcoming birthdays (names and dates only) and Favorite Contacts shows the people you \
                pick. Nothing leaves this Mac.
                """)
        }
    }
}

enum PermissionStatus: String, Codable, Sendable {
    case notAsked, granted, denied
}

struct PermissionsFile: Codable, Equatable, Sendable {
    var statuses: [String: PermissionStatus] = [:]

    func status(_ permission: WidgetPermission) -> PermissionStatus {
        statuses[permission.rawValue] ?? .notAsked
    }
}

/// An app-fed widget's data that also needs a permission.
enum Gated<Value> {
    case needs(WidgetPermission)
    case ready(Value)

    /// SuperDock must be running (`AppFed`) and allowed `permission` before the file means anything.
    static func read(_ name: SharedFiles.Name, as type: Value.Type, needing permission: WidgetPermission, now: Date,
                     in folder: URL = SharedFiles.folder) -> AppFed<Gated<Value>> where Value: Decodable {
        guard AppAlive.isRunning(at: now, in: folder) else { return .closed }
        let permissions = JSONFile.load(PermissionsFile.self, from: SharedFiles.url(.permissions, in: folder)) ?? PermissionsFile()
        guard permissions.status(permission) == .granted else { return .ready(.needs(permission)) }
        return AppFed.read(name, as: type, now: now, in: folder).map(Gated.ready)
    }

    func map<New>(_ transform: (Value) -> New) -> Gated<New> {
        switch self {
        case let .needs(permission): .needs(permission)
        case let .ready(value): .ready(transform(value))
        }
    }
}

extension Gated: Equatable where Value: Equatable {}
