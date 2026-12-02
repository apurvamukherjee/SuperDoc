# Desktop Widgets Part 3: New Widgets Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the 26 new desktop widgets from spec §6, the permissions flow (§3.6), and the iPhone health import (§6.2).

**Architecture:**
- Every widget reuses Part 2's machinery:
  - `ThemedProvider`/`ThemedIntent`/`ThemedWidgetView` for themes and timelines;
  - `TileAction` for buttons;
  - `AppFed` + `DesktopWidgetFeeds` for data the app supplies;
  - `SendCommandIntent` for buttons the app runs;
  - `SharedFiles.update` for widget-written state;
  - `EntryDates` for timelines.
- New pieces:
  - **`Gated<Value>`, `PermissionCenter` and `GrantAccessView`:** widgets that need Calendars, Reminders or Contacts show **Grant access** until the app may read the data. The app explains first, then macOS asks.
  - **Per-area files:** pure models and parsers (unit-tested) in `*Files.swift`; desktop-only views in `*Views.swift` (compiled into the app too, for the gallery); app feeds in `*Feed.swift`.
- Fetching widgets (Headlines, Currency, Air Quality, Stocks & Crypto) share a small `FetchCache`, so a failed fetch shows the last good value with its time.

**Tech Stack:** Swift 6, SwiftUI, WidgetKit, App Intents, EventKit, Contacts, XMLParser, Swift Testing, xcodegen, SwiftLint.

**Spec:** `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md` (§3.6, §6, §7, §8). Index: `2026-12-01-desktop-widgets-00-index.md`. Builds on Part 2 (`…-02-ports.md`), including its "Execution notes".

## Where this plan differs from the spec, and why

| Spec | This plan | Why |
|---|---|---|
| Quote of the Day: 365 public-domain quotes | 60 well-attested public-domain quotes, picked by day of year | Popular quotes are often misattributed. 60 checked ones beat 365 unchecked; the list can grow later |
| `focus-log.json` | Finished Pomodoros live in `trackers.json` (`TrackerState.focusSessions`) | The bar, the widget and the app already write that file, so logging "once per session" is a check inside one value instead of a second file to keep in step |
| App Time: tracking per activation | Sampled once a minute: a minute for the app in front, skipped when idle 2 min or locked | One timer instead of activation bookkeeping; minute resolution is plenty for a daily total |
| Sizes per §6.1 | S/M as listed. **L only for lists and pictures:** Agenda, Reminders, Headlines and Photo Frame | Lists and a photo scale naturally. Other large layouts still have no mockups (same reasoning as Part 2) |
| Time-Zone Planner: working hours | Fixed 9:00–18:00 | No settings until someone asks |
| Activity goals | Fixed 500 kcal, 30 min exercise, 12 stand hours | The export doesn't carry the user's own goals |
| Location for the Wi-Fi name | Not needed | Part 2's Wi-Fi shows on/off, not the network name |
| Frankfurter | `https://api.frankfurter.dev/v1/latest?base=…&symbols=…` | Checked 2026-12-02: `api.frankfurter.app` now redirects |
| Favorite Contacts | Picked in Settings (search and add) | macOS has no Favorites API |
| Water M (deferred in Part 2) | Added here: a 14-day history in `TrackerState.Water` and a week view | It needs the same day-history pattern as Habits and Mood |
| Air Quality: US/EU AQI | US AQI everywhere, with its six bands | One scale, one set of bands and colours; the European index is one more key when someone asks |
| §3.6 Notifications in the permissions flow | Asked when the first alert is scheduled (Break Reminder, as Part 2's timers already do) | macOS's own prompt says what it's for at that moment; the Settings list covers Calendars, Reminders and Contacts |
| `Photos/` folder | Downsized copies go in Part 2's `Images/` and are listed in `photos.json` | One pictures folder for the extension; the list is what keeps deletion to SuperDock's own copies |
| `docs/iphone-health-shortcut.md` | Written in Part 4 with the other docs | Part 3 only reads the file; Settings points to the guide |

## Global Constraints

- Everything in Part 2's Global Constraints still applies: macOS 14, Swift 6, `project.yml`, never commit, comments say *why*, no swallowed errors, lint ≤ 140, the test, full-test and build commands, `/usr/bin/log`.
- **Kinds:** new kinds are `dev.superdock.<area>.<name>`. All 26 are declared in Task 1.
- **Lessons from Part 2's execution:**
  - Any enum used as an Edit Widget choice (`AppEnum`) is declared `Sendable` in its own file.
  - Identifiers are at least 3 characters (no `at`, `to`).
  - Two closures in one call means no trailing-closure syntax.
  - After `scripts/release.sh`, unregister `build/release/…/SuperDock.app` with `lsregister -u`.
  - Don't use `rm -rf` in commands.
- **Hard rules:**
  - 4: fetching widgets call the network only from the extension, and only while placed.
  - 7: Calendars, Reminders and Contacts are asked for by the app, with an explanation first, the first time a widget needing them is placed. After that, only from the widget's Grant access or Settings.
  - 8: the app deletes only its own cache files (Photo Frame's downsized copies), never the user's photos.
- **Privacy:**
  - Birthdays stores only name and month/day.
  - App Time stays on the Mac.
  - The Finnhub key is stored in plain text in `keys.json`, and Settings says so (spec §3.1).
- New tests go in `SuperDockTests/DesktopWidgetNewTests.swift`, which starts with its own `scratchFolder()`. Part 2 left 127 tests.

---

## The 26 widgets

| # | Widget | Kind (`dev.superdock.` +) | Families | Data | Task |
|---|---|---|---|---|---|
| 1 | Up Next | `calendar.upNext` | S M | app-fed `calendar.json`, Calendars | 3 |
| 2 | Agenda | `calendar.agenda` | M L | app-fed `calendar.json`, Calendars | 3 |
| 3 | Reminders | `calendar.reminders` | M L | app-fed `reminders.json`, Reminders; list in Edit Widget; tick command | 3 |
| 4 | Birthdays | `calendar.birthdays` | S M | app-fed `birthdays.json`, Contacts | 3 |
| 5 | Countdown | `calendar.countdown` | S | self; title and date in Edit Widget | 4 |
| 6 | Time-Zone Planner | `calendar.timeZones` | M | self; three cities in Edit Widget | 4 |
| 7 | Mood | `habits.mood` | S M | self, `mood.json`, tap intents | 5 |
| 8 | Habits | `habits.habits` | M | self, `habits.json`; names in Edit Widget | 5 |
| 9 | Break Reminder | `habits.breaks` | S | self, `breaks.json`; app sends the alert | 6 |
| 10 | Top 3 Today | `focus.top3` | S M | self, `top3.json`; edited from the menu bar | 6 |
| 11 | Focus Stats | `focus.stats` | S M | self, `trackers.json` sessions | 6 |
| 12 | App Time Today | `focus.appTime` | M | app-fed `app-time.json` | 7 |
| 13 | Shortcuts Launcher | `focus.shortcuts` | S M | app-fed `shortcuts.json`; run command | 7 |
| 14 | Favorite Contacts | `focus.contacts` | S M | app-fed `contacts.json`, Contacts; tel/FaceTime/sms links | 7 |
| 15 | Headlines | `info.headlines` | M L | fetches RSS/Atom; feed in Edit Widget | 8 |
| 16 | Currency Rates | `info.rates` | S M | fetches Frankfurter; pairs in Edit Widget | 8 |
| 17 | Air Quality | `info.airQuality` | S | fetches Open-Meteo; city from Settings | 8 |
| 18 | Quote of the Day | `info.quote` | S M | self, bundled list | 9 |
| 19 | Stocks & Crypto | `info.markets` | S M | fetches CoinGecko and Finnhub; symbols in Edit Widget | 9 |
| 20 | Steps | `health.steps` | S | `health.json` (iPhone) | 10 |
| 21 | Sleep | `health.sleep` | S M | export + manual | 10 |
| 22 | Heart Rate | `health.heartRate` | S | export | 10 |
| 23 | Activity | `health.activity` | S M | export | 10 |
| 24 | Weight | `health.weight` | S M | export + manual | 10 |
| 25 | Photo Frame | `info.photos` | S M L | app-cached `Images/photo-*.jpg`; folder in Settings | 11 |
| 26 | Device Batteries | `devices.batteries` | S M | app-fed `devices.json` | 11 |

Plus: Water gains M (Task 5); the permissions flow (Task 1); Settings for health, contacts, photos and the Finnhub key (Tasks 7, 9, 10, 11); and the gallery (Task 12).

---

## File Structure

| File | New? | Responsibility | Compiled into |
|---|---|---|---|
| `SuperDock/DesktopWidgets/Permissions.swift` | new | `WidgetPermission`, `PermissionStatus`, `PermissionsFile`, `Gated` | app, widgets, tests |
| `SuperDock/DesktopWidgets/GatedView.swift` | new | `GrantAccessView`, `GatedView` | app, widgets |
| `SuperDock/DesktopWidgets/PermissionCenter.swift` | new | Explain, ask, publish (`permissions.json`) | app |
| `SuperDock/DesktopWidgets/CalendarFiles.swift` | new | Calendar/Reminders/Birthdays models, `JoinLink`, `DayCount`, `TimeZonePlanner` | app, widgets, tests |
| `SuperDock/DesktopWidgets/CalendarViews.swift` | new | Up Next, Agenda, Reminders, Birthdays, Countdown, Time-Zone Planner views | app, widgets |
| `SuperDock/DesktopWidgets/CalendarFeed.swift` | new | EventKit + Contacts → files; reminder completion | app |
| `SuperDock/DesktopWidgets/PersonalFiles.swift` | new | Mood, Habits, Top 3, Breaks, focus week, App Time, Shortcuts, Contacts, `WeekDays` | app, widgets, tests |
| `SuperDock/DesktopWidgets/PersonalViews.swift` | new | Mood, Habits, Water week, Top 3, Focus Stats, Break, App Time, Shortcuts, Contacts views | app, widgets |
| `SuperDock/DesktopWidgets/PersonalFeeds.swift` | new | `Top3Editor`, `BreakAlerts`, `AppTimeFeed`, `ShortcutsFeed`, `ContactsFeed` | app |
| `SuperDock/DesktopWidgets/InfoFiles.swift` | new | Feed parser, rates, air quality, markets, quotes | app, widgets, tests |
| `SuperDock/DesktopWidgets/InfoViews.swift` | new | Headlines, rates, air, quote, markets views | app, widgets |
| `SuperDock/DesktopWidgets/HealthFiles.swift` | new | `HealthExport`, `HealthManual`, `HealthSnapshot` | app, widgets, tests |
| `SuperDock/DesktopWidgets/HealthViews.swift` | new | Steps, Sleep, Heart Rate, Activity, Weight views | app, widgets |
| `SuperDock/DesktopWidgets/HealthFeed.swift` | new | iCloud export → shared folder | app |
| `SuperDock/DesktopWidgets/DeviceFiles.swift` | new | `DevicesFile`, ioreg/Bluetooth parsers, `PhotosFile` | app, widgets, tests |
| `SuperDock/DesktopWidgets/DeviceViews.swift` | new | Device Batteries, Photo Frame views | app, widgets |
| `SuperDock/DesktopWidgets/DeviceFeeds.swift` | new | `DevicesFeed`, `PhotosFeed` | app |
| `SuperDock/Settings/DesktopWidgetMoreSettings.swift` | new | Permissions, Favorite contacts, Finnhub key, Health and Photo folder sections | app |
| `SuperDock/Settings/DesktopNewGallery.swift` | new | `GallerySheets.desktopNew` (`-renderGallery`) | app |
| `SuperDockWidgets/DesktopCalendar.swift`, `DesktopPersonal.swift`, `DesktopInfo.swift`, `DesktopHealth.swift`, `DesktopDevices.swift` | new | The widgets, intents and reads | widgets |
| `SuperDockTests/DesktopWidgetNewTests.swift` | new | This part's tests | tests |
| Existing: `SharedFiles.swift`, `DesktopWidgetTheme.swift`, `SuperDockLink.swift`, `DesktopWidgetFeeds.swift`, `DesktopWidgetReloads.swift`, `FilesFeed.swift`, `DesktopWidgetViews.swift`, `DesktopWidgetSettings.swift`, `PersonalizationSettings.swift`, `SuperDockApp.swift`, `AppDelegate.swift`, `Info.plist`, `project.yml`, `SuperDockWidgets.swift`, `DesktopProductivity.swift`, `DesktopWidgetSharingTests.swift`, `DesktopWidgetPortsTests.swift` | modify | Wiring | — |

---
### Task 1: Permissions flow and shared plumbing

**Files:**
- Create: `SuperDock/DesktopWidgets/Permissions.swift`, `SuperDock/DesktopWidgets/GatedView.swift`, `SuperDock/DesktopWidgets/PermissionCenter.swift`, `SuperDock/Settings/DesktopWidgetMoreSettings.swift`, `SuperDockTests/DesktopWidgetNewTests.swift`
- Modify:
  - `SuperDock/DesktopWidgets/SharedFiles.swift`, `SuperDock/DesktopWidgets/DesktopWidgetTheme.swift`, `SuperDock/DesktopWidgets/SuperDockLink.swift`, `SuperDock/DesktopWidgets/DesktopWidgetViews.swift`
  - `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`
  - `SuperDock/App/AppDelegate.swift`, `SuperDock/Settings/PersonalizationSettings.swift`, `SuperDock/Resources/Info.plist`
  - `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`

**Interfaces:**
- Produces:
  - `enum WidgetPermission: String { calendars, reminders, contacts }`, with `.title` and `.reason`
  - `enum PermissionStatus { notAsked, granted, denied }`
  - `PermissionsFile { statuses }`, with `.status(_:)`
  - `enum Gated<Value> { needs(WidgetPermission), ready(Value) }`, with `.read(_:as:needing:now:in:) -> AppFed<Gated<Value>>` and `.map(_:)`
  - `GrantAccessView(permission:)`, `GatedView(data:content:)`
  - `PermissionCenter`: `.eventStore`, `.status(_:)`, `.publish()`, `.askOnce(_:)`, `.ask(_:)`, `.openSystemSettings(_:)`
  - `SuperDockLink.grant(WidgetPermission)` (`superdock://grant?permission=…`)
  - `DesktopWidgetKind`: the 26 new kinds plus `.health`
  - `SharedFiles.Name`: every file this part uses
  - `ThemedWidgetView` maps `.systemLarge` → `TileSize.large`; `DesktopWidgetPreview` draws `.large` as a square
  - `DesktopWidgetReloads.placedKinds: Set<String>`
  - `DesktopWidgetFeeds.say: (@MainActor (String) -> Void)?` (Limo message, set by AppDelegate)
  - `DesktopWidgetPermissionsSection` (Settings → Appearance)

- [ ] **Step 1: Write the failing tests.** Create `SuperDockTests/DesktopWidgetNewTests.swift`:

```swift
import Foundation
import Testing

private func scratchFolder() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "superdock-new-\(UUID().uuidString)", directoryHint: .isDirectory)
}

private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
}

struct PermissionTests {
    @Test func gatedReadsNeedTheAppThenThePermissionThenTheFile() {
        let folder = scratchFolder()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(Gated.read(.wifi, as: WiFiFile.self, needing: .calendars, now: now, in: folder) == .closed)
        JSONFile.save(AppAlive(date: now), to: SharedFiles.url(.alive, in: folder))
        #expect(Gated.read(.wifi, as: WiFiFile.self, needing: .calendars, now: now, in: folder) == .ready(.needs(.calendars)))
        JSONFile.save(PermissionsFile(statuses: ["calendars": .granted]), to: SharedFiles.url(.permissions, in: folder))
        #expect(Gated.read(.wifi, as: WiFiFile.self, needing: .calendars, now: now, in: folder) == .waiting)
        JSONFile.save(WiFiFile(isOn: true), to: SharedFiles.url(.wifi, in: folder))
        #expect(Gated.read(.wifi, as: WiFiFile.self, needing: .calendars, now: now, in: folder) == .ready(.ready(WiFiFile(isOn: true))))
    }

    @Test func grantLinksRoundTripAndRefuseUnknownPermissions() throws {
        let link = SuperDockLink.grant(.contacts)
        #expect(SuperDockLink(try #require(link.url)) == link)
        #expect(SuperDockLink(try #require(URL(string: "superdock://grant?permission=camera"))) == nil)
    }
}
```

- [ ] **Step 2: See them fail.** Create `SuperDock/DesktopWidgets/Permissions.swift` containing only `import Foundation`. In `project.yml`:
- add `- SuperDock/DesktopWidgets/Permissions.swift` to the `SuperDockTests` sources (after `AppFedFiles.swift`);
- add `- SuperDock/DesktopWidgets/Permissions.swift` and `- SuperDock/DesktopWidgets/GatedView.swift` to the `SuperDockWidgets` sources (after `AppFedView.swift`).

Create `SuperDock/DesktopWidgets/GatedView.swift` containing only `import SwiftUI`.
Run: `xcodegen generate && <test command> PermissionTests`
Expected: build failure, `cannot find 'Gated' in scope`.

- [ ] **Step 3: File names and kinds.** In `SuperDock/DesktopWidgets/SharedFiles.swift`, add to `SharedFiles.Name` after `case git = "git.json"`:

```swift
        // Part 3. Written by the app, except mood, habits, top3 and breaks, which widgets write too.
        case permissions = "permissions.json"
        case calendar = "calendar.json"
        case reminders = "reminders.json"
        case birthdays = "birthdays.json"
        case contacts = "contacts.json"
        case mood = "mood.json"
        case habits = "habits.json"
        case top3 = "top3.json"
        case breaks = "breaks.json"
        case appTime = "app-time.json"
        case shortcuts = "shortcuts.json"
        case healthExport = "health.json"
        case healthManual = "health-manual.json"
        case photos = "photos.json"
        case devices = "devices.json"
        case keys = "keys.json"
        case fetchCache = "fetch-cache.json"
```

In `SuperDock/DesktopWidgets/DesktopWidgetTheme.swift`, add at the end of `enum DesktopWidgetKind`:

```swift

    // Part 3: new widgets, named `dev.superdock.<area>.<name>`.
    static let upNext = "dev.superdock.calendar.upNext"
    static let agenda = "dev.superdock.calendar.agenda"
    static let reminders = "dev.superdock.calendar.reminders"
    static let birthdays = "dev.superdock.calendar.birthdays"
    static let countdown = "dev.superdock.calendar.countdown"
    static let timeZones = "dev.superdock.calendar.timeZones"
    static let mood = "dev.superdock.habits.mood"
    static let habits = "dev.superdock.habits.habits"
    static let breaks = "dev.superdock.habits.breaks"
    static let top3 = "dev.superdock.focus.top3"
    static let focusStats = "dev.superdock.focus.stats"
    static let appTime = "dev.superdock.focus.appTime"
    static let shortcuts = "dev.superdock.focus.shortcuts"
    static let contacts = "dev.superdock.focus.contacts"
    static let headlines = "dev.superdock.info.headlines"
    static let rates = "dev.superdock.info.rates"
    static let airQuality = "dev.superdock.info.airQuality"
    static let quote = "dev.superdock.info.quote"
    static let markets = "dev.superdock.info.markets"
    static let photos = "dev.superdock.info.photos"
    static let steps = "dev.superdock.health.steps"
    static let sleep = "dev.superdock.health.sleep"
    static let heartRate = "dev.superdock.health.heartRate"
    static let activity = "dev.superdock.health.activity"
    static let weight = "dev.superdock.health.weight"
    static let devices = "dev.superdock.devices.batteries"
    /// Reloaded together when an iPhone export or a manual entry arrives.
    static let health = [steps, sleep, heartRate, activity, weight]
```

- [ ] **Step 4: Write `SuperDock/DesktopWidgets/Permissions.swift`**

```swift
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
```

- [ ] **Step 5: Grant links.** In `SuperDock/DesktopWidgets/SuperDockLink.swift`:
- add after `case openPath(String)`:

```swift
    /// A widget's "Grant access": asks for the permission, or opens System Settings once it was denied.
    case grant(WidgetPermission)
```

- add this arm to `init?(_:)` before `default:`:

```swift
        case "grant":
            let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "permission" }?.value
            guard let permission = value.flatMap(WidgetPermission.init(rawValue:)) else { return nil }
            self = .grant(permission)
```

- add to the `url` switch:

```swift
        case let .grant(permission):
            components.host = "grant"
            components.queryItems = [URLQueryItem(name: "permission", value: permission.rawValue)]
```

Run: `<test command> PermissionTests`. Expected: 2 tests passed.

- [ ] **Step 6: Write `SuperDock/DesktopWidgets/GatedView.swift`**

```swift
import SwiftUI
import WidgetKit

/// What a permission-gated widget shows until SuperDock may read its data (spec §3.6, §7): never an empty widget that
/// looks broken. Clicking it asks, or opens System Settings once access was denied.
struct GrantAccessView: View {
    let permission: WidgetPermission

    var body: some View {
        TileStateView(state: .needsPermission(detail: String(localized: "Allow \(permission.title) in SuperDock")))
            .widgetURL(SuperDockLink.grant(permission).url)
    }
}

/// `AppFedView` for data that also needs a permission.
struct GatedView<Value, Content: View>: View {
    let data: AppFed<Gated<Value>>
    @ViewBuilder let content: (Value) -> Content

    var body: some View {
        AppFedView(data: data) { gated in
            switch gated {
            case let .needs(permission): GrantAccessView(permission: permission)
            case let .ready(value): content(value)
            }
        }
    }
}
```

- [ ] **Step 7: Write `SuperDock/DesktopWidgets/PermissionCenter.swift`**

```swift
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
```

- [ ] **Step 8: Usage strings and hardened-runtime entitlements.** In `SuperDock/Resources/Info.plist`, add before `</dict>`:

```xml
	<!-- Desktop widgets ask for these through PermissionCenter, the first time a widget needing them is placed. -->
	<key>NSCalendarsFullAccessUsageDescription</key>
	<string>Up Next and Agenda show your events for the next two days.</string>
	<key>NSRemindersFullAccessUsageDescription</key>
	<string>The Reminders widget shows a list and lets you tick items off.</string>
	<key>NSContactsUsageDescription</key>
	<string>Birthdays and Favorite Contacts show people from your contacts.</string>
```

In `project.yml`, add to the `SuperDock` target's `entitlements.properties`, after the apple-events line:

```yaml
        # The hardened runtime blocks EventKit and Contacts without these; desktop widgets ask for them on demand.
        com.apple.security.personal-information.calendars: true
        com.apple.security.personal-information.addressbook: true
```

- [ ] **Step 9: Large widgets, the placed set, the Limo hook.**
- In `SuperDockWidgets/SuperDockWidgets.swift` `ThemedWidgetView`, change the `DesktopTile(size:` argument to `family == .systemSmall ? .compact : family == .systemLarge ? .large : mediumSize`.
- In `SuperDock/DesktopWidgets/DesktopWidgetViews.swift` `DesktopWidgetPreview`, change the `.frame(width:height:)` line to:

```swift
            .frame(width: size == .compact ? Self.side : Self.side * 2 + 24, height: size == .large ? Self.side * 2 + 24 : Self.side)
```

- In `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`, add after `private static var watched`: `private(set) static var placedKinds: Set<String> = []`, and make the first line of `subscribe(to:)`: `placedKinds = kinds`.
- In `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`:
  - add after `private static var placed`:

```swift
    /// Limo's speech bubble, for failures you caused directly (spec §7), e.g. a Shortcut that's gone. Set at launch.
    static var say: (@MainActor (String) -> Void)?
```

  - add `PermissionCenter.publish()` as the second line of `beat(now:)`.
- In `AppDelegate.applicationDidFinishLaunching`, after `barController = bar`, add:

```swift
        DesktopWidgetFeeds.say = { [weak bar] message in
            limo.show(message: message, symbol: "exclamationmark.triangle", color: Palette.amber, action: nil,
                      above: bar?.visibleFrame)
        }
```

  and in `application(_:open:)` add the arm `case let .grant(permission): PermissionCenter.ask(permission)`.

- [ ] **Step 10: Settings.** Create `SuperDock/Settings/DesktopWidgetMoreSettings.swift`:

```swift
import SwiftUI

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
```

In `SuperDock/Settings/PersonalizationSettings.swift`, add `DesktopWidgetPermissionsSection()` on the line after `DesktopWidgetDataSection()`.

- [ ] **Step 11: Build, run all tests, lint.**
Run: `xcodegen generate`, the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 129 tests.
Check: `codesign -d --entitlements - build/dd/Build/Products/Debug/SuperDock.app | grep personal-information`. Expected: both keys.
Lint every file created or changed. Expected: no output.

---

### Task 2: Calendar, Reminders and Birthdays data

**Files:**
- Create: `SuperDock/DesktopWidgets/CalendarFiles.swift`, `SuperDock/DesktopWidgets/CalendarFeed.swift`
- Modify: `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `project.yml`, `SuperDockTests/DesktopWidgetNewTests.swift`

**Interfaces:**
- Consumes: Task 1's `PermissionCenter`, `DesktopWidgetKind`, `SharedFiles.Name`; Part 2's `DesktopWidgetReloads.reload`, `Color.hexString` (app).
- Produces:
  - `CalendarFile { events }` with `Event { id, title, start, end, isAllDay, location, join, color }`, plus `.upNext(at:)` and `.agenda(at:extraDays:calendar:)`
  - `JoinLink.find(in:) -> URL?`
  - `RemindersFile { lists, items }` with `.items(in:)`
  - `BirthdaysFile { people }` with `.upcoming(from:limit:calendar:)`
  - `CalendarFeed`: `.start(_:)`, `.writeCalendar(now:)`, `.writeReminders()`, `.writeBirthdays(now:)`, `.complete(_:)`
  - The `reminders.complete` command (value: the reminder's id)

- [ ] **Step 1: Write the failing tests** (append to `SuperDockTests/DesktopWidgetNewTests.swift`)

```swift
struct CalendarTests {
    @Test func joinLinksAreFoundInURLLocationOrNotes() {
        #expect(JoinLink.find(in: [nil, "Room 4", "Join: https://us02web.zoom.us/j/123456789?pwd=abc thanks"])
                == URL(string: "https://us02web.zoom.us/j/123456789?pwd=abc"))
        #expect(JoinLink.find(in: ["https://meet.google.com/abc-defg-hij"]) == URL(string: "https://meet.google.com/abc-defg-hij"))
        #expect(JoinLink.find(in: [nil, nil, "<https://teams.microsoft.com/l/meetup-join/19%3ameeting_x%40thread.v2/0>"])
                == URL(string: "https://teams.microsoft.com/l/meetup-join/19%3ameeting_x%40thread.v2/0"))
        #expect(JoinLink.find(in: ["Lunch at https://example.com", nil]) == nil)
    }

    @Test func upNextSkipsAllDayAndFinishedEvents() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let file = CalendarFile(events: [
            event("holiday", start: now - 3600, end: now + 80_000, allDay: true),
            event("done", start: now - 7200, end: now - 60),
            event("standup", start: now + 600, end: now + 1500)
        ])
        #expect(file.upNext(at: now)?.id == "standup")
    }

    @Test func agendaStopsAtTheEndOfTheLastDay() throws {
        let now = try Date("2026-12-02T10:00:00Z", strategy: .iso8601)
        let file = CalendarFile(events: [
            event("today", start: now + 3600, end: now + 7200),
            event("tomorrow", start: now + 86_400, end: now + 90_000),
            event("later", start: now + 2 * 86_400, end: now + 2 * 86_400 + 600)
        ])
        #expect(file.agenda(at: now, extraDays: 0, calendar: utcCalendar()).map(\.id) == ["today"])
        #expect(file.agenda(at: now, extraDays: 1, calendar: utcCalendar()).map(\.id) == ["today", "tomorrow"])
    }

    @Test func birthdaysComeInOrderFromToday() throws {
        let now = try Date("2026-12-02T10:00:00Z", strategy: .iso8601)
        let file = BirthdaysFile(people: [BirthdaysFile.Person(name: "Ben", month: 1, day: 5),
                                          BirthdaysFile.Person(name: "Ana", month: 12, day: 2),
                                          BirthdaysFile.Person(name: "Cy", month: 11, day: 30)])
        let upcoming = file.upcoming(from: now, limit: 2, calendar: utcCalendar())
        #expect(upcoming.map { $0.person.name } == ["Ana", "Ben"])
        #expect(upcoming.first?.date == (try Date("2026-12-02T00:00:00Z", strategy: .iso8601)))
    }

    private func event(_ id: String, start: Date, end: Date, allDay: Bool = false) -> CalendarFile.Event {
        CalendarFile.Event(id: id, title: id, start: start, end: end, isAllDay: allDay, color: "#FF5A4E")
    }
}
```

- [ ] **Step 2: See them fail.** Create `SuperDock/DesktopWidgets/CalendarFiles.swift` containing only `import Foundation`. Add it to the `SuperDockTests` sources (after `Permissions.swift`) and the `SuperDockWidgets` sources (after `GatedView.swift`).
Run: `xcodegen generate && <test command> CalendarTests`. Expected: build failure, `cannot find 'JoinLink' in scope`.

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/CalendarFiles.swift`**

