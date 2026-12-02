# Desktop widgets and widgets-only mode: design

Date: 2026-12-01 · Status: approved in brainstorming, awaiting spec review

## 1. Goal

SuperDock can run without its bar, as a set of native macOS desktop widgets (WidgetKit). This spec covers three parts, delivered as one plan:

1. **Widgets-only mode.** The bar turns off; SuperDock stays in the menu bar as the data source and keeps its other features.
2. **Port the bar tiles** to desktop widgets: 35 of the 39 not yet ported.
3. **26 new widgets** for calendar, health, habits, focus, information and devices.

With the 3 desktop widgets that exist today (AI Limits, Coding Agents, Date), SuperDock ends up with **64 desktop widgets**.

### Decisions made in brainstorming

| Question | Decision |
|---|---|
| Phasing | One spec and one plan covering all three parts |
| Health data | macOS has no Health store (`HKHealthStore.isHealthDataAvailable()` is false on macOS 26). Health widgets use **manual logging plus an iPhone Shortcut** that exports to iCloud Drive |
| What runs with the bar off | Clipboard, ⌥Tab, Launchpad, layouts, frozen-app alerts, Dock previews and Limo keep running. Onboarding offers "Desktop widgets only" |
| How widgets write data | **Shared folder** with a read-write sandbox exception. An App Group is ruled out while builds are ad-hoc (no Team ID) |
| New widgets | All 26 in §6 |

### Non-goals

- An iOS app, iPhone widgets, Lock Screen widgets.
- Control Center controls (`ControlWidget`, macOS 26).
- Typing inside a widget (WidgetKit has no text input). Editing happens in SuperDock.
- Moving to an App Group, Keychain sharing or Developer ID. These wait for a paid account; see §9.
- Ports of Unix Time, Volume, Brightness and File Shelf (reasons in §5).

## 2. Constraints

- macOS 14 minimum (hard rule 2). Interactive widgets (`Button(intent:)`, `Toggle(isOn:intent:)`) and `Text(timerInterval:)` are available there.
- The widget extension is sandboxed, as WidgetKit requires. The app is not (hard rule 10).
- Reload budget: each widget gets roughly 40–70 app-triggered reloads a day. Reloads after a widget's own button tap don't count against it. Timeline entries computed ahead of time are free.
- Widgets redraw at most once a minute, apart from `Text(date, style:)`, `Text(timerInterval:)` and `ProgressView(timerInterval:)`, which the system animates.
- Hard rule 4: no network traffic unless a widget that needs it is placed. Hard rule 7: ask for permissions only when they're needed, with an explanation first.

## 3. Architecture

### 3.1 Shared folder

`~/Library/Application Support/SuperDock/Widgets/` is the one place where the app and the widgets exchange data.

- Widget extension entitlements gain:
  - `com.apple.security.temporary-exception.files.home-relative-path.read-write`: `/Library/Application Support/SuperDock/Widgets/`
  - `com.apple.security.network.client`
- The existing read-only exceptions stay as they are.
- One JSON file per kind of data. Both targets compile one shared file, `SharedFiles.swift`, which holds the file names and the `Codable` models and reuses `JSONFile` for loading and saving.
- Writes are atomic (`Data.write(options: .atomic)`). The writer reads, changes and saves.
  `// ponytail: last writer wins on a simultaneous bar and widget tap; use NSFileCoordinator if that ever loses a tap`
