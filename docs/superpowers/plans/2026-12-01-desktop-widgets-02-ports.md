# Desktop Widgets Part 2: Ports Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Put 35 of the bar's tiles on the desktop as WidgetKit widgets, drawn by the bar's own views.

**Architecture:**
- Each desktop widget is a few lines in `SuperDockWidgets/Desktop*.swift`: an `AppIntentConfiguration`, a `read` that builds timeline entries, and the bar's existing view.
- Bar files whose dependencies are all extension-safe are compiled into the extension as they are. Their `SuperWidget` wrappers sit unused there. Only three files need splitting.
- A new `TileAction` lets one view drive a bar closure, a widget `AppIntent` or a `superdock://` link. WidgetKit only runs intents and links.
- Self-contained widgets read the clock, IOKit or the shared folder, or fetch from the network.
- App-fed widgets read files the app writes into the shared folder. A one-minute heartbeat (`alive.json`) tells them whether SuperDock is running. If it isn't, they draw "Open SuperDock" instead of buttons that would do nothing.

**Tech Stack:** Swift 6, SwiftUI, WidgetKit, App Intents, Swift Testing, xcodegen, SwiftLint.

**Spec:** `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md` (§3, §5, §7, §9). Index: `2026-12-01-desktop-widgets-00-index.md`. Built on Part 1 (`…-01-foundation.md`): `SharedFiles`, `TrackerState`, `SharedStore`, `WidgetCommand`, `CommandInbox`, `SuperDockLink`, `FolderWatcher`.

## Where this plan differs from the spec, and why

| Spec | This plan | Why |
|---|---|---|
| Sizes S/M/L per §5 | Each widget gets the families that match a bar layout: small = the compact tile; medium = the bar's medium tile, or its wide tile for Month Calendar and 7-Day. **No large sizes.** Water M (7-day history) is left out. | There are no desktop mockups, and the bar has no 2×2 layouts. Large sizes are new design work, best done after reviewing this part's gallery. Water's history needs storage that Part 3 adds for Habits. |
| Staleness from each snapshot's `writtenAt` (2× its interval) | One app heartbeat, `alive.json`, rewritten every minute. App-fed files are only rewritten when their data changes. | One rule for every app-fed widget, and no rewriting of unchanged data every minute. |
| Live progress via `ProgressView(timerInterval:)` | Now Playing gets one entry a minute; Pomodoro, Timer and Stopwatch count with `Text(timerInterval:)` | Keeps the bar's `MediaTile`. Now Playing's bar moves once a minute. |
| Weather location in `weather-location.json` | `widget-settings.json` holds the city, units and the Git repository, edited in Settings → Appearance → "Desktop widget data" | One small settings file for both things a widget can't ask for itself |
| Wi-Fi needs Location for the network name | Wi-Fi shows on/off and toggles it, like the bar tile | The bar's Wi-Fi tile never showed the network name |
| Each tile split into a pure view and a reader | Pure view files, plus bar files that already compile in the extension, are added as they are | The trial build passed with all 22 files (2026-12-02). That's less churn than moving views around |

## Global Constraints

- macOS 14.0 deployment target; Swift 6 (`SWIFT_VERSION: "6.0"`); `Button(intent:)` and `Text(timerInterval:)` are macOS 14 APIs.
- `project.yml` is the source of truth; run `xcodegen generate` after every change to it.
- **Kinds:** new kinds are `dev.superdock.<bar id>` via `DesktopWidgetKind.bar(_:)`. App Launcher (no bar id) is `dev.superdock.files.apps`.
- **Names:** desktop widget structs are `<Name>DesktopWidget`. Files in `SuperDockWidgets/` must not share a file name with any compiled-in file, because Swift rejects duplicate file names in one target. Hence the `Desktop*.swift` names.
- **Timelines:** WidgetKit reloads a timeline once its last entry's date has passed (`.atEnd`). So the last date a `read` returns is when the widget next reads its data. Keep every widget at or under about 48 reloads a day, counting its own and the app's.
- **Hard rules:**
  - 4: network only from widgets that need it, and only while placed.
  - 7: permissions on demand. Notifications are asked for the first time a countdown is scheduled.
  - 8: never delete user files. The app deletes only its own `alive.json`.
- **Style:** comments say *why*; never swallow errors (log through `Logger` or throw); no empty `catch`; SwiftLint line length ≤ 140.
- **Never commit.** Leave changes in the working tree.
- Test command (one suite): `xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd -only-testing:SuperDockTests/<Suite> 2>&1 | grep -E "error:|✔|✘|TEST (SUCCEEDED|FAILED)"`
- Full test command: `xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd 2>&1 | grep -E "error:|✘|Test run with|TEST (SUCCEEDED|FAILED)"`
- Build command: `xcodebuild build -project SuperDock.xcodeproj -scheme SuperDock -configuration Debug -derivedDataPath build/dd 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)"`
- Lint: `swiftlint lint --quiet <files>`. Expected output: nothing.
- In this shell `log` is a zsh builtin. Use `/usr/bin/log`.

---

## The 35 widgets

| # | Widget | Kind (`dev.superdock.` +) | Families | Data | Task |
|---|---|---|---|---|---|
| 1 | Clock | `time.clock` | S M | clock | 2 |
| 2 | World Clock | `time.worldClock` | S M | clock; city in Edit Widget | 2 |
| 3 | Analog Clock | `time.analog` | S | clock, no second hand | 2 |
| 4 | Progress | `time.progress` | S M | clock; period in Edit Widget | 2 |
| 5 | Week Number | `time.weekNumber` | S | clock | 2 |
| 6 | Moon Phase | `time.moon` | S M | clock | 2 |
| 7 | Month Calendar | `time.monthCalendar` | M (wide layout) | clock | 2 |
| 8 | Pomodoro | `productivity.pomodoro` | S | `trackers.json`, tap intent | 4 |
| 9 | Timer | `productivity.timer` | S | `trackers.json`, tap intent | 4 |
| 10 | Stopwatch | `productivity.stopwatch` | S M | `trackers.json`, intents | 4 |
| 11 | Water | `productivity.water` | S | `trackers.json`, tap intent; goal in Edit Widget | 4 |
| 12 | Quick Note | `productivity.note` | M | `notes.json`; tap opens the editor | 4 |
| 13 | To-Do | `productivity.todo` | M | `todos.json`, tick intent; tap opens the editor | 4 |
| 14 | Dice / Coin | `fun.dice` | S | `toys.json`, roll intent | 5 |
| 15 | Magic 8 Ball | `fun.eightBall` | S M | `toys.json`, roll intent | 5 |
| 16 | UUID | `dev.uuid` | S M | pasteboard, copy intent | 5 |
| 17 | Password | `dev.password` | S M | pasteboard, copy intent | 5 |
| 18 | Weather | `weather.current` | S M | Open-Meteo from the extension | 6 |
| 19 | 7-Day | `weather.sevenDay` | M (wide layout) | Open-Meteo | 6 |
| 20 | Sunrise & Sunset | `weather.sun` | S M | Open-Meteo | 6 |
| 21 | Feels Like / Wind / UV / Rain | `weather.detail` | S | Open-Meteo; metric in Edit Widget | 6 |
| 22 | Battery | `system.battery` | S M | IOKit; app reloads on plug and unplug | 7 |
| 23 | Disk | `system.disk` | S M | volume capacity | 7 |
| 24 | Uptime | `system.uptime` | S M | `kern.boottime` | 7 |
| 25 | Thermal | `system.thermal` | S | `ProcessInfo`; app reloads on change | 7 |
| 26 | CPU | `system.cpu` | S M | app-fed `system-history.json` | 9 |
| 27 | Memory | `system.memory` | S M | app-fed `system-history.json` | 9 |
| 28 | Network | `system.network` | S M | app-fed `system-history.json` | 9 |
| 29 | Now Playing | `media.nowPlaying` | S M | app-fed `now-playing.json` + artwork; commands | 10 |
| 30 | Quick Actions | `controls.quickActions` | S M | commands; actions in Edit Widget | 11 |
| 31 | Wi-Fi | `controls.wifi` | S | app-fed `wifi.json`; command | 11 |
| 32 | Folder / Smart Stack | `files.stack` | S M | app-fed `stack.json` + thumbnails; source in Edit Widget | 12 |
| 33 | App Launcher | `files.apps` | M | app-fed `apps.json` + icons | 12 |
| 34 | Local Ports | `dev.ports` | M | app-fed `ports.json` | 13 |
| 35 | Git Status | `dev.gitStatus` | M | app-fed `git.json`; repository in Settings | 13 |

---

## File Structure

| File | New? | Responsibility | Compiled into |
|---|---|---|---|
| `SuperDock/DesignSystem/TileAction.swift` | new | `TileAction` (closure / intent / link) and `TileActionButton` | app, widgets |
| `SuperDock/DesktopWidgets/EntryDates.swift` | new (moved out of `SuperDockWidgets.swift`) | Timeline entry dates | widgets, tests |
| `SuperDock/DesktopWidgets/SharedFiles.swift` | modify | New file names; `update`; `ToyState`; `DesktopWidgetPrefs`; tracker and to-do helpers | app, widgets, tests |
| `SuperDock/DesktopWidgets/AppFedFiles.swift` | new | `AppAlive`, `SystemHistory`, `NowPlayingFile`, `WiFiFile`, `StackFile`, `AppsFile`, `PortsFile`, `OpenablePaths` | app, widgets, tests |
| `SuperDock/DesktopWidgets/AppFedView.swift` | new | `AppFed.read` and `AppFedView` ("Open SuperDock") | app, widgets |
| `SuperDock/DesktopWidgets/CountdownAlerts.swift` | new | Pomodoro/Timer "done" notifications, driven by the shared file | app, tests |
| `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift` | new | Heartbeat, app-fed feeds, widget commands, `superdock://open?path=` | app |
| `SuperDock/DesktopWidgets/SystemHistoryRecorder.swift` | new | CPU/memory/network samples for the desktop | app |
| `SuperDock/DesktopWidgets/NowPlayingFeed.swift` | new | `now-playing.json` + `artwork.jpg` | app |
| `SuperDock/DesktopWidgets/FilesFeed.swift` | new | `stack.json`, `apps.json`, thumbnails and icons; also `WiFiFeed` and `DevFeed` | app |
| `SuperDock/DesktopWidgets/TileEditor.swift` | new | Window hosting the bar's Quick Note / To-Do tile | app |
| `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift` | modify | One-minute tick, trailing reloads, battery/thermal hooks, `keepObserving` | app |
| `SuperDock/DesktopWidgets/DesktopWidgetTheme.swift` | modify | `DesktopWidgetKind.bar(_:)` and constants | app, widgets, tests |
| `SuperDock/DesktopWidgets/SuperDockLink.swift` | modify | `.note`, `.todo`, `.openPath` | app, widgets, tests |
| `SuperDock/DesktopWidgets/SharedStore.swift` | modify | `onChange` hook | app |
| `SuperDock/Widgets/Files/StackFace.swift` | new (moved) | `StackFace`, `StackFan`, `FileThumbnail` | app, widgets |
| `SuperDock/Widgets/Files/AppLauncherView.swift` | new | App Launcher grid | app, widgets |
| `SuperDock/Widgets/Dev/GitStatusView.swift` | new (moved) | `GitSnapshot`, `GitPhase` (+ `poll`), `GitStatusView` | app, widgets |
| `SuperDock/Widgets/Controls/QuickAction.swift` | new (moved) | `QuickAction` | app, widgets |
| bar view files (see Task 1 Step 7) | modify | `TileAction` adoption, small view options | app (and widgets where listed) |
| `SuperDockWidgets/SuperDockWidgets.swift` | modify | Bundle; `ThemedIntent`; generic `ThemedProvider`; `mediumSize` | widgets |
| `SuperDockWidgets/DesktopTime.swift`, `DesktopProductivity.swift`, `DesktopFunDev.swift`, `DesktopWeather.swift`, `DesktopSystem.swift`, `DesktopMedia.swift`, `DesktopFiles.swift`, `DesktopIntents.swift` | new | The widgets and their intents | widgets |
| `SuperDock/Settings/DesktopWidgetSettings.swift` | modify | "Desktop widget data" section; `desktop-ports` gallery sheet | app |
| `SuperDockTests/DesktopWidgetPortsTests.swift` | new | Tests for this part | tests |

---

### Task 1: Plumbing every port uses

**Files:**
- Create: `SuperDock/DesktopWidgets/EntryDates.swift`, `SuperDock/DesignSystem/TileAction.swift`, `SuperDockTests/DesktopWidgetPortsTests.swift`
- Modify: `SuperDockWidgets/SuperDockWidgets.swift`, `SuperDock/DesktopWidgets/DesktopWidgetTheme.swift`, `project.yml`
- Modify (`TileIconButton` callers): `SuperDock/DesignSystem/TileParts.swift`, `SuperDock/DesignSystem/ArchetypesContent.swift`, `SuperDock/DesignSystem/ArchetypesMeasure.swift`, `SuperDock/Widgets/Time/TimeTiles.swift`, `SuperDock/Widgets/Controls/ControlViews.swift`

**Interfaces:**
- Produces:
  - `EntryDates.minutes(from:count:)`, `.days(from:count:calendar:)` (unchanged), plus `.refresh(from:after:)`, `.untilMidnight(from:calendar:)` and `.countdown(from:until:)`, all `-> [Date]`
  - `enum TileAction { case run(() -> Void), intent(any AppIntent), link(URL) }`, `struct TileActionButton<Label: View>(action:label:)`
  - `TileIconButton.action: TileAction`
  - `protocol ThemedIntent: WidgetConfigurationIntent { var theme: ThemeEntity? { get } }`
  - `ThemedProvider<Intent: ThemedIntent, Value>(sample:read:)`, where `read: @Sendable (Intent, Date) async -> [(date: Date, value: Value)]`. When `Intent == ThemedWidgetIntent`, `read` may also be `(Date) async -> …`
  - `ThemedWidgetView(entry:mediumSize:content:)`
  - `DesktopWidgetKind.bar(_:)`, plus the constants in Step 6

- [ ] **Step 1: Write the failing tests.** Create `SuperDockTests/DesktopWidgetPortsTests.swift`:

```swift
import Foundation
import Testing

private func scratchFolder() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "superdock-ports-\(UUID().uuidString)", directoryHint: .isDirectory)
}

struct EntryDatesTests {
    @Test func countdownStepsEachMinuteThenEnds() {
        let now = Date(timeIntervalSince1970: 1_800_000_030)   // 30 s past a minute
        let end = now.addingTimeInterval(150)
        let dates = EntryDates.countdown(from: now, until: end)
        #expect(dates.first == now)
        #expect(dates.dropFirst().prefix(2).map { Int($0.timeIntervalSince1970) % 60 } == [0, 0])
        #expect(dates[dates.count - 2] == end)
        #expect(dates.last == end.addingTimeInterval(86_400))
        #expect(dates == dates.sorted())
    }

    @Test func idleOrFinishedCountdownWaitsADay() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(EntryDates.countdown(from: now, until: nil) == [now, now.addingTimeInterval(86_400)])
        #expect(EntryDates.countdown(from: now, until: now - 5) == [now, now.addingTimeInterval(86_400)])
    }

    @Test func untilMidnightEndsAtTheNextDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Kolkata"))
        let now = try Date("2026-12-01T23:10:00+05:30", strategy: .iso8601)
        let midnight = try Date("2026-12-02T00:00:00+05:30", strategy: .iso8601)
        #expect(EntryDates.untilMidnight(from: now, calendar: calendar) == [now, midnight])
    }
}
```

- [ ] **Step 2: See them fail.** Create `SuperDock/DesktopWidgets/EntryDates.swift` containing only `import Foundation`. In `project.yml`, add `- SuperDock/DesktopWidgets/EntryDates.swift` to the `SuperDockTests` sources, after `- SuperDock/App/Onboarding/OnboardingFlow.swift`.
Run: `xcodegen generate && <test command> EntryDatesTests`
Expected: build failure, `cannot find 'EntryDates' in scope`.

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/EntryDates.swift`, and delete `enum EntryDates { … }` from `SuperDockWidgets/SuperDockWidgets.swift`**

```swift
import Foundation

/// Timeline entry dates. WidgetKit reloads a timeline once its last entry's date has passed (`.atEnd`), so the last
/// date returned is also when the widget next reads its data.
enum EntryDates {
    /// `count` dates a minute apart, from the start of the current minute.
    static func minutes(from now: Date, count: Int) -> [Date] {
        let start = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        return (0..<count).map { start.addingTimeInterval(Double($0) * 60) }
    }

    /// Now, then the next `count` midnights.
    static func days(from now: Date, count: Int, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return [now] + (1...count).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    /// Now and `minutes` later: for data that doesn't move with the clock.
    static func refresh(from now: Date, after minutes: Double) -> [Date] {
        [now, now.addingTimeInterval(minutes * 60)]
    }

    /// Now and the next midnight, when daily counts start again.
    static func untilMidnight(from now: Date, calendar: Calendar = .current) -> [Date] {
        days(from: now, count: 1, calendar: calendar)
    }

    /// A running countdown: each minute until `end` (the ring moves; the system draws the seconds), `end` itself for
    /// the done state, then a day later. Idle or finished: now and a day later.
    static func countdown(from now: Date, until end: Date?) -> [Date] {
        guard let end, end > now else { return refresh(from: now, after: 24 * 60) }
        let steps = minutes(from: now, count: Int(end.timeIntervalSince(now) / 60) + 1).filter { $0 < end }
        return [now] + steps.dropFirst() + [end, end.addingTimeInterval(86_400)]
    }
}
```

Add `- SuperDock/DesktopWidgets/EntryDates.swift` to the `SuperDockWidgets` sources, after `- SuperDock/DesktopWidgets/SuperDockLink.swift`.
Run: `xcodegen generate && <test command> EntryDatesTests`. Expected: 3 tests passed.

- [ ] **Step 4: Write `SuperDock/DesignSystem/TileAction.swift`**

```swift
import AppIntents
import SwiftUI

/// What a tile's button does. The bar runs closures; a desktop widget can only run an App Intent (WidgetKit performs
/// it in the widget's process) or follow a link (which opens SuperDock, the only app a widget may open).
enum TileAction {
    case run(() -> Void)
    case intent(any AppIntent)
    case link(URL)
}

/// A button for any `TileAction`, with the caller's label. Styles applied outside reach every case.
struct TileActionButton<Label: View>: View {
    let action: TileAction
    @ViewBuilder let label: Label

    var body: some View {
        switch action {
        case let .run(perform): Button(action: perform) { label }
        case let .intent(intent): button(intent)
        case let .link(url): Link(destination: url) { label }
        }
    }