```swift
import Foundation

/// The next two days of events (Up Next, Agenda), written by the app from EventKit.
struct CalendarFile: Codable, Equatable, Sendable {
    struct Event: Codable, Equatable, Identifiable, Sendable {
        var id: String
        var title: String
        var start: Date
        var end: Date
        var isAllDay: Bool
        var location: String?
        /// A Zoom, Meet or Teams link found in the event (`JoinLink`).
        var join: URL?
        /// "#RRGGBB" of the event's calendar.
        var color: String
    }

    /// Sorted by start: events that haven't ended, up to 48 hours ahead.
    var events: [Event] = []

    /// What's on now, or next. All-day events are left out: they'd always be "now".
    func upNext(at now: Date) -> Event? {
        events.first { !$0.isAllDay && $0.end > now }
    }

    /// Events still to come or under way on `now`'s day and the `extraDays` after it.
    func agenda(at now: Date, extraDays: Int, calendar: Calendar = .current) -> [Event] {
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: extraDays + 1, to: start) else { return [] }
        return events.filter { $0.end > now && $0.start < end }
    }
}

/// Finds the link a "Join" button opens.
enum JoinLink {
    private static let patterns = [
        #"https://[A-Za-z0-9.-]*zoom\.us/j/[^\s<>"]+"#,
        #"https://meet\.google\.com/[a-z]{3}-[a-z]{4}-[a-z]{3}"#,
        #"https://teams\.microsoft\.com/l/meetup-join/[^\s<>"]+"#
    ]

    /// The first Zoom, Meet or Teams link in the event's URL, location or notes, in that order.
    static func find(in texts: [String?]) -> URL? {
        for text in texts.compactMap(\.self) {
            for pattern in patterns {
                if let range = text.range(of: pattern, options: .regularExpression) {
                    return URL(string: String(text[range]))
                }
            }
        }
        return nil
    }
}

struct RemindersFile: Codable, Equatable, Sendable {
    struct List: Codable, Equatable, Identifiable, Sendable {
        var id: String
        var title: String
        var color: String
    }

    struct Item: Codable, Equatable, Identifiable, Sendable {
        var id: String
        var listID: String
        var title: String
        var due: Date?
    }

    var lists: [List] = []
    /// Incomplete reminders, dated ones first, soonest due first.
    var items: [Item] = []

    /// One list's items, or every list's when none is chosen.
    func items(in listID: String?) -> [Item] {
        guard let listID else { return items }
        return items.filter { $0.listID == listID }
    }
}

/// Only names and month/day are kept (spec §6.1).
struct BirthdaysFile: Codable, Equatable, Sendable {
    struct Person: Codable, Equatable, Sendable {
        var name: String
        var month: Int
        var day: Int
    }

    var people: [Person] = []

    /// The next `limit` birthdays from `now`'s day (today's included), with the day each falls on.
    func upcoming(from now: Date, limit: Int, calendar: Calendar = .current) -> [(person: Person, date: Date)] {
        let today = calendar.startOfDay(for: now)
        let dated = people.compactMap { person -> (person: Person, date: Date)? in
            let birthday = DateComponents(month: person.month, day: person.day)
            return calendar.nextDate(after: today.addingTimeInterval(-1), matching: birthday, matchingPolicy: .nextTime)
                .map { (person, $0) }
        }
        return Array(dated.sorted { $0.date < $1.date }.prefix(limit))
    }
}
```

Run: `<test command> CalendarTests`. Expected: 4 tests passed.

- [ ] **Step 4: Write `SuperDock/DesktopWidgets/CalendarFeed.swift`**

```swift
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
```

- [ ] **Step 5: Feed and command.** In `DesktopWidgetFeeds.swift`, add to the `feeds` literal (after the `git` entry, with a comma on the line before):

```swift
        DesktopWidgetKind.upNext: Feed(start: { CalendarFeed.start(.calendars) }, poll: { CalendarFeed.writeCalendar() }),
        DesktopWidgetKind.agenda: Feed(start: { CalendarFeed.start(.calendars) }, poll: { CalendarFeed.writeCalendar() }),
        DesktopWidgetKind.reminders: Feed(start: { CalendarFeed.start(.reminders) }, poll: { CalendarFeed.writeReminders() }),
        DesktopWidgetKind.birthdays: Feed(start: { PermissionCenter.askOnce(.contacts) }, poll: { CalendarFeed.writeBirthdays() })
```

and at the end of `registerCommands()`:

```swift
        inbox.handle("reminders.complete") { command in
            CalendarFeed.complete(command.args["value"] ?? "")
        }
```

- [ ] **Step 6: Build, run all tests, lint.** Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 133 tests; no lint output.

---

### Task 3: Up Next, Agenda, Reminders and Birthdays (4 widgets)

**Files:**
- Create: `SuperDock/DesktopWidgets/CalendarViews.swift`, `SuperDockWidgets/DesktopCalendar.swift`
- Modify: `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`

**Interfaces:**
- Consumes: Task 1's `Gated`, `GatedView`; Task 2's models; Part 2's `SendCommandIntent`, `SuperDockLink.open`, `TimeText`.
- Produces: `UpNextView(event:now:join:)`, `AgendaView(file:now:)`, `RemindersListView(title:color:items:tick:)`, `BirthdaysView(upcoming:now:)`; `ReminderListEntity`; four `*DesktopWidget`s; `CalendarReads`.

- [ ] **Step 1: Write `SuperDock/DesktopWidgets/CalendarViews.swift`** (and add it to the `SuperDockWidgets` sources after `CalendarFiles.swift`)

```swift
import SwiftUI

// Calendar desktop widgets: plain values in, the kit's type scale out. Desktop-only, so `tile.size` is the widget
// family: compact = small, medium, large.

/// Up Next. Small: when, what, how long until. Medium adds the end time, the place and a Join button.
struct UpNextView: View {
    @Environment(\.tile) private var tile
    var event: CalendarFile.Event?
    var now: Date
    /// The Join button; nil when the event has no Zoom, Meet or Teams link.
    var join: TileAction?

    var body: some View {
        if let event {
            let started = event.start <= now
            VStack(alignment: .leading, spacing: 3 * tile.scale) {
                HStack(spacing: 5 * tile.scale) {
                    Capsule().fill(Color(hex: event.color) ?? Palette.progress).frame(width: 3 * tile.scale, height: 11 * tile.scale)
                    Text(started ? String(localized: "Now") : event.start.formatted(date: .omitted, time: .shortened))
                        .tileStyle(.label, color: started ? Palette.coral : nil)
                    if !tile.isCompact {
                        Text("– \(event.end.formatted(date: .omitted, time: .shortened))").tileStyle(.label)
                    }
                    Spacer(minLength: 0)
                    if !tile.isCompact, let join { joinButton(join) }
                }
                Text(event.title).tileStyle(.title).lineLimit(2)
                if !tile.isCompact, let location = event.location, !location.isEmpty {
                    Text(location).tileStyle(.detail).lineLimit(1)
                }
                Spacer(minLength: 0)
                Group {
                    if started {
                        Text("ends in \(Text(event.end, style: .relative))")
                    } else {
                        Text("in \(Text(event.start, style: .relative))")
                    }
                }
                .tileStyle(.detail, color: started || event.start.timeIntervalSince(now) < 600 ? Palette.coral : nil)
                if tile.isCompact, let join { joinButton(join) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            TileStateView(state: .empty(title: String(localized: "Nothing next"),
                                        detail: String(localized: "No events in the next two days")))
        }
    }

    private func joinButton(_ action: TileAction) -> some View {
        TileActionButton(action: action) {
            Text("Join").font(.system(size: 11 * tile.scale, weight: .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 9 * tile.scale).padding(.vertical, 3 * tile.scale)
                .background(Capsule().fill(Palette.done))
        }
        .buttonStyle(.plain)
    }
}

/// Agenda. Medium: what's left today (four rows). Large: today and tomorrow (nine rows, tomorrow under its own label).
struct AgendaView: View {
    @Environment(\.tile) private var tile
    var file: CalendarFile
    var now: Date
    var calendar = Calendar.current

    var body: some View {
        let isLarge = tile.size == .large
        let events = Array(file.agenda(at: now, extraDays: isLarge ? 1 : 0, calendar: calendar).prefix(isLarge ? 9 : 4))
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            Text(TimeText.string(now, .dateTime.weekday(.wide).day().month(.wide), calendar: calendar)).tileStyle(.label)
            if events.isEmpty {
                Text("Nothing else today").tileStyle(.body, color: tile.surface.tertiary)
            }
            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                if index > 0, !calendar.isDate(event.start, inSameDayAs: events[index - 1].start) {
                    Text(TimeText.weekday(event.start, calendar: calendar)).tileStyle(.label).padding(.top, 3 * tile.scale)
                }
                row(event)
            }
            Spacer(minLength: 0)
        }
    }

    private func row(_ event: CalendarFile.Event) -> some View {
        HStack(spacing: 6 * tile.scale) {
            Circle().fill(Color(hex: event.color) ?? Palette.progress).frame(width: 6 * tile.scale, height: 6 * tile.scale)
            Text(event.isAllDay ? String(localized: "All day") : event.start.formatted(date: .omitted, time: .shortened))
                .tileStyle(.detail)
                .frame(width: 56 * tile.scale, alignment: .leading)
            Text(event.title).tileStyle(.body).lineLimit(1)
            Spacer(minLength: 0)
        }
    }
}

/// Reminders. Medium: four, large: nine, each with a tick that completes it in Reminders.
struct RemindersListView: View {
    @Environment(\.tile) private var tile
    var title: String
    var color: Color
    var items: [RemindersFile.Item]
    var tick: (RemindersFile.Item) -> TileAction = { _ in .run {} }

    var body: some View {
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            HStack {
                Text(title).tileStyle(.label, color: color)
                Spacer(minLength: 0)
                Text("\(items.count)").tileStyle(.label)
            }
            if items.isEmpty {
                Text("All done").tileStyle(.body, color: tile.surface.tertiary)
            }
            ForEach(items.prefix(tile.size == .large ? 9 : 4)) { item in
                TileActionButton(action: tick(item)) {
                    HStack(spacing: 7 * tile.scale) {
                        Image(systemName: "circle").font(.system(size: 13 * tile.scale, weight: .medium)).foregroundStyle(color)
                        Text(item.title).tileStyle(.body).lineLimit(1)
                        Spacer(minLength: 0)
                        if let due = item.due {
                            Text(due.formatted(.dateTime.day().month(.abbreviated)))
                                .tileStyle(.detail, color: due < Date.now ? tile.surface.danger : nil)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Birthdays. Small: the next one. Medium: the next five.
struct BirthdaysView: View {
    @Environment(\.tile) private var tile
    var upcoming: [(person: BirthdaysFile.Person, date: Date)]
    var now: Date
    var calendar = Calendar.current

    var body: some View {
        if let first = upcoming.first {
            if tile.isCompact {
                VStack(alignment: .leading, spacing: 3 * tile.scale) {
                    Text("Birthday").tileStyle(.label, color: Palette.coral)
                    Spacer(minLength: 0)
                    Image(systemName: "gift.fill").font(.system(size: 20 * tile.scale)).foregroundStyle(Palette.coral)
                    Text(first.person.name).tileStyle(.title).lineLimit(2)
                    Text(when(first.date)).tileStyle(.detail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 5 * tile.scale) {
                    Text("Birthdays").tileStyle(.label, color: Palette.coral)
                    ForEach(Array(upcoming.prefix(5).enumerated()), id: \.offset) { _, entry in
                        HStack {
                            Text(entry.person.name).tileStyle(.body).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(when(entry.date))
                                .tileStyle(.detail, color: calendar.isDate(entry.date, inSameDayAs: now) ? Palette.coral : nil)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        } else {
            TileStateView(state: .empty(title: String(localized: "No birthdays"), detail: String(localized: "None in your contacts")))
        }
    }

    private func when(_ date: Date) -> String {
        switch calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: date).day ?? 0 {
        case 0: String(localized: "Today")
        case 1: String(localized: "Tomorrow")
        default: date.formatted(.dateTime.day().month(.abbreviated))
        }
    }
}
```

- [ ] **Step 2: Write `SuperDockWidgets/DesktopCalendar.swift`**

```swift
import AppIntents
import SwiftUI
import WidgetKit

// Calendar widgets. Up Next, Agenda, Reminders and Birthdays are app-fed and need a permission (Gated). Countdown and
// the Time-Zone Planner compute from the clock (Task 4).

struct UpNextDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.upNext, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: CalendarReads.sampleCalendar, read: CalendarReads.calendar)) { entry in
            ThemedWidgetView(entry: entry) { data, date in
                GatedView(data: data) { file in
                    let event = file.upNext(at: date)
                    UpNextView(event: event, now: date,
                               join: event?.join.flatMap { SuperDockLink.open($0).url }.map(TileAction.link))
                }
            }
        }
        .configurationDisplayName("Up Next")
        .description("Your next event, a live countdown, and Join for Zoom, Meet and Teams.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct AgendaDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.agenda, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: CalendarReads.sampleCalendar, read: CalendarReads.calendar)) { entry in
            ThemedWidgetView(entry: entry) { data, date in
                GatedView(data: data) { file in AgendaView(file: file, now: date) }
            }
        }
        .configurationDisplayName("Agenda")
        .description("The rest of today; large adds tomorrow.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

/// A Reminders list as Edit Widget offers it, read from the app's `reminders.json`.
struct ReminderListEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "List"
    static let defaultQuery = ReminderListQuery()

    let id: String
    let title: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }
}

struct ReminderListQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ReminderListEntity] {
        lists().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [ReminderListEntity] {
        lists()
    }

    private func lists() -> [ReminderListEntity] {
        (JSONFile.load(RemindersFile.self, from: SharedFiles.url(.reminders))?.lists ?? [])
            .map { ReminderListEntity(id: $0.id, title: $0.title) }
    }
}

struct RemindersWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Reminders"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "List") var list: ReminderListEntity?
}

struct RemindersValue {
    var file: RemindersFile
    var listID: String?
}

struct RemindersDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.reminders, intent: RemindersWidgetIntent.self,
                               provider: ThemedProvider(sample: CalendarReads.sampleReminders, read: CalendarReads.reminders)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                GatedView(data: data) { value in
                    let list = value.file.lists.first { $0.id == value.listID }
                    RemindersListView(title: list?.title ?? String(localized: "Reminders"),
                                      color: list.flatMap { Color(hex: $0.color) } ?? Palette.progress,
                                      items: value.file.items(in: value.listID),
                                      tick: { .intent(SendCommandIntent("reminders.complete", value: $0.id, result: .reminders)) })
                }
            }
        }
        .configurationDisplayName("Reminders")
        .description("A Reminders list; tick to complete. Pick the list in Edit Widget.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct BirthdaysDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.birthdays, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: CalendarReads.sampleBirthdays, read: CalendarReads.birthdays)) { entry in
            ThemedWidgetView(entry: entry) { data, date in
                GatedView(data: data) { file in BirthdaysView(upcoming: file.upcoming(from: date, limit: 5), now: date) }
            }
        }
        .configurationDisplayName("Birthdays")
        .description("Upcoming birthdays from your contacts.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

enum CalendarReads {
    static var sampleCalendar: AppFed<Gated<CalendarFile>> {
        let now = Date.now
        return .ready(.ready(CalendarFile(events: [
            CalendarFile.Event(id: "1", title: "Design review", start: now + 12 * 60, end: now + 57 * 60, isAllDay: false,
                               location: "Studio", join: URL(string: "https://meet.google.com/abc-defg-hij"), color: "#5AA2FF"),
            CalendarFile.Event(id: "2", title: "Lunch with Sam", start: now + 3 * 3600, end: now + 4 * 3600, isAllDay: false,
                               color: "#34C77B")
        ])))
    }

    static var sampleReminders: AppFed<Gated<RemindersValue>> {
        .ready(.ready(RemindersValue(file: RemindersFile(
            lists: [RemindersFile.List(id: "home", title: "Home", color: "#FFB340")],
            items: [RemindersFile.Item(id: "1", listID: "home", title: "Book the plumber", due: .now),
                    RemindersFile.Item(id: "2", listID: "home", title: "Renew passport")]), listID: "home")))
    }

    static var sampleBirthdays: AppFed<Gated<BirthdaysFile>> {
        let today = Calendar.current.dateComponents([.month, .day], from: .now)
        return .ready(.ready(BirthdaysFile(people: [
            BirthdaysFile.Person(name: "Maya Patel", month: today.month ?? 1, day: today.day ?? 1)
        ])))
    }

    /// An entry at each event start and end in the next half hour, so "now" and "next" switch on time; then a re-read.
    static func calendar(now: Date) -> [(date: Date, value: AppFed<Gated<CalendarFile>>)] {
        let data = Gated.read(.calendar, as: CalendarFile.self, needing: .calendars, now: now)
        guard case let .ready(.ready(file)) = data else { return data.entries(from: now, after: 30) }
        let horizon = now.addingTimeInterval(30 * 60)
        let boundaries = file.events.flatMap { [$0.start, $0.end] }.filter { $0 > now && $0 < horizon }
        return ([now] + boundaries.sorted() + [horizon]).map { ($0, data) }
    }

    static func reminders(_ intent: RemindersWidgetIntent, now: Date) -> [(date: Date, value: AppFed<Gated<RemindersValue>>)] {
        let listID = intent.list?.id
        return Gated.read(.reminders, as: RemindersFile.self, needing: .reminders, now: now)
            .map { gated in gated.map { RemindersValue(file: $0, listID: listID) } }
            .entries(from: now, after: 30)
    }

    /// "Today" turns into a date at midnight.
    static func birthdays(now: Date) -> [(date: Date, value: AppFed<Gated<BirthdaysFile>>)] {
        let data = Gated.read(.birthdays, as: BirthdaysFile.self, needing: .contacts, now: now)
        guard case .ready = data else { return data.entries(from: now, after: 30) }
        return EntryDates.days(from: now, count: 2).map { ($0, data) }
    }
}
```

In `SuperDockWidgets.swift`, add after `GitDesktopWidget()`:

```swift
        UpNextDesktopWidget()
        AgendaDesktopWidget()
        RemindersDesktopWidget()
        BirthdaysDesktopWidget()
```

- [ ] **Step 3: Build, run all tests, check manually.**
Run: `xcodegen generate`, the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 133 tests.
Manual check (Debug app running):
1. Place Up Next. Expected: SuperDock's explanation, then macOS's Calendars prompt. Allow. Expected: within a minute, your next event, counting down.
2. Add a calendar event in 5 minutes with a Meet link in its notes. Expected: Up Next shows it (within about 5 minutes), with **Join**, which opens Meet in the browser.
3. Place Agenda (medium, then large). Expected: medium is today; large adds tomorrow under its own label.
4. Place Reminders (medium); Edit Widget offers your lists. Tick an item. Expected: it disappears from the widget and from Reminders.
5. Place Birthdays. Expected: the Contacts explanation and prompt. Allow. Expected: upcoming birthdays.
6. In System Settings → Privacy → Calendars, turn SuperDock off. Expected: within a minute, Up Next shows "Allow Calendars in SuperDock", and clicking it opens System Settings.

Lint every file created or changed. Expected: no output.

---

### Task 4: Countdown and Time-Zone Planner (2 widgets)

**Files:**
- Modify: `SuperDock/DesktopWidgets/CalendarFiles.swift`, `SuperDock/DesktopWidgets/CalendarViews.swift`, `SuperDockWidgets/DesktopCalendar.swift`, `SuperDockWidgets/SuperDockWidgets.swift`, `SuperDockTests/DesktopWidgetNewTests.swift`

**Interfaces:**
- Consumes: Part 2's `TimeZoneOptions` (`DesktopTime.swift`), `WorldClockWidget.city(_:)`, `EntryDates`.
- Produces: `DayCount.days(until:from:calendar:)`; `TimeZonePlanner.workingSpans(in:home:at:startHour:endHour:)`, `TimeZonePlanner.hour(of:home:)`; `CountdownDayView`, `TimeZonePlannerView`; `CountdownWidgetIntent`, `TimeZonesWidgetIntent`.

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct TimeMathTests {
    @Test func dayCountIsWholeCalendarDays() throws {
        let now = try Date("2026-12-02T23:30:00Z", strategy: .iso8601)
        #expect(DayCount.days(until: try Date("2026-12-03T00:10:00Z", strategy: .iso8601), from: now, calendar: utcCalendar()) == 1)
        #expect(DayCount.days(until: try Date("2026-12-25T12:00:00Z", strategy: .iso8601), from: now, calendar: utcCalendar()) == 23)
        #expect(DayCount.days(until: try Date("2026-11-30T12:00:00Z", strategy: .iso8601), from: now, calendar: utcCalendar()) == -2)
    }

    @Test func workingHoursAreShownInTheHomeDay() throws {
        let now = try Date("2026-12-02T06:00:00Z", strategy: .iso8601)   // 11:30 in India
        let home = try #require(TimeZone(identifier: "Asia/Kolkata"))
        func spans(_ zone: String) throws -> [Range<Double>] {
            TimeZonePlanner.workingSpans(in: try #require(TimeZone(identifier: zone)), home: home, at: now)
        }
        #expect(try spans("Europe/London") == [14.5..<23.5])
        #expect(try spans("America/New_York") == [0..<4.5, 19.5..<24])
        #expect(try spans("Asia/Tokyo") == [5.5..<14.5])
        #expect(TimeZonePlanner.hour(of: now, home: home) == 11.5)
    }
}
```

- [ ] **Step 2: See them fail.** Run: `<test command> TimeMathTests`. Expected: build failure, `cannot find 'DayCount' in scope`.

- [ ] **Step 3: Implement.** Append to `SuperDock/DesktopWidgets/CalendarFiles.swift`:

```swift
enum DayCount {
    /// Midnights between `now`'s day and `date`'s: 1 for tomorrow, negative once it's past.
    static func days(until date: Date, from now: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
    }
}

/// The Time-Zone Planner's bars: each city's working hours, drawn on the user's own day (0–24 h).
enum TimeZonePlanner {
    /// Spans of `home`'s day (hours from its midnight) when it's between `startHour` and `endHour` in `zone`. A city far
    /// enough away has two: the end of one working day and the start of the next.
    static func workingSpans(in zone: TimeZone, home: TimeZone, at now: Date, startHour: Double = 9,
                             endHour: Double = 18) -> [Range<Double>] {
        var homeCalendar = Calendar(identifier: .gregorian)
        homeCalendar.timeZone = home
        var zoneCalendar = Calendar(identifier: .gregorian)
        zoneCalendar.timeZone = zone
        let dayStart = homeCalendar.startOfDay(for: now)
        return (-1...1).compactMap { offset -> Range<Double>? in
            guard let day = zoneCalendar.date(byAdding: .day, value: offset, to: zoneCalendar.startOfDay(for: dayStart)) else {
                return nil
            }
            let start = day.addingTimeInterval(startHour * 3600).timeIntervalSince(dayStart) / 3600
            let end = day.addingTimeInterval(endHour * 3600).timeIntervalSince(dayStart) / 3600
            let clipped = max(start, 0)..<min(end, 24)
            return clipped.isEmpty ? nil : clipped
        }
    }

    /// Where `date` falls on `home`'s day, in hours.
    static func hour(of date: Date, home: TimeZone) -> Double {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = home
        return date.timeIntervalSince(calendar.startOfDay(for: date)) / 3600
    }
}
```

Run: `<test command> TimeMathTests`. Expected: 2 tests passed.

- [ ] **Step 4: Views.** Append to `SuperDock/DesktopWidgets/CalendarViews.swift`:

```swift
/// Countdown: days to a date set in Edit Widget.
struct CountdownDayView: View {
    @Environment(\.tile) private var tile
    var title: String
    var date: Date?
    var now: Date

    var body: some View {
        if let date {
            let days = DayCount.days(until: date, from: now)
            SlotStack(label: title, badge: nil, badgeColor: nil) {
                HeroText(value: days == 0 ? String(localized: "Today") : "\(abs(days))",
                         unit: days == 0 ? nil : (days > 0 ? String(localized: "days to go") : String(localized: "days ago")),
                         style: .hero, color: days == 0 ? Palette.coral : nil)
            } bottom: {
                Text(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())).tileStyle(.detail)
            }
        } else {
            TileStateView(state: .empty(title: String(localized: "Pick a date"), detail: String(localized: "In Edit Widget")))
        }
    }
}