- In the app, a `SharedStore` watches the folder (`DispatchSource` on the folder's file descriptor) and republishes changed files to the bar, so a tap on a desktop widget shows up on the bar straight away.

| File | Written by | Contents |
|---|---|---|
| `trackers.json` | app and widget | water (day, count, goal), stopwatch, timers and pomodoro (end dates, session ids) |
| `notes.json`, `todos.json`, `top3.json` | app; widget ticks to-dos | text and items |
| `habits.json`, `mood.json` | widget and app | ticks per date |
| `focus-log.json` | whoever first sees a session end | finished pomodoro sessions (by session id, so each counts once) |
| `health.json` | app (copied from iCloud) | the iPhone export, §6.2 |
| `health-manual.json` | app | sleep and weight you log yourself |
| `now-playing.json` + `artwork.jpg` | app | track, state, position anchor |
| `calendar.json`, `reminders.json` | app | next 48 h of events; reminder lists |
| `contacts.json`, `birthdays.json` | app | favourites (name, id, handles); name + month/day only |
| `system-history.json` | app | 60 one-minute samples for CPU, memory and network |
| `devices.json`, `app-time.json`, `ports.json`, `git.json`, `wifi.json`, `stack.json`, `apps.json`, `shortcuts.json` | app | snapshots for app-fed widgets |
| `weather-location.json`, `keys.json` | app (Settings) | chosen location; optional Finnhub key |
| `Photos/` | app | up to 20 downsized JPEGs (≤ 800 px) |
| `Commands/` | widget | one file per command, §3.3 |

`keys.json` holds a free quote API key in plain text, because the sandboxed widget can't share a Keychain item without a Team ID. Settings says this next to the key field.

### 3.2 Three kinds of widget

1. **Self-contained:** computes from the clock or reads and writes its own files. Works with SuperDock closed.
2. **Fetches its own data:** calls Open-Meteo, Frankfurter, CoinGecko, Finnhub or an RSS feed from the extension, with a timeline policy of `.after(30 min)`. Works with SuperDock closed, but needs app-written config such as the location or key.
3. **App-fed:** the app writes a snapshot and reloads that widget kind through `DesktopWidgetReloads`, rate-limited per kind (default: at most one reload every 10 min, urgent cases every 1 min). Each snapshot carries `writtenAt`. If a snapshot is missing, or more than 2× its kind's expected refresh interval old, the widget shows an **"Open SuperDock"** state: the whole widget is a link to `superdock://` and has no buttons.

`DesktopWidgetReloads.subscribe(to:)` grows a case per app-fed kind, which starts that kind's service while the widget is placed. That reuses the existing 15-minute placed-widget check. The `ponytail:` note there (no unsubscribe on removal) still applies.

### 3.3 Commands (widget → app)

Buttons that need the unsandboxed app (media keys, quick actions, ticking a Reminder, running a Shortcut, calling a contact, opening a file or URL) are `AppIntent`s.
- The intent writes `Commands/<unix-ms>-<uuid>.json` containing `{ "action": "nowPlaying.toggle", "args": {…}, "created": <date> }`.
- The app watches `Commands/`. It runs each file, then deletes it, and processes leftovers at launch.
- Commands older than 60 s are discarded unrun, so a stale play/pause never fires late.
- Opening things: widgets can only open their own app, so links are `superdock://open?url=…`, limited to an allowlist of schemes (https, http, mailto, tel, sms, facetime, facetime-audio, zoommtg, msteams). Opening a file (`?path=…`) arrives with Folder/Smart Stack and App Launcher in Part 2. It opens only paths listed in the app's current `stack.json` or `apps.json`, so a web page can't use the scheme to open arbitrary local files.
- When the app isn't running, app-fed widgets are already in the "Open SuperDock" state (§3.2), so they show no buttons that would silently do nothing.

### 3.4 Moving bar state into the shared folder

The bar's trackers keep their state in `UserDefaults` today: `productivity.water.*`, `productivity.note.*`, `productivity.todo.items`, `productivity.stopwatch.*`, and the `<id>.end` keys of Pomodoro and Timer. At launch, if a shared file is missing and those keys exist, the app writes them into the file once and leaves the keys alone, so an older SuperDock still works. After that, the bar tiles read and write through `SharedStore`, and the bar and desktop always agree.

### 3.5 Code reuse and the bundle

- Desktop widgets draw with the bar's own views. Each ported tile is split into a pure view that takes a `Content` value and a reader that builds `Content`, the same pattern `AILimitsView.Content` already uses. Views and readers go into the extension's `sources` in `project.yml`.
- Every desktop widget uses the existing `ThemedProvider`, `ThemedWidgetIntent` and `ThemedWidgetView`. Widgets with their own settings (countdown date, cities, habits, RSS URL, pairs, contacts, Shortcuts, Reminders list) get a configuration intent that also includes the theme parameter.
- Widget kinds are `dev.superdock.<bar id>` (for example `dev.superdock.productivity.water`), so widgets you've already placed keep working.
- The `WidgetBundle` is built from nested bundles per group with at most 10 widgets each, in case `WidgetBundleBuilder` caps how many widgets one bundle can list.

### 3.6 Permissions

- Calendars (Up Next, Agenda), Reminders, Contacts (Birthdays, Favorite Contacts), Notifications (timers, Break Reminder) and Location for Wi-Fi names are asked for **by the app**, the first time a widget that needs them is found placed.
- Until access is granted, the widget shows **Grant access**, which opens SuperDock's explanation sheet (hard rule 7).
- Settings → Desktop Widgets lists each permission with its state and a button.

## 4. Widgets-only mode

- **Preference:** `bar.visible` (`BarVisibility.key`), default `true`.
- **Where it's set:**
  - the top of Settings → Placement: "Show SuperDock as: Bar beside the Dock / Desktop widgets only". In widgets-only mode the rest of the pane is disabled and a note explains how to add widgets.
  - **Show Bar** in the menu bar menu.
  - onboarding.
- **Turning it off:** `BarController` stays alive and hides its panel. `BarModel.isActive` turns false, which unmounts every tile, so the services behind them unsubscribe. Limo's agent-alert wiring lives in `BarController`, which is why it isn't released. Replacement mode is forced off and `DockReplacement.restore()` runs.
- **Keeps running:** clipboard and the notch shelf, ⌥Tab, Launchpad (⌃⌥⌘L), layouts (⌃⌥⌘P), frozen-app alerts, Dock hover previews, Limo. With no bar, Limo already appears at the bottom centre of the main screen (`LimoController.place(above: nil)`), so no change is needed there.
- **Onboarding:** the placement step gets a third card, "Desktop widgets only". The step order becomes a pure function, `OnboardingStep.sequence(for: mode)`:
  - bar: welcome → placement → accessibility → starter
  - widgets only: welcome → placement → add widgets (a new step with the right-click → Edit Widgets → "SuperDock" illustration)
- **Accessibility:** in widgets-only mode, `Onboarding.showAccessibilityIfNeeded()` doesn't run at launch. Features that need Accessibility ask on first use.

## 5. Ported bar tiles (35)

Sizes: S = small, M = medium, L = large. Kinds follow §3.2. "App-fed" means it needs SuperDock running.

| Group | Widget (bar id) | Sizes | Kind | Desktop notes |
|---|---|---|---|---|
| Time | Clock (`time.clock`) | S M | self | `Text(date, style: .time)` |
| | World Clock (`time.worldClock`) | S M | self | cities from the bar setting, or picked in Edit Widget |
| | Analog Clock (`time.analog`) | S | self | one entry per minute, no second hand |
| | Day/Month/Year Progress (`time.progress`) | S M | self | |
| | Week Number (`time.weekNumber`) | S | self | |
| | Moon Phase (`time.moon`) | S | self | |
| | Month Calendar (`time.monthCalendar`) | S M L | self | L marks days that have events when calendar access is granted |
| Weather | Weather, 7-Day, Sunrise & Sunset, Feels Like/Wind/UV/Rain | S M (7-Day M L) | fetches | `WeatherService` (Open-Meteo) compiled into the extension; location from `weather-location.json` |
| System | Battery (`system.battery`) | S | self | IOKit power sources; app reloads on plug and unplug |
| | Disk (`system.disk`) | S | self | |
| | Uptime (`system.uptime`) | S | self | boot time from `sysctl`, counts up live |
| | Thermal (`system.thermal`) | S | app-fed | reloads on `thermalStateDidChange` |
| | CPU, Memory, Network | S M | app-fed | **Last-hour graph** plus the latest value; app samples once a minute while placed; reloads about every 30 min |
| Media & controls | Now Playing (`media.nowPlaying`) | S M | app-fed + commands | same `NowPlayingView`; progress via `ProgressView(timerInterval:)`; play/pause, next, previous |
| | Quick Actions (`controls.quickActions`) | S M | commands | the bar's actions |
| | Wi-Fi (`controls.wifi`) | S | app-fed | |
| Files | Folder/Smart Stack (`files.stack`) | M L | app-fed | newest files, clicked through `superdock://open?path=` |
| | App Launcher (from `files.launchpad`) | M L | app-fed | pinned apps grid; icons cached as PNGs by the app |
| Productivity | Pomodoro, Timer, Stopwatch | S M | self, interactive | start, pause and reset; live countdown; app sends the "done" alert when running |
| | Water (`productivity.water`) | S M | self, interactive | +1 glass; M shows the last 7 days |
| | Quick Note (`productivity.note`) | S M L | self | click opens the note editor in SuperDock |
| | To-Do (`productivity.todo`) | M L | self, interactive | tick items; adding happens in SuperDock |
| Dev | UUID, Password Generator | S | self, interactive | click copies a fresh value to the clipboard |
| | Local Ports, Git Status | S M | app-fed | the app runs `lsof` and git |
| Fun | Dice/Coin Flip, Magic 8 Ball | S | self, interactive | click to roll again |

**Not ported:**
- Unix Time: a seconds counter that refreshes once a minute is meaningless.
- Volume and Brightness: widgets have no sliders, and Control Center already has both.
- File Shelf: widgets can't accept dropped files.

## 6. New widgets (26)

### 6.1 List

| Group | Widget | Sizes | Kind | Behaviour |
|---|---|---|---|---|
| Calendar & time | Up Next | S M | app-fed | next event, live countdown, location; **Join** for Zoom, Meet and Teams links found in the event's URL, location or notes |
| | Agenda | M L | app-fed | today and tomorrow |
| | Reminders | M L | app-fed + commands | pick a list in Edit Widget; ticking sends `reminders.complete` |
| | Countdown | S | self | title and date in Edit Widget |
| | Birthdays | S M | app-fed | next 5; only name and month/day are stored |
| | Time-Zone Planner | M | self | you and up to 3 zones as 24 h bars, with working hours shaded |
| Health & habits | Steps | S | iPhone export | ring against a goal set in SuperDock |
| | Sleep | S M | export + manual | last night; M shows a 7-night bar chart |
| | Heart Rate | S | iPhone export | resting HR and its 7-day trend |
| | Activity | S M | iPhone export | active energy, exercise minutes, stand hours |
| | Weight | S M | export + manual | 30-day trend line |
| | Mood | S M | self, interactive | 5 faces; M shows the week |
| | Habits | M | self, interactive | up to 4 habits named in Edit Widget; tick today; streak counts |
| | Break Reminder | S | self + app alert | countdown to the next 20-20-20 or stand break (interval in Edit Widget); skip button; the app sends the alert |
| Focus | Top 3 Today | S M | self, interactive | resets daily; edited from the menu bar |
| | Focus Stats | S M | self | from `focus-log.json` |
| | App Time Today | M | app-fed | time per frontmost app; pauses after 2 min idle and while locked; kept 30 days; stays on the Mac |
| | Shortcuts Launcher | S M | commands | up to 6 Shortcuts picked from `shortcuts.json`; the app runs `shortcuts run` |
| | Favorite Contacts | S M | app-fed + commands | call, FaceTime and message through `tel:`, `facetime:` and `sms:` |
| Info | Headlines | M L | fetches | RSS URL or Hacker News preset; `XMLParser`; click opens through SuperDock |
| | Currency Rates | S M | fetches | Frankfurter (ECB, no key); pairs in Edit Widget |
| | Air Quality | S | fetches | Open-Meteo air quality (US/EU AQI); pollen shown only where returned (Europe) |
| | Quote of the Day | S M | self | a list of 365 public-domain quotes shipped with the app, picked by day of year |
| | Stocks & Crypto | S M | fetches | crypto from CoinGecko (no key); stocks from Finnhub with the user's free key in `keys.json`, and "Add a free key in SuperDock" when there isn't one |
| | Photo Frame | S M L | app-fed | folder picked in Settings; rotates hourly through timeline entries |
| Devices | Device Batteries | S M | app-fed | HID devices from `ioreg` (`BatteryPercent`); AirPods from `system_profiler SPBluetoothDataType -json`, at most every 10 min |

### 6.2 iPhone health export

- **On the iPhone:** a Shortcut built from the steps in `docs/iphone-health-shortcut.md` runs Find Health Samples and saves a dictionary to **iCloud Drive/SuperDock/health.json**, overwriting the old file. An iPhone Personal Automation runs it (for example every few hours, or when charging).
- **File format:** flat, because Shortcuts handles nested data badly:

```json
{
  "version": 1,
  "exportedAt": "2026-12-01T09:00:00+05:30",
  "stepsToday": 5234,
  "activeEnergyKcalToday": 420,
  "exerciseMinutesToday": 22,
  "standHoursToday": 8,
  "sleepHoursLast7": [7.2, 6.8, 7.5, 6.1, 8.0, 7.1, 6.9],
  "restingHeartRateLast7": [58, 57, 59, 60, 58, 57, 56],
  "weightKgLast30": [71.4, 71.2]
}
```

- **On the Mac:** the app reads `~/Library/Mobile Documents/com~apple~CloudDocs/SuperDock/health.json`, calling `startDownloadingUbiquitousItem` if the file isn't downloaded yet. It checks `version` and copies the data into the shared folder.
- **Handling bad data:** unknown keys are ignored; a missing key hides that metric.
- **Freshness:** every health widget shows "as of 9:00". Manual sleep and weight entries win over the export for the same date.

## 7. Error handling

- Readers never crash on bad files. A missing or corrupt file makes the widget fall back to its empty or sample state and logs through `Logger` in the app. Widgets don't throw out of timeline providers.
- Network failures keep the last good value (cached in the timeline entry), show its age, and retry at the next timeline refresh.
- A command that fails is deleted and logged. The app shows a Limo message only for failures you caused directly (for example, a Shortcut that's missing).
- Permission denied: the widget shows **Grant access**, never an empty widget that looks broken.
- Any app-fed widget whose snapshot is too old shows "Open SuperDock" (§3.2).

## 8. Testing

**Unit tests** (Swift Testing; pure-logic files compiled into `SuperDockTests` as today):
- Shared-file `Codable` round trips, and tolerance of unknown and missing keys.
- Migrating `UserDefaults` into the shared folder.
- Command expiry and ordering.
- `health.json` parsing, and manual entries overriding the export.
- Streak and week calculations (Habits, Mood, Water, Focus Stats).
- Detecting Join links (Zoom, Meet, Teams).
- Time-zone overlap maths.
- RSS parsing (RSS 2.0 and Atom fixtures).
- Staleness rules per kind.
- `OnboardingStep.sequence(for:)`.
- Widgets-only mode forcing replacement off.

**Visual review:** `GalleryRenderer` renders every desktop widget in every size and theme to PNGs for review against `design/mockups`.

**Manual checklist (run before release):**
- Place each widget.
- Tap every button with SuperDock running and with it quit.
- Revoke each permission.
- Unplug the network.
- Leave Now Playing running for an hour of track skips.

**Every milestone:** `xcodebuild test` and SwiftLint pass.

## 9. Risks and the first task

The plan starts with a **throwaway spike** that settles three risks before anything is built on them:

1. **Read-write exception inside a read-only one.** Can the extension write `…/SuperDock/Widgets/` when its parent folder is read-only to it? Fallback: move the shared folder outside the read-only path (for example `~/Library/Application Support/SuperDock Widgets/`).
2. **Now Playing reload budget.** Measure how many app-triggered reloads macOS 26 allows a widget with WidgetKit developer mode off. Fallback: reload only on track change, at most once every 3 min; the progress bar animates on its own; taps on the widget's own buttons refresh it for free.
3. **64 kinds in one extension.** Confirm the nested `WidgetBundle`s register and that the widget gallery stays usable.

Later, outside this spec: with a Developer ID, move the shared folder to an App Group and the key into a shared Keychain item.

### Spike findings (2026-12-02)

1. Read-write exception inside a read-only one: works. With `~/Library/Application Support/SuperDock/` present, the sandboxed tool printed `RW-CHILD: write OK` (it created `Widgets/` itself) and `RO-PARENT: write blocked (expected)`. With `SuperDock/` missing it failed (`NSCocoaErrorDomain 513`, "Operation not permitted"): the sandbox can't create the read-only parent. Shared folder: `~/Library/Application Support/SuperDock/Widgets/` (no fallback). Consequence: the app creates the folder at launch (`SharedMigration.run`), and widget writes must log and carry on when it's missing (a widget placed before SuperDock's first launch).
2. Now Playing reload budget: measured in Part 2's Now Playing task.
3. 64 widgets in one flat bundle: compiles (`swiftc -typecheck -target arm64-apple-macos14.0`, exit 0, Xcode 27.0). Bundle shape: flat is allowed; Part 2 may still group per section for readability. Gallery usability with 64 kinds is checked when Part 2 places them.

## 10. Order of work (one plan)

1. Spike (§9), with its findings written into this spec.
2. Plumbing: shared folder and `SharedStore`, entitlements, command channel, "Open SuperDock" state, migration, reload policy per kind, permissions flow.
3. Widgets-only mode (§4).
4. Ports by group (§5): time → productivity → fun/dev → weather → system → media/controls → files.
5. New widgets by group (§6): focus → habits/mood → calendar → info → health → devices.
6. Docs:
   - `docs/desktop-widgets.md`
   - `docs/iphone-health-shortcut.md`
   - README section
   - release notes for 1.2, mentioning the Dock crash-recovery fix