    /// `Button(intent:)` is generic over the intent type, so the existential is opened here.
    private func button(_ intent: some AppIntent) -> Button<Label> {
        Button(intent: intent) { label }
    }
}
```

Then switch `TileIconButton` (`SuperDock/DesignSystem/TileParts.swift`) to it:
- Change `var action: () -> Void = {}` to `var action: TileAction = .run {}`.
- Replace `Button(action: action) {` with `TileActionButton(action: action) {`.

Update every caller:
- `ArchetypesContent.swift`, `MediaTile`: in `playButton(_:diameter:)`, `nextButton` and `previousButton`, change `action: onPlayPause` → `action: .run(onPlayPause)`, `action: onNext` → `action: .run(onNext)`, `action: onPrevious` → `action: .run(onPrevious)`.
- `ArchetypesContent.swift`, `SliderTile`: both `action: onSymbolTap` → `action: .run(onSymbolTap)`.
- `ArchetypesMeasure.swift`: `action: action.run` → `action: .run(action.run)`.
- `ControlViews.swift`: `action: item.action` → `action: .run(item.action)`; `action: toggleMute` → `action: .run(toggleMute)`.
- `TimeTiles.swift`, `UnixTimeView.copyButton`: replace the trailing-closure call with

```swift
        TileIconButton(symbol: copied ? "checkmark" : "doc.on.doc", label: String(localized: "Copy"), style: .glyph,
                       diameter: 18, action: .run {
            onCopy(String(Int(date.timeIntervalSince1970)))
            copied = true
        })
```

- [ ] **Step 5: Theme-aware configurations and a medium layout choice.** In `SuperDockWidgets/SuperDockWidgets.swift`:

Above `struct ThemedWidgetIntent`, add the protocol, and make the intent adopt it:

```swift
/// Every SuperDock widget's configuration has a theme; some add their own parameters (minutes, city, metric…).
protocol ThemedIntent: WidgetConfigurationIntent {
    var theme: ThemeEntity? { get }
}

struct ThemedWidgetIntent: ThemedIntent {
```

Replace all of `struct ThemedProvider` with:

```swift
/// Every SuperDock widget: the chosen theme, plus what `read` says to show at each entry date.
struct ThemedProvider<Intent: ThemedIntent, Value>: AppIntentTimelineProvider {
    /// Shown in the widget gallery and as the placeholder.
    let sample: Value
    /// Reads the data once and returns the entries from `now` on; the timeline reloads when they run out.
    let read: @Sendable (Intent, Date) async -> [(date: Date, value: Value)]

    func placeholder(in context: Context) -> ThemedEntry<Value> {
        ThemedEntry(date: .now, value: sample, theme: .automatic, image: nil)
    }

    func snapshot(for configuration: Intent, in context: Context) async -> ThemedEntry<Value> {
        if context.isPreview { return entries(configuration, [(.now, sample)])[0] }
        let value = await read(configuration, .now).first?.value ?? sample
        return entries(configuration, [(.now, value)])[0]
    }

    func timeline(for configuration: Intent, in context: Context) async -> Timeline<ThemedEntry<Value>> {
        Timeline(entries: entries(configuration, await read(configuration, .now)), policy: .atEnd)
    }

    private func entries(_ configuration: Intent, _ values: [(date: Date, value: Value)]) -> [ThemedEntry<Value>] {
        let theme = DesktopWidgetTheme.named(configuration.theme?.id)
        let image = theme.imageURL().flatMap(NSImage.init(contentsOf:))
        return values.map { ThemedEntry(date: $0.date, value: $0.value, theme: theme, image: image) }
    }
}

extension ThemedProvider where Intent == ThemedWidgetIntent {
    /// Widgets whose only setting is the theme.
    init(sample: Value, read: @escaping @Sendable (Date) async -> [(date: Date, value: Value)]) {
        self.init(sample: sample, read: { _, now in await read(now) })
    }
}
```

In `struct ThemedWidgetView`, add this property between `entry` and `content` (that order keeps the trailing-closure call working):

```swift
    /// The bar layout a medium widget draws: `.wide` for tiles whose bar sizes start at W (Month Calendar, 7-Day).
    var mediumSize = TileSize.medium
```

and change the `DesktopTile` line to `DesktopTile(size: family == .systemSmall ? .compact : mediumSize, surface: surface) { content(entry.value, entry.date) }`.

- [ ] **Step 6: Kinds.** In `SuperDock/DesktopWidgets/DesktopWidgetTheme.swift`, replace `enum DesktopWidgetKind { … }` with:

```swift
enum DesktopWidgetKind {
    static let aiLimits = "dev.superdock.ai-limits"
    static let agents = "dev.superdock.agents"
    static let date = "dev.superdock.date"

    /// A ported bar widget's kind: its bar id under SuperDock's prefix (spec §3.5).
    static func bar(_ id: String) -> String { "dev.superdock.\(id)" }

    // Kinds the app reloads or feeds. Kinds only the extension names are spelled with `bar(_:)` there.
    static let pomodoro = bar("productivity.pomodoro")
    static let timer = bar("productivity.timer")
    static let stopwatch = bar("productivity.stopwatch")
    static let water = bar("productivity.water")
    static let note = bar("productivity.note")
    static let todo = bar("productivity.todo")
    static let uuid = bar("dev.uuid")
    static let password = bar("dev.password")
    static let battery = bar("system.battery")
    static let thermal = bar("system.thermal")
    static let cpu = bar("system.cpu")
    static let memory = bar("system.memory")
    static let network = bar("system.network")
    static let nowPlaying = bar("media.nowPlaying")
    static let quickActions = bar("controls.quickActions")
    static let wifi = bar("controls.wifi")
    static let stack = bar("files.stack")
    static let apps = "dev.superdock.files.apps"
    static let ports = bar("dev.ports")
    static let git = bar("dev.gitStatus")
}
```

- [ ] **Step 7: Compile the bar files into the extension.** In `project.yml`, after `- SuperDock/Widgets/Core/JSONFile.swift` in the `SuperDockWidgets` sources, add:

```yaml
      # Bar files that compile in the extension as they are; their SuperWidget wrappers are unused here. A file joins
      # only if everything it references already does (checked by building the SuperDockWidgets target).
      - SuperDock/Widgets/Core/SuperWidget.swift
      - SuperDock/Widgets/Time/ClockWidget.swift
      - SuperDock/Widgets/Time/TimeWidgets.swift
      - SuperDock/Widgets/Time/CalendarTiles.swift
      - SuperDock/Widgets/Time/MoonTile.swift
      - SuperDock/Widgets/Productivity/ProductivityTiles.swift
      - SuperDock/Widgets/Productivity/ProductivityText.swift
      - SuperDock/Widgets/Fun/FunWidgets.swift
      - SuperDock/Widgets/Dev/DevWidgets.swift
      - SuperDock/Widgets/Dev/DevParsing.swift
      - SuperDock/Services/WeatherService.swift
      - SuperDock/Widgets/Weather/WeatherWidget.swift
      - SuperDock/Widgets/Weather/WeatherExtraWidgets.swift
      - SuperDock/Widgets/Weather/SunWidget.swift
      - SuperDock/Widgets/Weather/WeatherDetailWidget.swift
      - SuperDock/Services/SystemStatsService.swift
      - SuperDock/Widgets/System/CPUWidget.swift
      - SuperDock/Widgets/System/SystemWidgets.swift
      - SuperDock/Widgets/System/BatteryWidget.swift
      - SuperDock/Widgets/System/ThermalWidget.swift
      - SuperDock/Widgets/Controls/ControlViews.swift
```

- [ ] **Step 8: Build, test, lint.**
Run: `xcodegen generate`, then the build command, then the full test command.
Expected: `** BUILD SUCCEEDED **`; `TEST SUCCEEDED`, with 114 tests (111 + 3).
Lint: `swiftlint lint --quiet SuperDock/DesktopWidgets/EntryDates.swift SuperDock/DesignSystem/TileAction.swift SuperDock/DesignSystem/TileParts.swift SuperDock/DesignSystem/ArchetypesContent.swift SuperDock/DesignSystem/ArchetypesMeasure.swift SuperDock/Widgets/Time/TimeTiles.swift SuperDock/Widgets/Controls/ControlViews.swift SuperDockWidgets/SuperDockWidgets.swift SuperDock/DesktopWidgets/DesktopWidgetTheme.swift SuperDockTests/DesktopWidgetPortsTests.swift`. Expected: no output.

---
### Task 2: Time (7 widgets)

**Files:**
- Create: `SuperDockWidgets/DesktopTime.swift`
- Modify: `SuperDock/Widgets/Time/TimeTiles.swift` (`AnalogClockView`), `SuperDockWidgets/SuperDockWidgets.swift` (bundle)

**Interfaces:**
- Consumes: Task 1's `ThemedProvider`, `ThemedIntent`, `EntryDates`, `DesktopWidgetKind.bar`.
- Uses these bar views as they are: `ClockWidgetView(date:)`, `WorldClockView(date:zone:city:)`, `PeriodProgressView(period:date:)`, `WeekNumberView(week:weeksInYear:)`, `MoonPhaseView(phase:)`, `MonthCalendarView(date:)`. Also `WorldClockWidget.city(_:)`, `TimeMath.isoWeek(of:)`, `MoonPhase(date:)`.
- Produces: `AnalogClockView(date:showsSeconds:)`; `ProgressWidget.Period: AppEnum`; seven `*DesktopWidget`s.

- [ ] **Step 1: An analog face without a second hand.** A desktop widget redraws once a minute, so a second hand would sit still. In `AnalogClockView`, add `var showsSeconds = true` after `var calendar = Calendar.current`, and wrap the second-hand line:

```swift
            if showsSeconds {
                line(seconds / 60, from: -0.16, to: 0.82, width: 1.1 * scale, color: Palette.coral)
            }
```

- [ ] **Step 2: Write `SuperDockWidgets/DesktopTime.swift`**

```swift
import AppIntents
import SwiftUI
import WidgetKit

// Time widgets: the bar's own views (TimeTiles.swift, CalendarTiles.swift, MoonTile.swift). Clocks get an entry a
// minute for the next hour; date-only widgets get one per midnight for a week.

struct ClockDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.clock"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.minutes)) { entry in
            ThemedWidgetView(entry: entry) { date, _ in ClockWidgetView(date: date) }
        }
        .configurationDisplayName("Clock")
        .description("The time, following your 12/24-hour setting.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WorldClockWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "World Clock"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "City", optionsProvider: TimeZoneOptions()) var timeZone: String?
}

struct TimeZoneOptions: DynamicOptionsProvider {
    func results() async throws -> [String] { TimeZone.knownTimeZoneIdentifiers }
}

struct WorldClockDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.worldClock"), intent: WorldClockWidgetIntent.self,
                               provider: ThemedProvider(sample: "Europe/London", read: TimeReads.worldClock)) { entry in
            ThemedWidgetView(entry: entry) { identifier, date in
                WorldClockView(date: date, zone: TimeZone(identifier: identifier) ?? .current,
                               city: WorldClockWidget.city(identifier))
            }
        }
        .configurationDisplayName("World Clock")
        .description("Another city's time on its own sky. Pick the city in Edit Widget.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct AnalogClockDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.analog"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.minutes)) { entry in
            ThemedWidgetView(entry: entry) { date, _ in AnalogClockView(date: date, showsSeconds: false) }
        }
        .configurationDisplayName("Analog Clock")
        .description("A clock face.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

extension ProgressWidget.Period: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Period"
    static let caseDisplayRepresentations: [ProgressWidget.Period: DisplayRepresentation] = [
        .day: "Day", .week: "Week", .month: "Month", .year: "Year"
    ]
}

struct ProgressWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Progress"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Period", default: .year) var period: ProgressWidget.Period
}

struct ProgressDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.progress"), intent: ProgressWidgetIntent.self,
                               provider: ThemedProvider(sample: ProgressWidget.Period.year, read: TimeReads.progress)) { entry in
            ThemedWidgetView(entry: entry) { period, date in PeriodProgressView(period: period, date: date) }
        }
        .configurationDisplayName("Progress")
        .description("How far through the day, week, month or year you are.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WeekNumberDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.weekNumber"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.days)) { entry in
            ThemedWidgetView(entry: entry) { date, _ in
                let iso = TimeMath.isoWeek(of: date)
                WeekNumberView(week: iso.week, weeksInYear: iso.weeksInYear)
            }
        }
        .configurationDisplayName("Week Number")
        .description("The ISO week of the year.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct MoonDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.moon"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.days)) { entry in
            ThemedWidgetView(entry: entry) { date, _ in MoonPhaseView(phase: MoonPhase(date: date)) }
        }
        .configurationDisplayName("Moon Phase")
        .description("Tonight's moon and the next full or new moon.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct MonthCalendarDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("time.monthCalendar"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: TimeReads.days)) { entry in
            ThemedWidgetView(entry: entry, mediumSize: .wide) { date, _ in MonthCalendarView(date: date) }
        }
        .configurationDisplayName("Month Calendar")
        .description("This week and next, with today marked.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

enum TimeReads {
    nonisolated static func minutes(now: Date) -> [(date: Date, value: Date)] {
        EntryDates.minutes(from: now, count: 60).map { ($0, $0) }
    }

    nonisolated static func days(now: Date) -> [(date: Date, value: Date)] {
        EntryDates.days(from: now, count: 7).map { ($0, $0) }
    }

    nonisolated static func worldClock(_ intent: WorldClockWidgetIntent, now: Date) -> [(date: Date, value: String)] {
        let zone = intent.timeZone ?? "Europe/London"
        return EntryDates.minutes(from: now, count: 60).map { ($0, zone) }
    }

    nonisolated static func progress(_ intent: ProgressWidgetIntent, now: Date) -> [(date: Date, value: ProgressWidget.Period)] {
        EntryDates.minutes(from: now, count: 60).map { ($0, intent.period) }
    }
}
```

- [ ] **Step 3: Register them.** In `SuperDockWidgets.swift`, add after `DateDesktopWidget()`:

```swift
        ClockDesktopWidget()
        WorldClockDesktopWidget()
        AnalogClockDesktopWidget()
        ProgressDesktopWidget()
        WeekNumberDesktopWidget()
        MoonDesktopWidget()
        MonthCalendarDesktopWidget()
```

- [ ] **Step 4: Build and lint.** Run the build command. Expected: `** BUILD SUCCEEDED **`. Lint `SuperDockWidgets/DesktopTime.swift SuperDock/Widgets/Time/TimeTiles.swift`. Expected: no output.

- [ ] **Step 5: Look at them.** Run `open build/dd/Build/Products/Debug/SuperDock.app` (registers the new extension), then right-click the desktop → Edit Widgets → search "SuperDock". Expected: the seven Time widgets are listed in their sizes; World Clock's Edit Widget offers a city list; Progress offers Day/Week/Month/Year. Quit SuperDock afterwards.

---

### Task 3: Shared state for the interactive widgets, and the bar views made widget-ready

**Files:**
- Create: `SuperDock/DesktopWidgets/CountdownAlerts.swift`
- Modify:
  - `SuperDock/DesktopWidgets/SharedFiles.swift`, `SuperDock/DesktopWidgets/SharedStore.swift`, `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`, `SuperDock/App/AppDelegate.swift`
  - `SuperDock/Widgets/Productivity/ProductivityWidgets.swift`, `SuperDock/Widgets/Productivity/ProductivityTiles.swift`, `SuperDock/DesignSystem/ArchetypesTime.swift`
  - `SuperDockTests/DesktopWidgetPortsTests.swift`, `project.yml`

**Interfaces:**
- Consumes: Part 1's `TrackerState`, `TodoState`, `SharedStore`, `JSONFile`; Task 1's `TileAction`.
- Produces:
  - `SharedFiles.Name.toys`
  - `SharedFiles.update(_:empty:in:_:) -> Value` (`@discardableResult`)
  - `TrackerState.toggleCountdown(_:minutes:at:)`, `TodoState.complete(_:)`
  - `enum Toy: String { dice, coin, eightBall, uuid, password }`
  - `ToyState { die, heads, answer, rolls, uuid, copied: Copied? }` and `roll(_:sides:answers:using:)`
  - `CountdownAlerts.titles`, `.plan(_:now:) -> Plan`, `.sync(_:now:)`
  - `SharedStore.onChange: ((SharedFiles.Name, _ byWidget: Bool) -> Void)?`
  - `DesktopWidgetReloads.sharedFileChanged(_:)`
  - `CountdownPhase(end:at:)` and `CountdownFace.liveEnd`
  - `StopwatchFace.onToggle/onLap/onReset: TileAction` and `.liveStart`
  - `TintedDiscButton.action: TileAction`
  - `TodoListTile.action: (TodoItem.ID) -> TileAction` and `.allowsAdding`
  - `NoteTile.isEditable`
- Fixes the problem noted in the outline: until now `Countdown.start` scheduled the "done" notification, so a timer started from a widget would never alert. Scheduling now follows the shared file, wherever the countdown was started.

- [ ] **Step 1: Write the failing tests** (append to `SuperDockTests/DesktopWidgetPortsTests.swift`)

```swift
struct SharedStateTests {
    @Test func countdownTapStartsThenClears() {
        var state = TrackerState()
        let now = Date(timeIntervalSince1970: 1_000)
        state.toggleCountdown("productivity.timer", minutes: 10, at: now)
        #expect(state.countdownEnds["productivity.timer"] == now + 600)
        state.toggleCountdown("productivity.timer", minutes: 10, at: now + 5)
        #expect(state.countdownEnds["productivity.timer"] == nil)
    }

    @Test func completingATodoRemovesOnlyThatOne() {
        let keep = TodoState.Todo(title: "Keep")
        let done = TodoState.Todo(title: "Done")
        var state = TodoState(items: [keep, done])
        state.complete(done.id)
        #expect(state.items == [keep])
    }

    @Test func rollsStayInRangeAndCount() {
        var generator = SystemRandomNumberGenerator()
        var toys = ToyState()
        for _ in 0..<50 { toys.roll(.dice, sides: 6, answers: 20, using: &generator) }
        #expect((1...6).contains(toys.die ?? 0))
        toys.roll(.eightBall, sides: 6, answers: 20, using: &generator)
        #expect((0..<20).contains(toys.answer ?? -1))
        toys.roll(.coin, sides: 6, answers: 20, using: &generator)
        #expect(toys.heads != nil)
        toys.roll(.uuid, sides: 6, answers: 20, using: &generator)
        #expect(toys.rolls == 52)
    }

    @Test func updateStartsFromEmptyAndSaves() {
        let folder = scratchFolder()
        SharedFiles.update(.trackers, empty: TrackerState(), in: folder) { $0.water.add(on: "2026-12-02") }
        let saved = SharedFiles.update(.trackers, empty: TrackerState(), in: folder) { $0.water.add(on: "2026-12-02") }
        #expect(saved.water == TrackerState.Water(day: "2026-12-02", count: 2))
        #expect(JSONFile.load(TrackerState.self, from: SharedFiles.url(.trackers, in: folder)) == saved)
    }
}

struct CountdownAlertsTests {
    @Test func schedulesRunningCountdownsAndCancelsTheRest() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let plan = CountdownAlerts.plan(["productivity.pomodoro": now + 90, "productivity.timer": now - 5], now: now)
        #expect(plan.schedule == ["productivity.pomodoro": 90])
        #expect(plan.cancel == ["productivity.timer"])
        #expect(CountdownAlerts.plan([:], now: now).cancel == ["productivity.pomodoro", "productivity.timer"])
    }
}
```

- [ ] **Step 2: See them fail.** Create `SuperDock/DesktopWidgets/CountdownAlerts.swift` containing only `import Foundation`. In `project.yml`, add `- SuperDock/DesktopWidgets/CountdownAlerts.swift` to the `SuperDockTests` sources, after `EntryDates.swift`.
Run: `xcodegen generate && <test command> SharedStateTests`
Expected: build failure (`value of type 'TrackerState' has no member 'toggleCountdown'`, `cannot find 'ToyState'`).

- [ ] **Step 3: Shared-state additions in `SuperDock/DesktopWidgets/SharedFiles.swift`.**
- Add `case toys = "toys.json"` to `SharedFiles.Name`.
- Add to `enum SharedFiles`, after `url(_:in:)`:

```swift
    /// Load (or start from `empty`), change, save: how the app and the widgets both change a shared file.
    /// ponytail: last writer wins on a simultaneous bar and widget tap; use NSFileCoordinator if that ever loses a tap.
    @discardableResult
    static func update<Value: Codable>(_ name: Name, empty: Value, in base: URL = SharedFiles.folder,
                                       _ change: (inout Value) -> Void) -> Value {
        let file = url(name, in: base)
        var value = JSONFile.load(Value.self, from: file) ?? empty
        change(&value)
        JSONFile.save(value, to: file)
        return value
    }
```

- Add to `struct TrackerState`, after `var countdownEnds`:

```swift
    /// The bar's tap rule: idle starts the countdown; running or finished clears it.
    mutating func toggleCountdown(_ id: String, minutes: Double, at now: Date) {
        countdownEnds[id] = countdownEnds[id] == nil ? now.addingTimeInterval(minutes * 60) : nil
    }
```

- Add to `struct TodoState`, after `var items`:

```swift
    mutating func complete(_ id: UUID) {
        items.removeAll { $0.id == id }
    }
```

- Add after `struct TodoState`:

```swift
/// The widgets that throw or generate something.
enum Toy: String, Codable, Sendable {
    case dice, coin, eightBall, uuid, password
}

/// The last throw and the last copy, so a widget redraw shows the same result. Passwords are never written down.
struct ToyState: Codable, Equatable, Sendable {
    struct Copied: Codable, Equatable, Sendable {
        var toy: Toy
        var at: Date
    }

    var die: Int?
    var heads: Bool?
    /// Index into `EightBallWidget.answers`.
    var answer: Int?
    var rolls = 0
    /// The UUID last copied, shown on the medium UUID widget.
    var uuid: String?
    var copied: Copied?

    mutating func roll(_ toy: Toy, sides: Int, answers: Int, using generator: inout some RandomNumberGenerator) {
        switch toy {
        case .dice: die = Int.random(in: 1...max(sides, 2), using: &generator)
        case .coin: heads = Bool.random(using: &generator)
        case .eightBall: answer = Int.random(in: 0..<max(answers, 1), using: &generator)
        case .uuid, .password: return   // copied, not thrown
        }
        rolls += 1
    }
}
```

- Add with the other tolerant decoders at the bottom:

```swift
extension ToyState {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        die = try values.decodeIfPresent(Int.self, forKey: .die)
        heads = try values.decodeIfPresent(Bool.self, forKey: .heads)
        answer = try values.decodeIfPresent(Int.self, forKey: .answer)
        rolls = try values.decodeIfPresent(Int.self, forKey: .rolls) ?? 0
        uuid = try values.decodeIfPresent(String.self, forKey: .uuid)
        copied = try values.decodeIfPresent(Copied.self, forKey: .copied)
    }
}
```

- [ ] **Step 4: Write `SuperDock/DesktopWidgets/CountdownAlerts.swift`**

```swift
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
```

- [ ] **Step 5: Run the tests.** Run: `<test command> SharedStateTests`, then `<test command> CountdownAlertsTests`. Expected: 4 tests passed, then 1.

- [ ] **Step 6: `SharedStore` reports changes.** In `SuperDock/DesktopWidgets/SharedStore.swift`:
- Add after `@ObservationIgnored private var watcher`:

```swift
    /// Told after every change: `byWidget` is true when a desktop widget wrote the file, false for the bar's own saves.
    @ObservationIgnored var onChange: ((SharedFiles.Name, _ byWidget: Bool) -> Void)?
```

- In `updateTrackers`, `updateNote` and `updateTodos`, add after the `JSONFile.save` line `onChange?(.trackers, false)`, `onChange?(.note, false)` and `onChange?(.todos, false)` respectively.
- Replace `reload()` with:

```swift
    /// Only assigns what changed: our own saves come back through the watcher too, and an equal value must not
    /// redraw the bar.
    private func reload() {
        if let new: TrackerState = Self.load(.trackers, in: folder), new != trackers {
            trackers = new
            onChange?(.trackers, true)
        }
        if let new: NoteState = Self.load(.note, in: folder), new != note {
            note = new
            onChange?(.note, true)
        }
        if let new: TodoState = Self.load(.todos, in: folder), new != todos {
            todos = new
            onChange?(.todos, true)
        }
    }
```

- [ ] **Step 7: Reload desktop widgets after bar edits.** In `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`, add after `private static var timer: Timer?` the line `private static var settling: [String: Task<Void, Never>] = [:]`, and add this function after `themesChanged()`:

```swift
    /// The bar changed a file desktop widgets show. Waits for the edit to settle (typing a note), then reloads; a
    /// widget's own taps reload it without this.
    static func sharedFileChanged(_ name: SharedFiles.Name) {
        let kinds: [String] = switch name {
        case .trackers: [DesktopWidgetKind.pomodoro, DesktopWidgetKind.timer, DesktopWidgetKind.stopwatch, DesktopWidgetKind.water]
        case .note: [DesktopWidgetKind.note]
        case .todos: [DesktopWidgetKind.todo]
        default: []
        }
        for kind in kinds {
            settling[kind]?.cancel()
            settling[kind] = Task {
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    return   // a newer edit reloads instead
                }
                WidgetCenter.shared.reloadTimelines(ofKind: kind)
            }
        }
    }
```

- [ ] **Step 8: Wire it at launch.** In `AppDelegate.applicationDidFinishLaunching`, directly after the `do { try SharedStore.shared.watch() } catch { … }` block, add:

```swift
        SharedStore.shared.onChange = { name, byWidget in
            if name == .trackers { CountdownAlerts.sync(SharedStore.shared.trackers.countdownEnds) }
            if !byWidget { DesktopWidgetReloads.sharedFileChanged(name) }
        }
        // A countdown started from a widget while SuperDock was closed gets its alert now.
        CountdownAlerts.sync(SharedStore.shared.trackers.countdownEnds)
```

- [ ] **Step 9: Bar productivity tiles.** In `SuperDock/Widgets/Productivity/ProductivityWidgets.swift`, replace everything from the top of the file to the end of `private struct CountdownTile` with the code below. That removes `Countdown`, its notification code and the now-unused `os` and `UserNotifications` imports.

```swift
import SwiftUI

/// Reads the shared end time and ticks once a second only until it is reached; idle and done tiles don't tick. The
/// "done" alert comes from `CountdownAlerts`, which follows the shared file, so a desktop widget's start alerts too.
private struct CountdownTile: View {
    let id: String
    let label: String
    let minutes: Double
    let tint: Color

    private var end: Date? { SharedStore.shared.trackers.countdownEnds[id] }

    var body: some View {
        Button {
            // A finished countdown stays on its check until tapped, so a tap there only clears it.
            SharedStore.shared.updateTrackers { $0.toggleCountdown(id, minutes: minutes, at: .now) }
        } label: {
            if let end, end > .now {
                TimelineView(.explicit(Self.ticks(until: end.timeIntervalSince1970))) { face(at: $0.date) }
            } else {
                face(at: .now)
            }
        }
        .buttonStyle(.plain)
    }

    private func face(at date: Date) -> CountdownFace {
        CountdownFace(label: label, total: minutes * 60, phase: CountdownPhase(end: end, at: date), tint: tint)
    }