/// Time-Zone Planner: you, then a row per city, each with its time and its working hours on your day; a line marks now.
struct TimeZonePlannerView: View {
    @Environment(\.tile) private var tile
    var zones: [TimeZone]
    var now: Date
    var home: TimeZone = .current

    var body: some View {
        let nowHour = TimeZonePlanner.hour(of: now, home: home)
        VStack(alignment: .leading, spacing: 4 * tile.scale) {
            ForEach([home] + zones, id: \.identifier) { zone in
                HStack(spacing: 8 * tile.scale) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(zone == home ? String(localized: "You") : WorldClockWidget.city(zone.identifier))
                            .tileStyle(.detail).lineLimit(1)
                        Text(now.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone))).tileStyle(.body)
                    }
                    .frame(width: 78 * tile.scale, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(tile.surface.divider)
                            ForEach(TimeZonePlanner.workingSpans(in: zone, home: home, at: now), id: \.lowerBound) { span in
                                Capsule().fill(Palette.good.opacity(0.75))
                                    .frame(width: geo.size.width * (span.upperBound - span.lowerBound) / 24)
                                    .offset(x: geo.size.width * span.lowerBound / 24)
                            }
                            Rectangle().fill(Palette.coral).frame(width: 2)
                                .offset(x: geo.size.width * nowHour / 24 - 1)
                        }
                    }
                    .frame(height: 8 * tile.scale)
                }
            }
            Spacer(minLength: 0)
        }
    }
}
```

- [ ] **Step 5: Widgets.** Append to `SuperDockWidgets/DesktopCalendar.swift`:

```swift
struct CountdownWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Countdown"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Name", default: "Holiday") var name: String
    @Parameter(title: "Date") var date: Date?
}

struct CountdownDayValue {
    var name: String
    var date: Date?
}

struct CountdownDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.countdown, intent: CountdownWidgetIntent.self,
                               provider: ThemedProvider(sample: CountdownDayValue(name: "Holiday",
                                                                                  date: .now + 12 * 86_400)) { intent, now in
                                   let value = CountdownDayValue(name: intent.name, date: intent.date)
                                   return EntryDates.days(from: now, count: 7).map { ($0, value) }
                               }) { entry in
            ThemedWidgetView(entry: entry) { value, date in CountdownDayView(title: value.name, date: value.date, now: date) }
        }
        .configurationDisplayName("Countdown")
        .description("Days to something. Set its name and date in Edit Widget.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct TimeZonesWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Time-Zone Planner"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "City 1", optionsProvider: TimeZoneOptions()) var zone1: String?
    @Parameter(title: "City 2", optionsProvider: TimeZoneOptions()) var zone2: String?
    @Parameter(title: "City 3", optionsProvider: TimeZoneOptions()) var zone3: String?
}

struct TimeZonesDesktopWidget: Widget {
    static let defaults = ["Europe/London", "America/New_York", "Asia/Tokyo"]

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.timeZones, intent: TimeZonesWidgetIntent.self,
                               provider: ThemedProvider(sample: Self.defaults) { intent, now in
                                   let ids = zip([intent.zone1, intent.zone2, intent.zone3], Self.defaults).map { $0 ?? $1 }
                                   return EntryDates.minutes(from: now, count: 60).map { ($0, ids) }
                               }) { entry in
            ThemedWidgetView(entry: entry) { ids, date in
                TimeZonePlannerView(zones: ids.compactMap(TimeZone.init(identifier:)), now: date)
            }
        }
        .configurationDisplayName("Time-Zone Planner")
        .description("You and up to three cities: working hours (9–18) on your day, and now.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}
```

In `SuperDockWidgets.swift`, after `BirthdaysDesktopWidget()`: `CountdownDesktopWidget()` and `TimeZonesDesktopWidget()`.

- [ ] **Step 6: Build, run all tests, check, lint.** Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 135 tests.
Manual: place Countdown and set a date 3 days out. Expected: "3 days to go". Place the Time-Zone Planner, pick London. Expected: a "You" row, then London, whose bar sits in your afternoon and evening if you're in India; the coral line is at your current time.

---

### Task 5: Mood, Habits and Water's week (2 widgets + Water M)

**Files:**
- Create: `SuperDock/DesktopWidgets/PersonalFiles.swift`, `SuperDock/DesktopWidgets/PersonalViews.swift`, `SuperDockWidgets/DesktopPersonal.swift`
- Modify:
  - `SuperDock/DesktopWidgets/SharedFiles.swift` (`TrackerState.Water.history`)
  - `SuperDockWidgets/DesktopProductivity.swift` (Water M), `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`
  - `SuperDockTests/DesktopWidgetNewTests.swift`, `SuperDockTests/DesktopWidgetSharingTests.swift`

**Interfaces:**
- Consumes: `TrackerState.dayKey(for:timeZone:)`, `SharedFiles.update`, `EntryDates`.
- Produces:
  - `WeekDays.keys(endingOn:count:calendar:) -> [String]` (oldest first)
  - `MoodLog { days }` with `.set(_:on:)`, `.mood(on:)`
  - `HabitLog { days }` with `.toggle(_:on:)`, `.isDone(_:on:)`, `.streak(_:endingOn:calendar:)`
  - `TrackerState.Water.history: [String: Int]` and `.glasses(on:)` reading it
  - `MoodView`, `HabitsView`, `HabitRow`, `WaterWeekView`, `WaterDay`
  - `SetMoodIntent`, `ToggleHabitIntent`

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct PersonalLogTests {
    @Test func weekKeysEndOnToday() throws {
        let now = try Date("2026-12-02T10:00:00Z", strategy: .iso8601)
        #expect(WeekDays.keys(endingOn: now, count: 3, calendar: utcCalendar()) == ["2026-11-30", "2026-12-01", "2026-12-02"])
    }

    @Test func moodIsClampedAndKeepsSixtyDays() {
        var log = MoodLog()
        log.set(9, on: "2026-12-02")
        #expect(log.mood(on: "2026-12-02") == 5)
        for day in 1...70 { log.set(3, on: String(format: "2026-0%d-%02d", day / 29 + 1, day % 29 + 1)) }
        #expect(log.days.count == 60)
        #expect(log.mood(on: "2026-12-02") == 5)   // the newest key stays
    }

    @Test func habitStreaksCountBackFromTodayOrYesterday() throws {
        let now = try Date("2026-12-02T10:00:00Z", strategy: .iso8601)
        var log = HabitLog()
        for day in ["2026-11-29", "2026-11-30", "2026-12-01"] { log.toggle("Read", on: day) }
        #expect(log.streak("Read", endingOn: now, calendar: utcCalendar()) == 3)   // today not done yet: still counts
        log.toggle("Read", on: "2026-12-02")
        #expect(log.streak("Read", endingOn: now, calendar: utcCalendar()) == 4)
        log.toggle("Read", on: "2026-12-02")
        #expect(!log.isDone("Read", on: "2026-12-02"))
        #expect(log.streak("Walk", endingOn: now, calendar: utcCalendar()) == 0)
    }

    @Test func waterKeepsTwoWeeksOfDays() {
        var water = TrackerState.Water(day: "2026-11-01", count: 4)
        for day in 2...20 { water.add(on: String(format: "2026-11-%02d", day)) }
        #expect(water.glasses(on: "2026-11-01") == 0)    // older than 14 days: dropped
        #expect(water.glasses(on: "2026-11-19") == 1)
        #expect(water.glasses(on: "2026-11-20") == 1)
        #expect(water.history.count == 14)
    }
}
```

- [ ] **Step 2: See them fail.** Create `SuperDock/DesktopWidgets/PersonalFiles.swift` with `import Foundation`; add it to the test and widget sources (after `CalendarFiles.swift`). Run: `<test command> PersonalLogTests`. Expected: build failure, `cannot find 'WeekDays' in scope`.

- [ ] **Step 3: Implement.** `SuperDock/DesktopWidgets/PersonalFiles.swift`:

```swift
import Foundation

enum WeekDays {
    /// `TrackerState.dayKey`s of the `count` days ending on `now`'s day, oldest first.
    static func keys(endingOn now: Date, count: Int = 7, calendar: Calendar = .current) -> [String] {
        let today = calendar.startOfDay(for: now)
        return (0..<count).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: today).map { TrackerState.dayKey(for: $0, timeZone: calendar.timeZone) }
        }
    }
}

/// Mood, 1 (low) to 5, per day.
struct MoodLog: Codable, Equatable, Sendable {
    var days: [String: Int] = [:]

    func mood(on day: String) -> Int? { days[day] }

    mutating func set(_ mood: Int, on day: String) {
        days[day] = min(max(mood, 1), 5)
        days = days.keepingNewest(60)
    }
}

/// Habit names done, per day. Names come from Edit Widget, so renaming a habit starts it afresh.
struct HabitLog: Codable, Equatable, Sendable {
    var days: [String: [String]] = [:]

    func isDone(_ habit: String, on day: String) -> Bool { days[day]?.contains(habit) ?? false }

    mutating func toggle(_ habit: String, on day: String) {
        var done = days[day] ?? []
        if let index = done.firstIndex(of: habit) { done.remove(at: index) } else { done.append(habit) }
        days[day] = done.isEmpty ? nil : done
        days = days.keepingNewest(60)
    }

    /// Days in a row up to today, or up to yesterday while today isn't done yet (so a streak doesn't vanish at midnight).
    func streak(_ habit: String, endingOn now: Date, calendar: Calendar = .current) -> Int {
        let keys = WeekDays.keys(endingOn: now, count: 60, calendar: calendar).reversed()
        let counted = isDone(habit, on: keys.first ?? "") ? Array(keys) : Array(keys.dropFirst())
        return counted.prefix { isDone(habit, on: $0) }.count
    }
}
```

In `SuperDock/DesktopWidgets/SharedFiles.swift`, add above `struct TrackerState`:

```swift
extension Dictionary where Key == String {
    /// The `limit` newest entries of a log keyed by `TrackerState.dayKey` (day keys sort as dates).
    func keepingNewest(_ limit: Int) -> Self {
        guard count > limit else { return self }
        let keep = Set(keys.sorted().suffix(limit))
        return filter { keep.contains($0.key) }
    }
}
```

change `TrackerState.Water` to:

```swift
    struct Water: Codable, Equatable, Sendable {
        /// `TrackerState.dayKey` of the day `count` belongs to.
        var day = ""
        var count = 0
        /// Earlier days' counts, the last 14 (Water's medium size shows a week).
        var history: [String: Int] = [:]

        func glasses(on key: String) -> Int { key == day ? count : history[key] ?? 0 }

        mutating func add(on today: String) {
            if day != today, !day.isEmpty {
                history[day] = count
                history = history.keepingNewest(14)
            }
            count = glasses(on: today) + 1
            day = today
        }
    }
```

and add to its decoder extension: `history = try values.decodeIfPresent([String: Int].self, forKey: .history) ?? [:]`.

In `SuperDockTests/DesktopWidgetSharingTests.swift` (line 22), `add` on a new day now keeps the old day:

```swift
        #expect(water == TrackerState.Water(day: "2026-12-01", count: 1, history: ["2026-11-30": 5]))
```

Run: `<test command> PersonalLogTests`, then the full suite. Expected: 4 passed; full suite passes (139 after this task's 4).

- [ ] **Step 4: Views.** Create `SuperDock/DesktopWidgets/PersonalViews.swift` (widget sources, after `PersonalFiles.swift`):

```swift
import SwiftUI

// Mood, Habits and Water's week. Buttons come in as TileActions so the gallery can show the same views inert.

/// Mood. Small: today's face, or five to pick from. Medium: the five, and the week as faces.
struct MoodView: View {
    @Environment(\.tile) private var tile
    static let faces = ["😞", "🙁", "😐", "🙂", "😄"]

    var log: MoodLog
    var now: Date
    var pick: (Int) -> TileAction = { _ in .run {} }

    var body: some View {
        let keys = WeekDays.keys(endingOn: now)
        let today = log.mood(on: keys.last ?? "")
        VStack(alignment: .leading, spacing: 6 * tile.scale) {
            Text("Mood").tileStyle(.label, color: Palette.amber)
            if tile.isCompact, let today {
                Spacer(minLength: 0)
                Text(Self.faces[today - 1]).font(.system(size: 44 * tile.scale)).frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else {
                if tile.isCompact { Text("How are you?").tileStyle(.title) }
                Spacer(minLength: 0)
                HStack(spacing: 2 * tile.scale) {
                    ForEach(1...5, id: \.self) { mood in
                        TileActionButton(action: pick(mood)) {
                            Text(Self.faces[mood - 1]).font(.system(size: (tile.isCompact ? 20 : 24) * tile.scale))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 3 * tile.scale)
                                .background(Circle().fill(today == mood ? Palette.amber.opacity(0.3) : .clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if !tile.isCompact {
                Spacer(minLength: 0)
                HStack(spacing: 4 * tile.scale) {
                    ForEach(keys, id: \.self) { key in
                        Text(log.mood(on: key).map { Self.faces[$0 - 1] } ?? "·")
                            .font(.system(size: 13 * tile.scale)).foregroundStyle(tile.surface.tertiary)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}

struct HabitRow: Identifiable {
    var name: String
    var week: [Bool]
    var streak: Int

    var id: String { name }
}

/// Habits (medium): up to four rows of name, the week as dots (today last, tappable) and the streak.
struct HabitsView: View {
    @Environment(\.tile) private var tile
    var rows: [HabitRow]
    var toggle: (String) -> TileAction = { _ in .run {} }

    var body: some View {
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            Text("Habits").tileStyle(.label, color: Palette.good)
            ForEach(rows) { row in
                HStack(spacing: 6 * tile.scale) {
                    Text(row.name).tileStyle(.body).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Array(row.week.dropLast().enumerated()), id: \.offset) { _, done in
                        Circle().fill(done ? Palette.good : tile.surface.track).frame(width: 8 * tile.scale, height: 8 * tile.scale)
                    }
                    TileActionButton(action: toggle(row.name)) {
                        Image(systemName: row.week.last == true ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 16 * tile.scale, weight: .medium)).foregroundStyle(Palette.good)
                    }
                    .buttonStyle(.plain)
                    Text(row.streak > 0 ? "🔥\(row.streak)" : "").tileStyle(.detail).frame(width: 30 * tile.scale, alignment: .trailing)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct WaterDay: Identifiable {
    var key: String
    var label: String
    var glasses: Int

    var id: String { key }
}

/// Water, medium: today's count and add button on the left, the week as bars against the goal.
struct WaterWeekView: View {
    @Environment(\.tile) private var tile
    var days: [WaterDay]
    var goal: Int
    var add: TileAction = .run {}

    var body: some View {
        HStack(spacing: 14 * tile.scale) {
            TileActionButton(action: add) {
                VStack(alignment: .leading, spacing: 3 * tile.scale) {
                    Text("Water").tileStyle(.label, color: Palette.water)
                    Spacer(minLength: 0)
                    HeroText(value: "\(days.last?.glasses ?? 0)", unit: "/\(goal)")
                    Text("Tap to add a glass").tileStyle(.detail)
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(alignment: .bottom, spacing: 5 * tile.scale) {
                ForEach(days) { day in
                    VStack(spacing: 3 * tile.scale) {
                        GeometryReader { geo in
                            VStack {
                                Spacer(minLength: 0)
                                Capsule().fill(day.glasses >= goal ? Palette.water : Palette.water.opacity(0.45))
                                    .frame(height: max(4, geo.size.height * min(Double(day.glasses) / Double(max(goal, 1)), 1)))
                            }
                        }
                        Text(day.label).tileStyle(.detail)
                    }
                }
            }
        }
    }
}
```

- [ ] **Step 5: Widgets.** Create `SuperDockWidgets/DesktopPersonal.swift`:

```swift
import AppIntents
import SwiftUI
import WidgetKit

// Mood, Habits, Top 3, Focus Stats and Break Reminder: no app needed. Taps write the shared files (SharedFiles.update).

private func todayKey() -> String { TrackerState.dayKey(for: .now) }

struct SetMoodIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Today's Mood"
    static let isDiscoverable = false
    @Parameter(title: "Mood") var mood: Int

    init() {}
    init(_ mood: Int) { self.mood = mood }

    func perform() async throws -> some IntentResult {
        SharedFiles.update(.mood, empty: MoodLog()) { $0.set(mood, on: todayKey()) }
        return .result()
    }
}

struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Tick a Habit"
    static let isDiscoverable = false
    @Parameter(title: "Habit") var habit: String

    init() {}
    init(_ habit: String) { self.habit = habit }

    func perform() async throws -> some IntentResult {
        SharedFiles.update(.habits, empty: HabitLog()) { $0.toggle(habit, on: todayKey()) }
        return .result()
    }
}

struct MoodDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.mood, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: MoodLog(days: [TrackerState.dayKey(for: .now): 4])) { now in
                                   let log = JSONFile.load(MoodLog.self, from: SharedFiles.url(.mood)) ?? MoodLog()
                                   return EntryDates.untilMidnight(from: now).map { ($0, log) }
                               }) { entry in
            ThemedWidgetView(entry: entry) { log, date in MoodView(log: log, now: date, pick: { .intent(SetMoodIntent($0)) }) }
        }
        .configurationDisplayName("Mood")
        .description("Tap how you feel today. Medium shows your week.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct HabitsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Habits"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Habit 1", default: "Read") var habit1: String
    @Parameter(title: "Habit 2", default: "Exercise") var habit2: String
    @Parameter(title: "Habit 3", default: "") var habit3: String
    @Parameter(title: "Habit 4", default: "") var habit4: String
}

struct HabitsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.habits, intent: HabitsWidgetIntent.self,
                               provider: ThemedProvider(sample: PersonalReads.habitRows(["Read", "Exercise"], log: HabitLog(),
                                                                                        now: .now)) { intent, now in
                                   PersonalReads.habits([intent.habit1, intent.habit2, intent.habit3, intent.habit4], now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry) { rows, _ in HabitsView(rows: rows, toggle: { .intent(ToggleHabitIntent($0)) }) }
        }
        .configurationDisplayName("Habits")
        .description("Up to four daily habits with streaks. Name them in Edit Widget.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

enum PersonalReads {
    static func habits(_ names: [String], now: Date) -> [(date: Date, value: [HabitRow])] {
        let log = JSONFile.load(HabitLog.self, from: SharedFiles.url(.habits)) ?? HabitLog()
        return EntryDates.untilMidnight(from: now).map { date in (date, habitRows(names, log: log, now: date)) }
    }

    static func habitRows(_ names: [String], log: HabitLog, now: Date) -> [HabitRow] {
        let keys = WeekDays.keys(endingOn: now)
        return names.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.map { name in
            HabitRow(name: name, week: keys.map { log.isDone(name, on: $0) }, streak: log.streak(name, endingOn: now))
        }
    }
}
```

Water M, in `SuperDockWidgets/DesktopProductivity.swift`. Replace `WaterValue` with:

```swift
struct WaterValue {
    var glasses: Int
    var goal: Int
    var week: [WaterDay] = []
}
```

replace `ProductivityReads.water` with:

```swift
    /// The last entry is midnight, when the count starts again.
    static func water(goal: Int, now: Date) -> [(date: Date, value: WaterValue)] {
        let water = trackers.water
        let calendar = Calendar.current
        return EntryDates.untilMidnight(from: now).map { date in
            let today = calendar.startOfDay(for: date)
            let week = (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map { day in
                let key = TrackerState.dayKey(for: day)
                return WaterDay(key: key, label: TimeText.weekday(day, .narrow, calendar: calendar), glasses: water.glasses(on: key))
            }
            return (date, WaterValue(glasses: water.glasses(on: TrackerState.dayKey(for: date)), goal: goal, week: week))
        }
    }
```

and in `WaterDesktopWidget`, replace the view closure and families:

```swift
            ThemedWidgetView(entry: entry) { value, _ in WaterWidgetBody(value: value) }
        }
        .configurationDisplayName("Water")
        .description("Tap for each glass. Starts again at midnight; medium shows your week.")
        .supportedFamilies([.systemSmall, .systemMedium])
```

with, in the same file:

```swift
private struct WaterWidgetBody: View {
    @Environment(\.widgetFamily) private var family
    let value: WaterValue

    var body: some View {
        if family == .systemMedium {
            WaterWeekView(days: value.week, goal: value.goal, add: .intent(AddWaterIntent()))
        } else {
            Button(intent: AddWaterIntent()) { WaterFace(glasses: value.glasses, goal: value.goal) }
                .buttonStyle(.plain)
        }
    }
}
```

In `SuperDockWidgets.swift`, after `TimeZonesDesktopWidget()`: `MoodDesktopWidget()`, `HabitsDesktopWidget()`. Add `PersonalFiles.swift` and `PersonalViews.swift` to the widget sources and `PersonalFiles.swift` to the test sources if Step 2 hasn't.

- [ ] **Step 6: Build, run all tests, check, lint.** Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 139 tests.
Manual: place Mood (small): tap 🙂, expect the big face. Place Habits, name one "Read", tick today: expect a filled tick and 🔥1. Place Water as medium: tap, expect today's bar to grow and the count to go up in the small Water too.

---

### Task 6: Top 3 Today, Focus Stats and Break Reminder (3 widgets)

**Files:**
- Create: `SuperDock/DesktopWidgets/PersonalFeeds.swift`
- Modify:
  - `SuperDock/DesktopWidgets/PersonalFiles.swift`, `SuperDock/DesktopWidgets/PersonalViews.swift`, `SuperDock/DesktopWidgets/SharedFiles.swift`
  - `SuperDock/DesktopWidgets/SuperDockLink.swift`, `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`
  - `SuperDock/App/AppDelegate.swift`, `SuperDock/App/SuperDockApp.swift`
  - `SuperDockWidgets/DesktopPersonal.swift`, `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`, `SuperDockTests/DesktopWidgetNewTests.swift`

**Interfaces:**
- Consumes: Task 5's `keepingNewest`, `WeekDays`; Part 2's `SharedStore.updateTrackers`, `CountdownAlerts` (the notification pattern); Task 1's `DesktopWidgetReloads.placedKinds`.
- Produces:
  - `Top3State { day, items }` with `.today(_:)`, `.set(_:on:)`, `.toggle(_:on:)`
  - `TrackerState.focusSessions: [Date]`, `TrackerState.pomodoroID`, `.recordFinishedPomodoro(at:)`, `.focusWeek(endingOn:calendar:) -> [FocusDay]`
  - `BreakKind` (stretch, eyes, walk), `BreakState { interval, anchor, kind }` with `.next(after:)`
  - `Top3Editor.show()`, `BreakAlerts.sync(isPlaced:now:)`, `SuperDockLink.top3`
  - `Top3View`, `FocusStatsView`, `BreakView`; `ToggleTop3Intent`, `BreakIntent`

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct FocusTests {
    @Test func topThreeStartsEachDayEmptyAndKeepsTicksOnEdit() {
        var state = Top3State()
        state.set(["Write spec", " ", "Call bank", "Gym", "Extra"], on: "2026-12-02")
        #expect(state.today("2026-12-02").map(\.title) == ["Write spec", "Call bank", "Gym"])
        state.toggle(1, on: "2026-12-02")
        state.set(["Write spec", "Call bank", "Walk"], on: "2026-12-02")
        #expect(state.today("2026-12-02").map(\.done) == [false, true, false])
        #expect(state.today("2026-12-03").isEmpty)
        state.toggle(0, on: "2026-12-03")   // yesterday's list: ignored
        #expect(state.items.map(\.done) == [false, true, false])
    }

    @Test func finishedPomodorosAreLoggedOnceAndCountedPerDay() throws {
        let end = try Date("2026-12-02T10:25:00Z", strategy: .iso8601)
        var trackers = TrackerState()
        trackers.countdownEnds[TrackerState.pomodoroID] = end
        trackers.recordFinishedPomodoro(at: end - 60)   // still running
        #expect(trackers.focusSessions.isEmpty)
        trackers.recordFinishedPomodoro(at: end + 60)
        trackers.recordFinishedPomodoro(at: end + 120)
        #expect(trackers.focusSessions == [end])
        trackers.toggleCountdown(TrackerState.pomodoroID, minutes: 25, at: end + 180)   // clearing it doesn't log it again
        #expect(trackers.focusSessions == [end])
        let week = trackers.focusWeek(endingOn: end, calendar: utcCalendar())
        #expect(week.count == 7)
        #expect(week.map(\.sessions) == [0, 0, 0, 0, 0, 0, 1])
    }

    @Test func breaksComeEveryIntervalFromTheAnchor() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var state = BreakState(interval: 50, anchor: nil, kind: .eyes)
        #expect(state.next(after: start) == nil)
        state.anchor = start
        #expect(state.next(after: start + 600) == start + 3000)
        #expect(state.next(after: start + 3000) == start + 6000)
    }
}
```

- [ ] **Step 2: See them fail.** Run: `<test command> FocusTests`. Expected: build failure, `cannot find 'Top3State' in scope`.

- [ ] **Step 3: Implement the models.** Append to `SuperDock/DesktopWidgets/PersonalFiles.swift`:

```swift
/// Today's three priorities. Typed in the app (Top3Editor); ticked on the widget. A new day starts empty.
struct Top3State: Codable, Equatable, Sendable {
    struct Item: Codable, Equatable, Sendable {
        var title: String
        var done = false
    }

    var day = ""
    var items: [Item] = []

    func today(_ key: String) -> [Item] { day == key ? items : [] }

    /// Keeps the tick of any title that was already there.
    mutating func set(_ titles: [String], on key: String) {
        let before = today(key)
        items = titles.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.prefix(3).map { title in
            Item(title: title, done: before.first { $0.title == title }?.done ?? false)
        }
        day = key
    }

    mutating func toggle(_ index: Int, on key: String) {
        guard day == key, items.indices.contains(index) else { return }
        items[index].done.toggle()
    }
}

struct FocusDay: Identifiable, Equatable, Sendable {
    var day: Date
    var sessions: Int

    var id: Date { day }
}

extension TrackerState {
    /// Pomodoros finished on each of the 7 days ending on `now`'s day, oldest first.
    func focusWeek(endingOn now: Date, calendar: Calendar = .current) -> [FocusDay] {
        let today = calendar.startOfDay(for: now)
        return (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map { day in
            FocusDay(day: day, sessions: focusSessions.filter { calendar.isDate($0, inSameDayAs: day) }.count)
        }
    }
}

enum BreakKind: String, Codable, Sendable, CaseIterable {
    case stretch, eyes, walk

    var title: String {
        switch self {
        case .stretch: String(localized: "Stretch")
        case .eyes: String(localized: "Rest your eyes")
        case .walk: String(localized: "Walk")
        }
    }

    var prompt: String {
        switch self {
        case .stretch: String(localized: "Time to stand up and stretch.")
        case .eyes: String(localized: "Look at something 20 feet away for 20 seconds.")
        case .walk: String(localized: "Time for a short walk.")
        }
    }

    var symbol: String {
        switch self {
        case .stretch: "figure.flexibility"
        case .eyes: "eye"
        case .walk: "figure.walk"
        }
    }
}

/// Break Reminder: on while `anchor` is set; a break every `interval` minutes from it. Skip moves the anchor to now.
struct BreakState: Codable, Equatable, Sendable {
    var interval: Double = 50
    var anchor: Date?
    var kind = BreakKind.stretch

    func next(after now: Date) -> Date? {
        guard let anchor else { return nil }
        let step = max(interval, 1) * 60
        let passed = max(0, (now.timeIntervalSince(anchor) / step).rounded(.down))
        return anchor.addingTimeInterval((passed + 1) * step)
    }
}
```

In `SuperDock/DesktopWidgets/SharedFiles.swift`, inside `TrackerState`, after `countdownEnds`:

```swift
    /// When each finished Pomodoro ended, the last 60 days (Focus Stats). Logged by whoever sees it finish first: the
    /// tap that clears it, or the app's minute beat.
    var focusSessions: [Date] = []

    static let pomodoroID = "productivity.pomodoro"

    mutating func recordFinishedPomodoro(at now: Date) {
        guard let end = countdownEnds[Self.pomodoroID], end <= now, !focusSessions.contains(end) else { return }
        focusSessions = focusSessions.filter { now.timeIntervalSince($0) < 60 * 86_400 } + [end]
    }
```

change `toggleCountdown`'s body to start with `recordFinishedPomodoro(at: now)`:

```swift
    mutating func toggleCountdown(_ id: String, minutes: Double, at now: Date) {
        recordFinishedPomodoro(at: now)
        countdownEnds[id] = countdownEnds[id] == nil ? now.addingTimeInterval(minutes * 60) : nil
    }
```

and add to `TrackerState`'s decoder: `focusSessions = try values.decodeIfPresent([Date].self, forKey: .focusSessions) ?? []`.

Run: `<test command> FocusTests`. Expected: 3 tests passed.

- [ ] **Step 4: App side.** Create `SuperDock/DesktopWidgets/PersonalFeeds.swift`:

```swift
import AppKit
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
```

Wire it:
- `SuperDockLink.swift`: add `case top3` (after `case todo`); in `init?`, `case "top3": self = .top3`; in `url`, `case .top3: components.host = "top3"`.
- `AppDelegate.application(_:open:)`: `case .top3: Top3Editor.show()`.
- `SuperDockApp.swift` `MenuContent`, after `Button("Launchpad")`: `Button("Top 3 Today…") { Top3Editor.show() }`.
- `DesktopWidgetFeeds.beat`, after the heartbeat line:

```swift
        // Write only when there's something new: every write reloads the tracker widgets.
        var trackers = SharedStore.shared.trackers
        trackers.recordFinishedPomodoro(at: now)
        if trackers != SharedStore.shared.trackers { SharedStore.shared.updateTrackers { $0.recordFinishedPomodoro(at: now) } }
        BreakAlerts.sync(isPlaced: DesktopWidgetReloads.placedKinds.contains(DesktopWidgetKind.breaks), now: now)
```

- `DesktopWidgetReloads.sharedFileChanged`: append `DesktopWidgetKind.focusStats` to the `.trackers` list.

- [ ] **Step 5: Views.** Append to `SuperDock/DesktopWidgets/PersonalViews.swift`:

```swift
/// Top 3 Today. Small: the three, tickable. Medium adds how many are done. Empty: a prompt to set them.
struct Top3View: View {
    @Environment(\.tile) private var tile
    var items: [Top3State.Item]
    var tick: (Int) -> TileAction = { _ in .run {} }

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * tile.scale) {
            HStack {
                Text("Top 3 Today").tileStyle(.label, color: Palette.coral)
                Spacer(minLength: 0)
                if !tile.isCompact, !items.isEmpty {
                    Text("\(items.filter(\.done).count)/\(items.count)").tileStyle(.label)
                }
            }
            if items.isEmpty {
                Spacer(minLength: 0)
                Text("Click to set today's three").tileStyle(.body, color: tile.surface.secondary)
            }
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                TileActionButton(action: tick(index)) {
                    HStack(spacing: 7 * tile.scale) {
                        Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 14 * tile.scale, weight: .medium)).foregroundStyle(Palette.coral)
                        Text(item.title).tileStyle(.body, color: item.done ? tile.surface.tertiary : nil)
                            .strikethrough(item.done).lineLimit(tile.isCompact ? 1 : 2)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Focus Stats. Small: today's finished Pomodoros. Medium: the week as bars.
struct FocusStatsView: View {
    @Environment(\.tile) private var tile
    var week: [FocusDay]

    var body: some View {
        let today = week.last?.sessions ?? 0
        if tile.isCompact {
            SlotStack(label: String(localized: "Focus"), badge: nil, badgeColor: nil) {
                HeroText(value: "\(today)", unit: String(localized: "today"), color: Palette.coral)
            } bottom: {
                Text("\(week.map(\.sessions).reduce(0, +)) this week").tileStyle(.detail)
            }
        } else {
            let most = max(week.map(\.sessions).max() ?? 0, 1)
            HStack(alignment: .bottom, spacing: 14 * tile.scale) {
                VStack(alignment: .leading, spacing: 3 * tile.scale) {
                    Text("Focus").tileStyle(.label, color: Palette.coral)
                    Spacer(minLength: 0)
                    HeroText(value: "\(today)", unit: String(localized: "today"))
                    Text("\(week.map(\.sessions).reduce(0, +)) this week").tileStyle(.detail)
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
                HStack(alignment: .bottom, spacing: 5 * tile.scale) {
                    ForEach(week) { day in
                        VStack(spacing: 3 * tile.scale) {
                            GeometryReader { geo in
                                VStack {
                                    Spacer(minLength: 0)
                                    Capsule().fill(Palette.coral.opacity(day.id == week.last?.id ? 1 : 0.5))
                                        .frame(height: max(4, geo.size.height * Double(day.sessions) / Double(most)))
                                }
                            }
                            Text(TimeText.weekday(day.day, .narrow, calendar: .current)).tileStyle(.detail)
                        }
                    }
                }
            }
        }
    }
}

/// Break Reminder (small). Off: tap to start. On: the next break, counting down, and Skip.
struct BreakView: View {
    @Environment(\.tile) private var tile
    var state: BreakState
    var now: Date
    var start: TileAction = .run {}
    var skip: TileAction = .run {}

    var body: some View {
        if let next = state.next(after: now) {
            VStack(alignment: .leading, spacing: 4 * tile.scale) {
                HStack {
                    Image(systemName: state.kind.symbol).foregroundStyle(Palette.good)
                    Text(state.kind.title).tileStyle(.label, color: Palette.good)
                }
                Spacer(minLength: 0)
                Text(timerInterval: now...next, countsDown: true).tileStyle(.hero).monospacedDigit()
                HStack {
                    Text("every \(Int(state.interval)) min").tileStyle(.detail)
                    Spacer(minLength: 0)
                    TileActionButton(action: skip) { Text("Skip").tileStyle(.detail, color: Palette.good) }.buttonStyle(.plain)
                }
            }
        } else {
            TileActionButton(action: start) {
                GlyphTile(caption: String(localized: "Breaks"), title: String(localized: "Tap to start"),
                          details: [String(localized: "every \(Int(state.interval)) min")], captionColor: Palette.good) {
                    TileSymbol(name: state.kind.symbol, color: Palette.good)
                }
            }
            .buttonStyle(.plain)
        }
    }
}
```

- [ ] **Step 6: Widgets.** Append to `SuperDockWidgets/DesktopPersonal.swift`:

```swift
struct ToggleTop3Intent: AppIntent {
    static let title: LocalizedStringResource = "Tick a Priority"
    static let isDiscoverable = false
    @Parameter(title: "Index") var index: Int

    init() {}
    init(_ index: Int) { self.index = index }

    func perform() async throws -> some IntentResult {
        SharedFiles.update(.top3, empty: Top3State()) { $0.toggle(index, on: todayKey()) }
        return .result()
    }
}

struct Top3DesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.top3, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: [Top3State.Item(title: "Ship the beta", done: true),
                                                                 Top3State.Item(title: "Call the bank")]) { now in
                                   let state = JSONFile.load(Top3State.self, from: SharedFiles.url(.top3)) ?? Top3State()
                                   return EntryDates.untilMidnight(from: now).map { ($0, state.today(TrackerState.dayKey(for: $0))) }
                               }) { entry in
            ThemedWidgetView(entry: entry) { items, _ in
                Top3View(items: items, tick: { .intent(ToggleTop3Intent($0)) })
                    .widgetURL(SuperDockLink.top3.url)
            }
        }
        .configurationDisplayName("Top 3 Today")
        .description("Today's three priorities. Click to write them; tick them off here.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct FocusStatsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.focusStats, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: PersonalReads.sampleFocus) { now in
                                   let trackers = JSONFile.load(TrackerState.self, from: SharedFiles.url(.trackers)) ?? TrackerState()
                                   return EntryDates.untilMidnight(from: now).map { ($0, trackers.focusWeek(endingOn: $0)) }
                               }) { entry in
            ThemedWidgetView(entry: entry) { week, _ in FocusStatsView(week: week) }
        }
        .configurationDisplayName("Focus Stats")
        .description("Pomodoros finished today and this week.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

extension BreakKind: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Break"
    static let caseDisplayRepresentations: [BreakKind: DisplayRepresentation] = [
        .stretch: "Stretch", .eyes: "Rest your eyes (20-20-20)", .walk: "Walk"
    ]
}

struct BreakWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Break Reminder"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Every (minutes)", default: 50, inclusiveRange: (10, 120)) var interval: Int
    @Parameter(title: "Break", default: .stretch) var kind: BreakKind
}

