import AppKit
import Contacts
import EventKit
import SwiftUI
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Feeds Up Next, Agenda, Reminders and Birthdays from EventKit and Contacts, once allowed. Polled each minute (events
/// move into "now") and on EventKit changes; a file is rewritten only when it changes.
@MainActor
enum CalendarFeed {
    private static var lastCalendar: CalendarFile?
    private static var lastReminders: RemindersFile?
    private static var lastBirthdays: BirthdaysFile?
    private static var birthdaysRead = Date.distantPast
    private static var observer: NSObjectProtocol?

    /// A calendar widget was placed: ask for `permission` the first time, and follow EventKit's changes.
    static func start(_ permission: WidgetPermission) {
        PermissionCenter.askOnce(permission)
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: PermissionCenter.eventStore,
                                                          queue: .main) { _ in
            MainActor.assumeIsolated {
                writeCalendar()
                writeReminders()
            }
        }
    }

    static func writeCalendar(now: Date = .now) {
        guard PermissionCenter.status(.calendars) == .granted else { return }
        let store = PermissionCenter.eventStore
        let predicate = store.predicateForEvents(withStart: Calendar.current.startOfDay(for: now),
                                                 end: now.addingTimeInterval(48 * 3600), calendars: nil)
        let events = store.events(matching: predicate)
            .filter { $0.endDate > now }
            .sorted { $0.startDate < $1.startDate }
            .prefix(30)
            .map { event in
                CalendarFile.Event(id: event.eventIdentifier ?? event.calendarItemIdentifier, title: event.title ?? "",
                                   start: event.startDate, end: event.endDate, isAllDay: event.isAllDay,
                                   location: event.location,
                                   join: JoinLink.find(in: [event.url?.absoluteString, event.location, event.notes]),
                                   color: Color(nsColor: event.calendar.color).hexString ?? "#5AA2FF")
            }
        save(CalendarFile(events: Array(events)), as: .calendar, last: &lastCalendar,
             kinds: [DesktopWidgetKind.upNext, DesktopWidgetKind.agenda])
    }

    static func writeReminders() {
        guard PermissionCenter.status(.reminders) == .granted else { return }
        let store = PermissionCenter.eventStore
        let lists = store.calendars(for: .reminder).map {
            RemindersFile.List(id: $0.calendarIdentifier, title: $0.title, color: Color(nsColor: $0.color).hexString ?? "#5AA2FF")
        }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        // `@Sendable`: EventKit calls back on a background queue; only plain values cross back to the main actor.
        store.fetchReminders(matching: predicate) { @Sendable reminders in
            let items = (reminders ?? [])
                .map { reminder in
                    RemindersFile.Item(id: reminder.calendarItemIdentifier, listID: reminder.calendar.calendarIdentifier,
                                       title: reminder.title ?? "",
                                       due: reminder.dueDateComponents.flatMap { Calendar.current.date(from: $0) })
                }
                .sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
            Task { @MainActor in
                save(RemindersFile(lists: lists, items: Array(items.prefix(60))), as: .reminders, last: &lastReminders,
                     kinds: [DesktopWidgetKind.reminders])
            }
        }
    }

    /// Contacts change rarely: read every six hours.
    static func writeBirthdays(now: Date = .now) {
        guard PermissionCenter.status(.contacts) == .granted, now.timeIntervalSince(birthdaysRead) > 6 * 3600 else { return }
        birthdaysRead = now
        Task {
            let people = await Task.detached(priority: .utility) { readBirthdays() }.value
            save(BirthdaysFile(people: people), as: .birthdays, last: &lastBirthdays, kinds: [DesktopWidgetKind.birthdays])
        }
    }

    /// `reminders.complete`, from the Reminders widget's tick.
    static func complete(_ id: String) {
        guard let reminder = PermissionCenter.eventStore.calendarItem(withIdentifier: id) as? EKReminder else { return }
        reminder.isCompleted = true
        do {
            try PermissionCenter.eventStore.save(reminder, commit: true)
        } catch {
            log.error("Couldn't complete the reminder: \(error)")
        }
        writeReminders()
    }

    private nonisolated static func readBirthdays() -> [BirthdaysFile.Person] {
        let keys: [CNKeyDescriptor] = [CNContactBirthdayKey as CNKeyDescriptor,
                                       CNContactFormatter.descriptorForRequiredKeys(for: .fullName)]
        var people: [BirthdaysFile.Person] = []
        do {
            try CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
                guard let birthday = contact.birthday, let month = birthday.month, let day = birthday.day else { return }
                let name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
                people.append(BirthdaysFile.Person(name: name, month: month, day: day))
            }
        } catch {
            log.error("Couldn't read birthdays: \(error)")
        }
        return people
    }

    private static func save<File: Codable & Equatable>(_ file: File, as name: SharedFiles.Name, last: inout File?,
                                                        kinds: [String]) {
        guard file != last else { return }
        last = file
        JSONFile.save(file, to: SharedFiles.url(name))
        for kind in kinds { DesktopWidgetReloads.reload(kind, minimumGap: 300) }
    }
}