    /// Whole-second marks counting down to `end`, landing exactly on it so the done state appears on time.
    private static func ticks(until end: Double) -> [Date] {
        let start = end - (end - Date().timeIntervalSince1970).rounded(.up)
        return stride(from: start, through: end, by: 1).map { Date(timeIntervalSince1970: $0) }
    }
}
```

Then:
- In `PomodoroWidget.view`, use `CountdownTile(id: id, label: String(localized: "Focus"), minutes: settings.minutes, tint: Palette.coral)`.
- In `TimerWidget.view`, use `CountdownTile(id: id, label: String(localized: "Timer"), minutes: settings.minutes, tint: Palette.progress)`.
- In `StopwatchTile.face(at:)`, change `onToggle: {`, `onLap: {` and `onReset: {` to `onToggle: .run {`, `onLap: .run {` and `onReset: .run {`.
- In `TodoWidgetTile.body`, change `onToggle: toggle,` to `action: { id in .run { toggle(id) } },`.

- [ ] **Step 10: Widget-ready bar views.** In `SuperDock/Widgets/Productivity/ProductivityTiles.swift`:

Add after `enum CountdownPhase { … }`:

```swift
extension CountdownPhase {
    /// Where a countdown that ends at `end` (nil: not started) is at `date`.
    init(end: Date?, at date: Date) {
        guard let end else {
            self = .idle
            return
        }
        let remaining = end.timeIntervalSince(date)
        self = remaining > 0 ? .running(remaining: remaining) : .done
    }
}
```

In `CountdownFace`, add after `var tint: Color`:

```swift
    /// Desktop widgets redraw once a minute, so they pass the end and the system counts the seconds down.
    var liveEnd: Date?
```

and replace the `.running` case's `Text(Self.clock(remaining)).tileStyle(.value)` with:

```swift
                if let liveEnd {
                    Text(timerInterval: min(Date.now, liveEnd)...liveEnd, countsDown: true)
                        .tileStyle(.value)
                        .multilineTextAlignment(.center)
                } else {
                    Text(Self.clock(remaining)).tileStyle(.value)
                }
```

Replace `struct TintedDiscButton` with:

```swift
/// A round button with a tinted disc: coral stop, green start, grey lap/reset.
struct TintedDiscButton<Label: View>: View {
    @Environment(\.tile) private var tile
    var tint: Color?
    var diameter: CGFloat
    var accessibilityLabel: String
    var action: TileAction
    @ViewBuilder var label: Label

    var body: some View {
        let side = diameter * tile.scale
        TileActionButton(action: action) {
            label
                .foregroundStyle(tint ?? tile.surface.primary)
                .frame(width: side, height: side)
                .background(Circle().fill(tint.map { $0.opacity(0.26) } ?? tile.surface.controlFill))
                .contentShape(Circle())
        }
        .buttonStyle(TilePressStyle())
        .accessibilityLabel(accessibilityLabel)
    }
}
```

In `StopwatchFace`, replace the three closure properties with:

```swift
    var onToggle: TileAction = .run {}
    var onLap: TileAction = .run {}
    var onReset: TileAction = .run {}
    /// Desktop widgets redraw once a minute, so they pass when this run began (banked time included) and the system
    /// counts up. Tenths drop off there.
    var liveStart: Date?
```

and replace `time(_:)` with:

```swift
    private func time(_ style: TileTextStyle) -> some View {
        let parts = StopwatchText.format(elapsed)
        return HStack(alignment: .firstTextBaseline, spacing: 0) {
            if isRunning, let liveStart {
                Text(timerInterval: liveStart...Date.distantFuture, countsDown: false).tileStyle(style)
            } else {
                Text(parts.main).tileStyle(style)
                Text(parts.fraction).tileStyle(style, color: tile.surface.tertiary)
            }
        }
    }
```

In `TodoListTile`:
- Replace `var onToggle: (TodoItem.ID) -> Void = { _ in }` with `var action: (TodoItem.ID) -> TileAction = { _ in .run {} }`.
- Add after `var onAdd`:

```swift
    /// Desktop widgets can't take typing; adding happens in SuperDock there.
    var allowsAdding = true
```

- Change `showsAddField` to `allowsAdding && (tile.size != .medium || tile.isPortrait || items.count <= 2)`.
- In `row(_:)`, replace `Button { onToggle(item.id) } label: {` with `TileActionButton(action: action(item.id)) {`.

In `SuperDock/DesignSystem/ArchetypesTime.swift` `NoteTile`, add after `var edited: String?`:

```swift
    /// Desktop widgets show the note; typing happens in SuperDock's editor window.
    var isEditable = true
```

and replace `TileTextField(text: $text, placeholder: "Note…")` with:

```swift
            if isEditable {
                TileTextField(text: $text, placeholder: "Note…")
            } else {
                Text(text.isEmpty ? String(localized: "Note…") : text)
                    .tileStyle(.body, color: text.isEmpty ? tile.surface.tertiary : nil)
            }
```

- [ ] **Step 11: Build, run all tests, check manually.**
Run: `xcodegen generate`, then the full test command. Expected: `TEST SUCCEEDED`, 119 tests.
Manual check:
1. Launch the Debug app with a Timer tile on the bar. In its settings, set Length to 1 min.
2. Tap it. Expected: the countdown runs, and after a minute a "Timer finished" notification arrives, as before.
3. Tap a running Pomodoro. Expected: it clears.

Lint every file changed in this task. Expected: no output.

---

### Task 4: Productivity (6 widgets) and the editor window

**Files:**
- Create: `SuperDockWidgets/DesktopProductivity.swift`, `SuperDock/DesktopWidgets/TileEditor.swift`
- Modify: `SuperDock/DesktopWidgets/SuperDockLink.swift`, `SuperDock/App/AppDelegate.swift`, `SuperDockWidgets/SuperDockWidgets.swift`, `SuperDockTests/DesktopWidgetPortsTests.swift`

**Interfaces:**
- Consumes: Task 3's state, actions and view options; Task 1's provider.
- Produces:
  - `SuperDockLink.note` (`superdock://note`) and `.todo` (`superdock://todo`)
  - `TileEditor.show(_ widgetID: String)`
  - Intents: `AddWaterIntent`, `ToggleCountdownIntent(id:minutes:)`, `StopwatchIntent(_: StopwatchStep)`, `CompleteTodoIntent(id:)`
  - Six `*DesktopWidget`s

- [ ] **Step 1: Write the failing test** (append)

```swift
struct EditorLinkTests {
    @Test func editorLinksRoundTrip() throws {
        for link in [SuperDockLink.note, .todo] {
            let url = try #require(link.url)
            #expect(url.absoluteString == "superdock://\(link == .note ? "note" : "todo")")
            #expect(SuperDockLink(url) == link)
        }
    }
}
```

Run: `<test command> EditorLinkTests`. Expected: build failure, `type 'SuperDockLink' has no member 'note'`.

- [ ] **Step 2: The links.** In `SuperDock/DesktopWidgets/SuperDockLink.swift`:
- Add after `case open(URL)`:

```swift
    /// Quick Note and To-Do: a widget can't take typing, so a click opens the bar's tile in an editor window.
    case note
    case todo
```

- In `init?(_:)`, add after the `case "":` arm: `case "note": self = .note` and `case "todo": self = .todo` (one line each).
- In `url`, add after the `.app` arm: `case .note: components.host = "note"` and `case .todo: components.host = "todo"`.

Run: `<test command> EditorLinkTests`. Expected: 1 test passed.

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/TileEditor.swift`**

```swift
import AppKit
import SwiftUI

/// Desktop widgets can't take typing (WidgetKit has no text input), so clicking Quick Note or To-Do opens the bar's own
/// tile, large, in a small window. It edits the same shared files, so the widget follows (`SharedStore.onChange`).
@MainActor
enum TileEditor {
    private static var windows: [String: NSWindow] = [:]

    static func show(_ widgetID: String) {
        if let window = windows[widgetID] { return present(window) }
        guard let widget = WidgetRegistry.widget(widgetID) else { return }
        let context = TileContext(unit: 120, size: .large, surface: SurfaceTokens(.solidDark))
        let content = widget.tileView(size: .large, settings: nil)
            .padding(context.padding)
            .frame(width: context.frame.width, height: context.frame.height)
            .background(context.surface.barFill)
            .tileContext(context)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: context.frame), styleMask: [.titled, .closable],
                              backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: content)
        window.title = widget.name
        window.isReleasedWhenClosed = false
        window.center()
        windows[widgetID] = window
        present(window)
    }

    private static func present(_ window: NSWindow) {
        NSApp.activate()   // SuperDock is never frontmost on its own, so the window would open behind other apps
        window.makeKeyAndOrderFront(nil)
    }
}
```

In `AppDelegate.application(_:open:)`, add these arms to the `switch` after `case let .open(target):`:

```swift
            case .note:
                TileEditor.show("productivity.note")
            case .todo:
                TileEditor.show("productivity.todo")
```

- [ ] **Step 4: Write `SuperDockWidgets/DesktopProductivity.swift`**

```swift
import AppIntents
import SwiftUI
import WidgetKit

// Productivity widgets: the bar's faces (ProductivityTiles.swift) over the shared tracker files. Taps run intents in the
// widget's process, which write the same files the bar's tiles do; SuperDock sends the "done" alert (CountdownAlerts).

// MARK: - Intents (hidden from Shortcuts: they only make sense as widget buttons)

struct AddWaterIntent: AppIntent {
    static let title: LocalizedStringResource = "Add a Glass of Water"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let today = TrackerState.dayKey(for: .now)
        SharedFiles.update(.trackers, empty: TrackerState()) { $0.water.add(on: today) }
        return .result()
    }
}

struct ToggleCountdownIntent: AppIntent {
    static let title: LocalizedStringResource = "Start or Clear a Countdown"
    static let isDiscoverable = false

    @Parameter(title: "Widget") var id: String
    @Parameter(title: "Minutes") var minutes: Double

    init() {}

    init(id: String, minutes: Double) {
        self.id = id
        self.minutes = minutes
    }

    func perform() async throws -> some IntentResult {
        SharedFiles.update(.trackers, empty: TrackerState()) { $0.toggleCountdown(id, minutes: minutes, at: .now) }
        return .result()
    }
}

enum StopwatchStep: String {
    case toggle, lap, reset
}

struct StopwatchIntent: AppIntent {
    static let title: LocalizedStringResource = "Stopwatch"
    static let isDiscoverable = false

    @Parameter(title: "Step") var step: String

    init() {}

    init(_ step: StopwatchStep) {
        self.step = step.rawValue
    }

    func perform() async throws -> some IntentResult {
        let step = StopwatchStep(rawValue: step)
        SharedFiles.update(.trackers, empty: TrackerState()) { state in
            switch step {
            case .toggle: state.stopwatch.toggle(at: .now)
            case .lap: state.stopwatch.takeLap(at: .now)
            case .reset: state.stopwatch = TrackerState.Stopwatch()
            case nil: break
            }
        }
        return .result()
    }
}

struct CompleteTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "Complete a To-Do"
    static let isDiscoverable = false

    @Parameter(title: "To-do") var id: String

    init() {}

    init(id: UUID) {
        self.id = id.uuidString
    }

    func perform() async throws -> some IntentResult {
        guard let todo = UUID(uuidString: id) else { return .result() }
        SharedFiles.update(.todos, empty: TodoState()) { $0.complete(todo) }
        return .result()
    }
}

// MARK: - Configuration

struct PomodoroWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Pomodoro"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Focus minutes", default: 25, inclusiveRange: (5, 90)) var minutes: Int
}

struct TimerWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Timer"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Minutes", default: 10, inclusiveRange: (1, 180)) var minutes: Int
}

struct WaterWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Water"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Daily goal", default: 8, inclusiveRange: (1, 20)) var goal: Int
}

// MARK: - Widgets

struct CountdownValue {
    var end: Date?
    var minutes: Int
}

struct WaterValue {
    var glasses: Int
    var goal: Int
}

/// Pomodoro and Timer: the bar's ring. A tap starts it, or clears it once running or done.
private struct CountdownButton: View {
    let id: String
    let label: String
    let tint: Color
    let value: CountdownValue
    let date: Date

    var body: some View {
        Button(intent: ToggleCountdownIntent(id: id, minutes: Double(value.minutes))) {
            CountdownFace(label: label, total: Double(value.minutes) * 60, phase: CountdownPhase(end: value.end, at: date),
                          tint: tint, liveEnd: value.end)
        }
        .buttonStyle(.plain)
    }
}

struct PomodoroDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.pomodoro, intent: PomodoroWidgetIntent.self,
                               provider: ThemedProvider(sample: CountdownValue(end: nil, minutes: 25)) { intent, now in
                                   ProductivityReads.countdown("productivity.pomodoro", minutes: intent.minutes, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry) { value, date in
                CountdownButton(id: "productivity.pomodoro", label: String(localized: "Focus"), tint: Palette.coral,
                                value: value, date: date)
            }
        }
        .configurationDisplayName("Pomodoro")
        .description("A focus timer. Tap to start; SuperDock tells you when it's done.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct TimerDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.timer, intent: TimerWidgetIntent.self,
                               provider: ThemedProvider(sample: CountdownValue(end: nil, minutes: 10)) { intent, now in
                                   ProductivityReads.countdown("productivity.timer", minutes: intent.minutes, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry) { value, date in
                CountdownButton(id: "productivity.timer", label: String(localized: "Timer"), tint: Palette.progress,
                                value: value, date: date)
            }
        }
        .configurationDisplayName("Timer")
        .description("A countdown. Set the minutes in Edit Widget.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct StopwatchDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.stopwatch, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: TrackerState.Stopwatch(), read: ProductivityReads.stopwatch)) { entry in
            ThemedWidgetView(entry: entry) { watch, date in
                let lap = StopwatchText.format(watch.lastLap)
                StopwatchFace(elapsed: watch.elapsed(at: date), isRunning: watch.start != nil,
                              lastLap: watch.laps > 0 ? String(localized: "Lap \(watch.laps) · \(lap.main)\(lap.fraction)") : nil,
                              onToggle: .intent(StopwatchIntent(.toggle)), onLap: .intent(StopwatchIntent(.lap)),
                              onReset: .intent(StopwatchIntent(.reset)),
                              liveStart: watch.start.map { $0.addingTimeInterval(-watch.banked) })
            }
        }
        .configurationDisplayName("Stopwatch")
        .description("Start, lap and reset. The same stopwatch as the bar's.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WaterDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.water, intent: WaterWidgetIntent.self,
                               provider: ThemedProvider(sample: WaterValue(glasses: 3, goal: 8)) { intent, now in
                                   ProductivityReads.water(goal: intent.goal, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry) { value, _ in
                Button(intent: AddWaterIntent()) { WaterFace(glasses: value.glasses, goal: value.goal) }
                    .buttonStyle(.plain)
            }
        }
        .configurationDisplayName("Water")
        .description("Tap for each glass. Starts again at midnight.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct NoteDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.note, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: NoteState(text: "Buy oat milk"), read: ProductivityReads.note)) { entry in
            ThemedWidgetView(entry: entry) { note, _ in
                NoteTile(text: .constant(note.text), isEditable: false)
                    .widgetURL(SuperDockLink.note.url)
            }
        }
        .configurationDisplayName("Quick Note")
        .description("Your note from the bar. Click it to edit in SuperDock.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct TodoDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.todo, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: TodoState.sample, read: ProductivityReads.todos)) { entry in
            ThemedWidgetView(entry: entry) { todos, _ in
                TodoListTile(items: todos.items.map { TodoItem(id: $0.id, title: $0.title) },
                             action: { .intent(CompleteTodoIntent(id: $0)) }, allowsAdding: false)
                    .widgetURL(SuperDockLink.todo.url)
            }
        }
        .configurationDisplayName("To-Do")
        .description("Tick things off. Click anywhere else on it to add more in SuperDock.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

extension TodoState {
    static let sample = TodoState(items: [Todo(title: "Ship 1.2"), Todo(title: "Water the plants")])
}

enum ProductivityReads {
    private static var trackers: TrackerState {
        JSONFile.load(TrackerState.self, from: SharedFiles.url(.trackers)) ?? TrackerState()
    }

    static func countdown(_ id: String, minutes: Int, now: Date) -> [(date: Date, value: CountdownValue)] {
        let end = trackers.countdownEnds[id]
        return EntryDates.countdown(from: now, until: end).map { ($0, CountdownValue(end: end, minutes: minutes)) }
    }

    static func stopwatch(now: Date) -> [(date: Date, value: TrackerState.Stopwatch)] {
        let watch = trackers.stopwatch
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, watch) }
    }

    /// The last entry is midnight, when the count starts again.
    static func water(goal: Int, now: Date) -> [(date: Date, value: WaterValue)] {
        let water = trackers.water
        return EntryDates.untilMidnight(from: now).map { date in
            (date, WaterValue(glasses: water.glasses(on: TrackerState.dayKey(for: date)), goal: goal))
        }
    }

    static func note(now: Date) -> [(date: Date, value: NoteState)] {
        let note = JSONFile.load(NoteState.self, from: SharedFiles.url(.note)) ?? NoteState()
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, note) }
    }

    static func todos(now: Date) -> [(date: Date, value: TodoState)] {
        let todos = JSONFile.load(TodoState.self, from: SharedFiles.url(.todos)) ?? TodoState()
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, todos) }
    }
}
```

- [ ] **Step 5: Register them.** In `SuperDockWidgets.swift`, add after `MonthCalendarDesktopWidget()`:

```swift
        PomodoroDesktopWidget()
        TimerDesktopWidget()
        StopwatchDesktopWidget()
        WaterDesktopWidget()
        NoteDesktopWidget()
        TodoDesktopWidget()
```

- [ ] **Step 6: Build, run all tests, check manually.**
Run: `xcodegen generate`, the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 120 tests.
Manual check (Debug app running, with the bar showing Water, Stopwatch, Note and To-Do tiles):
1. Place the six widgets.
2. Tap Water twice. Expected: it shows 2 at once, and so does the bar tile.
3. Tap Water on the bar. Expected: the widget shows 3 within a few seconds.
4. Set the Timer widget to 1 minute in Edit Widget and tap it. Expected: the ring counts down with live seconds. A minute later, "Timer finished" arrives and the widget shows the green check. Tap it: it clears.
5. Stopwatch (medium): Start, Lap, Stop, Reset. Expected: each works; while running the time counts live; the bar tile agrees.
6. Click the Note widget. Expected: a "Quick Note" window opens with the note. Type. Expected: the widget shows the new text within a few seconds of stopping.
7. Tick a to-do on the widget. Expected: it disappears from the widget and the bar. Click the widget outside the rows. Expected: the To-Do window opens; an item added there appears on the widget.
8. Quit SuperDock and tap Water. Expected: it still counts (the widget writes the file itself).

Lint `SuperDockWidgets/DesktopProductivity.swift SuperDock/DesktopWidgets/TileEditor.swift SuperDock/DesktopWidgets/SuperDockLink.swift SuperDock/App/AppDelegate.swift SuperDockTests/DesktopWidgetPortsTests.swift`. Expected: no output.

---

### Task 5: Fun and Dev, self-contained (4 widgets)

**Files:**
- Create: `SuperDockWidgets/DesktopFunDev.swift`
- Modify: `SuperDock/Widgets/Dev/DevWidgets.swift`, `SuperDockWidgets/SuperDockWidgets.swift`

**Interfaces:**
- Consumes: Task 3's `Toy`, `ToyState`, `SharedFiles.update`; bar views `DieView(face:)`, `CoinView(heads:)`, `EightBallView(answer:asks:)`, `UUIDView(value:copied:)`, `PasswordView(length:password:copied:)`; `EightBallWidget.answers`; `DevParsing.password(length:)`.
- Produces: `copyToPasteboard(_:concealed:)` (was the private `copy`); `RollIntent(_:sides:)`; `CopyIntent(_:length:)`; four `*DesktopWidget`s.

- [ ] **Step 1: Share the bar's copy function.** In `SuperDock/Widgets/Dev/DevWidgets.swift`, rename `@MainActor private func copy(_ text: String, concealed: Bool = false)` to `@MainActor func copyToPasteboard(_ text: String, concealed: Bool = false)`, and in `GenerateTile` change `copy(next, concealed: concealed)` to `copyToPasteboard(next, concealed: concealed)`.

- [ ] **Step 2: Write `SuperDockWidgets/DesktopFunDev.swift`**

```swift
import AppIntents
import SwiftUI
import WidgetKit

// Dice, Magic 8 Ball, UUID and Password. Results live in toys.json, so a redraw shows the same throw. A password is
// copied and never written down, so the desktop never shows one.

struct RollIntent: AppIntent {
    static let title: LocalizedStringResource = "Roll"
    static let isDiscoverable = false

    @Parameter(title: "Toy") var toy: String
    @Parameter(title: "Sides") var sides: Int

    init() {}

    init(_ toy: Toy, sides: Int = 6) {
        self.toy = toy.rawValue
        self.sides = sides
    }

    func perform() async throws -> some IntentResult {
        guard let toy = Toy(rawValue: toy) else { return .result() }
        var generator = SystemRandomNumberGenerator()
        SharedFiles.update(.toys, empty: ToyState()) {
            $0.roll(toy, sides: sides, answers: EightBallWidget.answers.count, using: &generator)
        }
        return .result()
    }
}

struct CopyIntent: AppIntent {
    static let title: LocalizedStringResource = "Copy"
    static let isDiscoverable = false

    @Parameter(title: "What") var what: String
    @Parameter(title: "Length") var length: Int

    init() {}

    init(_ toy: Toy, length: Int = 20) {
        what = toy.rawValue
        self.length = length
    }

    func perform() async throws -> some IntentResult {
        let toy = Toy(rawValue: what) ?? .uuid
        let value = toy == .password ? DevParsing.password(length: length) : UUID().uuidString.lowercased()
        await copyToPasteboard(value, concealed: toy == .password)
        SharedFiles.update(.toys, empty: ToyState()) { state in
            if toy == .uuid { state.uuid = value }
            state.copied = ToyState.Copied(toy: toy, at: .now)
        }
        return .result()
    }
}

extension DiceWidget.Mode: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Mode"
    static let caseDisplayRepresentations: [DiceWidget.Mode: DisplayRepresentation] = [.dice: "Dice", .coin: "Coin"]
}

struct DiceWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Dice"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Mode", default: .dice) var mode: DiceWidget.Mode
    @Parameter(title: "Sides", default: 6, inclusiveRange: (2, 100)) var sides: Int
}

struct PasswordWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Password Generator"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Length", default: 20, inclusiveRange: (8, 64)) var length: Int
}

struct DiceValue {
    var mode: DiceWidget.Mode
    var sides: Int
    var toys: ToyState
}

struct CopyValue {
    var uuid: String?
    var copied: Bool
    var length = 20
}