struct BreakIntent: AppIntent {
    static let title: LocalizedStringResource = "Start or Skip a Break"
    static let isDiscoverable = false
    @Parameter(title: "Minutes") var interval: Int
    @Parameter(title: "Break") var kind: String

    init() {}
    init(interval: Int, kind: BreakKind) {
        self.interval = interval
        self.kind = kind.rawValue
    }

    /// Start and Skip are the same move: the next break is a full interval from now.
    func perform() async throws -> some IntentResult {
        SharedFiles.update(.breaks, empty: BreakState()) { state in
            state = BreakState(interval: Double(interval), anchor: .now, kind: BreakKind(rawValue: kind) ?? .stretch)
        }
        return .result()
    }
}

struct BreakValue {
    var state: BreakState
    var interval: Int
    var kind: BreakKind
}

struct BreakDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.breaks, intent: BreakWidgetIntent.self,
                               provider: ThemedProvider(sample: BreakValue(state: BreakState(anchor: .now), interval: 50,
                                                                           kind: .stretch)) { intent, now in
                                   PersonalReads.breaks(interval: intent.interval, kind: intent.kind, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry) { value, date in
                let action = TileAction.intent(BreakIntent(interval: value.interval, kind: value.kind))
                BreakView(state: value.state, now: date, start: action, skip: action)
            }
        }
        .configurationDisplayName("Break Reminder")
        .description("A nudge to stretch, rest your eyes or walk. SuperDock sends the alert.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}
```

Add to `PersonalReads`:

```swift
    static var sampleFocus: [FocusDay] {
        TrackerState(focusSessions: (0..<9).map { Date.now - Double($0) * 40_000 }).focusWeek(endingOn: .now)
    }

    /// While on: an entry now and at the next break, when the countdown starts over. Off: a daily re-read.
    static func breaks(interval: Int, kind: BreakKind, now: Date) -> [(date: Date, value: BreakValue)] {
        let state = JSONFile.load(BreakState.self, from: SharedFiles.url(.breaks)) ?? BreakState()
        let value = BreakValue(state: state, interval: interval, kind: kind)
        guard let next = state.next(after: now) else { return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, value) } }
        return [(now, value), (next, value)]
    }
```

In `SuperDockWidgets.swift`, after `HabitsDesktopWidget()`: `Top3DesktopWidget()`, `FocusStatsDesktopWidget()`, `BreakDesktopWidget()`. `PersonalFeeds.swift` is app-only; the app target compiles all of `SuperDock/`.

- [ ] **Step 7: Build, run all tests, check, lint.** Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 142 tests.
Manual:
1. Menu bar → Top 3 Today…, type two items. Expected: the Top 3 widget shows them within seconds; tick one, it strikes through.
2. Click the Top 3 widget outside a row. Expected: the editor opens with the same items.
3. Start a 5-minute Pomodoro (set its minutes in Edit Widget) and let it finish. Expected: within a minute of the end, Focus Stats shows 1 today.
4. Place Break Reminder, set Every to 10 minutes, tap it. Expected: a countdown from 10:00. After 10 minutes, a "Break time" notification; the countdown starts over. Skip restarts it from 10:00.
5. Remove the Break widget. Expected: no more break notifications (`BreakAlerts` cancels when the kind isn't placed).

---

### Task 7: App Time Today, Shortcuts Launcher and Favorite Contacts (3 widgets)

**Files:**
- Modify:
  - `SuperDock/DesktopWidgets/PersonalFiles.swift`, `SuperDock/DesktopWidgets/PersonalViews.swift`, `SuperDock/DesktopWidgets/PersonalFeeds.swift`
  - `SuperDock/DesktopWidgets/SharedFiles.swift` (`DesktopWidgetPrefs.favoriteContacts`), `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`
  - `SuperDock/Settings/DesktopWidgetSettings.swift` (prefs saved field by field), `SuperDock/Settings/DesktopWidgetMoreSettings.swift`, `SuperDock/Settings/PersonalizationSettings.swift`
  - `SuperDockWidgets/DesktopPersonal.swift`, `SuperDockWidgets/SuperDockWidgets.swift`, `SuperDockTests/DesktopWidgetNewTests.swift`

**Interfaces:**
- Consumes: Task 1's `Gated`, `PermissionCenter`, `DesktopWidgetFeeds.say`; Part 2's `AppFed`, `AppFedView`, `runCommand`, `SendCommandIntent`, `SuperDockLink.open`.
- Produces:
  - `AppTimeLog { days }` with `.add(_:on:)`, `.top(on:limit:)`, `.total(on:)`
  - `ShortcutsFile { names }` with `.parse(_:)`
  - `ContactsFile { people }` with `Person { id, name, phone, email, image }`, `.links(for:)`
  - `AppTimeFeed`, `ShortcutsFeed`, `ContactsFeed`; the `shortcuts.run` command
  - `AppTimeView`, `ShortcutsView`, `ContactsView`; `ShortcutEntity`
  - `DesktopWidgetPrefs.favoriteContacts: [String]`; `FavoriteContactsSection`

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct AppsAndPeopleTests {
    @Test func appTimeAddsMinutesAndRanksApps() {
        var log = AppTimeLog()
        for _ in 0..<3 { log.add("Xcode", on: "2026-12-02") }
        log.add("Safari", on: "2026-12-02")
        log.add("Mail", on: "2026-12-01")
        #expect(log.top(on: "2026-12-02", limit: 1).map(\.app) == ["Xcode"])
        #expect(log.top(on: "2026-12-02", limit: 5).map(\.minutes) == [3, 1])
        #expect(log.total(on: "2026-12-02") == 4)
    }

    @Test func shortcutsListIsOneNamePerLine() {
        #expect(ShortcutsFile.parse("Morning Routine\n  Log Water \n\nMake GIF\n").names == ["Morning Routine", "Log Water", "Make GIF"])
    }

    @Test func contactLinksUseCleanedNumbers() {
        let person = ContactsFile.Person(id: "1", name: "Sam", phone: "+44 (20) 7946-0018", email: "sam@example.com")
        let links = ContactsFile.links(for: person)
        #expect(links.call == URL(string: "tel:+442079460018"))
        #expect(links.video == URL(string: "facetime:+442079460018"))
        #expect(links.message == URL(string: "sms:+442079460018"))
        #expect(ContactsFile.links(for: ContactsFile.Person(id: "2", name: "Kim", email: "kim@example.com")).video
                == URL(string: "facetime:kim@example.com"))
    }
}
```

- [ ] **Step 2: See them fail.** Run: `<test command> AppsAndPeopleTests`. Expected: build failure, `cannot find 'AppTimeLog' in scope`.

- [ ] **Step 3: Implement the models.** Append to `SuperDock/DesktopWidgets/PersonalFiles.swift`:

```swift
/// Minutes per app per day, the last 30 days. Stays on this Mac (spec §6.1).
struct AppTimeLog: Codable, Equatable, Sendable {
    var days: [String: [String: Int]] = [:]

    mutating func add(_ app: String, on day: String) {
        days[day, default: [:]][app, default: 0] += 1
        days = days.keepingNewest(30)
    }

    func top(on day: String, limit: Int) -> [(app: String, minutes: Int)] {
        (days[day] ?? [:]).sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(limit).map { ($0.key, $0.value) }
    }

    func total(on day: String) -> Int { (days[day] ?? [:]).values.reduce(0, +) }
}

/// The Shortcuts the user has, from `shortcuts list` (the widget can't run that).
struct ShortcutsFile: Codable, Equatable, Sendable {
    var names: [String] = []

    static func parse(_ output: String) -> Self {
        Self(names: output.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    }
}

/// Favorite Contacts, picked in Settings. `image` is a file name in the widgets' Images folder.
struct ContactsFile: Codable, Equatable, Sendable {
    struct Person: Codable, Equatable, Identifiable, Sendable {
        var id: String
        var name: String
        var phone: String?
        var email: String?
        var image: String?
    }

    var people: [Person] = []

    /// Call and Message need a number; FaceTime takes a number or an email.
    static func links(for person: Person) -> (call: URL?, video: URL?, message: URL?) {
        let number = person.phone.map { $0.filter { "+0123456789".contains($0) } }.flatMap { $0.isEmpty ? nil : $0 }
        let handle = number ?? person.email
        return (number.flatMap { URL(string: "tel:\($0)") }, handle.flatMap { URL(string: "facetime:\($0)") },
                number.flatMap { URL(string: "sms:\($0)") })
    }
}
```

Run: `<test command> AppsAndPeopleTests`. Expected: 3 tests passed.

- [ ] **Step 4: Prefs.** In `SuperDock/DesktopWidgets/SharedFiles.swift`, add to `DesktopWidgetPrefs` after `gitRepository`:

```swift
    /// Contact identifiers for Favorite Contacts, in order.
    var favoriteContacts: [String] = []
```

and to its decoder: `favoriteContacts = try values.decodeIfPresent([String].self, forKey: .favoriteContacts) ?? []`.

Settings now has several sections writing `prefs.json`. A section saving its whole stale copy would undo another's change, so each section writes only its own fields. In `SuperDock/Settings/DesktopWidgetSettings.swift`, replace the `DesktopWidgetDataSection` `.onChange(of: prefs)` body:

```swift
        .onChange(of: prefs) { _, prefs in
            SharedFiles.update(.prefs, empty: DesktopWidgetPrefs()) {
                $0.place = prefs.place
                $0.unit = prefs.unit
                $0.gitRepository = prefs.gitRepository
            }
            DesktopWidgetReloads.prefsChanged()
        }
```

- [ ] **Step 5: Feeds.** Append to `SuperDock/DesktopWidgets/PersonalFeeds.swift` (add `import Contacts` and `import CoreGraphics` at the top):

```swift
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
```

In `DesktopWidgetFeeds.swift`, add to `feeds`:

```swift
        DesktopWidgetKind.appTime: Feed(start: { AppTimeFeed.start() }, poll: { AppTimeFeed.sample() }),
        DesktopWidgetKind.shortcuts: Feed(poll: { ShortcutsFeed.write() }),
        DesktopWidgetKind.contacts: Feed(start: { PermissionCenter.askOnce(.contacts) }, poll: { ContactsFeed.write() })
```

and to `registerCommands()`:

```swift
        inbox.handle("shortcuts.run") { command in
            ShortcutsFeed.run(command.args["value"] ?? "")
        }
```

In `DesktopWidgetReloads.prefsChanged()`, after `DevFeed.writeGit(gap: 0)`, add `ContactsFeed.write()`, so a new favorite shows straight away.

- [ ] **Step 6: Settings.** Append to `SuperDock/Settings/DesktopWidgetMoreSettings.swift`, and add `import Contacts`, `import os` and `private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "settings")` at its top:

```swift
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
```

In `PersonalizationSettings.swift`, add `FavoriteContactsSection()` right after `DesktopWidgetPermissionsSection()`.

- [ ] **Step 7: Views.** Append to `SuperDock/DesktopWidgets/PersonalViews.swift`:

```swift
/// App Time Today (medium): today's total and the top four apps as bars.
struct AppTimeView: View {
    @Environment(\.tile) private var tile
    var top: [(app: String, minutes: Int)]
    var total: Int

    var body: some View {
        let most = max(top.first?.minutes ?? 0, 1)
        HStack(alignment: .top, spacing: 14 * tile.scale) {
            VStack(alignment: .leading, spacing: 3 * tile.scale) {
                Text("App Time").tileStyle(.label, color: Palette.progress)
                Spacer(minLength: 0)
                HeroText(value: Self.duration(total), unit: nil)
                Text("today").tileStyle(.detail)
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 5 * tile.scale) {
                if top.isEmpty { Text("Nothing yet today").tileStyle(.body, color: tile.surface.tertiary) }
                ForEach(top.prefix(4), id: \.app) { row in
                    VStack(alignment: .leading, spacing: 2 * tile.scale) {
                        HStack {
                            Text(row.app).tileStyle(.body).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(Self.duration(row.minutes)).tileStyle(.detail)
                        }
                        Meter(fraction: Double(row.minutes) / Double(most), color: Palette.progress)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    static func duration(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }
}

/// Shortcuts Launcher. Small: two, medium: six, as buttons.
struct ShortcutsView: View {
    @Environment(\.tile) private var tile
    var names: [String]
    var run: (String) -> TileAction = { _ in .run {} }

    var body: some View {
        let shown = Array(names.prefix(tile.isCompact ? 2 : 6))
        if shown.isEmpty {
            TileStateView(state: .empty(title: String(localized: "No shortcuts"), detail: String(localized: "Pick some in Edit Widget")))
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6 * tile.scale), count: tile.isCompact ? 1 : 2),
                      spacing: 6 * tile.scale) {
                ForEach(shown, id: \.self) { name in
                    TileActionButton(action: run(name)) {
                        HStack(spacing: 6 * tile.scale) {
                            Image(systemName: "square.stack.3d.up.fill").foregroundStyle(Palette.note)
                            Text(name).tileStyle(.body).lineLimit(2)
                            Spacer(minLength: 0)
                        }
                        .padding(6 * tile.scale)
                        .frame(maxWidth: .infinity, minHeight: 34 * tile.scale)
                        .background(RoundedRectangle(cornerRadius: 10 * tile.scale).fill(tile.surface.chipFill))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Favorite Contacts. Small: one person with call, FaceTime and message. Medium: four faces; a click calls.
struct ContactsView: View {
    @Environment(\.tile) private var tile
    var people: [ContactsFile.Person]
    var image: (ContactsFile.Person) -> NSImage? = { _ in nil }
    var link: (URL?) -> TileAction = { _ in .run {} }

    var body: some View {
        if people.isEmpty {
            TileStateView(state: .empty(title: String(localized: "No favorites"),
                                        detail: String(localized: "Pick them in SuperDock Settings → Appearance")))
        } else if tile.isCompact, let person = people.first {
            let links = ContactsFile.links(for: person)
            VStack(spacing: 6 * tile.scale) {
                face(person, size: 56)
                Text(person.name).tileStyle(.title).lineLimit(1)
                HStack(spacing: 10 * tile.scale) {
                    button("phone.fill", links.call)
                    button("video.fill", links.video)
                    button("message.fill", links.message)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: 8 * tile.scale) {
                ForEach(people.prefix(4)) { person in
                    let links = ContactsFile.links(for: person)
                    TileActionButton(action: link(links.call ?? links.video)) {
                        VStack(spacing: 5 * tile.scale) {
                            face(person, size: 52)
                            Text(person.name.components(separatedBy: " ").first ?? person.name).tileStyle(.detail).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func face(_ person: ContactsFile.Person, size: CGFloat) -> some View {
        ZStack {
            Circle().fill(Palette.progress.opacity(0.3))
            if let picture = image(person) {
                Image(nsImage: picture).resizable().scaledToFill().clipShape(Circle())
            } else {
                Text(person.name.prefix(1)).font(.system(size: size * 0.4 * tile.scale, weight: .semibold))
                    .foregroundStyle(tile.surface.primary)
            }
        }
        .frame(width: size * tile.scale, height: size * tile.scale)
    }

    private func button(_ symbol: String, _ url: URL?) -> some View {
        TileActionButton(action: link(url)) {
            Image(systemName: symbol).font(.system(size: 13 * tile.scale, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 30 * tile.scale, height: 30 * tile.scale)
                .background(Circle().fill(url == nil ? tile.surface.tertiary : Palette.done))
        }
        .buttonStyle(.plain)
        .disabled(url == nil)
    }
}
```

- [ ] **Step 8: Widgets.** Append to `SuperDockWidgets/DesktopPersonal.swift`:

```swift
struct AppTimeDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.appTime, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: PersonalReads.sampleAppTime, read: PersonalReads.appTime)) { entry in
            ThemedWidgetView(entry: entry) { data, date in
                AppFedView(data: data) { log in
                    let key = TrackerState.dayKey(for: date)
                    AppTimeView(top: log.top(on: key, limit: 4), total: log.total(on: key))
                }
            }
        }
        .configurationDisplayName("App Time Today")
        .description("Where today went, by app. Counted only while this widget is placed; stays on your Mac.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

/// A shortcut as Edit Widget offers it, from the app's `shortcuts.json`.
struct ShortcutEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Shortcut"
    static let defaultQuery = ShortcutQuery()

    let id: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(id)") }
}

struct ShortcutQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ShortcutEntity] {
        identifiers.map(ShortcutEntity.init(id:))
    }

    func suggestedEntities() async throws -> [ShortcutEntity] {
        (JSONFile.load(ShortcutsFile.self, from: SharedFiles.url(.shortcuts))?.names ?? []).map(ShortcutEntity.init(id:))
    }
}

struct ShortcutsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Shortcuts Launcher"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Shortcuts", size: 6) var shortcuts: [ShortcutEntity]?
}

struct ShortcutsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.shortcuts, intent: ShortcutsWidgetIntent.self,
                               provider: ThemedProvider(sample: AppFed.ready(["Morning Routine", "Log Water", "Focus",
                                                                              "Make GIF"])) { intent, now in
                                   PersonalReads.shortcuts(chosen: intent.shortcuts?.map(\.id), now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                AppFedView(data: data) { names in
                    ShortcutsView(names: names, run: { .intent(SendCommandIntent("shortcuts.run", value: $0)) })
                }
            }
        }
        .configurationDisplayName("Shortcuts Launcher")
        .description("Run your Shortcuts in one click. Pick them in Edit Widget.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct ContactsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.contacts, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: PersonalReads.sampleContacts, read: PersonalReads.contacts)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                GatedView(data: data) { file in
                    ContactsView(people: file.people,
                                 image: { $0.image.flatMap { NSImage(contentsOf: SharedFiles.images.appending(path: $0)) } },
                                 link: { url in url.flatMap { SuperDockLink.open($0).url }.map(TileAction.link) ?? .run {} })
                }
            }
        }
        .configurationDisplayName("Favorite Contacts")
        .description("Call, FaceTime or message your people. Pick them in SuperDock Settings → Appearance.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
```

Add to `PersonalReads`:

```swift
    static var sampleAppTime: AppFed<AppTimeLog> {
        .ready(AppTimeLog(days: [TrackerState.dayKey(for: .now): ["Xcode": 142, "Safari": 64, "Slack": 31, "Figma": 18]]))
    }

    static var sampleContacts: AppFed<Gated<ContactsFile>> {
        .ready(.ready(ContactsFile(people: [ContactsFile.Person(id: "1", name: "Maya Patel", phone: "+15550100"),
                                            ContactsFile.Person(id: "2", name: "Sam Lee", phone: "+15550101"),
                                            ContactsFile.Person(id: "3", name: "Ana Ruiz", email: "ana@example.com")])))
    }

    static func appTime(now: Date) -> [(date: Date, value: AppFed<AppTimeLog>)] {
        AppFed.read(.appTime, as: AppTimeLog.self, now: now).entries(from: now, after: 30)
    }

    /// Edit Widget's picks, or the first six when none are picked.
    static func shortcuts(chosen: [String]?, now: Date) -> [(date: Date, value: AppFed<[String]>)] {
        AppFed.read(.shortcuts, as: ShortcutsFile.self, now: now)
            .map { file in chosen.flatMap { $0.isEmpty ? nil : $0 } ?? Array(file.names.prefix(6)) }
            .entries(from: now, after: 30)
    }

    static func contacts(now: Date) -> [(date: Date, value: AppFed<Gated<ContactsFile>>)] {
        Gated.read(.contacts, as: ContactsFile.self, needing: .contacts, now: now).entries(from: now, after: 60)
    }
```

`AppFed.map` comes from Part 2 (`AppFedFiles.swift`); `RemindersWidgetIntent`'s read in Task 3 uses it too. In `SuperDockWidgets.swift`, after `BreakDesktopWidget()`: `AppTimeDesktopWidget()`, `ShortcutsDesktopWidget()`, `ContactsDesktopWidget()`.

- [ ] **Step 9: Build, run all tests, check, lint.** Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 145 tests.
Manual:
1. Place App Time; use two apps for five minutes. Expected (after a reload, or by removing and re-adding the widget): both listed with minutes.
2. Place Shortcuts (medium); Edit Widget lists your shortcuts. Click one. Expected: it runs. Rename it in Shortcuts and click the old one. Expected: Limo says it couldn't run it.
3. Settings → Appearance → Favorite contacts: add two people. Place Favorite Contacts (small). Expected: the first person; Call opens FaceTime's call prompt.

---

### Task 8: Headlines, Currency Rates and Air Quality (3 widgets)

These fetch from the widget extension (hard rule 4: only while placed, since only a placed widget's timeline runs). A shared cache, `fetch-cache.json`, keeps the last good answer for "as of" and offline.

**Files:**
- Create: `SuperDock/DesktopWidgets/InfoFiles.swift`, `SuperDock/DesktopWidgets/InfoViews.swift`, `SuperDockWidgets/DesktopInfo.swift`
- Modify: `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`, `SuperDockTests/DesktopWidgetNewTests.swift`

**Interfaces:**
- Consumes: `DesktopWidgetPrefs.place` (the weather city), `TileStateView`, `EntryDates`.
- Produces:
  - `FeedFile { title, items }`, `FeedItem { title, link, date }`, `FeedReader.parse(_:) -> FeedFile?` (RSS 2.0 and Atom)
  - `RatesResponse { base, date, rates }` with `.url(base:symbols:)`, `.symbols(from:)`
  - `AirQualityResponse { current }` with `.url(latitude:longitude:)`, `AirBand.band(usAQI:)`
  - `Fetched<Value> { ready(Value, asOf: Date?), offline, needsSetup }`
  - Extension only: `FetchCache`, `Fetcher.data(_:maxAge:now:)`; `HeadlinesView`, `RatesView`, `AirQualityView`

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct InfoParsingTests {
    @Test func rssItemsComeWithTitlesLinksAndDates() throws {
        let rss = """
        <?xml version="1.0"?><rss version="2.0"><channel><title>Hacker News</title>
        <item><title>Show HN: A widget kit</title><link>https://example.com/a</link>
        <pubDate>Wed, 02 Dec 2026 08:41:23 +0000</pubDate></item>
        <item><title><![CDATA[Tabs & spaces]]></title><link>https://example.com/b</link></item>
        </channel></rss>
        """
        let feed = try #require(FeedReader.parse(Data(rss.utf8)))
        #expect(feed.title == "Hacker News")
        #expect(feed.items.map(\.title) == ["Show HN: A widget kit", "Tabs & spaces"])
        #expect(feed.items.first?.link == URL(string: "https://example.com/a"))
        #expect(feed.items.first?.date == (try Date("2026-12-02T08:41:23Z", strategy: .iso8601)))
    }

    @Test func atomEntriesUseTheLinkHref() throws {
        let atom = """
        <?xml version="1.0" encoding="utf-8"?><feed xmlns="http://www.w3.org/2005/Atom"><title>Blog</title>
        <entry><title>Hello</title><link rel="alternate" href="https://example.com/hello"/>
        <updated>2026-12-01T10:00:00Z</updated></entry></feed>
        """
        let feed = try #require(FeedReader.parse(Data(atom.utf8)))
        #expect(feed.title == "Blog")
        #expect(feed.items == [FeedItem(title: "Hello", link: URL(string: "https://example.com/hello"),
                                        date: try Date("2026-12-01T10:00:00Z", strategy: .iso8601))])
        #expect(FeedReader.parse(Data("not xml".utf8)) == nil)
    }

    @Test func ratesDecodeAndSymbolsAreCleaned() throws {
        let json = #"{"amount":1.0,"base":"USD","date":"2026-12-01","rates":{"EUR":0.91684,"INR":92.5}}"#
        let rates = try JSONDecoder().decode(RatesResponse.self, from: Data(json.utf8))
        #expect(rates.rates["INR"] == 92.5)
        #expect(RatesResponse.symbols(from: " eur, inr,,usd ", base: "USD") == ["EUR", "INR"])
        #expect(RatesResponse.url(base: "USD", symbols: ["EUR", "INR"])?.absoluteString
                == "https://api.frankfurter.dev/v1/latest?base=USD&symbols=EUR,INR")
    }

    @Test func airQualityDecodesAndBands() throws {
        let json = #"{"current":{"time":"2026-12-02T10:00","us_aqi":72,"european_aqi":41,"pm2_5":21.3,"grass_pollen":null}}"#
        let air = try JSONDecoder().decode(AirQualityResponse.self, from: Data(json.utf8))
        #expect(air.current.usAQI == 72)
        #expect(air.current.pm25 == 21.3)
        #expect(air.current.grassPollen == nil)
        #expect(AirBand(usAQI: 72) == .moderate)
        #expect(AirBand(usAQI: 0) == .good)
        #expect(AirBand(usAQI: 420) == .hazardous)
    }
}
```

- [ ] **Step 2: See them fail.** Create `SuperDock/DesktopWidgets/InfoFiles.swift` with `import Foundation`; add it to test and widget sources (after `PersonalFiles.swift`). Run: `<test command> InfoParsingTests`. Expected: build failure, `cannot find 'FeedReader' in scope`.

- [ ] **Step 3: Implement.** `SuperDock/DesktopWidgets/InfoFiles.swift`:

```swift
import Foundation

/// A fetching widget's data: fresh, from the cache (`asOf` set once it's older than the widget's refresh), or nothing.
enum Fetched<Value> {
    case ready(Value, asOf: Date?)
    case offline
    /// The widget needs something set first (a city in Settings).
    case needsSetup
}

struct FeedItem: Codable, Equatable, Sendable {
    var title: String
    var link: URL?
    var date: Date?
}

struct FeedFile: Codable, Equatable, Sendable {
    var title: String
    var items: [FeedItem]
}

/// RSS 2.0 (`item`, `pubDate`) and Atom (`entry`, `link href`, `updated`/`published`).
enum FeedReader {
    static func parse(_ data: Data) -> FeedFile? {
        let delegate = FeedParserDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse(), delegate.sawFeed else { return nil }
        return FeedFile(title: delegate.feedTitle, items: delegate.items)
    }

    static func date(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let date = try? Date(trimmed, strategy: .iso8601) { return date }
        return rfc822.date(from: trimmed)
    }

    private static let rfc822: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        return formatter
    }()
}

private final class FeedParserDelegate: NSObject, XMLParserDelegate {
    var feedTitle = ""
    var items: [FeedItem] = []
    var sawFeed = false
    private var current: FeedItem?
    private var text = ""

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String] = [:]) {
        text = ""
        switch element {
        case "rss", "feed": sawFeed = true
        case "item", "entry": current = FeedItem(title: "")
        case "link" where current != nil:
            // Atom: the link is an attribute; take the page, not "self" or "enclosure".
            if let href = attributes["href"], (attributes["rel"] ?? "alternate") == "alternate" { current?.link = URL(string: href) }
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, foundCDATA data: Data) { text += String(decoding: data, as: UTF8.self) }

    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch element {
        case "title":
            if current != nil { current?.title = value } else if feedTitle.isEmpty { feedTitle = value }
        case "link" where current != nil && !value.isEmpty:
            current?.link = URL(string: value)
        case "pubDate", "updated", "published":
            if current?.date == nil { current?.date = FeedReader.date(value) }
        case "item", "entry":
            if let item = current { items.append(item) }
            current = nil
        default: break
        }
        text = ""
    }
}

/// Frankfurter (ECB reference rates, updated once a working day). No key.
struct RatesResponse: Codable, Equatable, Sendable {
    var base: String
    var date: String
    var rates: [String: Double]

    static func url(base: String, symbols: [String]) -> URL? {
        URL(string: "https://api.frankfurter.dev/v1/latest?base=\(base)&symbols=\(symbols.joined(separator: ","))")
    }

    /// "eur, inr" → ["EUR", "INR"], without the base itself.
    static func symbols(from text: String, base: String) -> [String] {
        text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).uppercased() }
            .filter { $0.count == 3 && $0 != base.uppercased() }
    }
}

/// Open-Meteo's air-quality API. No key.
struct AirQualityResponse: Codable, Equatable, Sendable {
    struct Current: Codable, Equatable, Sendable {
        var usAQI: Int?
        var pm25: Double?
        var grassPollen: Double?
        var birchPollen: Double?

        enum CodingKeys: String, CodingKey {
            case usAQI = "us_aqi"
            case pm25 = "pm2_5"
            case grassPollen = "grass_pollen"
            case birchPollen = "birch_pollen"
        }
    }

    var current: Current

    static func url(latitude: Double, longitude: Double) -> URL? {
        URL(string: "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=\(latitude)&longitude=\(longitude)"
            + "&current=us_aqi,pm2_5,grass_pollen,birch_pollen")
    }
}

/// The US AQI's six bands.
enum AirBand: Equatable {
    case good, moderate, sensitive, unhealthy, veryUnhealthy, hazardous

    init(usAQI: Int) {
        self = switch usAQI {
        case ..<51: .good
        case ..<101: .moderate
        case ..<151: .sensitive
        case ..<201: .unhealthy
        case ..<301: .veryUnhealthy
        default: .hazardous
        }
    }

    var title: String {
        switch self {
        case .good: String(localized: "Good")
        case .moderate: String(localized: "Moderate")
        case .sensitive: String(localized: "Unhealthy for some")
        case .unhealthy: String(localized: "Unhealthy")
        case .veryUnhealthy: String(localized: "Very unhealthy")
        case .hazardous: String(localized: "Hazardous")
        }
    }
}
```

The air-quality response has a `time` field and nulls; `Current`'s properties are optional and unknown keys are ignored, so both decode. Run: `<test command> InfoParsingTests`. Expected: 4 tests passed.

- [ ] **Step 4: Views.** Create `SuperDock/DesktopWidgets/InfoViews.swift` (widget sources, after `InfoFiles.swift`):

```swift
import SwiftUI

/// "as of 09:41" under a fetching widget showing its cached answer.
struct AsOfText: View {
    var date: Date?

    var body: some View {
        if let date {
            Text("as of \(date.formatted(date: .omitted, time: .shortened))").tileStyle(.detail, color: Palette.amber)
        }
    }
}

/// Wraps a fetching widget's content in its offline and setup states.
struct FetchedView<Value, Content: View>: View {
    var data: Fetched<Value>
    var setup = String(localized: "Set a city in SuperDock Settings → Appearance")
    @ViewBuilder var content: (Value, Date?) -> Content

    var body: some View {
        switch data {
        case let .ready(value, asOf): content(value, asOf)
        case .offline: TileStateView(state: .offline(detail: String(localized: "Will try again soon")))
        case .needsSetup: TileStateView(state: .empty(title: String(localized: "Not set up"), detail: setup))
        }
    }
}

/// Headlines. Medium: four, large: nine. Each opens its page (through SuperDock).
struct HeadlinesView: View {
    @Environment(\.tile) private var tile
    var feed: FeedFile
    var asOf: Date?
    var now: Date
    var open: (URL?) -> TileAction = { _ in .run {} }

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * tile.scale) {
            HStack {
                Text(feed.title).tileStyle(.label, color: Palette.coral).lineLimit(1)
                Spacer(minLength: 4)
                AsOfText(date: asOf)
            }
            ForEach(Array(feed.items.prefix(tile.size == .large ? 9 : 4).enumerated()), id: \.offset) { _, item in
                TileActionButton(action: open(item.link)) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title).tileStyle(.body).lineLimit(tile.size == .large ? 2 : 1)
                        if let date = item.date {
                            Text(date, format: .relative(presentation: .named)).tileStyle(.detail)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Currency Rates. Small: two, medium: five.
struct RatesView: View {
    @Environment(\.tile) private var tile
    var base: String
    var rates: [(code: String, value: Double)]
    var asOf: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            HStack {
                Text("1 \(base)").tileStyle(.label, color: Palette.good)
                Spacer(minLength: 4)
                AsOfText(date: asOf)
            }
            Spacer(minLength: 0)
            ForEach(rates.prefix(tile.isCompact ? 2 : 5), id: \.code) { rate in
                HStack(alignment: .firstTextBaseline) {
                    Text(rate.code).tileStyle(.detail)
                    Spacer(minLength: 4)
                    Text(rate.value.formatted(.number.precision(.significantDigits(4))))
                        .tileStyle(tile.isCompact ? .title : .body).monospacedDigit()
                }
            }
        }
    }
}

/// Air Quality (small): the US AQI, its band and PM2.5; pollen when it's in season.
struct AirQualityView: View {
    @Environment(\.tile) private var tile
    var air: AirQualityResponse.Current
    var place: String
    var asOf: Date?

    var body: some View {
        let band = AirBand(usAQI: air.usAQI ?? 0)
        let color: Color = switch band {
        case .good: Palette.good
        case .moderate: Palette.amber
        case .sensitive, .unhealthy: Palette.coral
        case .veryUnhealthy, .hazardous: Palette.hot
        }
        SlotStack(label: String(localized: "Air"), badge: nil, badgeColor: nil) {
            HeroText(value: air.usAQI.map(String.init) ?? "–", unit: "AQI", color: color)
        } bottom: {
            VStack(alignment: .leading, spacing: 1) {
                Text(band.title).tileStyle(.body, color: color)
                Text(place).tileStyle(.detail).lineLimit(1)
                if let pollen = [air.grassPollen, air.birchPollen].compactMap(\.self).max(), pollen > 0 {
                    Text("Pollen \(Int(pollen)) grains/m³").tileStyle(.detail)
                }
                AsOfText(date: asOf)
            }
        }
    }
}
```

- [ ] **Step 5: Widgets.** Create `SuperDockWidgets/DesktopInfo.swift`:

```swift
import AppIntents
import os
import SwiftUI
import WidgetKit

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-info")

/// The last good answer per URL, shared by every fetching widget, so a widget that can't reach the network shows the
/// last one with "as of", and two widgets with the same source fetch once.
struct FetchCache: Codable {
    struct Entry: Codable {
        var data: Data
        var fetched: Date
    }

    var entries: [String: Entry] = [:]
}

enum Fetcher {
    /// The response for `url`: from the cache when younger than `maxAge`, else fetched (and cached), else the cached
    /// one however old. `asOf` is set when the answer is older than `maxAge`.
    static func data(_ url: URL, maxAge: TimeInterval, now: Date) async -> (data: Data, asOf: Date?)? {
        let key = url.absoluteString
        let cached = JSONFile.load(FetchCache.self, from: SharedFiles.url(.fetchCache))?.entries[key]
        if let cached, now.timeIntervalSince(cached.fetched) < maxAge { return (cached.data, nil) }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            SharedFiles.update(.fetchCache, empty: FetchCache()) { cache in
                cache.entries[key] = FetchCache.Entry(data: data, fetched: now)
                cache.entries = cache.entries.filter { now.timeIntervalSince($0.value.fetched) < 2 * 86_400 }
            }
            return (data, nil)
        } catch {
            log.error("Fetch failed for \(url.host() ?? "?"): \(error)")
            return cached.map { ($0.data, $0.fetched) }
        }
    }

    static func decode<Value: Decodable>(_ type: Value.Type, from url: URL?, maxAge: TimeInterval,
                                         now: Date) async -> Fetched<Value> {
        guard let url, let result = await data(url, maxAge: maxAge, now: now) else { return .offline }
        do {
            return .ready(try JSONDecoder().decode(type, from: result.data), asOf: result.asOf)
        } catch {
            log.error("Couldn't decode \(url.host() ?? "?"): \(error)")
            return .offline
        }
    }
}

struct HeadlinesWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Headlines"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Feed URL", default: "https://news.ycombinator.com/rss") var feed: String
}

struct HeadlinesDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.headlines, intent: HeadlinesWidgetIntent.self,
                               provider: ThemedProvider(sample: InfoReads.sampleFeed, read: InfoReads.headlines)) { entry in
            ThemedWidgetView(entry: entry) { data, date in
                FetchedView(data: data) { feed, asOf in
                    HeadlinesView(feed: feed, asOf: asOf, now: date,
                                  open: { url in url.flatMap { SuperDockLink.open($0).url }.map(TileAction.link) ?? .run {} })
                }
            }
        }
        .configurationDisplayName("Headlines")
        .description("The latest from any RSS or Atom feed. Set the feed in Edit Widget.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct RatesWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Currency Rates"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "From", default: "USD") var base: String
    @Parameter(title: "To (comma-separated)", default: "EUR, GBP, INR, JPY") var symbols: String
}

struct RatesValue {
    var base: String
    var rates: [(code: String, value: Double)]
}

struct RatesDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.rates, intent: RatesWidgetIntent.self,
                               provider: ThemedProvider(sample: InfoReads.sampleRates, read: InfoReads.rates)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                FetchedView(data: data) { value, asOf in RatesView(base: value.base, rates: value.rates, asOf: asOf) }
            }
        }
        .configurationDisplayName("Currency Rates")
        .description("Exchange rates from the European Central Bank, updated each working day.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct AirValue {
    var air: AirQualityResponse.Current
    var place: String
}

