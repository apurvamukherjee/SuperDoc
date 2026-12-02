import AppKit
import Contacts
import CoreGraphics
import SwiftUI
import UserNotifications
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Top 3 Today's editor: a widget can't take typing, so clicking it opens this.
@MainActor
enum Top3Editor {
    private static var window: NSWindow?

    static func show() {
        let window = window ?? NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 170), styleMask: [.titled, .closable],
                                        backing: .buffered, defer: false)
        // A fresh view each time, so a window left open overnight doesn't show yesterday's list.
        window.contentView = NSHostingView(rootView: Top3EditorView())
        window.title = String(localized: "Top 3 Today")
        window.isReleasedWhenClosed = false
        if self.window == nil { window.center() }
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}

private struct Top3EditorView: View {
    @State private var titles: [String]

    init() {
        let today = JSONFile.load(Top3State.self, from: SharedFiles.url(.top3))?.today(TrackerState.dayKey(for: .now)) ?? []
        _titles = State(initialValue: Array((today.map(\.title) + ["", "", ""]).prefix(3)))
    }

    var body: some View {
        Form {
            ForEach(0..<3, id: \.self) { index in
                TextField(String(localized: "Priority \(index + 1)"), text: $titles[index])
            }
        }
        .padding()
        .onChange(of: titles) {
            SharedFiles.update(.top3, empty: Top3State()) { $0.set(titles, on: TrackerState.dayKey(for: .now)) }
            DesktopWidgetReloads.reload(DesktopWidgetKind.top3, minimumGap: 0)
        }
    }
}

/// Break Reminder's alert. The widget sets the schedule (breaks.json); the app keeps one notification pending for the
/// next break while the widget is placed, and schedules the one after when it has fired.
@MainActor
enum BreakAlerts {
    static let identifier = "superdock.break"
    private static var scheduled: Date?

    static func sync(isPlaced: Bool, now: Date = .now) {
        let state = JSONFile.load(BreakState.self, from: SharedFiles.url(.breaks)) ?? BreakState()
        let next = isPlaced ? state.next(after: now) : nil
        guard next != scheduled else { return }
        scheduled = next
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard let next else { return }
        let prompt = state.kind.prompt
        let seconds = next.timeIntervalSince(now)
        // `@Sendable`: the handler runs on a background queue.
        center.requestAuthorization(options: [.alert, .sound]) { @Sendable granted, error in
            if let error { log.error("Notification permission failed: \(error)") }
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Break time")
            content.body = prompt
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(seconds, 1), repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        }
    }
}

/// App Time Today: a minute for the app in front, once a minute, while the widget is placed. Idle (no input for two
/// minutes) or a locked screen counts for nothing.
@MainActor
enum AppTimeFeed {
    private static var isLocked = false
    private static var observers: [NSObjectProtocol] = []

    static func start() {
        guard observers.isEmpty else { return }
        let center = DistributedNotificationCenter.default()
        observers = [
            center.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { isLocked = true }
            },
            center.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { isLocked = false }
            }
        ]
    }

    static func sample(now: Date = .now) {
        guard !isLocked, let anyInput = CGEventType(rawValue: ~0),
              CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput) < 120,
              let app = NSWorkspace.shared.frontmostApplication?.localizedName else { return }
        SharedFiles.update(.appTime, empty: AppTimeLog()) { $0.add(app, on: TrackerState.dayKey(for: now)) }
        // The widget re-reads every 30 minutes on its own; this only keeps a long-idle desktop from lagging.
        DesktopWidgetReloads.reload(DesktopWidgetKind.appTime, minimumGap: 3600)
    }
}

/// Shortcuts Launcher: the list (every 15 minutes) and running one, both through `/usr/bin/shortcuts`.
@MainActor
enum ShortcutsFeed {
    private static var lastRead = Date.distantPast
    private static var last: ShortcutsFile?

    static func write(now: Date = .now) {
        guard now.timeIntervalSince(lastRead) > 15 * 60 else { return }
        lastRead = now
        Task {
            guard let output = await runCommand("/usr/bin/shortcuts", ["list"]) else {
                return log.error("shortcuts list failed")
            }
            let file = ShortcutsFile.parse(output)
            guard file != last else { return }
            last = file
            JSONFile.save(file, to: SharedFiles.url(.shortcuts))
            DesktopWidgetReloads.reload(DesktopWidgetKind.shortcuts, minimumGap: 0)
        }
    }

    /// `shortcuts.run`. A failure is said by Limo: the widget has no way to show it.
    static func run(_ name: String) {
        Task {
            if await runCommand("/usr/bin/shortcuts", ["run", name]) == nil {
                DesktopWidgetFeeds.say?(String(localized: "Couldn't run the shortcut “\(name)”."))
            }
        }
    }
}

/// Favorite Contacts: the people picked in Settings, with their photos copied for the widget.
@MainActor
enum ContactsFeed {
    private static var last: ContactsFile?

    static func write() {
        guard PermissionCenter.status(.contacts) == .granted else { return }
        let ids = (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()).favoriteContacts
        Task {
            let file = await Task.detached(priority: .utility) { read(ids) }.value
            guard file != last else { return }
            last = file
            JSONFile.save(file, to: SharedFiles.url(.contacts))
            DesktopWidgetReloads.reload(DesktopWidgetKind.contacts, minimumGap: 0)
        }
    }

    private nonisolated static func read(_ ids: [String]) -> ContactsFile {
        let keys: [CNKeyDescriptor] = [CNContactPhoneNumbersKey as CNKeyDescriptor, CNContactEmailAddressesKey as CNKeyDescriptor,
                                       CNContactThumbnailImageDataKey as CNKeyDescriptor,
                                       CNContactFormatter.descriptorForRequiredKeys(for: .fullName)]
        let contacts: [CNContact]
        do {
            contacts = try CNContactStore().unifiedContacts(matching: CNContact.predicateForContacts(withIdentifiers: ids),
                                                            keysToFetch: keys)
        } catch {
            log.error("Couldn't read favorite contacts: \(error)")
            return ContactsFile()
        }
        let people = ids.enumerated().compactMap { index, id -> ContactsFile.Person? in
            guard let contact = contacts.first(where: { $0.identifier == id }) else { return nil }
            var image: String?
            if let data = contact.thumbnailImageData {
                let name = "contact-\(index).jpg"
                do {
                    try FileManager.default.createDirectory(at: SharedFiles.images, withIntermediateDirectories: true)
                    try data.write(to: SharedFiles.images.appending(path: name), options: .atomic)
                    image = name
                } catch {
                    log.error("Couldn't save a contact photo: \(error)")
                }
            }
            return ContactsFile.Person(id: id, name: CNContactFormatter.string(from: contact, style: .fullName) ?? "",
                                       phone: contact.phoneNumbers.first?.value.stringValue,
                                       email: contact.emailAddresses.first.map { $0.value as String }, image: image)
        }
        return ContactsFile(people: people)
    }
}