struct DiceDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("fun.dice"), intent: DiceWidgetIntent.self,
                               provider: ThemedProvider(sample: DiceValue(mode: .dice, sides: 6, toys: ToyState(die: 5))) { intent, now in
                                   FunDevReads.dice(mode: intent.mode, sides: intent.sides, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry) { value, _ in
                Button(intent: RollIntent(value.mode == .coin ? .coin : .dice, sides: value.sides)) {
                    if value.mode == .coin {
                        CoinView(heads: value.toys.heads ?? true)
                    } else {
                        DieView(face: value.toys.die ?? 5)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .configurationDisplayName("Dice / Coin Flip")
        .description("Tap to roll a die or flip a coin.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct EightBallDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("fun.eightBall"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: ToyState(), read: FunDevReads.toys)) { entry in
            ThemedWidgetView(entry: entry) { toys, _ in
                Button(intent: RollIntent(.eightBall)) {
                    EightBallView(answer: FunDevReads.answer(toys.answer), asks: toys.rolls)
                }
                .buttonStyle(.plain)
            }
        }
        .configurationDisplayName("Magic 8 Ball")
        .description("Think of a question, then tap.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct UUIDDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.uuid, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: CopyValue(uuid: nil, copied: false), read: FunDevReads.uuid)) { entry in
            ThemedWidgetView(entry: entry) { value, _ in
                Button(intent: CopyIntent(.uuid)) { UUIDView(value: value.uuid, copied: value.copied) }
                    .buttonStyle(.plain)
            }
        }
        .configurationDisplayName("UUID")
        .description("Tap to copy a fresh UUID.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct PasswordDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.password, intent: PasswordWidgetIntent.self,
                               provider: ThemedProvider(sample: CopyValue(uuid: nil, copied: false)) { intent, now in
                                   FunDevReads.copied(.password, length: intent.length, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry) { value, _ in
                Button(intent: CopyIntent(.password, length: value.length)) {
                    PasswordView(length: value.length, password: nil, copied: value.copied)
                }
                .buttonStyle(.plain)
            }
        }
        .configurationDisplayName("Password Generator")
        .description("Tap to copy a strong password. It's never shown or saved.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

enum FunDevReads {
    private static var state: ToyState {
        JSONFile.load(ToyState.self, from: SharedFiles.url(.toys)) ?? ToyState()
    }

    static func toys(now: Date) -> [(date: Date, value: ToyState)] {
        let toys = state
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, toys) }
    }

    static func dice(mode: DiceWidget.Mode, sides: Int, now: Date) -> [(date: Date, value: DiceValue)] {
        let toys = state
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, DiceValue(mode: mode, sides: sides, toys: toys)) }
    }

    static func uuid(now: Date) -> [(date: Date, value: CopyValue)] {
        copied(.uuid, length: 0, now: now)
    }

    /// "Copied" shows until a minute after the tap: the bar's 1.5 s flash, at a widget's pace.
    static func copied(_ toy: Toy, length: Int, now: Date) -> [(date: Date, value: CopyValue)] {
        let toys = state
        let value = CopyValue(uuid: toys.uuid, copied: false, length: length)
        guard let copied = toys.copied, copied.toy == toy, now.timeIntervalSince(copied.at) < 60 else {
            return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, value) }
        }
        var flash = value
        flash.copied = true
        let clear = copied.at.addingTimeInterval(60)
        return [(now, flash), (clear, value), (clear.addingTimeInterval(86_400), value)]
    }

    static func answer(_ index: Int?) -> EightBallWidget.Answer? {
        guard let index, EightBallWidget.answers.indices.contains(index) else { return nil }
        return EightBallWidget.answers[index]
    }
}
```

- [ ] **Step 3: Register them.** In `SuperDockWidgets.swift`, add after `TodoDesktopWidget()`:

```swift
        DiceDesktopWidget()
        EightBallDesktopWidget()
        UUIDDesktopWidget()
        PasswordDesktopWidget()
```

- [ ] **Step 4: Build and lint.** Run the build command. Expected: `BUILD SUCCEEDED`. Lint `SuperDockWidgets/DesktopFunDev.swift SuperDock/Widgets/Dev/DevWidgets.swift`. Expected: no output.

- [ ] **Step 5: Check the pasteboard from the widget.** This is the one unknown in this task: whether the sandboxed widget extension may write the general pasteboard.
1. Place UUID (medium) and Password (small).
2. Tap UUID. Expected: "Copied" with the UUID shown; `pbpaste` prints the same lowercase UUID.
3. Tap Password. Expected: "Copied"; `pbpaste` prints a 20-character password; SuperDock's clipboard history doesn't list it (concealed type).
4. Roll Dice, flip a Coin (Edit Widget → Mode: Coin) and ask the 8 Ball. Expected: each shows a new result per tap.

If `pbpaste` is unchanged after step 2 or 3, the extension can't write the pasteboard. Carry on with Tasks 6–10, then apply **Contingency A** at the end of this plan.

---

### Task 6: Weather (4 widgets) and the "Desktop widget data" settings

**Files:**
- Create: `SuperDockWidgets/DesktopWeather.swift`
- Modify:
  - `SuperDock/Services/WeatherService.swift`, `SuperDock/Widgets/Weather/WeatherWidget.swift`, `SuperDock/DesktopWidgets/SharedFiles.swift`
  - `SuperDock/Settings/DesktopWidgetSettings.swift`, `SuperDock/Settings/PersonalizationSettings.swift`, `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`
  - `SuperDockWidgets/SuperDockWidgets.swift`, `SuperDockTests/DesktopWidgetPortsTests.swift`

**Interfaces:**
- Consumes: bar views `CurrentWeatherView(report:city:now:)`, `ForecastView(report:unit:)`, `SunView(report:now:)`, `WeatherDetailView(metric:report:unit:)`, `WeatherSettings(settings:)`; the `network.client` entitlement from Part 1.
- Produces:
  - `WeatherService.Report`/`.Day`/`.Hour` become `Codable`
  - `WeatherService.forecastURL(_:unit:)`, `.fetchReport(_:unit:) async throws -> Report`; `key` becomes `nonisolated`
  - `SharedFiles.Name.prefs` (`widget-settings.json`) and `.weather` (`weather.json`, the cache)
  - `DesktopWidgetPrefs { place, unit, gitRepository }` and `.defaultUnit`
  - `enum WeatherLoad`, `WeatherStateView(load:noCityDetail:content:)`, `WeatherNoCityView(detail:)`
  - `DesktopWidgetDataSection` (Settings → Appearance)
  - `DesktopWidgetReloads.prefsChanged()`
  - Four `*DesktopWidget`s

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct WeatherCacheTests {
    @Test func reportsSurviveTheCache() throws {
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "Fixtures/open-meteo-forecast.json")
        let report = try WeatherService.report(from: Data(contentsOf: fixture), fetchedAt: Date(timeIntervalSince1970: 1_800_000_000))
        let decoded = try JSONDecoder().decode(WeatherService.Report.self, from: JSONEncoder().encode(report))
        #expect(decoded == report)
    }

    @Test func prefsFromAnotherVersionStillLoad() throws {
        let prefs = try JSONDecoder().decode(DesktopWidgetPrefs.self, from: Data(#"{"gitRepository":"/repo","future":1}"#.utf8))
        #expect(prefs.gitRepository == "/repo")
        #expect(prefs.place == nil)
        #expect(prefs.unit == DesktopWidgetPrefs.defaultUnit)
    }
}
```

Run: `<test command> WeatherCacheTests`. Expected: build failure (`'Report' does not conform to 'Encodable'`, `cannot find 'DesktopWidgetPrefs'`).

- [ ] **Step 2: `WeatherService` for the extension.** In `SuperDock/Services/WeatherService.swift`:
- Add `Codable` to `struct Report`, `struct Day` and `struct Hour`: `: Codable, Equatable`. A round trip through JSON was checked on 2026-12-02 against the fixture and came back equal, time zone included.
- Change `static func key(` to `nonisolated static func key(`.
- Replace `private func fetch(_:unit:key:)` with:

```swift
    private func fetch(_ place: Place, unit: Unit, key: String) async {
        do {
            reports[key] = try await Self.fetchReport(place, unit: unit)
            failed.remove(key)
        } catch {
            log.error("Weather fetch failed: \(error)")
            failed.insert(key)
        }
    }

    /// One forecast request. Static so the desktop widgets, which have no shared service, fetch the same way.
    nonisolated static func fetchReport(_ place: Place, unit: Unit) async throws -> Report {
        guard let url = forecastURL(place, unit: unit) else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: url)
        return try report(from: data, fetchedAt: Date())
    }

    nonisolated static func forecastURL(_ place: Place, unit: Unit) -> URL? {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            .init(name: "latitude", value: String(place.latitude)),
            .init(name: "longitude", value: String(place.longitude)),
            // One request feeds every weather widget for this place.
            .init(name: "current", value: "temperature_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m,uv_index,"
                   + "relative_humidity_2m"),
            .init(name: "hourly", value: "temperature_2m,weather_code,precipitation_probability"),
            // Six hours so Rain Soon can say when rain starts, not just whether.
            .init(name: "forecast_hours", value: "6"),
            .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset"),
            .init(name: "forecast_days", value: "7"),
            .init(name: "timezone", value: "auto"),
            .init(name: "temperature_unit", value: unit.rawValue),
            .init(name: "wind_speed_unit", value: unit == .fahrenheit ? "mph" : "kmh")
        ]
        return components?.url
    }
```

- [ ] **Step 3: Settings the widgets read.** In `SuperDock/DesktopWidgets/SharedFiles.swift`:
- Add `case prefs = "widget-settings.json"` and `case weather = "weather.json"` to `SharedFiles.Name`.
- Add after `struct ToyState`:

```swift
/// What desktop widgets can't ask for themselves (WidgetKit has no text input or folder picker), set in Settings →
/// Appearance → Desktop widget data.
struct DesktopWidgetPrefs: Codable, Equatable, Sendable {
    static var defaultUnit: WeatherService.Unit { Locale.current.measurementSystem == .us ? .fahrenheit : .celsius }

    var place: WeatherService.Place?
    var unit = DesktopWidgetPrefs.defaultUnit
    /// The folder Git Status watches; empty for none.
    var gitRepository = ""
}
```

- Add with the tolerant decoders:

```swift
extension DesktopWidgetPrefs {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        place = try values.decodeIfPresent(WeatherService.Place.self, forKey: .place)
        unit = try values.decodeIfPresent(WeatherService.Unit.self, forKey: .unit) ?? Self.defaultUnit
        gitRepository = try values.decodeIfPresent(String.self, forKey: .gitRepository) ?? ""
    }
}
```

Run: `<test command> WeatherCacheTests`. Expected: 2 tests passed.

- [ ] **Step 4: One weather state view for bar and desktop.** In `SuperDock/Widgets/Weather/WeatherWidget.swift`, replace `struct WeatherReportView` and `struct WeatherNoCityView` with:

```swift
/// What a weather tile has to show.
enum WeatherLoad {
    case noCity
    case loading
    case offline
    /// `staleSince` is the time of the last good fetch when the latest one failed.
    case ready(WeatherService.Report, WeatherService.Place, staleSince: String?)
}

/// Maps a `WeatherLoad` onto the shared tile states; `content` draws a report. The bar and the desktop share it.
struct WeatherStateView<Content: View>: View {
    let load: WeatherLoad
    var noCityDetail = String(localized: "Widget Settings…")
    @ViewBuilder let content: (WeatherService.Report, WeatherService.Place) -> Content

    var body: some View {
        switch load {
        case .noCity:
            WeatherNoCityView(detail: noCityDetail)
        case .loading:
            TileStateView(state: .loading)
        case .offline:
            TileStateView(state: .offline(detail: String(localized: "Can't reach Open-Meteo")))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Weather unavailable")
        case let .ready(report, place, staleSince):
            content(report, place).tileStale(staleSince)
        }
    }
}

/// Shared by every weather tile on the bar: fetches for the configured city through `WeatherService`. A failed refresh
/// keeps the last report on screen, dimmed, with its age.
struct WeatherReportView<Content: View>: View {
    let settings: WeatherWidget.Settings
    @ViewBuilder let content: (WeatherService.Report, WeatherService.Place, Date) -> Content
    private let service = WeatherService.shared

    var body: some View {
        WeatherStateView(load: load) { report, place in
            // Day/night and the sun's position move between fetches; a minute tick is plenty.
            TimelineView(.everyMinute) { timeline in content(report, place, timeline.date) }
        }
        .task(id: settings.place.map { WeatherService.key($0, settings.unit) }) {
            guard let place = settings.place else { return }
            await service.keepFresh(place, unit: settings.unit)
        }
    }

    private var load: WeatherLoad {
        guard let place = settings.place else { return .noCity }
        let key = WeatherService.key(place, settings.unit)
        let failed = service.failed.contains(key)
        if let report = service.reports[key] {
            return .ready(report, place, staleSince: failed ? report.fetchedAt.formatted(date: .omitted, time: .shortened) : nil)
        }
        return failed ? .offline : .loading
    }
}

struct WeatherNoCityView: View {
    var detail = String(localized: "Widget Settings…")

    var body: some View {
        TileStateView(state: .needsSetup(verb: String(localized: "Set city"), title: String(localized: "Choose a city"),
                                         detail: detail))
            .help("Right-click → Widget Settings… to choose a city")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Weather: no city set")
    }
}
```

- [ ] **Step 5: The settings section.** In `SuperDock/Settings/DesktopWidgetSettings.swift`, add after `private struct DesktopThemeRow { … }`:

```swift
/// Settings → Appearance → Desktop widget data: what desktop widgets can't ask for themselves (WidgetKit has no text
/// input or folder picker), the weather city and the repository Git Status watches.
struct DesktopWidgetDataSection: View {
    @State private var prefs = JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()

    var body: some View {
        Section {
            WeatherSettings(settings: Binding(get: { WeatherWidget.Settings(place: prefs.place, unit: prefs.unit) },
                                              set: { prefs.place = $0.place; prefs.unit = $0.unit }))
            LabeledContent("Git repository") {
                HStack {
                    Text(prefs.gitRepository.isEmpty ? "None" : (prefs.gitRepository as NSString).lastPathComponent)
                    Button("Choose Folder…", action: chooseRepository)
                }
            }
        } header: {
            Text("Desktop widget data")
        } footer: {
            Text("The Weather widgets show this city. Git Status watches this repository.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: prefs) { _, prefs in
            JSONFile.save(prefs, to: SharedFiles.url(.prefs))
            DesktopWidgetReloads.prefsChanged()
        }
    }

    private func chooseRepository() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        prefs.gitRepository = url.path
    }
}
```

In `SuperDock/Settings/PersonalizationSettings.swift`, add `DesktopWidgetDataSection()` on the line after `DesktopWidgetThemesSection()`.

In `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`, add after `themesChanged()`:

```swift
    /// The city or repository changed in Settings; every widget that reads `widget-settings.json` reads it again.
    static func prefsChanged() {
        WidgetCenter.shared.reloadAllTimelines()
    }
```

- [ ] **Step 6: Write `SuperDockWidgets/DesktopWeather.swift`**

```swift
import AppIntents
import SwiftUI
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-weather")

// Weather widgets fetch Open-Meteo themselves (spec §3.2) for the city set in SuperDock Settings, at most every half hour:
// the four widgets share one cached report. A failed fetch shows the last good report with its time (spec §7).

struct WeatherValue {
    var load: WeatherLoad
    var unit: WeatherService.Unit
    var metric = WeatherDetailWidget.Metric.feelsLike
}

extension WeatherDetailWidget.Metric: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Show"
    static let caseDisplayRepresentations: [WeatherDetailWidget.Metric: DisplayRepresentation] = [
        .feelsLike: "Feels Like", .wind: "Wind", .uv: "UV", .rain: "Rain Soon"
    ]
}

struct WeatherDetailWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Weather Detail"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Show", default: .feelsLike) var metric: WeatherDetailWidget.Metric
}

struct WeatherDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.current"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample, read: WeatherReads.timeline)) { entry in
            ThemedWidgetView(entry: entry) { value, date in
                WeatherStateView(load: value.load, noCityDetail: WeatherReads.setCityHint) { report, place in
                    CurrentWeatherView(report: report, city: place.city, now: date)
                }
            }
        }
        .configurationDisplayName("Weather")
        .description("The weather for the city set in SuperDock Settings → Appearance.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct SevenDayDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.sevenDay"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample, read: WeatherReads.timeline)) { entry in
            ThemedWidgetView(entry: entry, mediumSize: .wide) { value, _ in
                WeatherStateView(load: value.load, noCityDetail: WeatherReads.setCityHint) { report, _ in
                    ForecastView(report: report, unit: value.unit)
                }
            }
        }
        .configurationDisplayName("7-Day Forecast")
        .description("The week ahead, high and low.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct SunDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.sun"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample, read: WeatherReads.timeline)) { entry in
            ThemedWidgetView(entry: entry) { value, date in
                WeatherStateView(load: value.load, noCityDetail: WeatherReads.setCityHint) { report, _ in
                    SunView(report: report, now: date)
                }
            }
        }
        .configurationDisplayName("Sunrise & Sunset")
        .description("Where the sun is in today's arc.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WeatherDetailDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.detail"), intent: WeatherDetailWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample, read: WeatherReads.detail)) { entry in
            ThemedWidgetView(entry: entry) { value, _ in
                WeatherStateView(load: value.load, noCityDetail: WeatherReads.setCityHint) { report, _ in
                    WeatherDetailView(metric: value.metric, report: report, unit: value.unit)
                }
            }
        }
        .configurationDisplayName("Feels Like / Wind / UV / Rain")
        .description("One weather detail. Pick which in Edit Widget.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

enum WeatherReads {
    static let setCityHint = String(localized: "In SuperDock Settings → Appearance")

    /// An entry a minute for half an hour (day and night, the sun's arc move with the clock), then a fresh read.
    static func timeline(now: Date) async -> [(date: Date, value: WeatherValue)] {
        let value = await load(now: now)
        return EntryDates.minutes(from: now, count: 30).map { ($0, value) }
    }

    static func detail(_ intent: WeatherDetailWidgetIntent, now: Date) async -> [(date: Date, value: WeatherValue)] {
        let metric = intent.metric
        return await timeline(now: now).map { entry in
            var value = entry.value
            value.metric = metric
            return (entry.date, value)
        }
    }

    private static func load(now: Date) async -> WeatherValue {
        let prefs = JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()
        guard let place = prefs.place else { return WeatherValue(load: .noCity, unit: prefs.unit) }
        let key = WeatherService.key(place, prefs.unit)
        let cached = JSONFile.load([String: WeatherService.Report].self, from: SharedFiles.url(.weather))?[key]
        // The four weather widgets reload together; the first fetch serves the rest.
        if let cached, now.timeIntervalSince(cached.fetchedAt) < 25 * 60 {
            return WeatherValue(load: .ready(cached, place, staleSince: nil), unit: prefs.unit)
        }
        do {
            let report = try await WeatherService.fetchReport(place, unit: prefs.unit)
            JSONFile.save([key: report], to: SharedFiles.url(.weather))
            return WeatherValue(load: .ready(report, place, staleSince: nil), unit: prefs.unit)
        } catch {
            log.error("Weather fetch failed: \(error)")
            guard let cached else { return WeatherValue(load: .offline, unit: prefs.unit) }
            let since = cached.fetchedAt.formatted(date: .omitted, time: .shortened)
            return WeatherValue(load: .ready(cached, place, staleSince: since), unit: prefs.unit)
        }
    }
}

extension WeatherValue {
    /// The widget gallery's preview: a clear afternoon in Lisbon.
    static var sample: WeatherValue {
        let now = Date.now
        let days = (0..<7).map { offset in
            WeatherService.Report.Day(date: now.addingTimeInterval(Double(offset) * 86_400), weatherCode: offset == 2 ? 61 : 0,
                                      high: 22, low: 15, sunrise: now.addingTimeInterval(-6 * 3600),
                                      sunset: now.addingTimeInterval(4 * 3600))
        }
        let report = WeatherService.Report(temperature: 19, feelsLike: 18, windSpeed: 12, uvIndex: 5, rainChance: 10,
                                           weatherCode: 0, days: days, sunrise: days[0].sunrise, sunset: days[0].sunset,
                                           fetchedAt: now)
        let place = WeatherService.Place(name: "Lisbon, Portugal", latitude: 38.72, longitude: -9.14)
        return WeatherValue(load: .ready(report, place, staleSince: nil), unit: .celsius)
    }
}
```

- [ ] **Step 7: Register them.** In `SuperDockWidgets.swift`, add after `PasswordDesktopWidget()`:

```swift
        WeatherDesktopWidget()
        SevenDayDesktopWidget()
        SunDesktopWidget()
        WeatherDetailDesktopWidget()
```

- [ ] **Step 8: Build, run all tests, check manually.**
Run: `xcodegen generate`, the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 122 tests.
Manual check:
1. Place Weather (small). Expected: "Choose a city · In SuperDock Settings → Appearance".
2. In Settings → Appearance → Desktop widget data, set "Lisbon". Expected: within a few seconds the widget shows Lisbon's weather, and `~/Library/Application Support/SuperDock/Widgets/weather.json` exists.
3. Place 7-Day, Sun and Detail (set Detail to UV in Edit Widget). Expected: all show Lisbon. Only one request is made per half hour: `/usr/bin/log show --last 5m --predicate 'subsystem == "dev.superdock.SuperDock" && category == "desktop-weather"'` shows no errors.
4. Turn Wi-Fi off, then in Edit Widget switch Weather's theme (which forces a reload). Expected: the widget keeps its report, dimmed with its time, once the cache is more than 25 minutes old. If it isn't that old yet, the cached report shows undimmed, which is also correct.
5. The bar's weather tiles behave as before (city, loading, offline).

Lint every file changed in this task. Expected: no output.

---

### Task 7: System, self-reading (4 widgets), and trailing reloads

**Files:**
- Create: `SuperDockWidgets/DesktopSystem.swift`
- Modify: `SuperDock/Services/SystemStatsService.swift`, `SuperDock/Widgets/System/SystemWidgets.swift`, `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`, `SuperDockWidgets/SuperDockWidgets.swift`

**Interfaces:**
- Consumes: bar views `BatteryTileView(battery:)`, `DiskTileView(disk:)`, `UptimeTileView(boot:now:)`, `ThermalTileView(state:)`; Task 2's `TimeReads.minutes`.
- Produces:
  - `SystemStatsService.currentBattery() -> Battery?` and `.currentDisk() throws -> Disk`, both `nonisolated static`
  - `UptimeWidget.bootDate` (no longer private)
  - `DesktopWidgetReloads.reload(_:minimumGap:now:)`, now internal and trailing: a change inside the gap reloads once at the gap's end instead of being dropped
  - `keepObserving(_:onChange:)` (app)
  - Four `*DesktopWidget`s

- [ ] **Step 1: Readers the extension can call.** In `SuperDock/Services/SystemStatsService.swift`, replace `private func sampleDisk()` with:

```swift
    private func sampleDisk() {
        do {
            disk = try Self.currentDisk()
        } catch {
            log.error("Disk capacity unavailable: \(error)")
        }
    }

    /// The startup volume's capacity. Static so the Disk desktop widget can read it in its own process.
    nonisolated static func currentDisk() throws -> Disk {
        let values = try URL(fileURLWithPath: "/").resourceValues(
            forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey, .volumeTotalCapacityKey,
                      .volumeLocalizedNameKey]
        )
        let available = values.volumeAvailableCapacityForImportantUsage ?? 0
        return Disk(available: available, total: Int64(values.volumeTotalCapacity ?? 0),
                    purgeable: max(available - Int64(values.volumeAvailableCapacity ?? Int(available)), 0),
                    name: values.volumeLocalizedName)
    }
```