struct AirQualityDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.airQuality, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: InfoReads.sampleAir, read: InfoReads.air)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                FetchedView(data: data) { value, asOf in AirQualityView(air: value.air, place: value.place, asOf: asOf) }
            }
        }
        .configurationDisplayName("Air Quality")
        .description("The air where you are, and pollen. Uses the city set in SuperDock Settings → Appearance.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

enum InfoReads {
    static var sampleFeed: Fetched<FeedFile> {
        .ready(FeedFile(title: "Hacker News", items: [
            FeedItem(title: "Show HN: A tiny desktop widget kit", date: .now - 1200),
            FeedItem(title: "The quiet return of RSS", date: .now - 3 * 3600),
            FeedItem(title: "How compilers inline", date: .now - 5 * 3600)
        ]), asOf: nil)
    }

    static var sampleRates: Fetched<RatesValue> {
        .ready(RatesValue(base: "USD", rates: [("EUR", 0.917), ("GBP", 0.79), ("INR", 92.5), ("JPY", 151.2)]), asOf: nil)
    }

    static var sampleAir: Fetched<AirValue> {
        .ready(AirValue(air: AirQualityResponse.Current(usAQI: 42, pm25: 9.8, grassPollen: 3), place: "Lisbon, Portugal"), asOf: nil)
    }

    static func headlines(_ intent: HeadlinesWidgetIntent, now: Date) async -> [(date: Date, value: Fetched<FeedFile>)] {
        let value: Fetched<FeedFile>
        if let url = URL(string: intent.feed.trimmingCharacters(in: .whitespaces)),
           let result = await Fetcher.data(url, maxAge: 30 * 60, now: now) {
            value = FeedReader.parse(result.data).map { .ready($0, asOf: result.asOf) } ?? .offline
        } else {
            value = .offline
        }
        return EntryDates.refresh(from: now, after: 30).map { ($0, value) }
    }

    static func rates(_ intent: RatesWidgetIntent, now: Date) async -> [(date: Date, value: Fetched<RatesValue>)] {
        let base = intent.base.trimmingCharacters(in: .whitespaces).uppercased()
        let symbols = RatesResponse.symbols(from: intent.symbols, base: base)
        let fetched = await Fetcher.decode(RatesResponse.self, from: RatesResponse.url(base: base, symbols: symbols),
                                           maxAge: 6 * 3600, now: now)
        let value: Fetched<RatesValue> = switch fetched {
        case let .ready(response, asOf):
            .ready(RatesValue(base: base, rates: symbols.compactMap { code in response.rates[code].map { (code, $0) } }), asOf: asOf)
        case .offline: .offline
        case .needsSetup: .needsSetup
        }
        return EntryDates.refresh(from: now, after: 60).map { ($0, value) }
    }

    static func air(now: Date) async -> [(date: Date, value: Fetched<AirValue>)] {
        let prefs = JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()
        let value: Fetched<AirValue>
        if let place = prefs.place {
            let url = AirQualityResponse.url(latitude: place.latitude, longitude: place.longitude)
            value = switch await Fetcher.decode(AirQualityResponse.self, from: url, maxAge: 3600, now: now) {
            case let .ready(response, asOf): .ready(AirValue(air: response.current, place: place.name), asOf: asOf)
            case .offline: .offline
            case .needsSetup: .needsSetup
            }
        } else {
            value = .needsSetup
        }
        return EntryDates.refresh(from: now, after: 60).map { ($0, value) }
    }
}
```

In `SuperDockWidgets.swift`, after `ContactsDesktopWidget()`: `HeadlinesDesktopWidget()`, `RatesDesktopWidget()`, `AirQualityDesktopWidget()`.

- [ ] **Step 6: Build, run all tests, check, lint.** Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 149 tests.
Manual:
1. Place Headlines (medium, then large). Expected: Hacker News headlines; a click opens the story in the browser.
2. Edit Widget → Feed URL `https://www.theverge.com/rss/index.xml` (Atom). Expected: The Verge's headlines.
3. Place Currency Rates (USD → EUR, INR). Expected: today's rates.
4. With a weather city set, place Air Quality. Expected: a US AQI and band. Clear the city. Expected: "Not set up".
5. Turn Wi-Fi off and remove/re-add Headlines. Expected: the cached headlines with an amber "as of".

---

### Task 9: Quote of the Day and Stocks & Crypto (2 widgets)

**Files:**
- Modify: `SuperDock/DesktopWidgets/InfoFiles.swift`, `SuperDock/DesktopWidgets/InfoViews.swift`, `SuperDockWidgets/DesktopInfo.swift`, `SuperDockWidgets/SuperDockWidgets.swift`, `SuperDock/Settings/DesktopWidgetMoreSettings.swift`, `SuperDock/Settings/PersonalizationSettings.swift`, `SuperDockTests/DesktopWidgetNewTests.swift`

**Interfaces:**
- Consumes: Task 8's `Fetcher`, `Fetched`, `FetchedView`, `AsOfText`.
- Produces: `Quote { text, author }`, `Quotes.all`, `Quotes.pick(for:calendar:)`; `MarketSymbols.split(_:)`, `MarketQuote { symbol, price, change }`, `MarketQuote.fromCoinGecko(_:symbols:)`, `MarketQuote.fromFinnhub(_:symbol:)`, `MarketSymbols.coinGeckoURL(_:)`, `MarketSymbols.finnhubURL(_:key:)`; `KeysFile { finnhub }`; `QuoteView`, `MarketsView`; `FinnhubKeySection`.

The quotes are short, and every author died long ago; translations are of long-standing public-domain wording. Each was checked against its source (named in the comment beside it), and the internet's usual misattributions ("Be the change…", "Simplicity is the ultimate sophistication", most "Einstein" and "Buddha" lines) are left out. Unattributable sayings are labelled "Proverb".

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct QuoteAndMarketTests {
    @Test func sixtyQuotesOneADay() throws {
        #expect(Quotes.all.count == 60)
        #expect(Quotes.all.allSatisfy { !$0.text.isEmpty && !$0.author.isEmpty && $0.text.count <= 220 })
        #expect(Set(Quotes.all.map(\.text)).count == 60)
        let calendar = utcCalendar()
        #expect(Quotes.pick(for: try Date("2026-01-01T09:00:00Z", strategy: .iso8601), calendar: calendar) == Quotes.all[0])
        #expect(Quotes.pick(for: try Date("2026-01-02T09:00:00Z", strategy: .iso8601), calendar: calendar) == Quotes.all[1])
        #expect(Quotes.pick(for: try Date("2026-03-02T09:00:00Z", strategy: .iso8601), calendar: calendar) == Quotes.all[0])   // day 61
    }

    @Test func symbolsSplitIntoCryptoAndStocks() {
        let split = MarketSymbols.split(" btc, AAPL ,eth,, msft ")
        #expect(split.crypto.map(\.symbol) == ["BTC", "ETH"])
        #expect(split.crypto.map(\.id) == ["bitcoin", "ethereum"])
        #expect(split.stocks == ["AAPL", "MSFT"])
        #expect(MarketSymbols.coinGeckoURL(split.crypto)?.absoluteString
                == "https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum&vs_currencies=usd&include_24hr_change=true")
    }

    @Test func pricesDecodeFromBothSources() throws {
        let gecko = Data(#"{"bitcoin":{"usd":59698,"usd_24h_change":-2.61},"ethereum":{"usd":2410.5,"usd_24h_change":1.2}}"#.utf8)
        let crypto = try MarketQuote.fromCoinGecko(gecko, symbols: MarketSymbols.split("ETH, BTC").crypto)
        #expect(crypto == [MarketQuote(symbol: "ETH", price: 2410.5, change: 1.2), MarketQuote(symbol: "BTC", price: 59698, change: -2.61)])
        let finnhub = Data(#"{"c":231.4,"d":2.1,"dp":0.92,"h":232,"l":228,"o":229,"pc":229.3,"t":1796203200}"#.utf8)
        #expect(try MarketQuote.fromFinnhub(finnhub, symbol: "AAPL") == MarketQuote(symbol: "AAPL", price: 231.4, change: 0.92))
        // Finnhub answers an unknown symbol with zeros, not an error.
        #expect(try MarketQuote.fromFinnhub(Data(#"{"c":0,"dp":null}"#.utf8), symbol: "ZZZZ") == nil)
    }
}
```

- [ ] **Step 2: See them fail.** Run: `<test command> QuoteAndMarketTests`. Expected: build failure, `cannot find 'Quotes' in scope`.

- [ ] **Step 3: Implement.** Append to `SuperDock/DesktopWidgets/InfoFiles.swift`:

```swift
struct Quote: Equatable, Sendable {
    var text: String
    var author: String
}

enum Quotes {
    /// The same quote all day, a new one at midnight; the list comes round again every 60 days.
    static func pick(for date: Date, calendar: Calendar = .current) -> Quote {
        let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        return all[(day - 1) % all.count]
    }

    static let all: [Quote] = [
        Quote(text: "Well done is better than well said.", author: "Benjamin Franklin"), // Poor Richard, 1737
        Quote(text: "Lost time is never found again.", author: "Benjamin Franklin"), // Poor Richard, 1748
        Quote(text: "Little strokes fell great oaks.", author: "Benjamin Franklin"), // Poor Richard, 1750
        Quote(text: "Time is money.", author: "Benjamin Franklin"), // Advice to a Young Tradesman, 1748
        Quote(text: "Diligence is the mother of good luck.", author: "Benjamin Franklin"), // Poor Richard, 1736
        Quote(text: "One to-day is worth two to-morrows.", author: "Benjamin Franklin"), // The Way to Wealth, 1758
        Quote(text: "Brevity is the soul of wit.", author: "William Shakespeare"), // Hamlet II.2
        Quote(text: "The better part of valour is discretion.", author: "William Shakespeare"), // Henry IV Part 1, V.4
        Quote(text: "We know what we are, but know not what we may be.", author: "William Shakespeare"), // Hamlet IV.5
        Quote(text: "Our doubts are traitors, and make us lose the good we oft might win, by fearing to attempt.",
              author: "William Shakespeare"), // Measure for Measure I.4
        Quote(text: "The fault, dear Brutus, is not in our stars, but in ourselves.", author: "William Shakespeare"), // Julius Caesar I.2
        Quote(text: "There is nothing either good or bad, but thinking makes it so.", author: "William Shakespeare"), // Hamlet II.2
        // De Brevitate Vitae 1
        Quote(text: "It is not that we have a short space of time, but that we waste much of it.", author: "Seneca"),
        Quote(text: "While we are postponing, life speeds by.", author: "Seneca"), // Letters 1
        Quote(text: "If one advances confidently in the direction of his dreams, he will meet with a success unexpected in common hours.",
              author: "Henry David Thoreau"), // Walden, Conclusion
        Quote(text: "Our life is frittered away by detail. Simplify, simplify.", author: "Henry David Thoreau"), // Walden, ch. 2
        Quote(text: "Rather than love, than money, than fame, give me truth.", author: "Henry David Thoreau"), // Walden, Conclusion
        Quote(text: "It is not enough to be busy; so are the ants. The question is: What are we busy about?",
              author: "Henry David Thoreau"), // Letter to H. G. O. Blake, 1857
        Quote(text: "Things do not change; we change.", author: "Henry David Thoreau"), // Walden, Conclusion
        Quote(text: "Heaven is under our feet as well as over our heads.", author: "Henry David Thoreau"), // Walden, ch. 16
        Quote(text: "Nothing great was ever achieved without enthusiasm.", author: "Ralph Waldo Emerson"), // Circles, 1841
        Quote(text: "To be great is to be misunderstood.", author: "Ralph Waldo Emerson"), // Self-Reliance, 1841
        Quote(text: "Trust thyself: every heart vibrates to that iron string.", author: "Ralph Waldo Emerson"), // Self-Reliance, 1841
        Quote(text: "The only way to have a friend is to be one.", author: "Ralph Waldo Emerson"), // Friendship, 1841
        Quote(text: "Hitch your wagon to a star.", author: "Ralph Waldo Emerson"), // Civilization, 1870
        Quote(text: "The journey of a thousand miles begins with a single step.", author: "Lao Tzu"), // Tao Te Ching 64
        Quote(text: "Knowledge is power.", author: "Francis Bacon"), // Meditationes Sacrae, 1597
        Quote(text: "Reading maketh a full man; conference a ready man; and writing an exact man.", author: "Francis Bacon"), // Of Studies
        Quote(text: "I have made this longer than usual because I have not had time to make it shorter.",
              author: "Blaise Pascal"), // Provincial Letters 16
        Quote(text: "The heart has its reasons which reason knows nothing of.", author: "Blaise Pascal"), // Pensées 277
        Quote(text: "The best is the enemy of the good.", author: "Voltaire"), // La Bégueule, 1772
        Quote(text: "We must cultivate our garden.", author: "Voltaire"), // Candide, ch. 30
        Quote(text: "He who has a why to live can bear almost any how.", author: "Friedrich Nietzsche"), // Twilight of the Idols, 1889
        Quote(text: "Hope is the thing with feathers that perches in the soul.", author: "Emily Dickinson"), // Poem 254
        Quote(text: "Two roads diverged in a wood, and I— I took the one less traveled by, and that has made all the difference.",
              author: "Robert Frost"), // The Road Not Taken, 1916
        Quote(text: "The woods are lovely, dark and deep, but I have promises to keep.", author: "Robert Frost"), // Stopping by Woods, 1923
        Quote(text: "Hope springs eternal in the human breast.", author: "Alexander Pope"), // An Essay on Man, 1734
        Quote(text: "To err is human, to forgive divine.", author: "Alexander Pope"), // An Essay on Criticism, 1711
        Quote(text: "A little learning is a dangerous thing.", author: "Alexander Pope"), // An Essay on Criticism, 1711
        Quote(text: "A thing of beauty is a joy for ever.", author: "John Keats"), // Endymion, 1818
        Quote(text: "The pen is mightier than the sword.", author: "Edward Bulwer-Lytton"), // Richelieu, 1839
        Quote(text: "Whatever is worth doing at all is worth doing well.", author: "Lord Chesterfield"), // Letters to his Son, 1746
        Quote(text: "Procrastination is the thief of time.", author: "Edward Young"), // Night-Thoughts, 1742
        Quote(text: "First say to yourself what you would be; and then do what you have to do.", author: "Epictetus"), // Discourses III.23
        Quote(text: "No man is free who is not master of himself.", author: "Epictetus"), // Fragments
        Quote(text: "Men are disturbed not by things, but by the views which they take of them.", author: "Epictetus"), // Enchiridion 5
        Quote(text: "Waste no more time arguing about what a good man should be. Be one.", author: "Marcus Aurelius"), // Meditations X.16
        Quote(text: "Very little is needed to make a happy life.", author: "Marcus Aurelius"), // Meditations VII.67
        Quote(text: "To know that we know what we know, and that we do not know what we do not know, that is true knowledge.",
              author: "Confucius"), // Analects II.17, as Thoreau gives it
        Quote(text: "The unexamined life is not worth living.", author: "Socrates"), // Plato, Apology 38a
        Quote(text: "I think, therefore I am.", author: "René Descartes"), // Discourse on the Method, 1637
        Quote(text: "Fortune favours the brave.", author: "Terence"), // Phormio, 161 BC
        Quote(text: "Make haste slowly.", author: "Augustus"), // Suetonius, Augustus 25
        Quote(text: "Know thyself.", author: "Delphic maxim"),
        Quote(text: "Nothing in excess.", author: "Delphic maxim"),
        Quote(text: "Fall seven times, stand up eight.", author: "Japanese proverb"),
        Quote(text: "Be not afraid of going slowly; be afraid only of standing still.", author: "Chinese proverb"),
        Quote(text: "Rome was not built in a day.", author: "Proverb"),
        Quote(text: "Well begun is half done.", author: "Proverb"),
        Quote(text: "Many hands make light work.", author: "Proverb")
    ]
}

struct MarketQuote: Equatable, Sendable {
    var symbol: String
    var price: Double
    /// Percent over 24 hours (crypto) or since the last close (stocks).
    var change: Double?

    /// In the order asked for; coins CoinGecko didn't return are left out.
    static func fromCoinGecko(_ data: Data, symbols: [(symbol: String, id: String)]) throws -> [MarketQuote] {
        let prices = try JSONDecoder().decode([String: [String: Double]].self, from: data)
        return symbols.compactMap { coin in
            prices[coin.id]?["usd"].map { MarketQuote(symbol: coin.symbol, price: $0, change: prices[coin.id]?["usd_24h_change"]) }
        }
    }

    static func fromFinnhub(_ data: Data, symbol: String) throws -> MarketQuote? {
        struct Response: Decodable {
            var price: Double?
            var percent: Double?

            enum CodingKeys: String, CodingKey {
                case price = "c"
                case percent = "dp"
            }
        }
        let response = try JSONDecoder().decode(Response.self, from: data)
        guard let price = response.price, price > 0 else { return nil }
        return MarketQuote(symbol: symbol, price: price, change: response.percent)
    }
}

/// Crypto goes to CoinGecko (no key); anything else is a stock, for Finnhub (needs a free key).
enum MarketSymbols {
    static let coins = ["BTC": "bitcoin", "ETH": "ethereum", "SOL": "solana", "DOGE": "dogecoin", "ADA": "cardano",
                        "XRP": "ripple", "LTC": "litecoin", "DOT": "polkadot", "AVAX": "avalanche-2", "USDT": "tether"]

    static func split(_ text: String) -> (crypto: [(symbol: String, id: String)], stocks: [String]) {
        let symbols = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).uppercased() }.filter { !$0.isEmpty }
        return (symbols.compactMap { symbol in coins[symbol].map { (symbol, $0) } }, symbols.filter { coins[$0] == nil })
    }

    static func coinGeckoURL(_ coins: [(symbol: String, id: String)]) -> URL? {
        guard !coins.isEmpty else { return nil }
        return URL(string: "https://api.coingecko.com/api/v3/simple/price?ids=\(coins.map(\.id).joined(separator: ","))"
                   + "&vs_currencies=usd&include_24hr_change=true")
    }

    static func finnhubURL(_ symbol: String, key: String) -> URL? {
        var components = URLComponents(string: "https://finnhub.io/api/v1/quote")
        components?.queryItems = [URLQueryItem(name: "symbol", value: symbol), URLQueryItem(name: "token", value: key)]
        return components?.url
    }
}

/// API keys typed in Settings. Plain text, and Settings says so (spec §3.1): the widget extension has to read it, and
/// a keychain item shared with a sandboxed extension needs an access group this unsigned build can't have.
struct KeysFile: Codable, Equatable, Sendable {
    var finnhub = ""
}
```

Run: `<test command> QuoteAndMarketTests`. Expected: 3 tests passed.

- [ ] **Step 4: Views.** Append to `SuperDock/DesktopWidgets/InfoViews.swift`:

```swift
/// Quote of the Day. Small: the quote, shrinking to fit. Medium: room for the longer ones.
struct QuoteView: View {
    @Environment(\.tile) private var tile
    var quote: Quote

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * tile.scale) {
            Image(systemName: "quote.opening").font(.system(size: 14 * tile.scale, weight: .bold)).foregroundStyle(Palette.coral)
            Text(quote.text).font(.system(size: (tile.isCompact ? 14 : 16) * tile.scale, weight: .medium, design: .serif))
                .foregroundStyle(tile.surface.primary).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Text("— \(quote.author)").tileStyle(.detail).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Stocks & Crypto. Small: two, medium: four; price and change, green up, red down.
struct MarketsView: View {
    @Environment(\.tile) private var tile
    var quotes: [MarketQuote]
    /// Stock symbols asked for with no Finnhub key set.
    var needsKey: Bool
    var asOf: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            HStack {
                Text("Markets").tileStyle(.label, color: Palette.progress)
                Spacer(minLength: 4)
                AsOfText(date: asOf)
            }
            Spacer(minLength: 0)
            ForEach(quotes.prefix(tile.isCompact ? 2 : 4), id: \.symbol) { quote in
                HStack(alignment: .firstTextBaseline) {
                    Text(quote.symbol).tileStyle(.body)
                    Spacer(minLength: 4)
                    Text(quote.price.formatted(.currency(code: "USD").precision(.significantDigits(2...6))))
                        .tileStyle(.body).monospacedDigit()
                    if let change = quote.change, !tile.isCompact {
                        Text(change.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always())) + "%")
                            .tileStyle(.detail, color: change >= 0 ? Palette.good : Palette.hot)
                            .frame(width: 50 * tile.scale, alignment: .trailing)
                    }
                }
            }
            if needsKey {
                Text("Stocks need a Finnhub key in SuperDock Settings").tileStyle(.detail).lineLimit(2)
            }
        }
    }
}
```

- [ ] **Step 5: Widgets.** Append to `SuperDockWidgets/DesktopInfo.swift`:

```swift
struct QuoteDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.quote, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Quotes.all[0]) { now in
                                   EntryDates.days(from: now, count: 7).map { ($0, Quotes.pick(for: $0)) }
                               }) { entry in
            ThemedWidgetView(entry: entry) { quote, _ in QuoteView(quote: quote) }
        }
        .configurationDisplayName("Quote of the Day")
        .description("A new quote each morning.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct MarketsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Stocks & Crypto"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Symbols (comma-separated)", default: "BTC, ETH, AAPL, MSFT") var symbols: String
}

struct MarketsValue {
    var quotes: [MarketQuote]
    var needsKey: Bool
}

