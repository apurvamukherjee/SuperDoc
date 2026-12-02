import AppKit
import Contacts
import os
import SwiftUI
import WidgetKit

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "settings")

/// Settings → Appearance → Desktop widget permissions: what SuperDock may read for widgets, and a way to change it.
struct DesktopWidgetPermissionsSection: View {
    /// Bumped after asking, so the statuses read again.
    @State private var asked = 0

    var body: some View {
        Section {
            ForEach(WidgetPermission.allCases, id: \.self) { permission in
                let status = PermissionCenter.status(permission)
                LabeledContent(permission.title) {
                    HStack {
                        Text(label(status)).foregroundStyle(.secondary)
                        if status != .granted {
                            Button(status == .denied ? String(localized: "Open System Settings") : String(localized: "Allow…")) {
                                PermissionCenter.ask(permission)
                                asked += 1
                            }
                        }
                    }
                }
            }
            .id(asked)
        } header: {
            Text("Desktop widget permissions")
        } footer: {
            Text("Asked for the first time you place a widget that needs it. Nothing leaves this Mac.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func label(_ status: PermissionStatus) -> String {
        switch status {
        case .granted: String(localized: "Allowed")
        case .denied: String(localized: "Not allowed")
        case .notAsked: String(localized: "Not asked yet")
        }
    }
}

/// Favorite Contacts' people: macOS has no Favorites list an app can read, so they're picked here.
struct FavoriteContactsSection: View {
    @State private var favorites: [CNContact] = []
    @State private var query = ""
    @State private var results: [CNContact] = []

    var body: some View {
        Section {
            if PermissionCenter.status(.contacts) != .granted {
                Text("Allow Contacts above to pick favorites.").foregroundStyle(.secondary)
            } else {
                ForEach(favorites, id: \.identifier) { contact in
                    HStack {
                        Text(Self.name(contact))
                        Spacer()
                        Button("Remove") { save(favorites.filter { $0.identifier != contact.identifier }) }
                    }
                }
                if favorites.count < 4 {
                    TextField("Add a contact", text: $query, prompt: Text("Search by name"))
                    ForEach(results, id: \.identifier) { contact in
                        Button(Self.name(contact)) {
                            save(favorites + [contact])
                            query = ""
                        }
                    }
                }
            }
        } header: {
            Text("Favorite contacts")
        } footer: {
            Text("Up to four, for the Favorite Contacts widget.").font(.caption).foregroundStyle(.secondary)
        }
        .task { favorites = Self.contacts(ids: Self.savedIDs()) }
        .onChange(of: query) { results = query.count < 2 ? [] : Self.search(query) }
    }

    private static let keys = [CNContactFormatter.descriptorForRequiredKeys(for: .fullName)]

    private static func name(_ contact: CNContact) -> String {
        CNContactFormatter.string(from: contact, style: .fullName) ?? String(localized: "No name")
    }

    private static func savedIDs() -> [String] {
        (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()).favoriteContacts
    }

    private static func contacts(ids: [String]) -> [CNContact] {
        guard !ids.isEmpty else { return [] }
        do {
            let found = try CNContactStore().unifiedContacts(matching: CNContact.predicateForContacts(withIdentifiers: ids),
                                                             keysToFetch: keys)
            return ids.compactMap { id in found.first { $0.identifier == id } }
        } catch {
            log.error("Couldn't read favorite contacts: \(error)")
            return []
        }
    }

    private static func search(_ text: String) -> [CNContact] {
        do {
            return Array(try CNContactStore().unifiedContacts(matching: CNContact.predicateForContacts(matchingName: text),
                                                              keysToFetch: keys).prefix(6))
        } catch {
            log.error("Contact search failed: \(error)")
            return []
        }
    }

    private func save(_ contacts: [CNContact]) {
        favorites = contacts
        SharedFiles.update(.prefs, empty: DesktopWidgetPrefs()) { $0.favoriteContacts = contacts.map(\.identifier) }
        DesktopWidgetReloads.prefsChanged()
    }
}

/// The Finnhub key for Stocks & Crypto's stocks.
struct FinnhubKeySection: View {
    @State private var key = JSONFile.load(KeysFile.self, from: SharedFiles.url(.keys))?.finnhub ?? ""

    var body: some View {
        Section {
            TextField("Finnhub API key", text: $key, prompt: Text("Free at finnhub.io"))
                .onSubmit(save)
                .onChange(of: key) { save() }
        } header: {
            Text("Stocks")
        } footer: {
            Text("Saved as plain text in SuperDock's widget folder, where the widget can read it. Crypto needs no key.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func save() {
        JSONFile.save(KeysFile(finnhub: key.trimmingCharacters(in: .whitespaces)), to: SharedFiles.url(.keys))
        WidgetCenter.shared.reloadTimelines(ofKind: DesktopWidgetKind.markets)
    }
}

/// Health widgets: the step goal, and sleep and weight typed by hand.
struct HealthSection: View {
    @State private var stepGoal = (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs))
                                   ?? DesktopWidgetPrefs()).stepGoal
    @State private var sleep = 7.5
    @State private var weight = ""
    private let usesPounds = Locale.current.measurementSystem == .us
    private static let guide = URL(string: "https://github.com/apurvamukherjee/SuperDoc/blob/main/docs/iphone-health-shortcut.md")
        ?? URL(fileURLWithPath: "/")

    var body: some View {
        Section {
            Stepper("Daily step goal: \(stepGoal.formatted())", value: $stepGoal, in: 1000...50_000, step: 500)
            HStack {
                Stepper("Last night's sleep: \(sleep.formatted(.number.precision(.fractionLength(0...2)))) h",
                        value: $sleep, in: 0...16, step: 0.25)
                Button("Save") { saveManual(sleep, in: \.sleepHours) }
            }
            HStack {
                TextField(usesPounds ? "Today's weight (lb)" : "Today's weight (kg)", text: $weight)
                Button("Save") {
                    guard let number = Double(weight.replacingOccurrences(of: ",", with: ".")) else { return }
                    saveManual(usesPounds ? number * 0.453_592_37 : number, in: \.weightKg)
                    weight = ""
                }
            }
        } header: {
            Text("Health")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Steps, heart rate and activity come from your iPhone, through a Shortcut you set up once.")
                Link("How to set up the iPhone Shortcut", destination: Self.guide)
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: stepGoal) {
            SharedFiles.update(.prefs, empty: DesktopWidgetPrefs()) { $0.stepGoal = stepGoal }
            WidgetCenter.shared.reloadTimelines(ofKind: DesktopWidgetKind.steps)
        }
    }

    private func saveManual(_ value: Double, in series: WritableKeyPath<HealthManual, [String: Double]>) {
        SharedFiles.update(.healthManual, empty: HealthManual()) { $0.set(value, on: TrackerState.dayKey(for: .now), in: series) }
        for kind in DesktopWidgetKind.health { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
    }
}

/// Photo Frame's folder. The widget can't open a folder picker.
struct PhotoFolderSection: View {
    @State private var folder = (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs))
                                 ?? DesktopWidgetPrefs()).photoFolder

    var body: some View {
        Section {
            LabeledContent("Photo Frame folder") {
                HStack {
                    Text(folder.isEmpty ? "None" : (folder as NSString).lastPathComponent).foregroundStyle(.secondary)
                    Button("Choose…", action: choose)
                }
            }
        } footer: {
            Text("SuperDock shows small copies of up to 20 photos from it, changing hourly. Your photos aren't moved or changed.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        folder = url.path
        SharedFiles.update(.prefs, empty: DesktopWidgetPrefs()) { $0.photoFolder = url.path }
        PhotosFeed.write(force: true)
    }
}