and replace `private func readBattery()` with:

```swift
    private func readBattery() {
        battery = Self.currentBattery()
    }

    /// The internal battery, or nil on a Mac without one. Static so the Battery desktop widget can read it itself.
    nonisolated static func currentBattery() -> Battery? {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let sources = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef]
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = description[kIOPSCurrentCapacityKey] as? Int,
                  let max = description[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            let minutes = description[kIOPSTimeToEmptyKey] as? Int   // -1 while estimating
            let toFull = description[kIOPSTimeToFullChargeKey] as? Int
            return Battery(
                level: Double(current) / Double(max),
                isCharging: description[kIOPSIsChargingKey] as? Bool ?? false,
                isOnPower: description[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue,
                minutesRemaining: minutes.flatMap { $0 > 0 ? $0 : nil },
                minutesToFull: toFull.flatMap { $0 > 0 ? $0 : nil }
            )
        }
        return nil
    }
```

In `SuperDock/Widgets/System/SystemWidgets.swift`, change `private static let bootDate: Date = {` to `static let bootDate: Date = {`.

- [ ] **Step 2: Trailing reloads, and hooks for Battery and Thermal.** In `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`:
- Delete the line `// ponytail: a change inside the gap waits for the next change or the widget's own half-hourly reload.`
- Add after `private static var settling`:

```swift
    private static var deferred: [String: Task<Void, Never>] = [:]
    private static var lastOnPower: Bool?
    private static var thermalObserver: NSObjectProtocol?
```

- Replace `private static func reload(_:minimumGap:now:)` with:

```swift
    /// At most one reload per `minimumGap`; a change inside the gap reloads once at its end, carrying every change made
    /// meanwhile.
    static func reload(_ kind: String, minimumGap: TimeInterval, now: Date = .now) {
        let wait = (lastReload[kind] ?? .distantPast).addingTimeInterval(minimumGap).timeIntervalSince(now)
        guard wait > 0 else {
            deferred[kind]?.cancel()
            deferred[kind] = nil
            lastReload[kind] = now
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
            return
        }
        guard deferred[kind] == nil else { return }
        deferred[kind] = Task {
            do {
                try await Task.sleep(for: .seconds(wait))
            } catch {
                return   // superseded by a reload outside the gap
            }
            deferred[kind] = nil
            reload(kind, minimumGap: minimumGap)
        }
    }
```

- In `subscribe(to:)`, add these arms before `default:`:

```swift
            case DesktopWidgetKind.battery: watchBattery()
            case DesktopWidgetKind.thermal: watchThermal()
```

- Add before `checkPlacedWidgets()`:

```swift
    /// Plugging in or out shows at once; the level creeping down waits for the widget's own half-hourly refresh, so
    /// battery reloads stay well inside the daily budget.
    private static func watchBattery() {
        SystemStatsService.shared.subscribe(.battery)
        keepObserving({ SystemStatsService.shared.battery?.isOnPower }) { onPower in
            guard onPower != lastOnPower else { return }
            lastOnPower = onPower
            reload(DesktopWidgetKind.battery, minimumGap: 60)
        }
    }

    private static func watchThermal() {
        thermalObserver = NotificationCenter.default.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification,
                                                                 object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { reload(DesktopWidgetKind.thermal, minimumGap: 60) }
        }
    }
```

- Add at the end of the file, after the closing brace of `DesktopWidgetReloads`:

```swift
/// Calls `onChange` with what `read` returns now and again after every change to the observable state it reads, for
/// as long as the app runs. `withObservationTracking` fires once per registration, so each change registers again.
@MainActor
func keepObserving<Value>(_ read: @escaping @MainActor @Sendable () -> Value,
                          onChange: @escaping @MainActor @Sendable (Value) -> Void) {
    let value = withObservationTracking(read) {
        Task { @MainActor in keepObserving(read, onChange: onChange) }
    }
    onChange(value)
}
```

and add `import Observation` to the imports.

- [ ] **Step 3: Write `SuperDockWidgets/DesktopSystem.swift`**

```swift
import SwiftUI
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-system")

// System widgets. Battery, Disk, Uptime and Thermal read the Mac in the widget's own process; SuperDock reloads Battery
// on plug and unplug and Thermal when the state changes. CPU, Memory and Network are app-fed (Task 9).

struct BatteryDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.battery, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: SystemReads.sampleBattery, read: SystemReads.battery)) { entry in
            ThemedWidgetView(entry: entry) { battery, _ in BatteryTileView(battery: battery) }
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
            ThemedWidgetView(entry: entry) { disk, _ in DiskTileView(disk: disk) }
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
            ThemedWidgetView(entry: entry) { date, _ in UptimeTileView(boot: UptimeWidget.bootDate, now: date) }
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
            ThemedWidgetView(entry: entry) { state, _ in ThermalTileView(state: state) }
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
```

- [ ] **Step 4: Register them.** In `SuperDockWidgets.swift`, add after `WeatherDetailDesktopWidget()`:

```swift
        BatteryDesktopWidget()
        DiskDesktopWidget()
        UptimeDesktopWidget()
        ThermalDesktopWidget()
```

- [ ] **Step 5: Build, run all tests, check manually.**
Run the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 122 tests.
Manual check (Debug app running, on a MacBook):
1. Place the four widgets. Expected: the Battery level matches the menu bar; Disk free space matches Finder's Get Info for Macintosh HD; Uptime matches `uptime`; Thermal says "Cool".
2. Unplug the charger. Expected: Battery switches from "On power"/"Charging" to time left within about a minute.
3. The bar's Battery and Disk tiles still update as before.

If Battery shows "On power · No battery" on a MacBook, the sandbox is blocking IOKit power sources: apply **Contingency B** at the end of this plan.

Lint `SuperDockWidgets/DesktopSystem.swift SuperDock/Services/SystemStatsService.swift SuperDock/Widgets/System/SystemWidgets.swift SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`. Expected: no output.

---

### Task 8: App-fed plumbing (heartbeat, feeds, command intent, file links)

**Files:**
- Create: `SuperDock/DesktopWidgets/AppFedFiles.swift`, `SuperDock/DesktopWidgets/AppFedView.swift`, `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `SuperDockWidgets/DesktopIntents.swift`
- Modify:
  - `SuperDock/DesktopWidgets/SharedFiles.swift`, `SuperDock/DesktopWidgets/SuperDockLink.swift`, `SuperDock/Widgets/Dev/DevParsing.swift`
  - `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`, `SuperDock/App/AppDelegate.swift`
  - `project.yml`, `SuperDockTests/DesktopWidgetPortsTests.swift`

**Interfaces:**
- Consumes: Part 1's `WidgetCommand`, `SuperDockLink`; Task 7's `DesktopWidgetReloads.reload`.
- Produces:
  - `SharedFiles.Name` gains `.alive`, `.systemHistory`, `.nowPlaying`, `.wifi`, `.stack`, `.stackWants`, `.apps`, `.ports` and `.git`; also `SharedFiles.images`
  - `AppAlive { at }` with `.interval` and `.isRunning(at:in:)`
  - `enum AppFed<Value> { closed, waiting, ready(Value) }` with `.read(_:as:now:in:)`, `.map(_:)`, `.entries(from:after:)`
  - `AppFedView(data:content:)`
  - `SystemHistory` (+ `append`, `.sample`), `NowPlayingFile`, `WiFiFile`, `StackFile` (+ `Source`, `Stack`), `StackWants`, `AppsFile`, `PortsFile`, `OpenablePaths.contains(_:stack:apps:)`
  - `DevParsing.ListeningPort: Codable`
  - `SuperDockLink.openPath(String)`
  - `DesktopWidgetFeeds`: `beat(now:)`, `start(_:) -> Bool`, `appWillQuit()`, `open(_:)`, and the `feeds` table that Tasks 9–13 fill
  - `SendCommandIntent(_:value:result:)`
- Rule for every feed (Tasks 9–13): write a file only when its value changed, then call `DesktopWidgetReloads.reload(kind, minimumGap:)`. The first write after launch reloads at once, because nothing has been reloaded yet. That's what takes a newly placed widget out of its skeleton.

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct AppFedTests {
    @Test func appFedReadsTellClosedWaitingAndReady() {
        let folder = scratchFolder()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(AppFed.read(.wifi, as: WiFiFile.self, now: now, in: folder) == .closed)
        JSONFile.save(AppAlive(at: now - 100), to: SharedFiles.url(.alive, in: folder))
        #expect(AppFed.read(.wifi, as: WiFiFile.self, now: now, in: folder) == .waiting)
        JSONFile.save(WiFiFile(isOn: true), to: SharedFiles.url(.wifi, in: folder))
        #expect(AppFed.read(.wifi, as: WiFiFile.self, now: now, in: folder) == .ready(WiFiFile(isOn: true)))
        // Two missed beats: SuperDock has quit or hung.
        #expect(AppFed.read(.wifi, as: WiFiFile.self, now: now + 30, in: folder) == .closed)
    }

    @Test func waitingRereadsSoon() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(AppFed<WiFiFile>.waiting.entries(from: now, after: 30).map { $0.date } == [now, now + 120])
        #expect(AppFed.ready(WiFiFile(isOn: false)).entries(from: now, after: 30).map { $0.date } == [now, now + 1800])
    }

    @Test func historyKeepsTheLastHour() {
        var history = SystemHistory()
        for minute in 0..<70 { history.append(cpu: Double(minute), download: nil, upload: 1) }
        #expect(history.cpu.count == 60)
        #expect(history.cpu.first == 10)
        #expect(history.download.isEmpty)
        #expect(history.upload.count == 60)
    }

    @Test func onlyPathsTheAppShowedCanBeOpened() {
        let stack = StackFile(stacks: ["downloads": StackFile.Stack(title: "Downloads", folder: "/Users/me/Downloads", total: 2,
                                                                     newestDate: nil, newest: ["/Users/me/Downloads/a.pdf"])])
        let apps = AppsFile(apps: [AppsFile.App(name: "Notes", path: "/System/Applications/Notes.app", icon: "app-0.png")])
        #expect(OpenablePaths.contains("/Users/me/Downloads/a.pdf", stack: stack, apps: apps))
        #expect(OpenablePaths.contains("/Users/me/Downloads", stack: stack, apps: apps))
        #expect(OpenablePaths.contains("/System/Applications/Notes.app", stack: stack, apps: apps))
        #expect(!OpenablePaths.contains("/Applications/Calculator.app", stack: stack, apps: apps))
        #expect(!OpenablePaths.contains("/etc/passwd", stack: nil, apps: nil))
    }

    @Test func pathLinksRoundTrip() throws {
        let link = SuperDockLink.openPath("/Users/me/Downloads/a b.pdf")
        #expect(SuperDockLink(try #require(link.url)) == link)
        #expect(SuperDockLink(try #require(URL(string: "superdock://open?path=relative/x"))) == nil)
    }
}
```

- [ ] **Step 2: See them fail.** Create `SuperDock/DesktopWidgets/AppFedFiles.swift` containing only `import Foundation`. In `project.yml`, add `- SuperDock/DesktopWidgets/AppFedFiles.swift` to the `SuperDockTests` sources (after `CountdownAlerts.swift`). In the `SuperDockWidgets` sources, add `- SuperDock/DesktopWidgets/AppFedFiles.swift` and `- SuperDock/DesktopWidgets/AppFedView.swift` (after `EntryDates.swift`).
Run: `xcodegen generate && <test command> AppFedTests`
Expected: build failure, `cannot find 'AppFed' in scope`.

- [ ] **Step 3: File names.** In `SuperDock/DesktopWidgets/SharedFiles.swift`, add to `SharedFiles.Name`:

```swift
        // Written by the app for app-fed widgets (AppFedFiles.swift), except stack-wants, which widgets write.
        case alive = "alive.json"
        case systemHistory = "system-history.json"
        case nowPlaying = "now-playing.json"
        case wifi = "wifi.json"
        case stack = "stack.json"
        case stackWants = "stack-wants.json"
        case apps = "apps.json"
        case ports = "ports.json"
        case git = "git.json"
```

and after `static let commands`:

```swift
    /// Artwork, file thumbnails and app icons for app-fed widgets.
    static let images = folder.appending(path: "Images", directoryHint: .isDirectory)
```

In `SuperDock/Widgets/Dev/DevParsing.swift`, change `struct ListeningPort: Equatable, Hashable` to `struct ListeningPort: Codable, Equatable, Hashable`.

- [ ] **Step 4: Write `SuperDock/DesktopWidgets/AppFedFiles.swift`**

```swift
import Foundation

// What the app writes for app-fed widgets (spec §3.2). These files are rewritten whenever their data changes, and a
// file from an older version that fails to decode is simply rewritten, so they have no tolerant decoders.

/// SuperDock's heartbeat, written every minute.
struct AppAlive: Codable, Equatable, Sendable {
    static let interval: TimeInterval = 60

    var at: Date

    /// Two missed beats means SuperDock has quit or hung.
    static func isRunning(at now: Date, in folder: URL = SharedFiles.folder) -> Bool {
        guard let alive = JSONFile.load(AppAlive.self, from: SharedFiles.url(.alive, in: folder)) else { return false }
        return now.timeIntervalSince(alive.at) <= 2 * interval
    }
}

/// An app-fed widget's data as its timeline sees it.
enum AppFed<Value> {
    /// SuperDock isn't running: the widget draws "Open SuperDock", never buttons that would do nothing (spec §3.3).
    case closed
    /// Running, but its file isn't written yet (the widget was just placed): a skeleton for up to a minute.
    case waiting
    case ready(Value)

    static func read(_ name: SharedFiles.Name, as type: Value.Type, now: Date,
                     in folder: URL = SharedFiles.folder) -> AppFed<Value> where Value: Decodable {
        guard AppAlive.isRunning(at: now, in: folder) else { return .closed }
        return JSONFile.load(type, from: SharedFiles.url(name, in: folder)).map(AppFed.ready) ?? .waiting
    }

    func map<New>(_ transform: (Value) -> New) -> AppFed<New> {
        switch self {
        case .closed: .closed
        case .waiting: .waiting
        case let .ready(value): .ready(transform(value))
        }
    }

    /// Entries for data that doesn't move with the clock: read again in `minutes`, or in two while waiting for the
    /// first write.
    func entries(from now: Date, after minutes: Double) -> [(date: Date, value: AppFed<Value>)] {
        let wait: Double = switch self {
        case .waiting: 2
        default: minutes
        }
        return EntryDates.refresh(from: now, after: wait).map { ($0, self) }
    }
}

extension AppFed: Equatable where Value: Equatable {}

/// The last hour of CPU, network and memory, one sample a minute (spec §5: the last hour plus the latest value).
struct SystemHistory: Codable, Equatable, Sendable {
    static let length = 60

    var cpu: [Double] = []
    var download: [Double] = []
    var upload: [Double] = []
    var memoryUsed: UInt64?
    var memoryTotal: UInt64?
    /// A `SystemStatsService.MemoryPressure` raw value.
    var memoryPressure: String?

    mutating func append(cpu: Double?, download: Double?, upload: Double?) {
        func push(_ value: Double?, to series: inout [Double]) {
            guard let value else { return }
            series.append(value)
            series.removeFirst(max(series.count - Self.length, 0))
        }
        push(cpu, to: &self.cpu)
        push(download, to: &self.download)
        push(upload, to: &self.upload)
    }

    /// A calm hour, for the widget gallery and previews.
    static var sample: SystemHistory {
        var history = SystemHistory(memoryUsed: 12_025_000_000, memoryTotal: 17_179_869_184, memoryPressure: "normal")
        for minute in 0..<length {
            let wave = sin(Double(minute) / 6)
            history.append(cpu: 0.22 + 0.14 * wave, download: 900_000 + 600_000 * wave, upload: 120_000 + 60_000 * wave)
        }
        return history
    }
}

struct NowPlayingFile: Codable, Equatable, Sendable {
    struct Track: Codable, Equatable, Sendable {
        var title: String
        var artist: String
        var album: String
        var isPlaying: Bool
        var duration: Double?
        /// Where playback was at `positionDate`; the widget runs it forward.
        var position: Double?
        var positionDate: Date?
        /// "#RRGGBB" pair sampled from the artwork, for the tile tint.
        var art: [String]
        /// `SharedFiles.images/artwork.jpg` holds this track's cover.
        var hasArtwork: Bool
    }

    var track: Track?
}

struct WiFiFile: Codable, Equatable, Sendable {
    /// nil on a Mac without Wi-Fi.
    var isOn: Bool?
}

struct StackFile: Codable, Equatable, Sendable {
    enum Source: String, Codable, CaseIterable, Sendable {
        case downloads, screenshots, recent
    }

    struct Stack: Codable, Equatable, Sendable {
        var title: String
        /// What a click opens; nil for Recent Files, which has no folder.
        var folder: String?
        var total: Int
        var newestDate: Date?
        /// Newest first, at most three; thumbnails are `SharedFiles.images/stack-<source>-<index>.png`.
        var newest: [String]
        /// SuperDock was refused the folder (Files & Folders privacy) or it's gone.
        var unreadable = false
    }

    /// `Source` raw value → stack. Only the sources a widget asked for (`StackWants`).
    var stacks: [String: Stack] = [:]
}

/// `Source` raw value → when a placed widget last asked for it. Widgets write this, so the app only reads folders
/// someone asked for: each folder can cost a privacy prompt (hard rule 7).
typealias StackWants = [String: Date]

struct AppsFile: Codable, Equatable, Sendable {
    struct App: Codable, Equatable, Sendable {
        var name: String
        var path: String
        /// File name in `SharedFiles.images`.
        var icon: String
    }

    var apps: [App] = []
}

struct PortsFile: Codable, Equatable, Sendable {
    var ports: [DevParsing.ListeningPort] = []
}

/// What `superdock://open?path=` may open: only what the app itself put on a widget, so a web page can't use the link to
/// open arbitrary files (spec §3.3).
enum OpenablePaths {
    static func contains(_ path: String, stack: StackFile?, apps: AppsFile?) -> Bool {
        let shown = (stack?.stacks.values.flatMap { $0.newest + [$0.folder].compactMap(\.self) } ?? [])
            + (apps?.apps.map(\.path) ?? [])
        return shown.contains(path)
    }
}
```

- [ ] **Step 5: Links to files.** In `SuperDock/DesktopWidgets/SuperDockLink.swift`:
- Add after `case todo`:

```swift
    /// A file or app the Stack or App Launcher widget shows; the app opens it only if a widget showed it.
    case openPath(String)
```

- Replace the `case "open":` arm of `init?(_:)` with:

```swift
        case "open":
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if let path = items.first(where: { $0.name == "path" })?.value, path.hasPrefix("/") {
                self = .openPath(path)
            } else if let target = items.first(where: { $0.name == "url" })?.value.flatMap(URL.init(string:)),
                      let scheme = target.scheme?.lowercased(), Self.openableSchemes.contains(scheme) {
                self = .open(target)
            } else {
                return nil
            }
```

- Add to the `url` switch:

```swift
        case let .openPath(path):
            components.host = "open"
            components.queryItems = [URLQueryItem(name: "path", value: path)]
```

Run: `<test command> AppFedTests`, then `<test command> SuperDockLinkTests`. Expected: 5 tests passed, then 2.

- [ ] **Step 6: Write `SuperDock/DesktopWidgets/AppFedView.swift`**

```swift
import SwiftUI
import WidgetKit

/// An app-fed widget's body: its content, a skeleton while SuperDock writes the first data, or "Open SuperDock", where
/// the whole widget launches the app.
struct AppFedView<Value, Content: View>: View {
    let data: AppFed<Value>
    @ViewBuilder let content: (Value) -> Content

    var body: some View {
        switch data {
        case let .ready(value):
            content(value)
        case .waiting:
            TileStateView(state: .loading)
        case .closed:
            TileStateView(state: .needsSetup(verb: String(localized: "Open"), title: String(localized: "Open SuperDock"),
                                             detail: String(localized: "It keeps this widget up to date")))
                .widgetURL(SuperDockLink.app.url)
        }
    }
}
```

- [ ] **Step 7: Write `SuperDockWidgets/DesktopIntents.swift`**

```swift
import AppIntents
import Foundation

/// A desktop-widget button that needs the app (spec §3.3). WidgetKit reloads the widget the moment this returns, so it
/// waits briefly for the app to rewrite `result` and the reload shows what the tap did.
struct SendCommandIntent: AppIntent {
    static let title: LocalizedStringResource = "Send to SuperDock"
    static let isDiscoverable = false

    @Parameter(title: "Action") var action: String
    @Parameter(title: "Value") var value: String
    /// A `SharedFiles.Name` raw value the app rewrites after this command; empty for none.
    @Parameter(title: "Result file") var result: String

    init() {}

    init(_ action: String, value: String = "", result: SharedFiles.Name? = nil) {
        self.action = action
        self.value = value
        self.result = result?.rawValue ?? ""
    }

    func perform() async throws -> some IntentResult {
        let watched = SharedFiles.Name(rawValue: result).map { SharedFiles.url($0) }
        let before = watched.flatMap(Self.modified)
        try WidgetCommand(action: action, args: value.isEmpty ? [:] : ["value": value]).send()
        guard let watched else { return .result() }
        for _ in 0..<15 {
            try await Task.sleep(for: .milliseconds(100))
            if Self.modified(watched) != before { break }
        }
        return .result()
    }

    private static func modified(_ url: URL) -> Date? {
        do {
            return try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date
        } catch {
            return nil   // not written yet; its first write counts as the change
        }
    }
}
```

- [ ] **Step 8: Write `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`**

```swift
import AppKit
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// The app's half of the app-fed widgets (spec §3.2, §3.3): the heartbeat they look for, the files they show and the
/// commands their buttons send. Each feed starts the first time its widget is found placed and runs until quit.
@MainActor
enum DesktopWidgetFeeds {
    /// What an app-fed kind needs: `start` once when it's first placed, then `poll` every minute (nil: event-driven).
    private struct Feed {
        var start: @MainActor () -> Void = {}
        var poll: (@MainActor () -> Void)?
    }

    /// App-fed kinds; Tasks 9–13 add theirs.
    private static let feeds: [String: Feed] = [:]
    private static var placed: Set<String> = []

    /// Every minute: the heartbeat, then each polled feed.
    static func beat(now: Date = .now) {
        JSONFile.save(AppAlive(at: now), to: SharedFiles.url(.alive))
        for kind in placed { feeds[kind]?.poll?() }
    }

    /// Starts `kind`'s feed once; false for kinds that aren't app-fed.
    static func start(_ kind: String) -> Bool {
        guard let feed = feeds[kind] else { return false }
        guard placed.insert(kind).inserted else { return true }
        feed.start()
        feed.poll?()
        return true
    }