struct MarketsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.markets, intent: MarketsWidgetIntent.self,
                               provider: ThemedProvider(sample: InfoReads.sampleMarkets, read: InfoReads.markets)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                FetchedView(data: data) { value, asOf in MarketsView(quotes: value.quotes, needsKey: value.needsKey, asOf: asOf) }
            }
        }
        .configurationDisplayName("Stocks & Crypto")
        .description("Prices for the symbols you pick. Crypto works as is; stocks need a free Finnhub key in Settings.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
```

Add to `InfoReads`:

```swift
    static var sampleMarkets: Fetched<MarketsValue> {
        .ready(MarketsValue(quotes: [MarketQuote(symbol: "BTC", price: 59_698, change: -2.6),
                                     MarketQuote(symbol: "ETH", price: 2_410.5, change: 1.2),
                                     MarketQuote(symbol: "AAPL", price: 231.4, change: 0.9)], needsKey: false), asOf: nil)
    }

    /// One CoinGecko call for every coin, one Finnhub call per stock (its free tier has no batch quote). The oldest
    /// cached answer sets "as of".
    static func markets(_ intent: MarketsWidgetIntent, now: Date) async -> [(date: Date, value: Fetched<MarketsValue>)] {
        let split = MarketSymbols.split(intent.symbols)
        let key = JSONFile.load(KeysFile.self, from: SharedFiles.url(.keys))?.finnhub
            .trimmingCharacters(in: .whitespaces) ?? ""
        var quotes: [MarketQuote] = []
        var asOf: Date?
        var reached = false
        if let url = MarketSymbols.coinGeckoURL(split.crypto), let result = await Fetcher.data(url, maxAge: 10 * 60, now: now) {
            reached = true
            asOf = result.asOf
            do {
                quotes += try MarketQuote.fromCoinGecko(result.data, symbols: split.crypto)
            } catch {
                log.error("Couldn't decode CoinGecko: \(error)")
            }
        }
        if !key.isEmpty {
            for symbol in split.stocks.prefix(4) {
                guard let url = MarketSymbols.finnhubURL(symbol, key: key),
                      let result = await Fetcher.data(url, maxAge: 10 * 60, now: now) else { continue }
                reached = true
                asOf = [asOf, result.asOf].compactMap(\.self).min()
                do {
                    if let quote = try MarketQuote.fromFinnhub(result.data, symbol: symbol) { quotes.append(quote) }
                } catch {
                    log.error("Couldn't decode Finnhub for \(symbol): \(error)")
                }
            }
        }
        let needsKey = key.isEmpty && !split.stocks.isEmpty
        let value: Fetched<MarketsValue> = reached || needsKey
            ? .ready(MarketsValue(quotes: quotes, needsKey: needsKey), asOf: asOf) : .offline
        return EntryDates.refresh(from: now, after: 15).map { ($0, value) }
    }
```

In `SuperDockWidgets.swift`, after `AirQualityDesktopWidget()`: `QuoteDesktopWidget()`, `MarketsDesktopWidget()`.

- [ ] **Step 6: Settings.** Append to `SuperDock/Settings/DesktopWidgetMoreSettings.swift`:

```swift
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
```

Add `import WidgetKit` to the file. In `PersonalizationSettings.swift`, add `FinnhubKeySection()` after `FavoriteContactsSection()`.

- [ ] **Step 7: Build, run all tests, check, lint.** Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 152 tests.
Manual: place Quote of the Day (expected: a quote with its author). Place Stocks & Crypto with the defaults. Expected: BTC and ETH prices, and the Finnhub note. Add a key in Settings. Expected: AAPL and MSFT appear within a minute.

---

### Task 10: Health — Steps, Sleep, Heart Rate, Activity and Weight (5 widgets)

The Mac has no HealthKit store. An iPhone Shortcut saves `iCloud Drive/SuperDock/health.json` in spec §6.2's flat format. Part 4 writes the guide for building that Shortcut (`docs/iphone-health-shortcut.md`). The app copies the file into the widgets' folder. Settings adds a step goal plus manual sleep and weight entries. A manual entry wins over the export for the same date.

**Files:**
- Create: `SuperDock/DesktopWidgets/HealthFiles.swift`, `SuperDock/DesktopWidgets/HealthViews.swift`, `SuperDock/DesktopWidgets/HealthFeed.swift`, `SuperDockWidgets/DesktopHealth.swift`
- Modify:
  - `SuperDock/DesktopWidgets/SharedFiles.swift` (`DesktopWidgetPrefs.stepGoal`), `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`
  - `SuperDock/Settings/DesktopWidgetMoreSettings.swift`, `SuperDock/Settings/PersonalizationSettings.swift`
  - `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`, `SuperDockTests/DesktopWidgetNewTests.swift`

**Interfaces:**
- Consumes:
  - Task 1's `SharedFiles.Name.healthExport` and `.healthManual`, `DesktopWidgetKind.health`, `DesktopWidgetFeeds.say`.
  - Task 5's `keepingNewest`.
- Produces:
  - `HealthExport` (spec §6.2's keys, every metric optional), with `.parse(_:) throws(HealthImportError)`.
  - `HealthManual { sleepHours, weightKg }`, keyed by day, with `.set(_:on:in:)`.
  - `DayValue { day, value }`.
  - `HealthSnapshot`, with `.make(export:manual:calendar:)` and `.isEmpty`.
  - `HealthFeed.importExport()`, `HealthSection`, `DesktopWidgetPrefs.stepGoal`.
  - `StepsView`, `SleepView`, `HeartRateView`, `ActivityView`, `WeightView`, `HealthAsOf`.

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct HealthTests {
    /// Spec §6.2's example, plus a key SuperDock doesn't know.
    private let export = """
    {"version":1,"exportedAt":"2026-12-01T09:00:00+05:30","stepsToday":5234,"activeEnergyKcalToday":420,
     "exerciseMinutesToday":22,"standHoursToday":8,"sleepHoursLast7":[7.2,6.8,7.5,6.1,8.0,7.1,6.9],
     "restingHeartRateLast7":[58,57,59,60,58,57,56],"weightKgLast30":[71.4,71.2],"vo2Max":41}
    """

    @Test func theSpecsExampleParses() throws {
        let parsed = try HealthExport.parse(Data(export.utf8))
        #expect(parsed.exportedAt == (try Date("2026-12-01T03:30:00Z", strategy: .iso8601)))
        #expect(parsed.stepsToday == 5234)
        #expect(parsed.sleepHoursLast7?.last == 6.9)
        let partial = try HealthExport.parse(Data(#"{"version":1,"exportedAt":"2026-12-01T09:00:00Z","stepsToday":10}"#.utf8))
        #expect(partial.weightKgLast30 == nil)   // a missing key hides that metric
    }

    @Test func unknownVersionsAndJunkAreRejected() {
        #expect(throws: HealthImportError.unsupportedVersion(2)) {
            try HealthExport.parse(Data(#"{"version":2,"exportedAt":"2026-12-01T09:00:00Z"}"#.utf8))
        }
        #expect(throws: HealthImportError.self) { try HealthExport.parse(Data("{}".utf8)) }
    }

    @Test func manualEntriesWinOnTheirDate() throws {
        var calendar = utcCalendar()
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Kolkata"))
        var manual = HealthManual()
        manual.set(7.5, on: "2026-12-01", in: \.sleepHours)   // the export's last night
        manual.set(70.9, on: "2026-12-03", in: \.weightKg)    // after the export
        let snapshot = HealthSnapshot.make(export: try HealthExport.parse(Data(export.utf8)), manual: manual, calendar: calendar)
        #expect(snapshot.sleep.map(\.day) == ["2026-11-25", "2026-11-26", "2026-11-27", "2026-11-28", "2026-11-29",
                                              "2026-11-30", "2026-12-01"])
        #expect(snapshot.sleep.last?.value == 7.5)
        #expect(snapshot.weightKg == [71.4, 71.2, 70.9])
        #expect(snapshot.restingHeartRate.count == 7)
        #expect(HealthSnapshot.make(export: nil, manual: HealthManual(), calendar: calendar).isEmpty)
    }
}
```

- [ ] **Step 2: See them fail.** Create `SuperDock/DesktopWidgets/HealthFiles.swift` containing only `import Foundation`. Add it to the test and widget sources, after `InfoFiles.swift`.
Run: `<test command> HealthTests`. Expected: build failure, `cannot find 'HealthExport' in scope`.

- [ ] **Step 3: Implement.** `SuperDock/DesktopWidgets/HealthFiles.swift`:

```swift
import Foundation

enum HealthImportError: Error, Equatable {
    case unsupportedVersion(Int)
    case unreadable(String)
}

/// What the iPhone Shortcut saves (spec §6.2). Flat, because Shortcuts handles nested data badly. Every metric is
/// optional: a missing key hides that metric, and unknown keys are ignored.
struct HealthExport: Codable, Equatable, Sendable {
    var version: Int
    var exportedAt: Date
    var stepsToday: Double?
    var activeEnergyKcalToday: Double?
    var exerciseMinutesToday: Double?
    var standHoursToday: Double?
    /// Oldest first; the last is last night.
    var sleepHoursLast7: [Double]?
    var restingHeartRateLast7: [Double]?
    /// Readings over the last 30 days, oldest first. Not one per day: people weigh themselves when they like.
    var weightKgLast30: [Double]?

    static func parse(_ data: Data) throws(HealthImportError) -> HealthExport {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let export: HealthExport
        do {
            export = try decoder.decode(HealthExport.self, from: data)
        } catch {
            throw .unreadable(String(describing: error))
        }
        guard export.version == 1 else { throw .unsupportedVersion(export.version) }
        return export
    }
}

struct DayValue: Codable, Equatable, Sendable {
    /// `TrackerState.dayKey`, e.g. "2026-12-02".
    var day: String
    var value: Double
}

/// Sleep and weight typed in Settings, by day.
struct HealthManual: Codable, Equatable, Sendable {
    var sleepHours: [String: Double] = [:]
    var weightKg: [String: Double] = [:]

    mutating func set(_ value: Double, on day: String, in series: WritableKeyPath<Self, [String: Double]>) {
        self[keyPath: series][day] = value
        self[keyPath: series] = self[keyPath: series].keepingNewest(60)
    }
}

/// What the health widgets draw: the export, with manual entries merged in.
struct HealthSnapshot: Equatable, Sendable {
    /// nil with manual entries only.
    var exportedAt: Date?
    var steps: Double?
    var activeEnergy: Double?
    var exerciseMinutes: Double?
    var standHours: Double?
    /// By night, oldest first.
    var sleep: [DayValue] = []
    var restingHeartRate: [Double] = []
    var weightKg: [Double] = []

    var isEmpty: Bool { exportedAt == nil && sleep.isEmpty && weightKg.isEmpty }

    /// Sleep nights are dated back from the export's day, so a manual entry replaces its night. Weight readings have
    /// no dates: a manual entry on the export's day replaces the export's latest reading, and later ones follow it.
    static func make(export: HealthExport?, manual: HealthManual, calendar: Calendar = .current) -> HealthSnapshot {
        var snapshot = HealthSnapshot(exportedAt: export?.exportedAt, steps: export?.stepsToday,
                                      activeEnergy: export?.activeEnergyKcalToday, exerciseMinutes: export?.exerciseMinutesToday,
                                      standHours: export?.standHoursToday, restingHeartRate: export?.restingHeartRateLast7 ?? [])
        var nights: [String: Double] = [:]
        var exportDay = ""
        if let export {
            exportDay = TrackerState.dayKey(for: export.exportedAt, timeZone: calendar.timeZone)
            let hours = export.sleepHoursLast7 ?? []
            let keys = WeekDays.keys(endingOn: export.exportedAt, count: hours.count, calendar: calendar)
            nights = Dictionary(zip(keys, hours), uniquingKeysWith: { _, last in last })
        }
        nights.merge(manual.sleepHours) { _, typed in typed }
        snapshot.sleep = nights.map { DayValue(day: $0.key, value: $0.value) }.sorted { $0.day < $1.day }

        var weights = export?.weightKgLast30 ?? []
        if let sameDay = manual.weightKg[exportDay], !weights.isEmpty { weights[weights.count - 1] = sameDay }
        weights += manual.weightKg.filter { $0.key > exportDay }.sorted { $0.key < $1.key }.map(\.value)
        snapshot.weightKg = Array(weights.suffix(30))
        return snapshot
    }
}
```

With manual entries only, `exportDay` is empty, so every manual weight counts as later than the export and is listed in date order.

Run: `<test command> HealthTests`. Expected: 3 tests passed.

- [ ] **Step 4: App side.** Add `var stepGoal = 10_000` to `DesktopWidgetPrefs`, after `favoriteContacts`. In its decoder, add `stepGoal = try values.decodeIfPresent(Int.self, forKey: .stepGoal) ?? 10_000`.

Create `SuperDock/DesktopWidgets/HealthFeed.swift`:

```swift
import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Copies the iPhone's export from iCloud Drive into the widgets' folder (the sandboxed widget can't read iCloud
/// Drive). Checked every 15 minutes while a health widget is placed.
@MainActor
enum HealthFeed {
    static let source = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Mobile Documents/com~apple~CloudDocs/SuperDock/health.json")
    private static var lastCheck = Date.distantPast
    private static var lastExported: Date?
    private static var warned = false

    static func importExport(now: Date = .now) {
        guard now.timeIntervalSince(lastCheck) > 15 * 60 else { return }
        lastCheck = now
        // iCloud may hold only a placeholder until the file is asked for: ask, and look again in a minute.
        let placeholder = source.deletingLastPathComponent().appending(path: ".health.json.icloud")
        if FileManager.default.fileExists(atPath: placeholder.path) {
            do {
                try FileManager.default.startDownloadingUbiquitousItem(at: source)
            } catch {
                log.error("Couldn't download the health export: \(error)")
            }
            lastCheck = now - 14 * 60
            return
        }
        guard FileManager.default.fileExists(atPath: source.path) else { return }
        do {
            let export = try HealthExport.parse(try Data(contentsOf: source))
            guard export.exportedAt != lastExported else { return }
            lastExported = export.exportedAt
            JSONFile.save(export, to: SharedFiles.url(.healthExport))
            for kind in DesktopWidgetKind.health { DesktopWidgetReloads.reload(kind, minimumGap: 600) }
        } catch {
            log.error("Couldn't import the health export: \(error)")
            if !warned {
                warned = true
                DesktopWidgetFeeds.say?(String(localized: "Your iPhone's health export couldn't be read."))
            }
        }
    }
}
```

`JSONFile.save` writes dates in `JSONEncoder`'s default format, and the widget's `JSONFile.load` reads them back the same way. Only the iPhone's own file goes through `HealthExport.parse` and ISO 8601.

In `DesktopWidgetFeeds.swift`, add to `feeds`:

```swift
        DesktopWidgetKind.steps: Feed(poll: { HealthFeed.importExport() }),
        DesktopWidgetKind.sleep: Feed(poll: { HealthFeed.importExport() }),
        DesktopWidgetKind.heartRate: Feed(poll: { HealthFeed.importExport() }),
        DesktopWidgetKind.activity: Feed(poll: { HealthFeed.importExport() }),
        DesktopWidgetKind.weight: Feed(poll: { HealthFeed.importExport() })
```

The health widgets aren't app-fed. The files outlive the app, so the widgets keep showing the last import while SuperDock is closed.

- [ ] **Step 5: Settings.** Append to `SuperDock/Settings/DesktopWidgetMoreSettings.swift`:

```swift
/// Health widgets: the step goal, and sleep and weight typed by hand.
struct HealthSection: View {
    @State private var stepGoal = (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs))
                                   ?? DesktopWidgetPrefs()).stepGoal
    @State private var sleep = 7.5
    @State private var weight = ""
    private let usesPounds = Locale.current.measurementSystem == .us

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
            Text("Steps, heart rate and activity come from your iPhone: see \"iPhone health shortcut\" in SuperDock's docs.")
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
```

In `PersonalizationSettings.swift`, add `HealthSection()` after `FinnhubKeySection()`.

- [ ] **Step 6: Views.** Create `SuperDock/DesktopWidgets/HealthViews.swift`, and add it to the widget sources after `HealthFiles.swift`:

```swift
import SwiftUI

// Health widgets. Every one shows "as of" (spec §6.2); it turns amber once the export is a day old.

struct HealthAsOf: View {
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        if let date = snapshot.exportedAt {
            let old = now.timeIntervalSince(date) > 86_400
            Text("as of \(date.formatted(old ? .dateTime.day().month(.abbreviated) : .dateTime.hour().minute()))")
                .tileStyle(.detail, color: old ? Palette.amber : nil)
        }
    }
}

/// Steps (small): the export's count against the goal, as a ring.
struct StepsView: View {
    @Environment(\.tile) private var tile
    var snapshot: HealthSnapshot
    var goal: Int
    var now: Date

    var body: some View {
        let steps = snapshot.steps ?? 0
        VStack(alignment: .leading, spacing: 4 * tile.scale) {
            Text("Steps").tileStyle(.label, color: Palette.good)
            ZStack {
                RingGauge(rings: [.init(fraction: min(steps / Double(max(goal, 1)), 1), color: Palette.good)], lineWidth: 8)
                VStack(spacing: 0) {
                    Text(snapshot.steps.map { Int($0).formatted() } ?? "–").tileStyle(.title).monospacedDigit()
                    Text("of \(goal.formatted())").tileStyle(.detail)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HealthAsOf(snapshot: snapshot, now: now)
        }
    }
}

/// Sleep. Small: last night. Medium adds seven nights as bars against eight hours.
struct SleepView: View {
    @Environment(\.tile) private var tile
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        let nights = Array(snapshot.sleep.suffix(7))
        HStack(alignment: .bottom, spacing: 14 * tile.scale) {
            SlotStack(label: String(localized: "Sleep"), badge: nil, badgeColor: nil) {
                HeroText(value: nights.last.map { Self.hours($0.value) } ?? "–", unit: nil, color: Palette.note)
            } bottom: {
                VStack(alignment: .leading, spacing: 1) {
                    Text("last night").tileStyle(.detail)
                    HealthAsOf(snapshot: snapshot, now: now)
                }
            }
            if !tile.isCompact {
                HStack(alignment: .bottom, spacing: 5 * tile.scale) {
                    ForEach(nights, id: \.day) { night in
                        GeometryReader { geo in
                            VStack {
                                Spacer(minLength: 0)
                                Capsule().fill(Palette.note.opacity(night.value >= 7 ? 1 : 0.5))
                                    .frame(height: max(4, geo.size.height * min(night.value / 8, 1)))
                            }
                        }
                    }
                }
            }
        }
    }

    static func hours(_ value: Double) -> String {
        let minutes = Int((value * 60).rounded())
        return "\(minutes / 60)h \(minutes % 60)m"
    }
}

/// Heart Rate (small): the latest resting rate and its 7-day trend.
struct HeartRateView: View {
    @Environment(\.tile) private var tile
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 3 * tile.scale) {
            Text("Resting heart rate").tileStyle(.label, color: Palette.hot)
            HeroText(value: snapshot.restingHeartRate.last.map { "\(Int($0))" } ?? "–", unit: "bpm")
            if snapshot.restingHeartRate.count > 1 {
                AreaChart(series: [.init(values: snapshot.restingHeartRate, color: Palette.hot)])
            } else {
                Spacer(minLength: 0)
            }
            HealthAsOf(snapshot: snapshot, now: now)
        }
    }
}

/// Activity. Small: move, exercise and stand rings. Medium adds the numbers. The goals are fixed: the export has none.
struct ActivityView: View {
    @Environment(\.tile) private var tile
    static let goals = (move: 500.0, exercise: 30.0, stand: 12.0)
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        let move = snapshot.activeEnergy ?? 0
        let exercise = snapshot.exerciseMinutes ?? 0
        let stand = snapshot.standHours ?? 0
        HStack(spacing: 14 * tile.scale) {
            RingGauge(rings: [.init(fraction: min(move / Self.goals.move, 1), color: Palette.hot),
                              .init(fraction: min(exercise / Self.goals.exercise, 1), color: Palette.good),
                              .init(fraction: min(stand / Self.goals.stand, 1), color: Palette.water)], lineWidth: 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !tile.isCompact {
                VStack(alignment: .leading, spacing: 4 * tile.scale) {
                    Text("Move \(Int(move))/\(Int(Self.goals.move)) kcal").tileStyle(.body, color: Palette.hot)
                    Text("Exercise \(Int(exercise))/\(Int(Self.goals.exercise)) min").tileStyle(.body, color: Palette.good)
                    Text("Stand \(Int(stand))/\(Int(Self.goals.stand)) h").tileStyle(.body, color: Palette.water)
                    HealthAsOf(snapshot: snapshot, now: now)
                }
            }
        }
    }
}

/// Weight. Small: the latest reading and the change over the 30 days. Medium adds the trend line.
struct WeightView: View {
    @Environment(\.tile) private var tile
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        let readings = snapshot.weightKg
        let change = (readings.last ?? 0) - (readings.first ?? 0)
        HStack(spacing: 14 * tile.scale) {
            SlotStack(label: String(localized: "Weight"), badge: nil, badgeColor: nil) {
                HeroText(value: readings.last.map(Self.format) ?? "–", unit: nil)
            } bottom: {
                VStack(alignment: .leading, spacing: 1) {
                    if readings.count > 1 {
                        Text((change >= 0 ? "+" : "−") + Self.format(abs(change))).tileStyle(.detail)
                    }
                    HealthAsOf(snapshot: snapshot, now: now)
                }
            }
            if !tile.isCompact, readings.count > 1 {
                AreaChart(series: [.init(values: readings, color: Palette.progress)])
            }
        }
    }

    static func format(_ kilograms: Double) -> String {
        Measurement(value: kilograms, unit: UnitMass.kilograms)
            .formatted(.measurement(width: .abbreviated, usage: .personWeight,
                                    numberFormatStyle: .number.precision(.fractionLength(1))))
    }
}
```

- [ ] **Step 7: Widgets.** Create `SuperDockWidgets/DesktopHealth.swift`:

```swift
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

private func healthWidget<Content: View>(_ kind: String, _ name: LocalizedStringKey, _ description: LocalizedStringKey,
                                          _ families: [WidgetFamily],
                                          @ViewBuilder content: @escaping (HealthValue, Date) -> Content) -> some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: ThemedWidgetIntent.self,
                           provider: ThemedProvider(sample: HealthReads.sample, read: HealthReads.read)) { entry in
        ThemedWidgetView(entry: entry) { value, date in HealthBody(value: value) { content(value, date) } }
    }
    .configurationDisplayName(name)
    .description(description)
    .supportedFamilies(families)
    .contentMarginsDisabled()
}

struct StepsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        healthWidget(DesktopWidgetKind.steps, "Steps", "Today's steps against your goal, from your iPhone.",
                     [.systemSmall]) { value, date in
            StepsView(snapshot: value.snapshot, goal: value.stepGoal, now: date)
        }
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
    static func read(now: Date) -> [(date: Date, value: HealthValue)] {
        let export = JSONFile.load(HealthExport.self, from: SharedFiles.url(.healthExport))
        let manual = JSONFile.load(HealthManual.self, from: SharedFiles.url(.healthManual)) ?? HealthManual()
        let goal = (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()).stepGoal
        let value = HealthValue(snapshot: HealthSnapshot.make(export: export, manual: manual), stepGoal: goal)
        let midnight = Calendar.current.startOfDay(for: now).addingTimeInterval(86_400)
        return [(now, value), (min(now.addingTimeInterval(3600), midnight), value)]
    }
}
```

In `SuperDockWidgets.swift`, after `MarketsDesktopWidget()`, add `StepsDesktopWidget()`, `SleepDesktopWidget()`, `HeartRateDesktopWidget()`, `ActivityDesktopWidget()` and `WeightDesktopWidget()`.

- [ ] **Step 8: Build, run all tests, check, lint.** Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 155 tests.
Manual:
1. Place Sleep. Expected: "No health data". In Settings → Health, save 7.5 h. Expected: Sleep shows 7h 30m.
2. Save the JSON from the Step 1 test, with `exportedAt` set to now, as `~/Library/Mobile Documents/com~apple~CloudDocs/SuperDock/health.json`. Place Steps. Expected: within a minute, 5,234 of 10,000, "as of" the export's time. Change the goal in Settings. Expected: the ring follows.
3. Set `exportedAt` two days back and save again. Expected: after the next import, the "as of" date is amber on every health widget.

---

### Task 11: Photo Frame and Device Batteries (2 widgets)

**Files:**
- Create: `SuperDock/DesktopWidgets/DeviceFiles.swift`, `SuperDock/DesktopWidgets/DeviceViews.swift`, `SuperDock/DesktopWidgets/DeviceFeeds.swift`, `SuperDockWidgets/DesktopDevices.swift`
- Modify: `SuperDock/DesktopWidgets/SharedFiles.swift` (`DesktopWidgetPrefs.photoFolder`), `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`, `SuperDock/Settings/DesktopWidgetMoreSettings.swift`, `SuperDock/Settings/PersonalizationSettings.swift`, `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`, `SuperDockTests/DesktopWidgetNewTests.swift`

**Interfaces:**
- Consumes: Part 2's `DesktopWidgetTheme.importImage(_:into:maxPixels:)`, `runCommand`, `AppFed`, `AppFedView`; `SharedFiles.images`.
- Produces:
  - `PhotosFile { folder, files }` with `.pick(at:)`
  - `DevicesFile { devices }`, `Device { name, percent, symbol }`, `DeviceParsers.fromIORegistry(_:)`, `DeviceParsers.fromBluetooth(_:)`, `DeviceParsers.symbol(for:)`
  - `PhotosFeed.write(force:)`, `DevicesFeed.write()`; `PhotoFolderSection`; `DesktopWidgetPrefs.photoFolder`
  - `PhotoFrameView`, `DeviceBatteriesView`

- [ ] **Step 1: Write the failing tests** (append). The fixtures use generic device names, never real ones from this Mac.

```swift
struct DeviceTests {
    @Test func ioRegistryGivesProductAndPercent() throws {
        let plist: [[String: Any]] = [["Product": "Magic Keyboard", "BatteryPercent": 71], ["Product": "Magic Mouse"],
                                      ["Product": "Magic Trackpad", "BatteryPercent": 15]]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        #expect(DeviceParsers.fromIORegistry(data) == [Device(name: "Magic Keyboard", percent: 71, symbol: "keyboard"),
                                                       Device(name: "Magic Trackpad", percent: 15,
                                                              symbol: "rectangle.and.hand.point.up.left")])
        #expect(DeviceParsers.fromIORegistry(Data("junk".utf8)).isEmpty)
    }

    @Test func bluetoothUsesTheLowerBudThenTheCase() {
        let json = """
        {"SPBluetoothDataType":[{
          "device_connected":[
            {"Test AirPods Pro":{"device_batteryLevelLeft":"80%","device_batteryLevelRight":"65%","device_batteryLevelCase":"40%"}},
            {"Test AirPods":{"device_batteryLevelCase":"55%"}},
            {"Test Speaker":{"device_minorType":"Speaker"}},
            {"Test Headphones":{"device_batteryLevelMain":"90%"}}],
          "device_not_connected":[{"Old Mouse":{"device_batteryLevelMain":"10%"}}]}]}
        """
        #expect(DeviceParsers.fromBluetooth(Data(json.utf8)) == [
            Device(name: "Test AirPods Pro", percent: 65, symbol: "airpodspro"),
            Device(name: "Test AirPods", percent: 55, symbol: "airpods"),
            Device(name: "Test Headphones", percent: 90, symbol: "headphones")
        ])
    }

    @Test func photoFrameMovesOnEachHour() {
        let file = PhotosFile(folder: "/x", files: ["a.jpg", "b.jpg", "c.jpg"])
        let hour = Date(timeIntervalSince1970: 3600 * 10)   // hour 10: 10 % 3 == 1
        #expect(file.pick(at: hour) == "b.jpg")
        #expect(file.pick(at: hour + 3599) == "b.jpg")
        #expect(file.pick(at: hour + 3600) == "c.jpg")
        #expect(PhotosFile(folder: "/x", files: []).pick(at: hour) == nil)
    }
}
```

- [ ] **Step 2: See them fail.** Create `SuperDock/DesktopWidgets/DeviceFiles.swift` with `import Foundation`; add it to test and widget sources (after `HealthFiles.swift`). Run: `<test command> DeviceTests`. Expected: build failure, `cannot find 'DeviceParsers' in scope`.

- [ ] **Step 3: Implement.** `SuperDock/DesktopWidgets/DeviceFiles.swift`:

```swift
import Foundation

/// Photo Frame's pictures: downsized copies the app made from the folder picked in Settings.
struct PhotosFile: Codable, Equatable, Sendable {
    /// The folder they came from, so a new pick is noticed.
    var folder: String
    /// File names in the widgets' Images folder. The app deletes only these, never the originals.
    var files: [String]

    /// A different photo each hour.
    func pick(at date: Date) -> String? {
        files.isEmpty ? nil : files[Int(date.timeIntervalSince1970 / 3600) % files.count]
    }
}

struct Device: Codable, Equatable, Sendable {
    var name: String
    var percent: Int
    var symbol: String
}

struct DevicesFile: Codable, Equatable, Sendable {
    var devices: [Device] = []
}

/// Two sources: the I/O Registry has Apple's own keyboards, mice and trackpads; System Profiler has Bluetooth audio.
enum DeviceParsers {
    /// `ioreg -r -a -k BatteryPercent`: a plist array of dictionaries.
    static func fromIORegistry(_ data: Data) -> [Device] {
        let entries: [[String: Any]]
        do {
            entries = try PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]] ?? []
        } catch {
            return []   // ioreg prints nothing at all when no device reports a battery: not an error
        }
        return entries.compactMap { entry in
            guard let name = entry["Product"] as? String, let percent = entry["BatteryPercent"] as? Int else { return nil }
            return Device(name: name, percent: percent, symbol: symbol(for: name))
        }
    }

    /// `system_profiler SPBluetoothDataType -json`. AirPods report each bud and the case: the lower bud counts, or the
    /// case when the buds are in it.
    static func fromBluetooth(_ data: Data) -> [Device] {
        struct Report: Decodable {
            struct Section: Decodable {
                var connected: [[String: [String: String]]]?

                enum CodingKeys: String, CodingKey { case connected = "device_connected" }
            }

            var sections: [Section]

            enum CodingKeys: String, CodingKey { case sections = "SPBluetoothDataType" }
        }
        let report: Report
        do {
            report = try JSONDecoder().decode(Report.self, from: data)
        } catch {
            return []   // System Profiler printed nothing (Bluetooth off) or a shape we don't know: show no Bluetooth devices
        }
        let entries = report.sections.flatMap { $0.connected ?? [] }.flatMap { $0 }
        return entries.compactMap { name, properties in
            func level(_ key: String) -> Int? { properties["device_batteryLevel\(key)"].flatMap { Int($0.dropLast()) } }
            let buds = [level("Left"), level("Right")].compactMap(\.self)
            guard let percent = buds.min() ?? level("Main") ?? level("Case") else { return nil }
            return Device(name: name, percent: percent, symbol: symbol(for: name))
        }
    }

    static func symbol(for name: String) -> String {
        let lower = name.lowercased()
        return if lower.contains("airpods pro") { "airpodspro" }
        else if lower.contains("airpods max") { "airpodsmax" }
        else if lower.contains("airpods") { "airpods" }
        else if lower.contains("keyboard") { "keyboard" }
        else if lower.contains("trackpad") { "rectangle.and.hand.point.up.left" }
        else if lower.contains("mouse") { "magicmouse" }
        else if lower.contains("headphone") || lower.contains("beats") { "headphones" }
        else { "battery.75percent" }
    }
}
```

Run: `<test command> DeviceTests`. Expected: 3 tests passed.

- [ ] **Step 4: App side.** Add to `DesktopWidgetPrefs` after `stepGoal`: `var photoFolder = ""`, with `photoFolder = try values.decodeIfPresent(String.self, forKey: .photoFolder) ?? ""` in its decoder. Create `SuperDock/DesktopWidgets/DeviceFeeds.swift`:

```swift
import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Photo Frame: 20 random photos from the chosen folder, downsized into the widgets' folder; a new set every 6 hours.
@MainActor
enum PhotosFeed {
    static let extensions: Set<String> = ["jpg", "jpeg", "png", "heic", "tiff", "gif"]
    private static var lastWrite = Date.distantPast

    static func write(force: Bool = false, now: Date = .now) {
        let folder = (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs())
            .photoFolder
        let old = JSONFile.load(PhotosFile.self, from: SharedFiles.url(.photos))
        guard force || old?.folder != folder || now.timeIntervalSince(lastWrite) > 6 * 3600 else { return }
        lastWrite = now
        Task {
            let files = await Task.detached(priority: .utility) { copies(from: folder) }.value
            JSONFile.save(PhotosFile(folder: folder, files: files), to: SharedFiles.url(.photos))
            // Only our own downsized copies from the last set (hard rule 8).
            for name in old?.files ?? [] where !files.contains(name) {
                do {
                    try FileManager.default.removeItem(at: SharedFiles.images.appending(path: name))
                } catch {
                    log.error("Couldn't remove an old photo copy: \(error)")
                }
            }
            DesktopWidgetReloads.reload(DesktopWidgetKind.photos, minimumGap: 0)
        }
    }

    private nonisolated static func copies(from folder: String) -> [String] {
        guard !folder.isEmpty else { return [] }
        let photos: [URL]
        do {
            photos = try FileManager.default.contentsOfDirectory(at: URL(filePath: folder), includingPropertiesForKeys: nil,
                                                                 options: [.skipsHiddenFiles])
                .filter { extensions.contains($0.pathExtension.lowercased()) }
        } catch {
            log.error("Couldn't list the photo folder: \(error)")
            return []
        }
        return photos.shuffled().prefix(20).compactMap { photo in
            do {
                return try DesktopWidgetTheme.importImage(photo, into: SharedFiles.images, maxPixels: 800)
            } catch {
                log.error("Couldn't copy a photo: \(error)")
                return nil
            }
        }
    }
}

/// Device Batteries: the I/O Registry each minute; System Profiler (slow, about a second) at most every 10 minutes.
@MainActor
enum DevicesFeed {
    private static var bluetooth: [Device] = []
    private static var bluetoothRead = Date.distantPast
    private static var last: DevicesFile?

    static func write(now: Date = .now) {
        let readBluetooth = now.timeIntervalSince(bluetoothRead) > 10 * 60
        if readBluetooth { bluetoothRead = now }
        Task {
            let registry = await runCommand("/usr/sbin/ioreg", ["-r", "-a", "-k", "BatteryPercent"])
            if readBluetooth, let output = await runCommand("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json"]) {
                bluetooth = DeviceParsers.fromBluetooth(Data(output.utf8))
            }
            let devices = DeviceParsers.fromIORegistry(Data((registry ?? "").utf8))
            let file = DevicesFile(devices: devices + bluetooth.filter { device in !devices.contains { $0.name == device.name } })
            guard file != last else { return }
            last = file
            JSONFile.save(file, to: SharedFiles.url(.devices))
            DesktopWidgetReloads.reload(DesktopWidgetKind.devices, minimumGap: 600)
        }
    }
}
```

In `DesktopWidgetFeeds.swift`, add to `feeds`:

```swift
        DesktopWidgetKind.photos: Feed(poll: { PhotosFeed.write() }),
        DesktopWidgetKind.devices: Feed(poll: { DevicesFeed.write() })
```

and in `DesktopWidgetReloads.prefsChanged()` add `PhotosFeed.write()` (it notices a new folder itself).

- [ ] **Step 5: Settings.** Append to `SuperDock/Settings/DesktopWidgetMoreSettings.swift` (add `import AppKit`):

```swift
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
```

In `PersonalizationSettings.swift`, add `PhotoFolderSection()` after `HealthSection()`.

- [ ] **Step 6: Views.** Create `SuperDock/DesktopWidgets/DeviceViews.swift` (widget sources, after `DeviceFiles.swift`):

```swift
import AppKit
import SwiftUI

/// Photo Frame: the picture edge to edge. It ignores the tile padding, so it draws over the margins.
struct PhotoFrameView: View {
    var image: NSImage?

    var body: some View {
        if let image {
            Image(nsImage: image).resizable().scaledToFill()
                .padding(-DesktopTile<EmptyView>.margin)
                .clipped()
        } else {
            TileStateView(state: .empty(title: String(localized: "No photos"),
                                        detail: String(localized: "Choose a folder in SuperDock Settings → Appearance")))
        }
    }
}

/// Device Batteries. Small: two rings. Medium: four rows with meters. Under 20% turns red.
struct DeviceBatteriesView: View {
    @Environment(\.tile) private var tile
    var devices: [Device]

    var body: some View {
        if devices.isEmpty {
            TileStateView(state: .empty(title: String(localized: "No devices"),
                                        detail: String(localized: "Connect a keyboard, mouse or AirPods")))
        } else if tile.isCompact {
            VStack(alignment: .leading, spacing: 6 * tile.scale) {
                Text("Batteries").tileStyle(.label, color: Palette.good)
                HStack(spacing: 10 * tile.scale) {
                    ForEach(devices.prefix(2), id: \.name) { device in
                        VStack(spacing: 4 * tile.scale) {
                            ZStack {
                                RingGauge(rings: [.init(fraction: Double(device.percent) / 100, color: color(device))], lineWidth: 5)
                                Image(systemName: device.symbol).font(.system(size: 15 * tile.scale))
                                    .foregroundStyle(tile.surface.primary)
                            }
                            Text("\(device.percent)%").tileStyle(.detail)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: 6 * tile.scale) {
                Text("Batteries").tileStyle(.label, color: Palette.good)
                ForEach(devices.prefix(4), id: \.name) { device in
                    HStack(spacing: 8 * tile.scale) {
                        Image(systemName: device.symbol).frame(width: 20 * tile.scale).foregroundStyle(tile.surface.secondary)
                        Text(device.name).tileStyle(.body).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        Meter(fraction: Double(device.percent) / 100, color: color(device)).frame(width: 60 * tile.scale)
                        Text("\(device.percent)%").tileStyle(.detail).frame(width: 34 * tile.scale, alignment: .trailing)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func color(_ device: Device) -> Color { device.percent < 20 ? Palette.hot : Palette.good }
}
```

- [ ] **Step 7: Widgets.** Create `SuperDockWidgets/DesktopDevices.swift`:

```swift
import AppKit
import SwiftUI
import WidgetKit

struct PhotoFrameDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.photos, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: PhotosFile(folder: "", files: []),
                                                        read: DeviceReads.photos)) { entry in
            ThemedWidgetView(entry: entry) { file, date in
                PhotoFrameView(image: file.pick(at: date).flatMap { NSImage(contentsOf: SharedFiles.images.appending(path: $0)) })
            }
        }
        .configurationDisplayName("Photo Frame")
        .description("Photos from a folder you choose in SuperDock Settings, a new one each hour.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct DeviceBatteriesDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.devices, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: DeviceReads.sampleDevices, read: DeviceReads.devices)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                AppFedView(data: data) { file in DeviceBatteriesView(devices: file.devices) }
            }
        }
        .configurationDisplayName("Device Batteries")
        .description("Your keyboard, mouse, trackpad and AirPods. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

enum DeviceReads {
    static var sampleDevices: AppFed<DevicesFile> {
        .ready(DevicesFile(devices: [Device(name: "Magic Keyboard", percent: 71, symbol: "keyboard"),
                                     Device(name: "AirPods Pro", percent: 46, symbol: "airpodspro"),
                                     Device(name: "Magic Mouse", percent: 12, symbol: "magicmouse")]))
    }

    /// An entry each hour for six hours, each with its own photo; the app swaps the set every six hours.
    static func photos(now: Date) -> [(date: Date, value: PhotosFile)] {
        let file = JSONFile.load(PhotosFile.self, from: SharedFiles.url(.photos)) ?? PhotosFile(folder: "", files: [])
        let hour = Calendar.current.dateInterval(of: .hour, for: now)?.start ?? now
        return [(now, file)] + (1...6).map { (hour.addingTimeInterval(Double($0) * 3600), file) }
    }

    static func devices(now: Date) -> [(date: Date, value: AppFed<DevicesFile>)] {
        AppFed.read(.devices, as: DevicesFile.self, now: now).entries(from: now, after: 30)
    }
}
```

The gallery sample photo is empty (it shows "No photos"); Task 12 gives the gallery a real picture. In `SuperDockWidgets.swift`, after `WeightDesktopWidget()`: `PhotoFrameDesktopWidget()`, `DeviceBatteriesDesktopWidget()`.

- [ ] **Step 8: Build, run all tests, check, lint.** Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 158 tests.
Manual:
1. Settings → Photo Frame folder → pick a folder with photos. Place Photo Frame (small, medium, large). Expected: a photo, edge to edge. In Finder, the folder's photos are unchanged; `~/Library/Group Containers/…/Images` holds up to 20 new `.jpg` copies.
2. Pick another folder. Expected: the old copies are deleted, new ones appear, and the widget changes.
3. With AirPods or a Bluetooth keyboard connected, place Device Batteries. Expected: each with a percentage (AirPods within 10 minutes). Run `ioreg -r -a -k BatteryPercent` and compare.

---

### Task 12: Gallery sheet for the new widgets

**Files:**
- Create: `SuperDock/Settings/DesktopNewGallery.swift`
- Modify: `SuperDock/DesignSystem/GalleryRenderer.swift`

**Interfaces:**
- Consumes: every view from Tasks 1–11; Part 2's `DesktopWidgetPreview`, `GallerySheets`.
- Produces: `GallerySheets.desktopNew`. `-renderGallery` renders it as `sheet-desktop-new.png`. This is spec §8's visual review.

- [ ] **Step 1: Write the sheet.** Create `SuperDock/Settings/DesktopNewGallery.swift`:

```swift
import AppKit
import SwiftUI

extension GallerySheets {
    /// `-renderGallery`: Part 3's 26 widgets at their sizes, dark then light, and their states.
    @MainActor static var desktopNew: AnyView? { AnyView(DesktopNewSheet()) }
}

private struct DesktopNewSheet: View {
    private let now = Date(timeIntervalSince1970: 1_796_220_000)   // a fixed afternoon, so renders are repeatable

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            ForEach([true, false], id: \.self) { isDark in
                VStack(alignment: .leading, spacing: 18) {
                    row("Calendar") { calendar(isDark) }
                    row("Habits") { habits(isDark) }
                    row("Focus") { focus(isDark) }
                    row("Info") { info(isDark) }
                    row("Health") { health(isDark) }
                    row("Devices") { devices(isDark) }
                }
            }
            row("States") { states }
        }
        .padding(32)
        .background(LinearGradient(colors: [Color(rgb: 0x3B4A6B), Color(rgb: 0x9AA7BF)], startPoint: .top, endPoint: .bottom))
    }

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Text(verbatim: title).foregroundStyle(.white).frame(width: 120, alignment: .leading)
            content()
        }
    }

    private func widget<Content: View>(_ isDark: Bool, _ size: TileSize = .compact,
                                       @ViewBuilder content: () -> Content) -> some View {
        DesktopWidgetPreview(theme: .automatic, isDark: isDark, size: size, content: content)
    }

    // MARK: Samples

    private var events: CalendarFile {
        CalendarFile(events: [
            CalendarFile.Event(id: "1", title: "Design review", start: now + 9 * 60, end: now + 54 * 60, isAllDay: false,
                               location: "Studio 2", join: URL(string: "https://meet.google.com/abc-defg-hij"), color: "#5AA2FF"),
            CalendarFile.Event(id: "2", title: "Lunch with Sam", start: now + 3 * 3600, end: now + 4 * 3600, isAllDay: false,
                               color: "#34C77B"),
            CalendarFile.Event(id: "3", title: "Gym", start: now + 6 * 3600, end: now + 7 * 3600, isAllDay: false, color: "#FF5A4E"),
            CalendarFile.Event(id: "4", title: "Sprint planning", start: now + 20 * 3600, end: now + 21 * 3600, isAllDay: false,
                               color: "#5AA2FF")
        ])
    }

    private var reminders: [RemindersFile.Item] {
        [RemindersFile.Item(id: "1", listID: "home", title: "Book the plumber", due: now - 86_400),
         RemindersFile.Item(id: "2", listID: "home", title: "Renew passport", due: now + 5 * 86_400),
         RemindersFile.Item(id: "3", listID: "home", title: "Buy oat milk")]
    }

    private var keys: [String] { WeekDays.keys(endingOn: now) }

    private var snapshot: HealthSnapshot {
        HealthSnapshot.make(export: HealthExport(version: 1, exportedAt: now - 1800, stepsToday: 6_840, activeEnergyKcalToday: 320,
                                                 exerciseMinutesToday: 22, standHoursToday: 8,
                                                 sleepHoursLast7: [7, 6.5, 8, 7.2, 5.9, 7.8, 7.4],
                                                 restingHeartRateLast7: [58, 57, 59, 60, 58, 57, 56],
                                                 weightKgLast30: [72.8, 72.6, 72.7, 72.4, 72.3, 72.5, 72.1]),
                            manual: HealthManual())
    }

    /// A stand-in photo: the gallery mustn't depend on files on this Mac.
    private var photo: NSImage {
        NSImage(size: NSSize(width: 400, height: 400), flipped: false) { rect in
            NSGradient(colors: [NSColor(red: 0.95, green: 0.55, blue: 0.35, alpha: 1),
                                NSColor(red: 0.25, green: 0.35, blue: 0.65, alpha: 1)])?.draw(in: rect, angle: -60)
            return true
        }
    }

    // MARK: Rows

    @ViewBuilder private func calendar(_ isDark: Bool) -> some View {
        widget(isDark) { UpNextView(event: events.upNext(at: now), now: now, join: .run {}) }
        widget(isDark, .medium) { UpNextView(event: events.upNext(at: now), now: now, join: .run {}) }
        widget(isDark, .medium) { AgendaView(file: events, now: now) }
        widget(isDark, .large) { AgendaView(file: events, now: now) }
        widget(isDark, .medium) { RemindersListView(title: "Home", color: Palette.amber, items: reminders) }
        widget(isDark) {
            BirthdaysView(upcoming: BirthdaysFile(people: [BirthdaysFile.Person(name: "Maya Patel", month: 12, day: 3)])
                .upcoming(from: now, limit: 5), now: now)
        }
        widget(isDark) { CountdownDayView(title: "Holiday", date: now + 12 * 86_400, now: now) }
        widget(isDark, .medium) {
            TimeZonePlannerView(zones: ["Europe/London", "America/New_York", "Asia/Tokyo"].compactMap(TimeZone.init(identifier:)),
                                now: now)
        }
    }

    @ViewBuilder private func habits(_ isDark: Bool) -> some View {
        widget(isDark) { MoodView(log: MoodLog(days: [keys[6]: 4]), now: now) }
        widget(isDark, .medium) { MoodView(log: MoodLog(days: [keys[2]: 2, keys[4]: 3, keys[5]: 5, keys[6]: 4]), now: now) }
        widget(isDark, .medium) {
            HabitsView(rows: [HabitRow(name: "Read", week: [true, true, false, true, true, true, true], streak: 4),
                              HabitRow(name: "Exercise", week: [false, true, false, true, false, false, false], streak: 0),
                              HabitRow(name: "Meditate", week: [true, true, true, true, true, true, false], streak: 6)])
        }
        widget(isDark, .medium) {
            WaterWeekView(days: zip(keys, [6, 8, 5, 9, 7, 8, 3]).map { WaterDay(key: $0, label: String($0.suffix(2)), glasses: $1) },
                          goal: 8)
        }
        widget(isDark) { BreakView(state: BreakState(interval: 50, anchor: now - 1200, kind: .eyes), now: now) }
        widget(isDark) { BreakView(state: BreakState(), now: now) }
    }

    @ViewBuilder private func focus(_ isDark: Bool) -> some View {
        widget(isDark) { Top3View(items: [Top3State.Item(title: "Ship the beta", done: true), Top3State.Item(title: "Call the bank")]) }
        widget(isDark, .medium) {
            Top3View(items: [Top3State.Item(title: "Ship the beta", done: true), Top3State.Item(title: "Call the bank"),
                             Top3State.Item(title: "Write the release notes")])
        }
        widget(isDark) { FocusStatsView(week: focusWeek) }
        widget(isDark, .medium) { FocusStatsView(week: focusWeek) }
        widget(isDark, .medium) { AppTimeView(top: [("Xcode", 142), ("Safari", 64), ("Slack", 31), ("Figma", 18)], total: 255) }
        widget(isDark) { ShortcutsView(names: ["Morning Routine", "Log Water"]) }
        widget(isDark, .medium) { ShortcutsView(names: ["Morning Routine", "Log Water", "Focus", "Make GIF", "Resize", "Home"]) }
        widget(isDark) { ContactsView(people: people) }
        widget(isDark, .medium) { ContactsView(people: people) }
    }

    private var focusWeek: [FocusDay] {
        (0..<7).map { FocusDay(day: now - Double(6 - $0) * 86_400, sessions: [2, 4, 0, 3, 5, 1, 3][$0]) }
    }

    private var people: [ContactsFile.Person] {
        [ContactsFile.Person(id: "1", name: "Maya Patel", phone: "+15550100"),
         ContactsFile.Person(id: "2", name: "Sam Lee", phone: "+15550101"),
         ContactsFile.Person(id: "3", name: "Ana Ruiz", email: "ana@example.com"),
         ContactsFile.Person(id: "4", name: "Kim Ito", phone: "+15550102")]
    }

    @ViewBuilder private func info(_ isDark: Bool) -> some View {
        let feed = FeedFile(title: "Hacker News", items: [
            FeedItem(title: "Show HN: A tiny desktop widget kit", date: now - 1200),
            FeedItem(title: "The quiet return of RSS", date: now - 3 * 3600),
            FeedItem(title: "How compilers inline", date: now - 5 * 3600),
            FeedItem(title: "A field guide to time zones", date: now - 8 * 3600)
        ])
        widget(isDark, .medium) { HeadlinesView(feed: feed, now: now) }
        widget(isDark, .large) { HeadlinesView(feed: feed, asOf: now - 7200, now: now) }
        widget(isDark) { RatesView(base: "USD", rates: [("EUR", 0.917), ("INR", 92.5)]) }
        widget(isDark, .medium) { RatesView(base: "USD", rates: [("EUR", 0.917), ("GBP", 0.79), ("INR", 92.5), ("JPY", 151.2)]) }
        widget(isDark) {
            AirQualityView(air: AirQualityResponse.Current(usAQI: 72, pm25: 21.3, grassPollen: 12), place: "Lisbon, Portugal")
        }
        widget(isDark) { QuoteView(quote: Quotes.all[0]) }
        widget(isDark, .medium) { QuoteView(quote: Quotes.all[14]) }
        widget(isDark) { MarketsView(quotes: markets, needsKey: false) }
        widget(isDark, .medium) { MarketsView(quotes: Array(markets.prefix(2)), needsKey: true) }
        widget(isDark, .large) { PhotoFrameView(image: photo) }
    }

    private var markets: [MarketQuote] {
        [MarketQuote(symbol: "BTC", price: 59_698, change: -2.6), MarketQuote(symbol: "ETH", price: 2_410.5, change: 1.2),
         MarketQuote(symbol: "AAPL", price: 231.4, change: 0.9), MarketQuote(symbol: "MSFT", price: 418.2, change: -0.4)]
    }

    @ViewBuilder private func health(_ isDark: Bool) -> some View {
        widget(isDark) { StepsView(snapshot: snapshot, goal: 10_000, now: now) }
        widget(isDark) { SleepView(snapshot: snapshot, now: now) }
        widget(isDark, .medium) { SleepView(snapshot: snapshot, now: now) }
        widget(isDark) { HeartRateView(snapshot: snapshot, now: now) }
        widget(isDark) { ActivityView(snapshot: snapshot, now: now) }
        widget(isDark, .medium) { ActivityView(snapshot: snapshot, now: now) }
        widget(isDark) { WeightView(snapshot: snapshot, now: now) }
        widget(isDark, .medium) { WeightView(snapshot: snapshot, now: now) }
    }

    @ViewBuilder private func devices(_ isDark: Bool) -> some View {
        let devices = [Device(name: "Magic Keyboard", percent: 71, symbol: "keyboard"),
                       Device(name: "AirPods Pro", percent: 46, symbol: "airpodspro"),
                       Device(name: "Magic Mouse", percent: 12, symbol: "magicmouse")]
        widget(isDark) { DeviceBatteriesView(devices: devices) }
        widget(isDark, .medium) { DeviceBatteriesView(devices: devices) }
        widget(isDark) { PhotoFrameView(image: photo) }
        widget(isDark, .medium) { PhotoFrameView(image: photo) }
    }

    @ViewBuilder private var states: some View {
        widget(true) { GrantAccessView(permission: .calendars) }
        widget(false, .medium) { GrantAccessView(permission: .contacts) }
        widget(true) { FetchedView(data: Fetched<FeedFile>.offline) { _, _ in EmptyView() } }
        widget(false) { FetchedView(data: Fetched<FeedFile>.needsSetup) { _, _ in EmptyView() } }
        widget(true) { UpNextView(event: nil, now: now, join: nil) }
        widget(false) { ContactsView(people: []) }
        widget(true) { PhotoFrameView(image: nil) }
        widget(false) { HeartRateView(snapshot: HealthSnapshot.make(export: nil, manual: HealthManual()), now: now) }
    }
}
```

In `SuperDock/DesignSystem/GalleryRenderer.swift`, change `("desktop-ports", GallerySheets.desktopPorts)` to `("desktop-ports", GallerySheets.desktopPorts), ("desktop-new", GallerySheets.desktopNew)`.

- [ ] **Step 2: Render and review.**
Run: the build command, then:

```bash
G=/private/tmp/claude-501/-Users-apurvamukherjee-Desktop-code-SuperDoc/gallery-new; mkdir -p "$G"
build/dd/Build/Products/Debug/SuperDock.app/Contents/MacOS/SuperDock -renderGallery "$G"; echo "exit $?"
open "$G/sheet-desktop-new.png"
```

Expected: `exit 0`. Every widget is drawn in both themes, with no clipped or overlapping text, and matches the kit's look in `design/mockups`. Check these in particular:
- Habits with four rows, and the six-shortcut medium widget: there isn't much height, so shrink the row spacing if anything clips.
- The large Agenda and Headlines: they should fill the square without a big empty bottom.
- Photo Frame: the picture should reach every edge (the negative padding).

Note anything changed in the record (Task 13).

- [ ] **Step 3: Lint** both files. Expected: no output.

---

### Task 13: Part 3 verification

- [ ] **Step 1: Full test run.** Run the full test command. Expected: `TEST SUCCEEDED`, 158 tests. That's Part 2's 127 plus:

| Group | Tests |
|---|---|
| Permission | 2 |
| Calendar | 4 |
| TimeMath | 2 |
| PersonalLog | 4 |
| Focus | 3 |
| AppsAndPeople | 3 |
| InfoParsing | 4 |
| QuoteAndMarket | 3 |
| Health | 3 |
| Device | 3 |

If Task 1's own count differs from 129, carry the difference through.

- [ ] **Step 2: Whole-repo lint.** Run `swiftlint lint --quiet`. Expected: no output.

- [ ] **Step 3: Every widget, by hand** (spec §8's checklist). Use a release-style build; Step 5 explains how to keep `build/dist` safe. Place each of the 26 widgets, plus Water as medium, and check:
- It appears in Edit Widgets under SuperDock, in the families from the widget table.
- Every button works with SuperDock running.
- With SuperDock quit:
  - App-fed widgets show "Open SuperDock": Up Next, Agenda, Reminders, Birthdays, App Time, Shortcuts, Favorite Contacts and Device Batteries.
  - Self-contained widgets keep working: Countdown, Time-Zone Planner, Mood, Habits, Top 3 ticks, Focus Stats, Break Reminder's countdown, Quote, Photo Frame and the health widgets.
  - Fetching widgets still fetch.
- **Revoke each permission** in System Settings → Privacy (Calendars, Reminders, Contacts). Expected: within a minute, the widgets that need it show **Grant access**. Clicking it brings up SuperDock's explanation, then System Settings.
- **Unplug the network** (Wi-Fi off), then remove and re-add Headlines, Currency, Air Quality and Stocks. Expected: the cached values, each with an amber "as of". With an empty cache, expect the offline state.
- A custom theme from Settings → Appearance applies to each widget.

- [ ] **Step 4: Privacy check.** List the shared folder and read what's in it:

```bash
ls ~/Library/Application\ Support/SuperDock/Widgets/
jq 'keys' ~/Library/Application\ Support/SuperDock/Widgets/birthdays.json ~/Library/Application\ Support/SuperDock/Widgets/app-time.json
jq '.people[0] | keys' ~/Library/Application\ Support/SuperDock/Widgets/birthdays.json
```

Expected:
- Birthdays people carry only `name`, `month` and `day`.
- No file contains event notes. `calendar.json` keeps only title, times, location, join link and colour.
- `keys.json` is the only file holding a key.

- [ ] **Step 5: Release-style build.** `scripts/release.sh` deletes `build/dist` and rewrites `packaging/homebrew/superdock.rb`, so:

```bash
mv build/dist build/dist-keep
scripts/release.sh 1.2.0-part3
git diff --stat packaging/homebrew/superdock.rb    # expect only the version and sha256 lines
git checkout -- packaging/homebrew/superdock.rb
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u build/release/Build/Products/Release/SuperDock.app
codesign -d --entitlements - build/dist/SuperDock.app | grep -E "personal-information"
codesign -d --entitlements - build/dist/SuperDock.app/Contents/PlugIns/SuperDockWidgets.appex | grep -E "read-write|network.client"
plutil -p build/dist/SuperDock.app/Contents/Info.plist | grep -E "NSCalendarsFullAccess|NSRemindersFullAccess|NSContacts"
```

Expected:
- The app lists `com.apple.security.personal-information.calendars` and `.addressbook`. Under the hardened runtime, EventKit and Contacts fail silently without them.
- The extension lists both of its entitlements.
- All three usage strings are present.

After Steps 3 and 4, put the folders back: `mv build/dist build/dist-1.2.0-part3 && mv build/dist-keep build/dist`.

- [ ] **Step 6: Records.**
- In `docs/superpowers/plans/2026-12-01-desktop-widgets-00-index.md`, set Part 3's status to "Done".
- In `docs/superpowers/desktop-widgets-full-plan.md`, add "§1.6 Part 3 results". Include:
  - the test count and lint output;
  - gallery review notes;
  - the manual checks run and those still pending;
  - any deviations found while building;
  - the uncommitted files.
- Report all of that to the owner. Then write Part 4 (`…-04-docs-release.md`) from §9.3 of the full plan. It includes `docs/iphone-health-shortcut.md`, using `HealthExport`'s keys from Task 10.

---

## Spec coverage (self-review)

| Spec | Where |
|---|---|
| §3.1 files: `calendar`, `reminders`, `contacts`, `birthdays`, `mood`, `habits`, `top3`, `health`, `health-manual`, `devices`, `app-time`, `shortcuts`, `keys` | Task 1 (`SharedFiles.Name`), each written in Tasks 2–11 |
| §3.1 `focus-log.json` | `TrackerState.focusSessions` in `trackers.json` (Task 6; deviations table) |
| §3.1 `Photos/`, up to 20 at ≤ 800 px | Task 11: 20 copies at 800 px in `Images/`, listed in `photos.json` (deviations table) |
| §3.1 `keys.json` plain text, said in Settings | Task 9 (`KeysFile`, `FinnhubKeySection` footer) |
| §3.3 commands | `reminders.complete` (Task 2) and `shortcuts.run` (Task 7); `tel:`, `facetime:` and `sms:` through `SuperDockLink.open` (Task 7) |
| §3.6 permissions asked by the app, Grant access, the Settings list | Task 1 (`PermissionCenter`, `Gated`, `GrantAccessView`, `DesktopWidgetPermissionsSection`); Notifications and Location in the deviations table |
| §6.1 Calendar & time (6) | Tasks 2–4 |
| §6.1 Health & habits (8) | Tasks 5, 6 and 10 |
| §6.1 Focus (5) | Tasks 6 and 7 |
| §6.1 Info (6) | Tasks 8, 9 and 11 |
| §6.1 Devices (1) | Task 11 |
| §6.2 iPhone health export: format, iCloud download, version check, unknown and missing keys, manual entries winning, "as of" | Task 10; the Shortcut guide is Part 4 |
| §7 errors | Readers fall back to empty or sample values. Fetchers keep the last good value with "as of". Denied permission shows Grant access. App-fed widgets show "Open SuperDock". A missing Shortcut gets a Limo message (Task 7). An unreadable health export gets one Limo message (Task 10). |
| §8 unit tests | `health.json` and manual entries (10); streaks and weeks for Habits, Mood, Water and Focus (5, 6); Join links (2); time-zone maths (4); RSS and Atom (8); quotes, markets and devices (9, 11) |
| §8 visual review | Task 12 |
| §8 manual checklist | Task 13 Step 3, including revoking permissions and unplugging the network |
| Hard rule 4: network only while placed | Fetches run only in the timelines of placed widgets (Tasks 8, 9) |
| Hard rule 7: permissions on demand, explained first | Task 1 |
| Hard rule 8: never delete user files | `PhotosFeed` deletes only the copies listed in `photos.json` (Task 11) |
| Privacy: birthdays name and month/day only; App Time stays on the Mac | Tasks 2 and 7; checked in Task 13 Step 4 |

---

## Execution handoff

Run the tasks in order: each one builds on names from the ones before it. After each task, run the build, the full tests and lint, and report the actual output. Don't commit.

---

## Execution notes (2026-12-02)

Run inline. Every task passed its build, full tests and lint before the next began, ending at 158 tests and a clean whole-repo lint. Differences from the text above:

- **Task 1:**
  - `Permissions.swift` is `SuperDock/DesktopWidgets/WidgetPermissions.swift`. Two files named `Permissions.swift` in one target produce the same `.stringsdata`, and `SuperDock/App/Permissions.swift` exists.
  - `ThemedWidgetView` computes the tile size in a `let`, to keep the line under 140 characters.
- **Task 2:** `CalendarFeed.save`'s second parameter line was re-aligned (lint).
- **Task 4:**
  - The test suite is `DayCountAndZoneTests`, because `TimeMathTests` already exists.
  - `TimeZonesDesktopWidget.defaults` is `nonisolated`, since the provider closure isn't main-actor.
  - `workingSpans` checks `lower < upper` before building the `Range`: building an inverted range traps.
- **Task 6:** `SuperDockLink.init` looks up argument-less hosts in `plainHosts` (cyclomatic-complexity lint).
- **Task 7:** `ContactsFile.links(for:)` returns `ContactsFile.Links` instead of a 3-tuple (large-tuple lint).
- **Task 8:** CDATA is decoded with `String(bytes:encoding:)` (lint).
- **Task 10:** `healthWidget` is `@MainActor`; as a free function it was nonisolated, and its modifiers are main-actor.
- **Task 11:**
  - `PhotosFeed.extensions` is `nonisolated`.
  - The Bluetooth report is two file-level private types (nesting lint).
  - `DeviceParsers.symbol(for:)` is an ordered table (statement-position lint on the `if` expression).
- **Task 12:**
  - The gallery file is inside `#if DEBUG`; `GallerySheets` exists only in Debug, and the release build failed without the guard.
  - Review fixes:
    - Photo Frame clips before its negative padding.
    - Headlines medium shows 3 rows.
    - Weight is formatted `.asProvided` in kg or lb.
    - Health trends are zoomed to their range.
    - Break Reminder's off state is written out.
    - "Rest your eyes" is now "Eye rest", and "Resting heart rate" is now "Heart rate" with "bpm resting".
- **Task 13:** Steps 1, 2 and 5 are done. Steps 3 and 4 need someone at the screen; they're listed in the full plan, §1.6.
