import AppKit
import Contacts
import EventKit
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "permissions")

/// Asks for Calendars, Reminders and Contacts on behalf of desktop widgets (spec §3.6): SuperDock's explanation first,
/// then macOS's own prompt (hard rule 7). Publishes what's allowed to `permissions.json` for the widgets.
@MainActor
enum PermissionCenter {
    static let eventStore = EKEventStore()
    private static let askedKey = "permissions.asked"

    static func status(_ permission: WidgetPermission) -> PermissionStatus {
        switch permission {
        case .calendars: status(EKEventStore.authorizationStatus(for: .event))
        case .reminders: status(EKEventStore.authorizationStatus(for: .reminder))
        case .contacts:
            switch CNContactStore.authorizationStatus(for: .contacts) {
            case .authorized: .granted
            case .notDetermined: .notAsked
            default: .denied
            }
        }
    }

    private static func status(_ status: EKAuthorizationStatus) -> PermissionStatus {
        switch status {
        case .fullAccess: .granted
        case .notDetermined: .notAsked
        default: .denied
        }
    }

    /// Every minute (`DesktopWidgetFeeds.beat`) and after asking: access can change in System Settings at any time.
    static func publish() {
        let statuses = WidgetPermission.allCases.map { ($0.rawValue, status($0)) }
        let file = PermissionsFile(statuses: Dictionary(uniqueKeysWithValues: statuses))
        let url = SharedFiles.url(.permissions)
        guard file != JSONFile.load(PermissionsFile.self, from: url) else { return }
        JSONFile.save(file, to: url)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The first time a widget needing `permission` is placed. After that SuperDock asks only when you click the
    /// widget's "Grant access" or the button in Settings, so "Not Now" isn't asked again every minute.
    static func askOnce(_ permission: WidgetPermission) {
        var asked = Set(UserDefaults.standard.stringArray(forKey: askedKey) ?? [])
        guard asked.insert(permission.rawValue).inserted else { return }
        UserDefaults.standard.set(Array(asked), forKey: askedKey)
        ask(permission)
    }

    /// SuperDock's explanation, then macOS's prompt. Once denied, macOS won't ask again, so this opens System Settings.
    static func ask(_ permission: WidgetPermission) {
        switch status(permission) {
        case .granted:
            publish()
            return
        case .denied:
            openSystemSettings(permission)
            return
        case .notAsked:
            break
        }
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = String(localized: "Allow SuperDock to read \(permission.title)?")
        alert.informativeText = permission.reason
        alert.addButton(withTitle: String(localized: "Continue"))
        alert.addButton(withTitle: String(localized: "Not Now"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        // `@Sendable`: macOS calls back on a background queue; inheriting main-actor isolation would trap there.
        let done: @Sendable (Bool, (any Error)?) -> Void = { _, error in
            if let error { log.error("\(permission.rawValue) access request failed: \(error)") }
            Task { @MainActor in publish() }
        }
        switch permission {
        case .calendars: eventStore.requestFullAccessToEvents(completion: done)
        case .reminders: eventStore.requestFullAccessToReminders(completion: done)
        case .contacts: CNContactStore().requestAccess(for: .contacts, completionHandler: done)
        }
    }

    static func openSystemSettings(_ permission: WidgetPermission) {
        let pane = switch permission {
        case .calendars: "Privacy_Calendars"
        case .reminders: "Privacy_Reminders"
        case .contacts: "Privacy_Contacts"
        }
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") else { return }
        NSWorkspace.shared.open(url)
    }
}