    /// Quitting: app-fed widgets switch to "Open SuperDock" now rather than at their next refresh.
    static func appWillQuit() {
        do {
            try FileManager.default.removeItem(at: SharedFiles.url(.alive))
        } catch {
            log.error("Couldn't remove the heartbeat: \(error)")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// `superdock://open?path=`: only paths a widget was shown.
    static func open(_ path: String) {
        let stack = JSONFile.load(StackFile.self, from: SharedFiles.url(.stack))
        let apps = JSONFile.load(AppsFile.self, from: SharedFiles.url(.apps))
        guard OpenablePaths.contains(path, stack: stack, apps: apps) else {
            return log.error("Ignored an open link for a path no widget showed: \(path, privacy: .private)")
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }
}
```

- [ ] **Step 9: A one-minute tick.** In `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`, replace the `// ponytail: a widget added between checks…` line, the doc comment under it and `watchPlacedWidgets()` with:

```swift
    // ponytail: never unsubscribes after a widget is removed; the services and feeds it started run until quit.

    /// Every minute: SuperDock's heartbeat and app-fed data (DesktopWidgetFeeds), then which widgets are placed, so a
    /// newly placed widget's service or feed starts within a minute.
    static func watchPlacedWidgets() {
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: AppAlive.interval, repeats: true) { _ in
            MainActor.assumeIsolated { tick() }
        }
    }

    private static func tick() {
        DesktopWidgetFeeds.beat()
        checkPlacedWidgets()
    }
```

In `subscribe(to:)`, replace `default: continue` with `default: guard DesktopWidgetFeeds.start(kind) else { continue }`.

- [ ] **Step 10: Launch and quit.** In `AppDelegate`:
- In `application(_:open:)`, add the arm `case let .openPath(path): DesktopWidgetFeeds.open(path)`.
- In `applicationWillTerminate`, add `DesktopWidgetFeeds.appWillQuit()` after `DockReplacement.standard.restore()`.

- [ ] **Step 11: Build, run all tests, check manually.**
Run: `xcodegen generate`, the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 127 tests.
Manual check:
1. Launch the Debug app. Run `cat ~/Library/Application\ Support/SuperDock/Widgets/alive.json`, and again a minute later. Expected: the `at` value moves on.
2. Quit SuperDock. Expected: `alive.json` is gone.
3. Run `open 'superdock://open?path=%2Fetc%2Fpasswd'` with SuperDock running. Expected: nothing opens, and `/usr/bin/log show --last 1m --predicate 'subsystem == "dev.superdock.SuperDock"'` shows "Ignored an open link…".

Lint every file created or changed in this task. Expected: no output.

---

### Task 9: CPU, Memory and Network (3 app-fed widgets)

**Files:**
- Create: `SuperDock/DesktopWidgets/SystemHistoryRecorder.swift`
- Modify: `SuperDock/Services/SystemStatsService.swift`, `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `SuperDockWidgets/DesktopSystem.swift`, `SuperDockWidgets/SuperDockWidgets.swift`

**Interfaces:**
- Consumes: Task 8's `SystemHistory`, `AppFed`, `AppFedView`, feeds table; bar views `CPUTileView(usage:history:clusters:)`, `MemoryTileView(memory:)`, `NetworkTileView(download:upload:downloadHistory:uploadHistory:)`.
- Produces:
  - `SystemStatsService.MemoryPressure: String`
  - `SystemHistory.memory: SystemStatsService.Memory?`
  - `SystemHistoryRecorder.sample(now:)`
  - Three `*DesktopWidget`s
- Budget: the widgets re-read hourly, and the recorder reloads them at most hourly. That's about 48 reloads a day each, inside the budget (Global Constraints). So the graphs are up to an hour behind; spec §5 hoped for about 30 minutes.

- [ ] **Step 1: Memory pressure the file can carry.** In `SuperDock/Services/SystemStatsService.swift`, change `enum MemoryPressure { case normal, warning, critical }` to `enum MemoryPressure: String { case normal, warning, critical }`, and add at the end of the file:

```swift
extension SystemHistory {
    /// The latest memory reading, as the bar's Memory tile takes it.
    var memory: SystemStatsService.Memory? {
        guard let memoryUsed, let memoryTotal else { return nil }
        let pressure = memoryPressure.flatMap(SystemStatsService.MemoryPressure.init(rawValue:)) ?? .normal
        return SystemStatsService.Memory(used: memoryUsed, total: memoryTotal, pressure: pressure)
    }
}
```

- [ ] **Step 2: Write `SuperDock/DesktopWidgets/SystemHistoryRecorder.swift`**

```swift
import Foundation

/// Feeds the CPU, Memory and Network desktop widgets. Once a minute it borrows the bar's sampler for a few seconds (CPU
/// and network are deltas between two samples 2 s apart) and appends to the last hour. Starts empty each launch, so an
/// old hour never passes for today's.
@MainActor
enum SystemHistoryRecorder {
    private static let metrics: [SystemStatsService.Metric] = [.cpu, .memory, .network]
    private static var history = SystemHistory()
    private static var lastSample = Date.distantPast

    /// Three kinds poll this each minute; the first one samples.
    static func sample(now: Date = .now) {
        guard now.timeIntervalSince(lastSample) > 50 else { return }
        lastSample = now
        let stats = SystemStatsService.shared
        metrics.forEach(stats.subscribe)
        Task {
            defer { metrics.forEach(stats.unsubscribe) }
            do {
                try await Task.sleep(for: .seconds(4.5))   // two sampler ticks
            } catch {
                return   // only cancelled at quit
            }
            history.append(cpu: stats.cpuUsage, download: stats.download, upload: stats.upload)
            history.memoryUsed = stats.memory?.used
            history.memoryTotal = stats.memory?.total
            history.memoryPressure = stats.memory?.pressure.rawValue
            JSONFile.save(history, to: SharedFiles.url(.systemHistory))
            for kind in [DesktopWidgetKind.cpu, DesktopWidgetKind.memory, DesktopWidgetKind.network] {
                DesktopWidgetReloads.reload(kind, minimumGap: 3600)
            }
        }
    }
}
```

- [ ] **Step 3: Feed them.** In `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, replace `private static let feeds: [String: Feed] = [:]` with:

```swift
    private static let feeds: [String: Feed] = [
        DesktopWidgetKind.cpu: Feed(poll: { SystemHistoryRecorder.sample() }),
        DesktopWidgetKind.memory: Feed(poll: { SystemHistoryRecorder.sample() }),
        DesktopWidgetKind.network: Feed(poll: { SystemHistoryRecorder.sample() })
    ]
```

- [ ] **Step 4: The widgets.** Append to `SuperDockWidgets/DesktopSystem.swift`:

```swift
struct CPUDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.cpu, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: AppFed.ready(SystemHistory.sample), read: SystemReads.history)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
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
            ThemedWidgetView(entry: entry) { data, _ in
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
            ThemedWidgetView(entry: entry) { data, _ in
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
```

In `SuperDockWidgets.swift`, add after `ThermalDesktopWidget()`:

```swift
        CPUDesktopWidget()
        MemoryDesktopWidget()
        NetworkDesktopWidget()
```

- [ ] **Step 5: Build, run all tests, check manually.**
Run the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 127 tests.
Manual check (Debug app running, widgets-only mode, so no bar tile samples the CPU):
1. Place CPU, Memory and Network. Expected: a skeleton for under a minute, then values, with the chart filling in over the hour.
2. Activity Monitor → SuperDock. Expected: idle CPU, apart from a brief blip once a minute.
3. Quit SuperDock. Expected: within seconds, all three show "Open SuperDock"; clicking one launches SuperDock, and values return within a minute.

Lint `SuperDock/DesktopWidgets/SystemHistoryRecorder.swift SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift SuperDock/Services/SystemStatsService.swift SuperDockWidgets/DesktopSystem.swift`. Expected: no output.

---

### Task 10: Now Playing (1 app-fed widget with commands)

**Files:**
- Create: `SuperDock/DesktopWidgets/NowPlayingFeed.swift`, `SuperDockWidgets/DesktopMedia.swift`
- Modify:
  - `SuperDock/Widgets/Controls/NowPlayingView.swift`, `SuperDock/Services/NowPlayingService.swift`, `SuperDock/Widgets/Controls/ControlWidgets.swift`, `SuperDock/DesignSystem/ArchetypesContent.swift`
  - `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `SuperDock/App/AppDelegate.swift`, `project.yml`, `SuperDockWidgets/SuperDockWidgets.swift`

**Interfaces:**
- Consumes: Task 8's `NowPlayingFile`, `AppFed`, `SendCommandIntent`, feeds; Task 7's `keepObserving`.
- Produces:
  - `enum MediaCommand: String { playPause, next, previous }`, with `NowPlayingService.Command` kept as a typealias
  - `NowPlayingView(track:action:)`
  - `NowPlayingTrack.timing(position:duration:isPlaying:at:)`
  - `MediaTile.onPlayPause/onNext/onPrevious: TileAction`
  - `NowPlayingFeed.start()`
  - `DesktopWidgetFeeds.registerCommands()`, with the `nowPlaying` command
  - `NowPlayingDesktopWidget`
- Budget: `NowPlayingFeed` reloads at most once every 3 minutes, the spec's §9 fallback. A button tap shows its own result: `SendCommandIntent` waits for `now-playing.json` to change before WidgetKit's automatic reload. Task 15 measures the real budget.

- [ ] **Step 1: A command type the extension knows.** In `SuperDock/Widgets/Controls/NowPlayingView.swift`:
- Add above `struct NowPlayingTrack`:

```swift
/// What a Now Playing button asks the player to do.
enum MediaCommand: String, CaseIterable, Sendable {
    case playPause, next, previous
}
```

- In `NowPlayingView`, replace `var send: (NowPlayingService.Command) -> Void = { _ in }` with `var action: (MediaCommand) -> TileAction = { _ in .run {} }`, and replace `onPlayPause: { send(.playPause) }, onNext: { send(.next) }, onPrevious: { send(.previous) })` with `onPlayPause: action(.playPause), onNext: action(.next), onPrevious: action(.previous))`.
- Add at the end of the file:

```swift
extension NowPlayingTrack {
    /// Progress and "2:08 / 4:12" at `date`, run forward from where playback was at `position.date`.
    static func timing(position: (seconds: Double, date: Date)?, duration: Double?, isPlaying: Bool,
                       at date: Date) -> (progress: Double?, time: String?) {
        guard let position, let duration, duration > 0 else { return (nil, nil) }
        let elapsed = position.seconds + (isPlaying ? date.timeIntervalSince(position.date) : 0)
        let clamped = min(max(elapsed, 0), duration)
        return (clamped / duration, "\(clock(clamped)) / \(clock(duration))")
    }

    private static func clock(_ seconds: Double) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }
}
```

In `SuperDock/Services/NowPlayingService.swift`, replace the whole `enum Command { … }` (with its `keyType`) with `typealias Command = MediaCommand`, and add at the end of the file:

```swift
extension MediaCommand {
    /// NX_KEYTYPE_* values from IOKit's ev_keymap.h.
    var keyType: Int {
        switch self {
        case .playPause: 16
        case .next: 17
        case .previous: 18
        }
    }
}
```

In `SuperDock/DesignSystem/ArchetypesContent.swift` `MediaTile`, change the three `() -> Void = {}` properties to `var onPlayPause: TileAction = .run {}`, `var onNext: TileAction = .run {}` and `var onPrevious: TileAction = .run {}`. In its buttons, change `action: .run(onPlayPause)` → `action: onPlayPause`, `action: .run(onNext)` → `action: onNext` and `action: .run(onPrevious)` → `action: onPrevious`.

In `SuperDock/Widgets/Controls/ControlWidgets.swift` `NowPlayingTile`:
- Change both `NowPlayingView(…, send: service.send)` calls to end with `action: { command in .run { service.send(command) } })`.
- Replace `model(_:at:)` and delete `clock(_:)`:

```swift
    private func model(_ track: NowPlayingService.Track, at date: Date) -> NowPlayingTrack {
        let timing = NowPlayingTrack.timing(position: service.position.map { (seconds: $0.seconds, date: $0.date) },
                                            duration: track.duration, isPlaying: track.isPlaying, at: date)
        return NowPlayingTrack(
            title: track.title, artist: track.artist, album: track.album, isPlaying: track.isPlaying,
            artwork: service.artwork.map { Image(nsImage: $0) },
            art: service.artworkColors.isEmpty ? NowPlayingTrack.fallbackArt : service.artworkColors.map { Color(nsColor: $0) },
            progress: timing.progress, time: timing.time)
    }
```

In `project.yml`, add `- SuperDock/Widgets/Controls/NowPlayingView.swift` to the `SuperDockWidgets` sources, after `ControlViews.swift`.

- [ ] **Step 2: Write `SuperDock/DesktopWidgets/NowPlayingFeed.swift`**

```swift
import AppKit
import SwiftUI
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Feeds the Now Playing widget: what's playing, written whenever the track, play state, position or artwork changes.
@MainActor
enum NowPlayingFeed {
    private static var lastFile: NowPlayingFile?
    private static var lastArtwork: NSImage?

    static func start() {
        NowPlayingService.shared.subscribe()
        keepObserving({ file() }) { file in write(file) }
    }

    private static func file() -> NowPlayingFile {
        let service = NowPlayingService.shared
        guard let track = service.track else { return NowPlayingFile() }
        return NowPlayingFile(track: NowPlayingFile.Track(
            title: track.title, artist: track.artist, album: track.album, isPlaying: track.isPlaying,
            duration: track.duration, position: service.position?.seconds, positionDate: service.position?.date,
            art: service.artworkColors.compactMap { Color(nsColor: $0).hexString }, hasArtwork: service.artwork != nil))
    }

    private static func write(_ file: NowPlayingFile) {
        let artwork = NowPlayingService.shared.artwork
        let artworkChanged = artwork !== lastArtwork
        if artworkChanged {
            lastArtwork = artwork
            if let artwork { saveArtwork(artwork) }
        }
        guard file != lastFile || artworkChanged else { return }
        lastFile = file
        JSONFile.save(file, to: SharedFiles.url(.nowPlaying))
        // ponytail: one reload per 3 minutes at most (spec §9 fallback); Task 15 measures what the budget really allows.
        DesktopWidgetReloads.reload(DesktopWidgetKind.nowPlaying, minimumGap: 180)
    }

    private static func saveArtwork(_ image: NSImage) {
        guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
              let jpeg = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.8]) else {
            return log.error("Couldn't encode the artwork for the Now Playing widget")
        }
        do {
            try FileManager.default.createDirectory(at: SharedFiles.images, withIntermediateDirectories: true)
            try jpeg.write(to: SharedFiles.images.appending(path: "artwork.jpg"), options: .atomic)
        } catch {
            log.error("Couldn't save the artwork for the Now Playing widget: \(error)")
        }
    }
}
```

- [ ] **Step 3: Feed and commands.** In `DesktopWidgetFeeds.swift`:
- Add to the `feeds` literal: `DesktopWidgetKind.nowPlaying: Feed(start: { NowPlayingFeed.start() }),`
- Add after `start(_:)`:

```swift
    /// Handlers for desktop-widget buttons. AppDelegate calls this before `CommandInbox.shared.start()`.
    static func registerCommands() {
        let inbox = CommandInbox.shared
        inbox.handle("nowPlaying") { command in
            guard let media = MediaCommand(rawValue: command.args["value"] ?? "") else { return }
            NowPlayingService.shared.send(media)
        }
    }
```

In `AppDelegate.applicationDidFinishLaunching`, add `DesktopWidgetFeeds.registerCommands()` on the line before the comment `// Last, so every feature has registered its command handlers first.`

- [ ] **Step 4: Write `SuperDockWidgets/DesktopMedia.swift`**

```swift
import AppIntents
import AppKit
import SwiftUI
import WidgetKit

// Now Playing, Quick Actions and Wi-Fi need SuperDock: it knows what's playing (MediaRemote isn't reachable from the
// sandbox) and runs what their buttons ask (SendCommandIntent → CommandInbox).

struct NowPlayingValue {
    var track: NowPlayingFile.Track?
    var artwork: NSImage?

    static var sample: NowPlayingValue {
        NowPlayingValue(track: NowPlayingFile.Track(title: "Night Drive", artist: "Sora Vale", album: "Low Tide",
                                                    isPlaying: true, duration: 252, position: 84, positionDate: .now,
                                                    art: ["#3B2A6B", "#C2547A"], hasArtwork: false))
    }
}

struct NowPlayingDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.nowPlaying, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: MediaReads.sampleNowPlaying, read: MediaReads.nowPlaying)) { entry in
            ThemedWidgetView(entry: entry) { data, date in
                AppFedView(data: data) { value in
                    NowPlayingView(track: value.track.map { MediaReads.track($0, artwork: value.artwork, at: date) },
                                   action: { .intent(SendCommandIntent("nowPlaying", value: $0.rawValue, result: .nowPlaying)) })
                }
            }
        }
        .configurationDisplayName("Now Playing")
        .description("What's playing in any app, with play/pause and skip. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

enum MediaReads {
    static var sampleNowPlaying: AppFed<NowPlayingValue> { .ready(NowPlayingValue.sample) }

    /// While playing: a minute at a time for the next hour, so the progress bar moves. A track change reloads it sooner
    /// (NowPlayingFeed).
    static func nowPlaying(now: Date) -> [(date: Date, value: AppFed<NowPlayingValue>)] {
        let data = AppFed.read(.nowPlaying, as: NowPlayingFile.self, now: now).map { file in
            let artwork = file.track?.hasArtwork == true ? NSImage(contentsOf: SharedFiles.images.appending(path: "artwork.jpg")) : nil
            return NowPlayingValue(track: file.track, artwork: artwork)
        }
        guard case let .ready(value) = data, value.track?.isPlaying == true else { return data.entries(from: now, after: 60) }
        return EntryDates.minutes(from: now, count: 60).map { ($0, data) }
    }

    static func track(_ track: NowPlayingFile.Track, artwork: NSImage?, at date: Date) -> NowPlayingTrack {
        let position = track.position.flatMap { seconds in track.positionDate.map { (seconds: seconds, date: $0) } }
        let timing = NowPlayingTrack.timing(position: position, duration: track.duration, isPlaying: track.isPlaying, at: date)
        return NowPlayingTrack(title: track.title, artist: track.artist, album: track.album, isPlaying: track.isPlaying,
                               artwork: artwork.map { Image(nsImage: $0) },
                               art: track.art.isEmpty ? NowPlayingTrack.fallbackArt : track.art.compactMap(Color.init(hex:)),
                               progress: timing.progress, time: timing.time)
    }
}
```

In `SuperDockWidgets.swift`, add `NowPlayingDesktopWidget()` after `NetworkDesktopWidget()`.

- [ ] **Step 5: Build, run all tests, check manually.**
Run: `xcodegen generate`, the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 127 tests.
Manual check (Debug app running):
1. Play something in Music or Spotify, then place Now Playing (medium). Expected: title, artist and artwork; the progress bar moves once a minute.
2. Tap pause. Expected: the player pauses, and the widget shows the play icon within about 2 seconds.
3. Tap next. Expected: the next track plays, and the widget shows it within about 2 seconds.
4. Skip tracks in the player itself, three times within a minute. Expected: the widget catches up within 3 minutes.
5. The bar's Now Playing tile still works.
6. Quit SuperDock. Expected: "Open SuperDock".

Lint every file changed in this task. Expected: no output.

---

### Task 11: Quick Actions and Wi-Fi (2 widgets with commands)

**Files:**
- Create: `SuperDock/Widgets/Controls/QuickAction.swift` (moved out of `ControlWidgets.swift`)
- Modify: `SuperDock/Widgets/Controls/ControlWidgets.swift`, `SuperDock/Widgets/Controls/ControlViews.swift`, `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `SuperDockWidgets/DesktopMedia.swift`, `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`

**Interfaces:**
- Consumes: Task 10's `registerCommands`; Task 8's `AppFed`, `SendCommandIntent`, `WiFiFile`.
- Produces:
  - `QuickAction` in its own file, compiled into both targets, and `QuickAction: AppEnum` in the extension
  - `QuickActionsView.Item.action: TileAction`, `WiFiView.toggle: TileAction`
  - Commands `quickAction` (value: a `QuickAction` raw value) and `wifi.toggle`
  - `QuickActionsDesktopWidget` and `WiFiDesktopWidget`
- Known limits:
  - Lock Screen sends ⌃⌘Q through `CGEvent`, which needs Accessibility. In widgets-only mode that may not be granted, so Lock Screen does nothing until it is.
  - The "on" state of Show/Hide Hidden Files can't be read from the sandbox, so its button never lights on the desktop.

- [ ] **Step 1: Move `QuickAction`.** Create `SuperDock/Widgets/Controls/QuickAction.swift` with these lines, followed by the whole `enum QuickAction { … }` cut unchanged from `ControlWidgets.swift`:

```swift
import AppKit
import Carbon.HIToolbox
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "quick-actions")
```

In `ControlWidgets.swift`, delete `import Carbon.HIToolbox`, `import os`, the `private let log = …` line and the `// MARK: - Quick Actions` enum you just moved. Add `- SuperDock/Widgets/Controls/QuickAction.swift` to the `SuperDockWidgets` sources in `project.yml`, after `NowPlayingView.swift`.

- [ ] **Step 2: Buttons that take intents.** In `SuperDock/Widgets/Controls/ControlViews.swift`:
- In `QuickActionsView.Item`, change `var action: () -> Void = {}` to `var action: TileAction = .run {}`, and in its button change `action: .run(item.action)` to `action: item.action`.
- In `WiFiView`, change `var toggle: () -> Void = {}` to `var toggle: TileAction = .run {}`, and `Button(action: toggle) {` to `TileActionButton(action: toggle) {`.

In `ControlWidgets.swift`, `QuickActionsTile.body` becomes:

```swift
        QuickActionsView(items: actions.map { action in
            QuickActionsView.Item(id: action.rawValue, symbol: action.symbol, label: action.title,
                                  isOn: lit.contains(action), action: .run {
                action.run()
                lit = QuickAction.lit()
            })
        })
        // Dark Mode can change elsewhere while the tile is hidden.
        .onAppear { lit = QuickAction.lit() }
```

and `WiFiTile.body` becomes:

```swift
        WiFiView(isOn: isOn, toggle: .run {
            guard let isOn else { return }
            WiFiControl.setPower(!isOn)
            self.isOn = WiFiControl.isOn
        })
        .onAppear { isOn = WiFiControl.isOn }
```

- [ ] **Step 3: Feed and commands.** In `DesktopWidgetFeeds.swift`:
- Add to the `feeds` literal: `DesktopWidgetKind.wifi: Feed(poll: { writeWiFi() }),`
- Add after `private static var placed`: `private static var lastWiFi: WiFiFile?`
- Add these handlers at the end of `registerCommands()`:

```swift
        inbox.handle("quickAction") { command in
            QuickAction(rawValue: command.args["value"] ?? "")?.run()
        }
        inbox.handle("wifi.toggle") { _ in
            if let isOn = WiFiControl.isOn { WiFiControl.setPower(!isOn) }
            writeWiFi()
        }
```

- Add before `appWillQuit()`:

```swift
    /// Wi-Fi on or off, polled each minute and straight after a widget toggle.
    private static func writeWiFi() {
        let file = WiFiFile(isOn: WiFiControl.isOn)
        guard file != lastWiFi else { return }
        lastWiFi = file
        JSONFile.save(file, to: SharedFiles.url(.wifi))
        DesktopWidgetReloads.reload(DesktopWidgetKind.wifi, minimumGap: 600)
    }
```

- [ ] **Step 4: The widgets.** Append to `SuperDockWidgets/DesktopMedia.swift`:

```swift
extension QuickAction: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Action"
    static let caseDisplayRepresentations: [QuickAction: DisplayRepresentation] = [
        .lock: "Lock Screen", .sleepDisplays: "Sleep Displays", .screenshot: "Screenshot", .emptyTrash: "Empty Trash",
        .hiddenFiles: "Show/Hide Hidden Files", .darkMode: "Toggle Dark Mode"
    ]
}

struct QuickActionsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Quick Actions"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Actions", default: [.lock, .screenshot, .darkMode]) var actions: [QuickAction]
}

struct QuickActionsValue {
    var actions: [QuickAction]
    var lit: Set<QuickAction>
}

struct QuickActionsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.quickActions, intent: QuickActionsWidgetIntent.self,
                               provider: ThemedProvider(sample: MediaReads.sampleQuickActions, read: MediaReads.quickActions)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                AppFedView(data: data) { value in
                    QuickActionsView(items: value.actions.map { action in
                        QuickActionsView.Item(id: action.rawValue, symbol: action.symbol, label: action.title,
                                              isOn: value.lit.contains(action),
                                              action: .intent(SendCommandIntent("quickAction", value: action.rawValue)))
                    })
                }
            }
        }
        .configurationDisplayName("Quick Actions")
        .description("Lock, screenshot, Dark Mode and more. Pick them in Edit Widget. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WiFiDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.wifi, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: AppFed.ready(WiFiFile(isOn: true)), read: MediaReads.wifi)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                AppFedView(data: data) { file in
                    WiFiView(isOn: file.isOn, toggle: .intent(SendCommandIntent("wifi.toggle", result: .wifi)))
                }
            }
        }
        .configurationDisplayName("Wi-Fi")
        .description("Turn Wi-Fi on or off. Needs SuperDock running.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

extension MediaReads {
    static var sampleQuickActions: AppFed<QuickActionsValue> {
        .ready(QuickActionsValue(actions: [.lock, .screenshot, .darkMode], lit: [.darkMode]))
    }

    /// Not a file: the buttons only need SuperDock running to work.
    static func quickActions(_ intent: QuickActionsWidgetIntent, now: Date) -> [(date: Date, value: AppFed<QuickActionsValue>)] {
        let data: AppFed<QuickActionsValue> = AppAlive.isRunning(at: now)
            ? .ready(QuickActionsValue(actions: intent.actions, lit: QuickAction.lit()))
            : .closed
        return data.entries(from: now, after: 30)
    }

    static func wifi(now: Date) -> [(date: Date, value: AppFed<WiFiFile>)] {
        AppFed.read(.wifi, as: WiFiFile.self, now: now).entries(from: now, after: 30)
    }
}
```

In `SuperDockWidgets.swift`, add after `NowPlayingDesktopWidget()`:

```swift
        QuickActionsDesktopWidget()
        WiFiDesktopWidget()
```

- [ ] **Step 5: Build, run all tests, check manually.**
Run: `xcodegen generate`, the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 127 tests.
Manual check (Debug app running):
1. Place Quick Actions (medium) and Wi-Fi.
2. Tap Screenshot. Expected: Screenshot.app opens.
3. Tap Toggle Dark Mode. Expected: the first time, macOS asks to let SuperDock control System Events; after that, the appearance flips.
4. Tap Wi-Fi. Expected: Wi-Fi turns off and the widget shows it within about 2 seconds. Tap again: it turns back on.
5. In Edit Widget, set Quick Actions to Sleep Displays only. Expected: one button.
6. Quit SuperDock. Expected: both widgets show "Open SuperDock", with no buttons.
7. The bar's Quick Actions and Wi-Fi tiles still work.

Lint every file changed in this task. Expected: no output.

---

### Task 12: Folder / Smart Stack and App Launcher (2 app-fed widgets with file links)

**Files:**
- Create: `SuperDock/Widgets/Files/StackFace.swift` (moved), `SuperDock/Widgets/Files/AppLauncherView.swift`, `SuperDock/DesktopWidgets/FilesFeed.swift`, `SuperDockWidgets/DesktopFiles.swift`
- Modify: `SuperDock/Widgets/Files/StackWidget.swift`, `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`

**Interfaces:**
- Consumes:
  - Task 8's `StackFile`, `StackWants`, `AppsFile`, `SuperDockLink.openPath` (checked by `DesktopWidgetFeeds.open`)
  - the bar's `StackContents.snapshot(_:)` and `StackContents.folder(_:)`
  - `AppStrip.shared.items`
- Produces:
  - `StackFace`, `StackFan` and `FileThumbnail` in their own file, compiled into both targets
  - `LauncherApp { name, icon, action }` and `AppLauncherView(apps:)`
  - `FilesFeed.writeStacks(now:)` and `.writeApps()`
  - `StackDesktopWidget` and `AppLauncherDesktopWidget`
- Privacy: the app reads only the stacks a placed widget asked for (`stack-wants.json`), so placing a Downloads stack never prompts for the Desktop folder, where screenshots usually live (hard rule 7).

- [ ] **Step 1: Move the stack face.** Create `SuperDock/Widgets/Files/StackFace.swift` with `import SwiftUI`, followed by `struct StackFace`, `struct StackFan` and `struct FileThumbnail`, cut unchanged from `StackWidget.swift`. In `project.yml`, add `- SuperDock/Widgets/Files/StackFace.swift` and `- SuperDock/Widgets/Files/AppLauncherView.swift` to the `SuperDockWidgets` sources, after `QuickAction.swift`.

- [ ] **Step 2: Write `SuperDock/Widgets/Files/AppLauncherView.swift`**

```swift
import AppKit
import SwiftUI

/// One app on the App Launcher widget.
struct LauncherApp {
    var name: String
    var icon: NSImage?
    var action: TileAction
}

/// App Launcher (desktop only): the apps pinned in your Dock, two rows of four. Each opens through SuperDock.
struct AppLauncherView: View {
    @Environment(\.tile) private var tile
    var apps: [LauncherApp]

    var body: some View {
        if apps.isEmpty {
            TileStateView(state: .empty(title: String(localized: "No apps"), detail: String(localized: "Pin apps in your Dock")))
        } else {
            Grid(horizontalSpacing: 10 * tile.scale, verticalSpacing: 8 * tile.scale) {
                ForEach(0..<2, id: \.self) { row in
                    GridRow {
                        ForEach(0..<4, id: \.self) { column in
                            let index = row * 4 + column
                            if apps.indices.contains(index) { cell(apps[index]) } else { Color.clear }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func cell(_ app: LauncherApp) -> some View {
        TileActionButton(action: app.action) {
            Group {
                if let icon = app.icon {
                    Image(nsImage: icon).resizable().scaledToFit()
                } else {
                    RoundedRectangle(cornerRadius: 8 * tile.scale, style: .continuous).fill(tile.surface.chipFill)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .help(app.name)
        .accessibilityLabel(app.name)
    }
}
```

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/FilesFeed.swift`**

```swift
import AppKit
import ImageIO
import QuickLookThumbnailing
import UniformTypeIdentifiers
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Feeds Folder/Smart Stack and App Launcher: the newest files of each stack a placed widget asked for (with
/// thumbnails) and the apps pinned in the Dock (with icons). Polled each minute; written only when something changed.
@MainActor
enum FilesFeed {
    private static var lastStacks: StackFile?
    private static var lastApps: AppsFile?
    private static var reading = false

    static func writeStacks(now: Date = .now) {
        guard !reading else { return }   // Recent Files' Spotlight query can outlast a minute on a busy disk
        let wants = JSONFile.load(StackWants.self, from: SharedFiles.url(.stackWants)) ?? [:]
        let asked = StackFile.Source.allCases.filter { wants[$0.rawValue].map { now.timeIntervalSince($0) < 86_400 } ?? false }
        reading = true
        Task {
            defer { reading = false }
            var file = StackFile()
            for source in asked {
                file.stacks[source.rawValue] = await read(source)
            }
            guard file != lastStacks else { return }
            for (key, stack) in file.stacks where stack.newest != lastStacks?.stacks[key]?.newest {
                await writeThumbnails(stack.newest, prefix: "stack-\(key)")
            }
            lastStacks = file
            JSONFile.save(file, to: SharedFiles.url(.stack))
            DesktopWidgetReloads.reload(DesktopWidgetKind.stack, minimumGap: 600)
        }
    }

    static func writeApps() {
        let pinned = AppStrip.shared.items.filter(\.isPinned).prefix(8).map(\.url)
        let file = AppsFile(apps: pinned.enumerated().map { index, url in
            AppsFile.App(name: FileManager.default.displayName(atPath: url.path), path: url.path, icon: "app-\(index).png")
        })
        guard file != lastApps else { return }
        lastApps = file
        for (index, url) in pinned.enumerated() {
            if let image = icon(for: url.path) { savePNG(image, as: "app-\(index).png") }
        }
        JSONFile.save(file, to: SharedFiles.url(.apps))
        DesktopWidgetReloads.reload(DesktopWidgetKind.apps, minimumGap: 600)
    }

    private static func read(_ source: StackFile.Source) async -> StackFile.Stack {
        let bar: StackWidget.Source = switch source {
        case .downloads: .downloads
        case .screenshots: .screenshots
        case .recent: .recent
        }
        do {
            let snapshot = try await Task.detached(priority: .utility) { try StackContents.snapshot(bar) }.value
            return StackFile.Stack(title: bar.title, folder: StackContents.folder(bar)?.path, total: snapshot.total,
                                   newestDate: snapshot.newestDate, newest: snapshot.newest.map(\.path))
        } catch {
            log.error("Couldn't read \(bar.title) for the Stack widget: \(error)")
            return StackFile.Stack(title: bar.title, folder: nil, total: 0, newestDate: nil, newest: [], unreadable: true)
        }
    }

    /// Quick Look previews (the file's icon when there's none), as PNGs the widget can load.
    private static func writeThumbnails(_ paths: [String], prefix: String) async {
        for (index, path) in paths.enumerated() {
            let url = URL(fileURLWithPath: path)
            let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 96, height: 96), scale: 2,
                                                       representationTypes: .all)
            let image: CGImage?
            do {
                image = try await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).cgImage
            } catch {
                log.error("No preview for \(url.lastPathComponent): \(error)")
                image = icon(for: path)
            }
            if let image { savePNG(image, as: "\(prefix)-\(index).png") }
        }
    }

    private static func icon(for path: String) -> CGImage? {
        var rect = NSRect(x: 0, y: 0, width: 128, height: 128)
        return NSWorkspace.shared.icon(forFile: path).cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }

    private static func savePNG(_ image: CGImage, as name: String) {
        do {
            try FileManager.default.createDirectory(at: SharedFiles.images, withIntermediateDirectories: true)
        } catch {
            return log.error("Couldn't create the widget images folder: \(error)")
        }
        let url = SharedFiles.images.appending(path: name)
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            return log.error("Couldn't write \(name)")
        }
        CGImageDestinationAddImage(destination, image, nil)
        if !CGImageDestinationFinalize(destination) { log.error("Couldn't write \(name)") }
    }
}
```

Add to the `feeds` literal in `DesktopWidgetFeeds.swift`:

```swift
        DesktopWidgetKind.stack: Feed(poll: { FilesFeed.writeStacks() }),
        DesktopWidgetKind.apps: Feed(poll: { FilesFeed.writeApps() }),
```

- [ ] **Step 4: Write `SuperDockWidgets/DesktopFiles.swift`**

```swift
import AppIntents
import AppKit
import SwiftUI
import WidgetKit

// Folder/Smart Stack and App Launcher: SuperDock lists the files and apps (the sandbox can't read Downloads or the Dock)
// and a click opens through superdock://open?path=, which SuperDock only honours for what it put on a widget.

extension StackFile.Source: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Stack"
    static let caseDisplayRepresentations: [StackFile.Source: DisplayRepresentation] = [
        .downloads: "Downloads", .screenshots: "Screenshots", .recent: "Recent Files"
    ]
}

struct StackWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Stack"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Show", default: .downloads) var source: StackFile.Source
}

struct StackValue {
    var stack: StackFile.Stack
    var thumbnails: [FileThumbnail]
}

struct StackDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.stack, intent: StackWidgetIntent.self,
                               provider: ThemedProvider(sample: FilesReads.sampleStack, read: FilesReads.stack)) { entry in
            ThemedWidgetView(entry: entry) { data, date in
                AppFedView(data: data) { value in StackDesktopFace(value: value, date: date) }
            }
        }
        .configurationDisplayName("Folder / Smart Stack")
        .description("The newest files in Downloads, Screenshots or Recent Files. Click to open. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

private struct StackDesktopFace: View {
    let value: StackValue
    let date: Date

    var body: some View {
        let stack = value.stack
        if stack.unreadable {
            TileStateView(state: .needsPermission(detail: String(localized: "SuperDock can't read \(stack.title)")))
        } else if stack.total == 0 {
            TileStateView(state: .empty(title: stack.title, detail: String(localized: "Nothing here yet")))
        } else {
            StackFace(title: stack.title, thumbnails: value.thumbnails, count: stack.total,
                      newest: stack.newestDate.map { String(localized: "Newest \(ShortAge.text(since: $0, now: date))") })
                .widgetURL(stack.folder.flatMap { SuperDockLink.openPath($0).url } ?? SuperDockLink.app.url)
        }
    }
}

struct AppLauncherDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.apps, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: FilesReads.sampleApps, read: FilesReads.apps)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                AppFedView(data: data) { apps in AppLauncherView(apps: apps) }
            }
        }
        .configurationDisplayName("App Launcher")
        .description("The apps pinned in your Dock. Click one to open it. Needs SuperDock running.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

enum FilesReads {
    static var sampleStack: AppFed<StackValue> {
        .ready(StackValue(stack: StackFile.Stack(title: "Downloads", folder: nil, total: 24, newestDate: .now, newest: []),
                          thumbnails: []))
    }

    static var sampleApps: AppFed<[LauncherApp]> {
        .ready(["Safari", "Mail", "Notes", "Music"].map { LauncherApp(name: $0, icon: nil, action: .run {}) })
    }

    static func stack(_ intent: StackWidgetIntent, now: Date) -> [(date: Date, value: AppFed<StackValue>)] {
        let source = intent.source
        // Tell SuperDock which stack this widget shows, so it only reads folders someone asked for.
        SharedFiles.update(.stackWants, empty: StackWants()) { $0[source.rawValue] = now }
        let data: AppFed<StackValue>
        switch AppFed.read(.stack, as: StackFile.self, now: now) {
        case .closed:
            data = .closed
        case .waiting:
            data = .waiting
        case let .ready(file):
            if let stack = file.stacks[source.rawValue] {
                data = .ready(StackValue(stack: stack, thumbnails: thumbnails(stack.newest, prefix: "stack-\(source.rawValue)")))
            } else {
                data = .waiting   // SuperDock reads a newly asked-for stack within a minute
            }
        }
        return data.entries(from: now, after: 30)
    }

    static func apps(now: Date) -> [(date: Date, value: AppFed<[LauncherApp]>)] {
        AppFed.read(.apps, as: AppsFile.self, now: now).map { file in
            file.apps.compactMap { app in
                SuperDockLink.openPath(app.path).url.map { link in
                    LauncherApp(name: app.name, icon: NSImage(contentsOf: SharedFiles.images.appending(path: app.icon)),
                                action: .link(link))
                }
            }
        }
        .entries(from: now, after: 60)
    }

    private static func thumbnails(_ paths: [String], prefix: String) -> [FileThumbnail] {
        paths.indices.compactMap { index in
            NSImage(contentsOf: SharedFiles.images.appending(path: "\(prefix)-\(index).png")).map {
                FileThumbnail(id: URL(fileURLWithPath: paths[index]), image: Image(nsImage: $0))
            }
        }
    }
}
```

In `SuperDockWidgets.swift`, add after `WiFiDesktopWidget()`:

```swift
        StackDesktopWidget()
        AppLauncherDesktopWidget()
```

- [ ] **Step 5: Build, run all tests, check manually.**
Run: `xcodegen generate`, the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 127 tests.
Manual check (Debug app running):
1. Place a Stack (medium), which shows Downloads by default. Expected: a skeleton for up to a minute (the first time, macOS may ask SuperDock for the Downloads folder), then the fan of the newest files with "N items" and "Newest …".
2. Click it. Expected: Finder opens Downloads.
3. Download a file. Expected: the widget shows it within about a minute plus the reload gap.
4. In Edit Widget, switch to Screenshots. Expected: a skeleton, then Screenshots. Nothing prompts for folders that no widget shows.
5. Place App Launcher. Expected: your Dock's pinned apps, with icons. Click one: it opens.
6. Run `open 'superdock://open?path=%2FApplications%2FCalculator.app'`, where Calculator isn't pinned. Expected: nothing opens.

Lint every file created or changed in this task. Expected: no output.

---

### Task 13: Local Ports and Git Status (2 app-fed widgets)

**Files:**
- Create: `SuperDock/Widgets/Dev/GitStatusView.swift` (moved), `SuperDock/DesktopWidgets/DevFeed.swift`
- Modify:
  - `SuperDock/Widgets/Dev/GitStatusWidget.swift`, `SuperDock/Widgets/Dev/DevWidgets.swift`, `SuperDock/Widgets/Dev/DevParsing.swift`
  - `SuperDock/DesktopWidgets/DesktopWidgetFeeds.swift`, `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift`
  - `SuperDockWidgets/DesktopFunDev.swift`, `SuperDockWidgets/SuperDockWidgets.swift`, `project.yml`

**Interfaces:**
- Consumes: Task 8's `PortsFile`, `AppFed`; Task 6's `DesktopWidgetPrefs.gitRepository`; `runCommand`; `DevParsing`.
- Produces:
  - `GitSnapshot`, `GitPhase` and `GitStatusView` in their own file, now `Codable`
  - `GitPhase.poll(repository:wantsLineCounts:) async -> GitPhase`
  - `PortsView(ports:open:)`, where `open: (DevParsing.ListeningPort) -> TileAction`
  - `DevFeed.writePorts()` and `.writeGit(gap:)`
  - `PortsDesktopWidget` and `GitDesktopWidget`

- [ ] **Step 1: Move the Git view and share its poll.** Create `SuperDock/Widgets/Dev/GitStatusView.swift` with `import SwiftUI`, followed by `struct GitSnapshot`, `enum GitPhase` and `struct GitStatusView`, cut unchanged from `GitStatusWidget.swift`. Then:
- Change `struct GitSnapshot: Equatable` to `struct GitSnapshot: Codable, Equatable`.
- Change `enum GitPhase: Equatable` to `enum GitPhase: Codable, Equatable`.
- In `DevParsing.swift`, change `struct GitStatus: Equatable` and `struct Commit: Equatable` to `Codable, Equatable`.
- Add at the end of `GitStatusView.swift`:

```swift
extension GitPhase {
    /// One poll of `git status`, `git log -1` and, when asked, `git diff --shortstat` for `repository`.
    static func poll(repository: String, wantsLineCounts: Bool) async -> GitPhase {
        let folder = (repository as NSString).lastPathComponent
        guard let output = await runCommand("/usr/bin/git", ["-C", repository, "status", "--porcelain=v1", "-b"]),
              let status = DevParsing.gitStatus(fromPorcelain: output) else { return .notARepo(folder: folder) }
        var snapshot = GitSnapshot(repo: folder, status: status)
        if let log = await runCommand("/usr/bin/git", ["-C", repository, "log", "-1", "--format=\(DevParsing.commitFormat)"]) {
            snapshot.commit = DevParsing.lastCommit(fromLog: log)
        }
        // The diff walks every changed file, so only the size that shows line counts pays for it.
        if wantsLineCounts, let stat = await runCommand("/usr/bin/git", ["-C", repository, "diff", "--shortstat", "HEAD"]) {
            let lines = DevParsing.lineChanges(fromShortstat: stat)
            (snapshot.insertions, snapshot.deletions) = (lines.insertions, lines.deletions)
        }
        return .ready(snapshot)
    }
}
```

In `GitStatusWidget.swift` `GitStatusTile`, replace `phase = await poll()` with `phase = await GitPhase.poll(repository: repository, wantsLineCounts: wantsLineCounts)`, and delete `private func poll()`.

In `project.yml`, add `- SuperDock/Widgets/Dev/GitStatusView.swift` to the `SuperDockWidgets` sources, after `DevParsing.swift`.

- [ ] **Step 2: Port rows that take any action.** In `DevWidgets.swift`:
- In `PortsView`, replace `var onOpen: (DevParsing.ListeningPort) -> Void = { _ in }` with `var open: (DevParsing.ListeningPort) -> TileAction = { _ in .run {} }`.
- In `row(_:)`, replace `Button { onOpen(port) } label: {` with `TileActionButton(action: open(port)) {`.
- In `PortsTile.body`, replace the `PortsView(ports: ports) { port in … }` call with:

```swift
        PortsView(ports: ports, open: { port in
            .run { if let url = URL(string: "http://localhost:\(port.port)") { NSWorkspace.shared.open(url) } }
        })
```

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/DevFeed.swift`**

```swift
import Foundation

/// Feeds Local Ports and Git Status: the app runs `lsof` and `git`, which the sandboxed widget can't.
@MainActor
enum DevFeed {
    private static var lastPorts: PortsFile?
    private static var lastGit: GitPhase?

    static func writePorts() {
        Task {
            // lsof exits non-zero when nothing listens, which runCommand reports as nil.
            let output = await runCommand("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN"])
            let file = PortsFile(ports: output.map(DevParsing.listeningPorts(fromLsof:)) ?? [])
            guard file != lastPorts else { return }
            lastPorts = file
            JSONFile.save(file, to: SharedFiles.url(.ports))
            DesktopWidgetReloads.reload(DesktopWidgetKind.ports, minimumGap: 600)
        }
    }

    /// `gap` is 0 when the user has just picked a repository in Settings.
    static func writeGit(gap: TimeInterval = 600) {
        let prefs = JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()
        Task {
            let phase: GitPhase
            if prefs.gitRepository.isEmpty {
                phase = .chooseRepo
            } else {
                phase = await GitPhase.poll(repository: prefs.gitRepository, wantsLineCounts: false)
            }
            guard phase != lastGit else { return }
            lastGit = phase
            JSONFile.save(phase, to: SharedFiles.url(.git))
            DesktopWidgetReloads.reload(DesktopWidgetKind.git, minimumGap: gap)
        }
    }
}
```

Add to the `feeds` literal in `DesktopWidgetFeeds.swift`:

```swift
        DesktopWidgetKind.ports: Feed(poll: { DevFeed.writePorts() }),
        DesktopWidgetKind.git: Feed(poll: { DevFeed.writeGit() }),
```

In `DesktopWidgetReloads.prefsChanged()`, add `DevFeed.writeGit(gap: 0)` after `WidgetCenter.shared.reloadAllTimelines()`.

- [ ] **Step 4: The widgets.** Append to `SuperDockWidgets/DesktopFunDev.swift`:

```swift
struct PortsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.ports, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: DevReads.samplePorts, read: DevReads.ports)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
                AppFedView(data: data) { file in PortsView(ports: file.ports, open: DevReads.localhost) }
            }
        }
        .configurationDisplayName("Local Ports")
        .description("What's listening on this Mac. Click a port to open it. Needs SuperDock running.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct GitDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.git, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: DevReads.sampleGit, read: DevReads.git)) { entry in
            ThemedWidgetView(entry: entry) { data, date in
                AppFedView(data: data) { phase in GitStatusView(phase: phase, now: date) }
            }
        }
        .configurationDisplayName("Git Status")
        .description("Branch, changes and last commit for the repository set in SuperDock Settings → Appearance.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

enum DevReads {
    static var samplePorts: AppFed<PortsFile> {
        .ready(PortsFile(ports: [.init(port: 3000, process: "node"), .init(port: 5173, process: "vite"),
                                 .init(port: 8080, process: "java")]))
    }

    static var sampleGit: AppFed<GitPhase> {
        .ready(.ready(GitSnapshot(repo: "superdock", status: DevParsing.GitStatus(branch: "main", changed: 3, ahead: 1, behind: 0))))
    }

    static func ports(now: Date) -> [(date: Date, value: AppFed<PortsFile>)] {
        AppFed.read(.ports, as: PortsFile.self, now: now).entries(from: now, after: 30)
    }

    static func git(now: Date) -> [(date: Date, value: AppFed<GitPhase>)] {
        AppFed.read(.git, as: GitPhase.self, now: now).entries(from: now, after: 30)
    }

    /// A port opens through SuperDock, the only app a widget can open.
    static func localhost(_ port: DevParsing.ListeningPort) -> TileAction {
        guard let target = URL(string: "http://localhost:\(port.port)"), let link = SuperDockLink.open(target).url else {
            return .run {}
        }
        return .link(link)
    }
}
```

In `SuperDockWidgets.swift`, add after `AppLauncherDesktopWidget()`:

```swift
        PortsDesktopWidget()
        GitDesktopWidget()
```

- [ ] **Step 5: Build, run all tests, check manually.**
Run: `xcodegen generate`, the build command, then the full test command. Expected: `BUILD SUCCEEDED`; `TEST SUCCEEDED`, 127 tests.
Manual check (Debug app running):
1. Start a dev server (`python3 -m http.server 8765`) and place Local Ports. Expected: `:8765 Python` within about a minute. Click it: the browser opens `http://localhost:8765`.
2. Place Git Status. Expected: "Choose a repo".
3. Settings → Appearance → Desktop widget data → Choose Folder…, and pick this repository. Expected: within seconds the branch, changes and last commit appear.
4. The bar's Ports and Git tiles still work.

Lint every file created or changed in this task. Expected: no output.

---

### Task 14: Gallery sheet for review

**Files:**
- Modify: `SuperDock/Settings/DesktopWidgetSettings.swift`, `SuperDock/DesignSystem/GalleryRenderer.swift`

**Interfaces:**
- Consumes: every view above, at desktop sizes through `DesktopWidgetPreview`; `WeatherSamples`; `SystemHistory.sample`.
- Produces: `GallerySheets.desktopPorts`, rendered as `sheet-desktop-ports.png` by `-renderGallery`. This is spec §8's visual review, against `design/mockups` and the bar's own sheets.

- [ ] **Step 1: The sheet.** In `SuperDock/Settings/DesktopWidgetSettings.swift`, inside the existing `#if DEBUG` block and after `private struct DesktopWidgetsSheet { … }`, add:

```swift
extension GallerySheets {
    /// `-renderGallery`: every ported desktop widget at its sizes, dark then light, and the app-fed states.
    @MainActor static var desktopPorts: AnyView? { AnyView(DesktopPortsSheet()) }
}

private struct DesktopPortsSheet: View {
    private let now = Date(timeIntervalSince1970: 1_796_220_000)   // a fixed afternoon, so renders are repeatable
    private let battery = SystemStatsService.Battery(level: 0.72, isCharging: false, isOnPower: false, minutesRemaining: 312,
                                                     minutesToFull: nil)
    private let disk = SystemStatsService.Disk(available: 212_000_000_000, total: 494_000_000_000, purgeable: 18_000_000_000,
                                               name: "Macintosh HD")

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            ForEach([true, false], id: \.self) { isDark in
                VStack(alignment: .leading, spacing: 18) {
                    row("Time") { time(isDark) }
                    row("Productivity") { productivity(isDark) }
                    row("Fun & Dev") { funDev(isDark) }
                    row("Weather") { weather(isDark) }
                    row("System") { system(isDark) }
                    row("Media & controls") { media(isDark) }
                    row("Files & dev") { filesDev(isDark) }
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

    @ViewBuilder private func time(_ isDark: Bool) -> some View {
        widget(isDark) { ClockWidgetView(date: now) }
        widget(isDark, .medium) { ClockWidgetView(date: now) }
        widget(isDark) { WorldClockView(date: now, zone: TimeZone(identifier: "Asia/Tokyo") ?? .gmt, city: "Tokyo") }
        widget(isDark) { AnalogClockView(date: now, showsSeconds: false) }
        widget(isDark) { PeriodProgressView(period: .year, date: now) }
        widget(isDark, .medium) { PeriodProgressView(period: .month, date: now) }
        widget(isDark) { WeekNumberView(week: 49, weeksInYear: 53) }
        widget(isDark, .medium) { MoonPhaseView(phase: MoonPhase(date: now)) }
        widget(isDark, .wide) { MonthCalendarView(date: now) }
    }

    @ViewBuilder private func productivity(_ isDark: Bool) -> some View {
        widget(isDark) { CountdownFace(label: "Focus", total: 1500, phase: .running(remaining: 754), tint: Palette.coral) }
        widget(isDark) { CountdownFace(label: "Timer", total: 600, phase: .idle, tint: Palette.progress) }
        widget(isDark) { StopwatchFace(elapsed: 84.6, isRunning: true) }
        widget(isDark, .medium) { StopwatchFace(elapsed: 126.2, isRunning: false, lastLap: "Lap 2 · 0:41.3") }
        widget(isDark) { WaterFace(glasses: 5, goal: 8) }
        widget(isDark, .medium) { NoteTile(text: .constant("Call the landlord about the boiler"), isEditable: false) }
        widget(isDark, .medium) {
            TodoListTile(items: [TodoItem(title: "Ship 1.2"), TodoItem(title: "Review PR #212"), TodoItem(title: "Water plants")],
                         allowsAdding: false)
        }
    }

    @ViewBuilder private func funDev(_ isDark: Bool) -> some View {
        widget(isDark) { DieView(face: 5) }
        widget(isDark) { CoinView(heads: true) }
        widget(isDark, .medium) { EightBallView(answer: EightBallWidget.answers[0], asks: 1) }
        widget(isDark, .medium) { UUIDView(value: "3f2b8c1e-9d4a-4e7b-a1c2-5f6e7d8c9b0a", copied: true) }
        widget(isDark) { PasswordView(length: 20, password: nil, copied: false) }
    }

    @ViewBuilder private func weather(_ isDark: Bool) -> some View {
        let report = WeatherSamples.report()
        widget(isDark) { CurrentWeatherView(report: report, city: "Lisbon", now: WeatherSamples.night) }
        widget(isDark, .medium) { CurrentWeatherView(report: report, city: "Lisbon", now: WeatherSamples.night) }
        widget(isDark, .wide) { ForecastView(report: report, unit: .celsius) }
        widget(isDark, .medium) { SunView(report: report, now: WeatherSamples.night) }
        widget(isDark) { WeatherDetailView(metric: .uv, report: report, unit: .celsius) }
    }

    @ViewBuilder private func system(_ isDark: Bool) -> some View {
        let history = SystemHistory.sample
        widget(isDark, .medium) { BatteryTileView(battery: battery) }
        widget(isDark) { DiskTileView(disk: disk) }
        widget(isDark, .medium) { UptimeTileView(boot: now - 3 * 86_400 - 4 * 3600, now: now) }
        widget(isDark) { ThermalTileView(state: .fair) }
        widget(isDark, .medium) { CPUTileView(usage: history.cpu.last, history: history.cpu, clusters: nil) }
        widget(isDark) { MemoryTileView(memory: history.memory) }
        widget(isDark, .medium) {
            NetworkTileView(download: history.download.last, upload: history.upload.last,
                            downloadHistory: history.download, uploadHistory: history.upload)
        }
    }

    @ViewBuilder private func media(_ isDark: Bool) -> some View {
        widget(isDark, .medium) {
            NowPlayingView(track: NowPlayingTrack(title: "Night Drive", artist: "Sora Vale", album: "Low Tide", isPlaying: true,
                                                  art: [Color(rgb: 0x3B2A6B), Color(rgb: 0xC2547A)], progress: 0.33,
                                                  time: "1:24 / 4:12"))
        }
        widget(isDark) { NowPlayingView(track: nil) }
        widget(isDark, .medium) {
            QuickActionsView(items: [QuickAction.lock, .screenshot, .darkMode].map {
                QuickActionsView.Item(id: $0.rawValue, symbol: $0.symbol, label: $0.title, isOn: $0 == .darkMode)
            })
        }
        widget(isDark) { WiFiView(isOn: true) }
    }

    @ViewBuilder private func filesDev(_ isDark: Bool) -> some View {
        widget(isDark) { StackFace(title: "Downloads", thumbnails: [], count: 24) }
        widget(isDark, .medium) { StackFace(title: "Downloads", thumbnails: [], count: 24, newest: "Newest 2m ago") }
        widget(isDark, .medium) {
            AppLauncherView(apps: ["Safari", "Mail", "Notes", "Music", "Xcode"].map { LauncherApp(name: $0, icon: nil, action: .run {}) })
        }
        widget(isDark, .medium) {
            PortsView(ports: [.init(port: 3000, process: "node"), .init(port: 5173, process: "vite"), .init(port: 8080, process: "java")])
        }
        widget(isDark, .medium) {
            GitStatusView(phase: .ready(GitSnapshot(repo: "superdock",
                                                    status: DevParsing.GitStatus(branch: "main", changed: 3, ahead: 1, behind: 0),
                                                    commit: DevParsing.Commit(hash: "f22fe5c", date: now - 720,
                                                                              subject: "Point Homebrew cask"))),
                          now: now)
        }
    }

    @ViewBuilder private var states: some View {
        widget(true) { AppFedView(data: AppFed<Int>.closed) { _ in EmptyView() } }
        widget(true) { AppFedView(data: AppFed<Int>.waiting) { _ in EmptyView() } }
        widget(true) { WeatherNoCityView(detail: String(localized: "In SuperDock Settings → Appearance")) }
        widget(false, .medium) { GitStatusView(phase: .chooseRepo, now: now) }
    }
}
```

In `SuperDock/DesignSystem/GalleryRenderer.swift`, change `("desktop-widgets", GallerySheets.desktopWidgets)` to `("desktop-widgets", GallerySheets.desktopWidgets), ("desktop-ports", GallerySheets.desktopPorts)`.

- [ ] **Step 2: Render and review.**
Run: the build command, then:

```bash
G=/private/tmp/claude-501/-Users-apurvamukherjee-Desktop-code-SuperDoc/gallery; mkdir -p "$G"
build/dd/Build/Products/Debug/SuperDock.app/Contents/MacOS/SuperDock -renderGallery "$G"; echo "exit $?"
open "$G/sheet-desktop-ports.png"
```

Expected: `exit 0`, and every widget is drawn without clipped or overlapping text, in both themes. Compare with the bar tiles in `design/mockups/02-…` and `03-…`. The usual suspects are the `.wide` layouts in a medium widget (Month Calendar, 7-Day): their bar layout assumes a 3:1 strip, and a medium widget is about 2:1. If one is cramped, give that widget `mediumSize: .medium` instead, and note it in the record.

- [ ] **Step 3: Lint** both files. Expected: no output.

---

### Task 15: Part 2 verification

- [ ] **Step 1: Full test run.** Run the full test command. Expected: `TEST SUCCEEDED`, 127 tests: Part 1's 111 plus EntryDates 3, SharedState 4, CountdownAlerts 1, EditorLink 1, WeatherCache 2 and AppFed 5.

- [ ] **Step 2: Whole-repo lint.** Run `swiftlint lint --quiet`. Expected: no output.

- [ ] **Step 3: Every widget, by hand.** With a release-style build (Step 5 explains how to keep `build/dist` safe), place each of the 35 widgets and check:
- it appears in Edit Widgets under SuperDock in the families from the widget table;
- every button works with SuperDock running;
- with SuperDock quit: self-contained widgets still work (Time, Productivity taps, Fun, UUID/Password, Weather, Battery, Disk, Uptime, Thermal), and app-fed ones (CPU, Memory, Network, Now Playing, Quick Actions, Wi-Fi, Stack, App Launcher, Ports, Git) show "Open SuperDock", which launches SuperDock when clicked;
- a custom theme from Settings → Appearance applies to each.

- [ ] **Step 4: Now Playing's reload budget** (spec §9 risk 2). Measure with the release-style build launched normally, not from Xcode. The budget only applies outside a debugger.
1. Place Now Playing (medium) and leave a playlist playing for an hour, with tracks around 3–4 minutes.
2. Meanwhile, record WidgetKit's log:

```bash
/usr/bin/log stream --info --predicate 'process == "chronod" AND eventMessage CONTAINS[c] "superdock"' > /private/tmp/claude-501/-Users-apurvamukherjee-Desktop-code-SuperDoc/chrono.log &
```

3. After the hour, stop it (`kill %1`) and run `grep -ciE "budget|throttl" …/chrono.log`.
Expected: 0, and the widget kept up with track changes, at most about 3 minutes behind. If budget or throttle lines appear, raise `NowPlayingFeed`'s `minimumGap` from 180 to 300, and record that in the spec's §9 spike findings. Either way, add the result there as "2. Now Playing reload budget: …".

- [ ] **Step 5: Release-style build.** `scripts/release.sh` deletes `build/dist` (your 1.1.0 DMG) and rewrites `packaging/homebrew/superdock.rb`, so:

```bash
mv build/dist build/dist-keep
scripts/release.sh 1.2.0-test
git diff --stat packaging/homebrew/superdock.rb    # expect only the version and sha256 lines
git checkout -- packaging/homebrew/superdock.rb
codesign -d --entitlements - build/dist/SuperDock.app/Contents/PlugIns/SuperDockWidgets.appex | grep -E "read-write|network.client"
```

Expected: both entitlements are listed. After Steps 3–4, put the folders back: `mv build/dist build/dist-1.2.0-test && mv build/dist-keep build/dist`.

- [ ] **Step 6: Records.**
- In `docs/superpowers/plans/2026-12-01-desktop-widgets-00-index.md`, set Part 2's status to "Done".
- In `docs/superpowers/desktop-widgets-full-plan.md`, add "§1.5 Part 2 results": the test count, lint output, gallery review notes, the budget measurement, whether Contingency A or B was needed, and the uncommitted files.
- Report all of that to the owner. Then write Part 3 (`…-03-new-widgets.md`) from §9.2 of the full plan, using the interfaces built here: `ThemedIntent`, `TileAction`, `AppFed`, the feeds table, `SendCommandIntent`, `DesktopWidgetPrefs`.

---

## Contingency A: the widget extension can't write the pasteboard

Apply only if Task 5 Step 5 failed. Copying moves into the app, so UUID and Password need SuperDock running. They draw "Open SuperDock" without it, like the other app-fed widgets.

1. In `SuperDockWidgets/DesktopFunDev.swift`, replace `CopyIntent.perform()` with:

```swift
    func perform() async throws -> some IntentResult {
        // The extension can't write the pasteboard, so SuperDock generates, copies and records the value.
        _ = try await SendCommandIntent("clipboard.copy", value: "\(what):\(length)", result: .toys).perform()
        return .result()
    }
```

2. Gate the two reads on the heartbeat. In `FunDevReads`, replace `uuid(now:)` and `copied(_:length:now:)` with:

```swift
    static func uuid(now: Date) -> [(date: Date, value: AppFed<CopyValue>)] {
        copied(.uuid, length: 0, now: now)
    }

    /// "Copied" shows until a minute after the tap. SuperDock does the copying, so it has to be running.
    static func copied(_ toy: Toy, length: Int, now: Date) -> [(date: Date, value: AppFed<CopyValue>)] {
        guard AppAlive.isRunning(at: now) else { return AppFed<CopyValue>.closed.entries(from: now, after: 30) }
        let toys = state
        let value = CopyValue(uuid: toys.uuid, copied: false, length: length)
        guard let copied = toys.copied, copied.toy == toy, now.timeIntervalSince(copied.at) < 60 else {
            return AppFed.ready(value).entries(from: now, after: 30)
        }
        var flash = value
        flash.copied = true
        let clear = copied.at.addingTimeInterval(60)
        return [(now, .ready(flash)), (clear, .ready(value)), (clear.addingTimeInterval(1800), .ready(value))]
    }
```

and in `UUIDDesktopWidget` and `PasswordDesktopWidget`:
- change the samples to `AppFed.ready(CopyValue(uuid: nil, copied: false))`;
- wrap each `Button(intent: CopyIntent(…)) { … }` in `AppFedView(data: data) { value in … }`, renaming the closure's first parameter from `value` to `data`.

3. In `DesktopWidgetFeeds.registerCommands()`, add:

```swift
        inbox.handle("clipboard.copy") { command in
            let parts = (command.args["value"] ?? "").split(separator: ":")
            let toy = parts.first.flatMap { Toy(rawValue: String($0)) } ?? .uuid
            let length = parts.count > 1 ? Int(parts[1]) ?? 20 : 20
            let value = toy == .password ? DevParsing.password(length: length) : UUID().uuidString.lowercased()
            copyToPasteboard(value, concealed: toy == .password)
            SharedFiles.update(.toys, empty: ToyState()) { state in
                if toy == .uuid { state.uuid = value }
                state.copied = ToyState.Copied(toy: toy, at: .now)
            }
        }
```

4. Build, then repeat Task 5 Step 5. Expected: `pbpaste` shows the copied value.

## Contingency B: the widget extension can't read the battery

Apply only if Task 7 Step 5 showed "No battery" on a MacBook. Battery becomes app-fed.

1. In `SuperDock/Services/SystemStatsService.swift`, add `Codable` to `struct Battery` (`: Codable, Equatable`), and add at the end of the file:

```swift
/// What the app writes for the Battery widget when the sandbox can't read IOKit power sources.
struct BatteryFile: Codable, Equatable, Sendable {
    var battery: SystemStatsService.Battery?
}
```

2. Add `case battery = "battery.json"` to `SharedFiles.Name`. In `DesktopWidgetReloads.watchBattery()`, replace the `keepObserving` call with:

```swift
        keepObserving({ SystemStatsService.shared.battery }) { battery in
            JSONFile.save(BatteryFile(battery: battery), to: SharedFiles.url(.battery))
            guard battery?.isOnPower != lastOnPower else { return }
            lastOnPower = battery?.isOnPower
            reload(DesktopWidgetKind.battery, minimumGap: 60)
        }
```

3. In `SuperDockWidgets/DesktopSystem.swift`, make the Battery widget app-fed:
- Change its provider to `ThemedProvider(sample: AppFed.ready(BatteryFile(battery: SystemReads.sampleBattery)), read: SystemReads.battery)`.
- Change its view to `AppFedView(data: data) { file in BatteryTileView(battery: file.battery) }`, with the closure parameter renamed to `data`.
- Replace `SystemReads.battery(now:)` with:

```swift
    static func battery(now: Date) -> [(date: Date, value: AppFed<BatteryFile>)] {
        AppFed.read(.battery, as: BatteryFile.self, now: now).entries(from: now, after: 30)
    }
```

4. Build, then repeat Task 7 Step 5. Expected: the real battery level, and "Open SuperDock" when SuperDock is quit.

---

## Spec coverage (self-review)

| Spec | Where |
|---|---|
| §3.1 shared folder, files | Part 1; this part adds `toys`, `widget-settings`, `weather`, the app-fed files and `Images/` (Tasks 3, 6, 8) |
| §3.2 three kinds of widget | self-contained: Tasks 2–5, 7; fetching: Task 6; app-fed: Tasks 8–13, with the heartbeat in place of per-file `writtenAt` (see the deviations table) |
| §3.2 reloads per kind | `DesktopWidgetReloads.reload` gaps: trackers settle 2 s; battery and thermal 60 s; Now Playing 180 s; Wi-Fi, Stack, Apps, Ports and Git 600 s; system history 3600 s |
| §3.3 commands, `open?url=`, `open?path=` with a membership check | Part 1, plus Tasks 8 (`SendCommandIntent`, `openPath`, `OpenablePaths`), 10, 11 and 12 |
| §3.4 bar state moved into the shared folder | Part 1; Task 3 moves the countdown alerts onto it |
| §3.5 reuse the bar's views; `dev.superdock.<bar id>`; nested bundles if needed | Task 1 (compile-in, kinds); the spike showed a flat bundle is fine |
| §5 the 35 ports | Tasks 2, 4, 5, 6, 7, 9, 10, 11, 12, 13 (widget table above); large sizes deferred (deviations table) |
| §7 errors | Readers fall back to empty or sample values; Weather goes stale or offline; Stack shows "needs access"; app-fed widgets show "Open SuperDock" |
| §8 testing | Unit tests in Tasks 1, 3, 4, 6, 8; gallery in Task 14; manual checks in each task and in Task 15 |
| §9 risk 2, the Now Playing budget | Task 15 Step 4 |
| Outline §9.1 "a timer started from a widget never alerts" | Task 3 (`CountdownAlerts` follows the shared file) |
| Outline §9.1 pasteboard in the sandbox | Task 5 Step 5, with Contingency A |

---

## Execution notes (2026-12-02)

Where the code that landed differs from the text above:

- **`AppEnum` needs `Sendable`, declared in the enum's own file.** `ProgressWidget.Period`, `DiceWidget.Mode`, `WeatherDetailWidget.Metric` and `QuickAction` gained `Sendable` at their declarations. Without it the build fails with "conformance to 'Sendable' must occur in the same source file".
- **`ToyState.Copied.at` → `.date` and `AppAlive.at` → `.date`.** SwiftLint's identifier length rule rejects `at`.
- **`keepObserving(…, onChange: { … })`** is called with the label rather than as a trailing closure (SwiftLint `multiple_closures_with_trailing_closure`).
- **`DesktopTile` paints `TileAppearanceKey` tints** (`SuperDock/DesktopWidgets/DesktopWidgetViews.swift`). Found in the Task 14 gallery: World Clock and Weather draw light text for their sky, and without the sky they were unreadable in light themes.
- **LaunchServices:** after `scripts/release.sh`, run `lsregister -u build/release/Build/Products/Release/SuperDock.app`. Otherwise `superdock://` links can launch that unlaunchable intermediate copy.
