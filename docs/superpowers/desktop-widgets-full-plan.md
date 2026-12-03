# SuperDock: Desktop Widgets, Full Planning Record

Everything decided and planned on 2026-12-01, in one file, so work can continue from here with no other context. It covers: the Dock incident that started the session and its fix; every product decision and the reasons for it; the research; the codebase facts the later parts depend on; the approved design spec; the implementation plan; and how to resume.

| | |
|---|---|
| Date | 2026-12-01 |
| Status | Part 1 **implemented 2026-12-02** (inline), all automated checks pass, **uncommitted**; UI checks pending (§1.4). Dock fix done, **uncommitted** |
| Next action | Part 4 done and 1.2.0 released 2026-12-02. Open: build the iPhone health Shortcut on a device and correct the guide (Part 4 Task 2 Step 5); UI checks in §1.4–§1.6 |
| Working copies | `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md`, `docs/superpowers/plans/2026-12-01-desktop-widgets-00-index.md`, `docs/superpowers/plans/2026-12-01-desktop-widgets-01-foundation.md`. §6–§8 below are verbatim copies of these as of today. If you edit one, keep the other in step, or delete the split files and treat this file as the only source |

---

## 1. Status

### 1.1 Done

- **Dock incident fixed in code** (§2): 7/7 `DockReplacementTests` pass (2 new), and SwiftLint reports nothing on the changed files.
- **Your Mac's Dock restored.** The `autohide` and `autohide-delay` keys in `com.apple.dock` were deleted, which means macOS defaults: always visible. Your original values were lost because SuperDock's restore file was already gone. If you used auto-hide, turn it back on in System Settings → Desktop & Dock.
- **The leftover SuperDock widget-extension process was killed** (it was the only SuperDock process still running).
- **Design approved:** all four sections (architecture, widgets-only mode, ports, new widgets), keeping all 26 new widgets.
- **Plan:** the index and Part 1 (foundation) are written in full. Parts 2–4 are written one at a time, each after the part before it lands (see §7 for why).

### 1.2 Not done (stale as of 2026-12-02: Parts 1–4 are done and committed; see §1.4–§1.7)

- Part 1 hasn't started. The open question is how to run it (§10.1).
- Part 2 is implemented (2026-12-02); see §1.5. It differs from the spec in six places, listed at its top (no large sizes; one heartbeat instead of per-file `writtenAt`; Weather/Git settings in `widget-settings.json`; and others). The plans for Parts 3 and 4 are still outlines (§9).
- Nothing is committed. The owner's rule is never commit unless asked.

### 1.4 Part 1 results (2026-12-02)

- **Tests:** 111/111 pass (94 before + 17 new: SharedFiles 5, FolderWatcher 1, SharedMigration 2, WidgetCommand 3, SuperDockLink 2, WidgetsOnlyMode 4). `swiftlint lint --quiet` on the whole repo prints nothing.
- **Spike:** see spec §9 findings. The read-write exception works, but only once `~/Library/Application Support/SuperDock/` exists; the app creates it at launch (checked: a Debug launch created `Widgets/` with the three files and `Commands/`). A flat 64-widget bundle compiles.
- **Checked by running the app:** `superdock://` launches the closed app; a `file://` target is refused and logged (`application(_:open:)` receives links, so the Apple Event fallback isn't needed); `scripts/release.sh 1.2.0-test` builds, the dist appex carries the read-write and network entitlements, and the dist app launches and quits cleanly with no crash report.
- **Deviations from the plan text:**
  - `Countdown.start`'s notification completion is marked `@Sendable`: the UserNotifications header doesn't annotate it, so under `@MainActor` it would inherit main-actor isolation and trap when called off the main queue.
  - `BarController.hideBar()` always calls `updateActivity()`: `BarModel.isActive` starts true, and a widgets-only launch never shows the panel, so the plan's `guard panel.isVisible` would have left tiles mounted.
  - The placement copy is a multi-line string (the plan's one-liner was 147 characters, over the lint limit).
  - Added a widgets-only row to the Debug onboarding gallery (`OnboardingGallery.swift`) for visual review; rendered and checked.
- **`release.sh` side effects to know:** it `rm -rf`s `build/dist` (your 1.1.0 DMG lives there) and rewrites `packaging/homebrew/superdock.rb`. For the test build, `build/dist` was moved aside and restored, the test output kept in `build/dist-1.2.0-test/`, and the cask reverted.
- **Pre-existing log noise (not Part 1):** each launch logs `Could not find an intent with identifier ThemedWidgetIntent` from `DesktopWidgetReloads`' `getCurrentConfigurations`; the intent type exists only in the extension. **Won't fix (2026-12-02):** `siriactionsd` logs it (61 times in 24 h) and nothing breaks; that call is what starts the feeds for placed widgets, so it stays.
- **UI checks still to do (need a person at the screen):**
  1. Water tile on the bar: tap twice → `trackers.json` shows `"count" : 2` for today; edit it to 5 → the bar shows 5 within a second.
  2. Menu bar → untick **Show Bar**: the bar goes, CPU settles, ⌥Tab still works; Settings → Placement shows "Desktop widgets only" with the rest greyed out; tick it again → bar returns. With "Replace the system Dock" on, unticking **Show Bar** brings the system Dock back.
  3. Onboarding (`defaults delete dev.superdock.SuperDock onboarding.done; defaults delete dev.superdock.SuperDock bar.visible`): pick **Widgets** → 3 dots → "Put me on your desktop" → Finish shows no Accessibility prompt and no bar. Picking **Right** gives the old 4-step flow.
  4. The placed AI Limits, Coding Agents and Date desktop widgets still render, and Edit Widget lists themes.

### 1.5 Part 2 results (2026-12-02)

- **Tests:** 127/127 pass (111 + EntryDates 3, SharedState 4, CountdownAlerts 1, EditorLink 1, WeatherCache 2, AppFed 5). `swiftlint lint --quiet` on the whole repo prints nothing.
- **35 widgets** are registered in the bundle (38 counting AI Limits, Agents and Date), built in the families from the widget table at the top of the Part 2 plan.
- **Gallery:** `-renderGallery` → `sheet-desktop-ports.png` renders every port in dark and light. That review found one bug, fixed: `DesktopTile` never painted the bar's `tileTint`, so World Clock and Weather were unreadable in light themes. It now paints the tint, so the note paper, the "Copied" green and the art wash show as on the bar. The wide layouts (Month Calendar, 7-Day) fit a medium widget, so `mediumSize: .wide` stays.
- **Checked by running the app:** the heartbeat (`alive.json`) is written at launch and removed on quit; `superdock://open?path=/etc/passwd` is refused and logged; the ad-hoc release build signs, its appex carries the read-write and network entitlements, and it launches and quits cleanly.
- **Found and fixed while verifying:** two crash reports (11:01 and 11:45) were `superdock://` links routed to `build/release/…/SuperDock.app`. That's the intermediate release copy, which dies at launch on Sparkle's library check, before any SuperDock code runs (no Dock risk). It had been registered with LaunchServices. Unregistered with `lsregister -u`; re-run that after any `scripts/release.sh`.
- **Differences from the plan text** (the plan's "Execution notes" lists them): enums used as Edit Widget choices are declared `Sendable` where they're defined (`AppEnum` requires it, and Swift won't add `Sendable` from another file); `ToyState.Copied.at` and `AppAlive.at` became `.date` (identifier length lint); `keepObserving` calls use an explicit `onChange:` label (lint); the `DesktopTile` tint fix above.
- **Not done (needs a person at the screen):**
  1. Place each of the 35 widgets and tap every button with SuperDock running and quit (Part 2 plan Task 15 Step 3, plus each task's manual check).
  2. Task 5 Step 5, pasteboard from the widget: if `pbpaste` doesn't change after tapping UUID or Password, apply Contingency A.
  3. Task 7 Step 5, battery on a MacBook: if it shows "No battery", apply Contingency B.
  4. Task 15 Step 4, the Now Playing reload budget: an hour of music with `chronod` logging. Record the result in spec §9.
  5. Bar regressions to glance at: Timer/Pomodoro notification (now via `CountdownAlerts`), Stopwatch/To-Do/Quick Actions/Wi-Fi/Now Playing/Ports buttons (now `TileAction`), weather tiles (now `WeatherStateView`).
- **Build folders:** `build/dist` is untouched (1.1.0). The Part 2 release-style build is in `build/dist-1.2.0-part2/`; Part 1's is in `build/dist-1.2.0-test/`.

### 1.6 Part 3 results (2026-12-02)

- **Tests:** 158/158 pass (Part 2's 127 + Permission 2, Calendar 4, DayCountAndZone 2, PersonalLog 4, Focus 3, AppsAndPeople 3, InfoParsing 4, QuoteAndMarket 3, Health 3, Device 3). `swiftlint lint --quiet` on the whole repo prints nothing.
- **26 new widgets** are registered (64 in the bundle), plus Water's medium size, the permissions flow (`PermissionCenter`, Grant access, Settings → Appearance → Desktop widget permissions), and Settings sections for favorite contacts, the Finnhub key, health and the photo folder.
- **Gallery:** `-renderGallery` → `sheet-desktop-new.png` renders every new widget in dark and light, plus the states. The review found and fixed:
  - Photo Frame didn't reach the widget's edges.
  - Headlines (medium) overflowed with 4 rows; it now shows 3.
  - Weight's change read "−700.0 g"; it now shows kg or lb by region.
  - Weight and heart-rate trends drew flat, because `AreaChart` starts at zero; they now zoom to their range.
  - Break Reminder's off state lost its "Tap to start".
  - Two labels were truncated.
- **Release-style build:** succeeds. The app carries `personal-information.calendars` and `.addressbook`; the appex keeps read-write and network; the three usage strings are in Info.plist. The cask was reverted, and the intermediate `build/release` copy was unregistered with `lsregister -u`.
- **Differences from the plan text** (the plan's "Execution notes" lists them):
  - `Permissions.swift` → `WidgetPermissions.swift` (it clashed with `SuperDock/App/Permissions.swift`).
  - Suite `TimeMathTests` → `DayCountAndZoneTests` (that name was taken).
  - `TimeZonesDesktopWidget.defaults` is `nonisolated`.
  - `workingSpans` builds its range only when it's non-empty (it trapped).
  - `SuperDockLink.init` reads plain hosts from a table (complexity lint).
  - `ContactsFile.links` returns a struct (tuple lint).
  - `healthWidget` is `@MainActor`.
  - The Bluetooth report types moved to file level, and `symbol(for:)` became a table (lint).
  - `PhotosFeed.extensions` is `nonisolated`.
  - `DesktopNewGallery.swift` is inside `#if DEBUG`, like the other gallery code.
- **Not done (needs a person at the screen):**
  1. Place each of the 26 widgets (Part 3 plan Task 13 Step 3, plus each task's manual check), including the macOS prompts for Calendars, Reminders and Contacts and Grant access after revoking each.
  2. Network off: the cached values with an amber "as of".
  3. The privacy check of the shared folder (Task 13 Step 4), once widgets have written their files.
  4. Break Reminder's notification firing, and a finished Pomodoro appearing in Focus Stats.
- **Build folders:** `build/dist` is untouched (1.1.0). Part 3's release-style build is in `build/dist-1.2.0-part3/`.

### 1.7 Part 4 results (2026-12-02)

- **Released:** v1.2.0 is on GitHub (unsigned, ad-hoc; `SuperDock-1.2.0.dmg`), and its checksum is in `packaging/homebrew/superdock.rb`. Docs for all 64 widgets, the iPhone health Shortcut guide and the 1.2 release notes are committed.
- **Tests:** 158/158 pass; `swiftlint lint --quiet` prints nothing.
- **Shipped without a Sparkle key**, so 1.2.0 never checks for updates; the cask no longer claims `auto_updates`.
- **What's left:** `docs/superpowers/plans/2026-12-02-after-1.2.0.md` (install, UI checks, the iPhone Shortcut, cleanup, a possible 1.2.1).

### 1.3 Uncommitted files (stale as of 2026-12-02: everything below is committed)

| File | Change |
|---|---|
| `SuperDock/Dock/AppStrip.swift` | Dock fix: no defaults write while the shared instance is being created |
| `SuperDock/Dock/DockReplacement.swift` | Dock fix: `reconcile(enabled:) -> Bool` restores the Dock and turns the mode off after a crash |
| `SuperDock/App/AppDelegate.swift` | Dock fix: saves the result of `reconcile` |
| `SuperDockTests/Phase7Tests.swift` | Dock fix: 2 new tests, 1 updated |
| `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md` | new: the spec |
| `docs/superpowers/plans/2026-12-01-desktop-widgets-00-index.md` | new: plan index |
| `docs/superpowers/plans/2026-12-01-desktop-widgets-01-foundation.md` | new: Part 1 plan |
| `docs/superpowers/desktop-widgets-full-plan.md` | new: this file |

Outside the repo, the assistant's memory (`~/.claude/projects/…/memory/widgets-only-direction.md`) records that you want SuperDock as desktop widgets only, with no bar or Dock.

---

## 2. The Dock incident (2026-12-01, about 22:11–22:18 IST)

### 2.1 What happened

| Time | Event | Evidence |
|---|---|---|
| 22:11:52 | An **old 0.1.0 Debug build** was launched from somewhere under `~/Desktop/code/SuperDoc/…` (probably `build/dd/…`, built 2026-11-20), not 1.1.0 | crash reports: `app_version 0.1.0`, `SuperDock.debug.dylib`, `BarController.init(tracker:buddy:)`, which no longer exists in the source |
| 22:13:32 | "Replace the system Dock" was turned on. `apply()` hid the Dock, then the app crashed: `AppStrip.shared` was re-entered during its own initialisation and `dispatch_once` trapped | `SuperDock-2026-12-01-221335.ips`: `AppStrip.pinned.setter → NSNotificationCenter post → BarController observer → layout() → layoutAsDock() → AppStrip.shared` |
| 22:13:44, 22:13:54, 22:17:38 | Relaunches died about 0.15 s in, with `os_unfair_lock` recursion in SwiftUI text metrics (old build; no SuperDock frames on the stack). Replacement mode was still on, so each launch hid the Dock again first | `…221345.ips`, `…221354.ips`, `…221740.ips` |
| about 22:16 | Reboot | `uptime 140` in the 22:18:07 report |
| 22:17:57, 22:18:07 | `build/release/Build/Products/Release/SuperDock.app` (1.1.0) **couldn't launch at all**. dyld refused `Sparkle.framework`: "different Team IDs", because hardened runtime plus ad-hoc signing fails library validation | `…221757.ips`, `…221807.ips` |
| afterwards | No Dock (`autohide=1`, `autohide-delay=1000`), and no SuperDock menu bar icon to switch it back | `defaults read com.apple.dock` |

**`build/release/…` is unlaunchable by design.** It's the intermediate xcodebuild output. `scripts/release.sh` copies it to `build/dist/` and re-signs it inside-out without hardened runtime for ad-hoc builds. **Run `build/dist/SuperDock.app` or the DMG**, never `build/release/…`.

**Unknown:** what deleted `~/Library/Preferences/dev.superdock.SuperDock.plist` and `~/Library/Application Support/SuperDock/dock-replaced.json` (the restore file). Both were already gone when this session started. One plausible cause is the Homebrew cask's `zap`: it trashes both paths and never restores the Dock. See the follow-ups in §2.4.

### 2.2 Root causes in the current source

1. `AppStrip.init()` wrote `dock.pinnedApps` to `UserDefaults` while `AppStrip.shared` was still being created. `UserDefaults.didChangeNotification` is delivered synchronously on the main thread, and `BarController`'s observer calls `layout()` → `layoutAsDock()` → `AppStrip.shared` again, which crashes. This happens the first time replacement mode is used.
2. After a crash with replacement mode on, `DockReplacement.reconcile(enabled: true)` hid the Dock again at the next launch. A crash at launch therefore left the user with no Dock and no menu bar icon.

### 2.3 Fix (uncommitted, tested)

- **`AppStrip.swift`:** the `pinned` getter falls back to `DockReplacement.standard.nativePinnedApps()` when the key is unset, and `init` no longer writes anything. The key is first written when the user pins or unpins.
- **`DockReplacement.swift`:** `reconcile(enabled:) -> Bool`. If the restore file exists at launch (the last run died with the Dock hidden, since a clean quit restores it), it calls `restore()` and returns `false`. Otherwise it applies if enabled and returns `enabled`.
- **`AppDelegate.swift`:**

  ```swift
  let replaces = DockReplacement.standard.reconcile(enabled: DockReplacement.isEnabled)
  UserDefaults.standard.set(replaces, forKey: DockReplacement.enabledKey)
  ```

  Part 1 Task 9 changes the argument to `DockReplacement.isEnabled && BarVisibility.isVisible()`.
- **Tests:** `launchAfterCrashWithModeOnRestoresAndTurnsTheModeOff`, `cleanLaunchWithModeOnHidesTheDock`, and `launchAfterCrashWithModeOffRestores` updated. Run with:

  ```bash
  xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd -only-testing:SuperDockTests/DockReplacementTests
  ```

  Result on 2026-12-01: 7 tests, all passed. `swiftlint lint --quiet` on the 4 files printed nothing.

### 2.4 Suggested follow-ups (not done)

- **Unregister stale copies.** About 30 stale `SuperDock.app` copies are registered with LaunchServices (`.claude/worktrees/agent-*/build/dd/…`, scratchpad folders, `build/dd`, `build/Build/…`, `build/release/…`, `/Volumes/SuperDock`), so Spotlight can open an old one. To unregister one:

  ```bash
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u <path>
  ```

  The assistant offered to do this; you haven't answered.
- **Cask `zap`** (`packaging/homebrew/superdock.rb`) trashes the restore file without restoring the Dock. Consider running `defaults delete com.apple.dock autohide-delay; killall Dock` in an `uninstall_postflight` when the restore file exists. **Done 2026-12-03:** an `uninstall script:` restores the saved values (after-1.2.0 plan, D3).
- **The 0.1.0 SwiftUI lock crash** wasn't reproduced on the current source. The reconcile safety net means that even if it happens again, the second launch gives the Dock back.

---

## 3. Decision log

| # | Question | Decision | Why |
|---|---|---|---|
| 1 | Feature request | You want to stop using the Dock and bar, use SuperDock as **native macOS desktop widgets**, convert the bar's widgets, and add 15–30 new ones (water, health, calendar, music with the same UI, quick notes…), **not** more AI or memory widgets | Your request |
| 2 | Classification | Architectural, so the full process: questions → approaches → sectioned design → spec → plan | New subsystem |
| 3 | Phasing: A→B→C, A→C→B, or one big plan | **One big plan** | Your choice. Recorded as one spec; the plan is split into 4 parts written in sequence (§7) so no part contains placeholders |
| 4 | Health data (macOS has no Health store) | **Manual tracking + iPhone Shortcut export** to iCloud Drive | Steps, sleep, heart rate and workouts aren't readable on a Mac; the Shortcut brings them over, hours old at worst |
| 5 | What runs with the bar off | **Widgets + extras**: clipboard, ⌥Tab, Launchpad, Limo alerts stay; onboarding asks "Bar or widgets only?" and skips Accessibility for widgets only | Recommended option, accepted |
| 6 | How widget taps reach SuperDock | **Shared folder** with a read-write sandbox exception | Works with today's ad-hoc builds. An App Group needs a paid Team ID. Links that open the app flash it on every tap and do nothing when it's closed |
| 7 | Section 1: architecture | Approved | — |
| 8 | Section 2: widgets-only mode | Approved | — |
| 9 | Section 3: port 35 of 39 bar tiles; skip Unix Time, Volume, Brightness, File Shelf | Approved | Explained in spec §5 |
| 10 | Section 4: 26 new widgets | **Keep all 26** | — |
| 11 | Corrections after reading the code (folded into the spec) | The bar **hides** and isn't released (`BarModel.isActive=false` unmounts tiles; Limo's alert wiring lives in `BarController`). Limo needs no change (already bottom-centre with no bar). `superdock://open?path=` waits for Part 2 with a snapshot-membership check (security). Water's day key uses the local time zone (the bar used UTC, rolling over at 05:30 IST) | Code reading |
| 12 | How to run Part 1 | **Pending.** Recommendation: inline in one session (the tasks are tightly coupled and context is shared); the alternative is a subagent per task with reviews | §10.1 |

---

## 4. Research (2026-12-01)

- **HealthKit on the Mac:** developers report `HKHealthStore.isHealthDataAvailable()` returns false on macOS 26.6 and 26.6.2, and that Apple ships no Health store on macOS. No Apple document was found confirming or denying this, so treat it as strong field evidence. Sources: [steady #97](https://github.com/jnnabugwu/steady/issues/97), [bridge](https://github.com/narasim-teja/bridge), [HealthKit guide 2026](https://nirmitee.io/blog/apple-health-healthkit-api-integration-guide/).
- **App Groups on macOS** need a `<TeamID>.` prefix outside the App Store. Ad-hoc builds have no Team ID, so the shared-folder approach was chosen instead. Sources: [forum 763093](https://developer.apple.com/forums/thread/763093), [forum 737732](https://developer.apple.com/forums/thread/737732).
- **Interactive widgets:** `Button(intent:)` and `Toggle(isOn:intent:)` on macOS 14+. Intents run in the widget extension's process. Source: [Apple: adding interactivity](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities.md).
- **The market:** desktop-widget apps cluster around sticky notes, to-dos, reminders, calendar/agenda and Pomodoro (DeskWidgets); system stats and photos (WidgetWall); Drafts-style notes. Sources: [DeskWidgets](https://apps.apple.com/us/app/deskwidgets/id6446226257), [SlashGear](https://www.slashgear.com/2315854/macos-widgets-best-every-user-desktop/), [iGeeksBlog](https://www.igeeksblog.com/best-widgets-for-mac/), [Digital Trends](https://digitaltrends.com/computing/i-never-cared-about-mac-desktop-widgets-until-i-found-this-app/).
- **Facts used in the spec:**
  - The reload budget is roughly 40–70 app-triggered reloads per widget per day; taps on a widget's own buttons don't count.
  - Widgets redraw at most once a minute, except `Text(date, style:)`, `Text(timerInterval:)` and `ProgressView(timerInterval:)`, which the system animates.
  - Open-Meteo pollen data covers Europe only.
  - Frankfurter (ECB rates) and CoinGecko (crypto) need no API key. Stocks need a key (Finnhub's free tier).

---

## 5. Codebase facts for Parts 2–4

### 5.1 Project and tooling

- `project.yml` (xcodegen) is the source of truth. `*.xcodeproj/` is gitignored, so run `xcodegen generate` after editing `project.yml`. `SuperDoc.xcodeproj` is a stale extra; use `SuperDock.xcodeproj`.
- **Targets:**
  - `SuperDock`: app; `LSUIElement`; hardened runtime; **not sandboxed** (hard rule 10); Sparkle.
  - `SuperDockWidgets`: app-extension; **sandboxed**; compiles specific app files listed in `project.yml`.
  - `SuperDockTests`: compiles pure-logic files directly, with no host app.
- Deployment target macOS 14.0; `SWIFT_VERSION 6.0`; `MARKETING_VERSION 0.1.0` in `project.yml` (`release.sh` sets the real version).
- **Lint:** `.swiftlint.yml` sets `line_length: 140` and excludes `ai`, `id`, `uv` from identifier-name length checks; nesting is limited to type level 2. SwiftLint also runs as a pre-build script.
- **Tests:** Swift Testing (`@Test`, `#expect`, `#require`). Fixtures are found with `URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "Fixtures")` and live in `SuperDockTests/Fixtures` (`claude-limits.json`, `codex-rollout.jsonl`, `open-meteo-forecast.json`).
- **Release:** `scripts/release.sh <version>` builds into `build/release`, copies to `build/dist/SuperDock.app` with `ditto`, then re-signs inside-out (Sparkle XPCs, Autoupdate, Updater, Sparkle.framework, MediaRemoteAdapter.framework, the widget appex with `SuperDockWidgets/SuperDockWidgets.entitlements`, then the app). Ad-hoc builds get no hardened runtime. It then makes the DMG with dmgbuild, and `--publish` creates a GitHub release.

### 5.2 Desktop widgets today

- `SuperDockWidgets/SuperDockWidgets.swift` (190 lines) holds `@main struct SuperDockWidgets: WidgetBundle` with `AILimitsDesktopWidget`, `AgentsDesktopWidget` and `DateDesktopWidget`.
- **The pattern each widget follows:**

  ```swift
  AppIntentConfiguration(kind: DesktopWidgetKind.x, intent: ThemedWidgetIntent.self,
                         provider: ThemedProvider(sample: <Value>, read: Self.read)) { entry in
      ThemedWidgetView(entry: entry) { value, date in SomeView(...) }
  }
  .configurationDisplayName(...).description(...).supportedFamilies([.systemSmall, .systemMedium]).contentMarginsDisabled()
  nonisolated static func read(now: Date) -> [(date: Date, value: Value)]
  ```

  - `ThemedProvider` uses timeline policy `.atEnd`.
  - `EntryDates.minutes(from:count:)` and `EntryDates.days(from:count:)` build entry dates.
  - Themes come from `ThemedWidgetIntent` with a `theme: ThemeEntity?` parameter, using `ThemeQuery` and `DesktopWidgetTheme`.
  - `ThemedWidgetView` draws `DesktopTile(size:surface:)` with `containerBackground` set to `DesktopThemeBackground`. Outside full colour it uses the `.glassDark` surface.
- `SuperDock/DesktopWidgets/DesktopWidgetTheme.swift`:
  - `DesktopWidgetKind` (`dev.superdock.ai-limits`, `dev.superdock.agents`, `dev.superdock.date`). The existing kinds keep their names; **new kinds use `dev.superdock.<bar id>`**.
  - `DesktopWidgetFiles`: the real home via `getpwuid`, because inside the sandbox `homeDirectoryForCurrentUser` points into the container. Also `support`, `folder` ("Desktop Widgets", for themes), `claudeLimits`, `codexSessions`, `claudeSessions`.
  - A `ponytail:` note: App Group later, once Developer ID signed.
- `SuperDock/DesktopWidgets/DesktopWidgetReloads.swift` (app side):
  - `watchPlacedWidgets()` checks `WidgetCenter.getCurrentConfigurations` now and every 15 min, and `subscribe(to:)` starts the services the placed kinds need. A `ponytail:` note says it never unsubscribes.
  - `reload(kind, minimumGap:)`; `limitsChanged()` uses a 600 s gap; `agentsChanged(urgent:)` uses 60 s or 600 s; `themesChanged()` reloads all.
- Current entitlements (`SuperDockWidgets.entitlements`): sandbox, plus read-only home-relative `/Library/Application Support/SuperDock/`, `/.claude/sessions/` and `/.codex/sessions/`.

### 5.3 Bar widget system

- `SuperWidget` protocol (`SuperDock/Widgets/Core/SuperWidget.swift`): `id`, `name`, `category`, `symbol`, `supportedSizes: [TileSize]`, `usesNetwork`, `Settings: Codable`, `view(size:settings:)`, `settingsView(_:)`.
- `TileSize`: `.compact`, `.medium`, `.wide`, `.large`. Tiles read `@Environment(\.tile)`.
- `WidgetRegistry` (`Core/WidgetRegistry.swift`) lists the 42 built-ins and the JSON plugins (`PluginStore`).
- `WidgetHost` and `BarModel` (`Core/WidgetHost.swift`): `BarModel.isActive=false` unmounts every tile, which unsubscribes services.
- **Bar widgets** (id → file under `SuperDock/Widgets/`):

  | Group | Widgets |
  |---|---|
  | AI (done as desktop) | `ai.limits` AI/AILimitsWidget.swift; `ai.agents` AI/AgentsBoardWidget.swift |
  | Time | `time.clock` Time/ClockWidget.swift; `time.date` Time/DateWidget.swift (done as desktop); `time.worldClock`, `time.progress`, `time.unix`, `time.weekNumber`, `time.analog`, `time.moon`, `time.monthCalendar` Time/TimeWidgets.swift; views in TimeTiles.swift, DateTile.swift, CalendarTiles.swift, MoonTile.swift; maths in TimeMath.swift |
  | System | `system.cpu` System/CPUWidget.swift; `system.memory`, `system.network`, `system.disk`, `system.uptime` System/SystemWidgets.swift; `system.battery` System/BatteryWidget.swift; `system.thermal` System/ThermalWidget.swift |
  | Weather | `weather.current` Weather/WeatherWidget.swift; `weather.sevenDay` Weather/WeatherExtraWidgets.swift; `weather.sun` Weather/SunWidget.swift; `weather.detail` Weather/WeatherDetailWidget.swift |
  | Media/Controls | `media.nowPlaying`, `controls.quickActions`, `controls.volume`, `controls.brightness`, `controls.wifi` Controls/ControlWidgets.swift; views in Controls/NowPlayingView.swift, ControlViews.swift |
  | Files | `files.stack` Files/StackWidget.swift; `files.shelf` Files/FileShelfWidget.swift; `files.launchpad` Files/LaunchpadWidget.swift |
  | Productivity | `productivity.pomodoro`, `.timer`, `.stopwatch`, `.water`, `.note`, `.todo` Productivity/ProductivityWidgets.swift; faces in ProductivityTiles.swift (`CountdownFace`, `StopwatchFace`, `WaterFace`, `NoteTile`, `TodoListTile`, `TodoItem`, `StopwatchText`, `ShortAge`) |
  | Dev | `dev.uuid`, `dev.password`, `dev.ports` Dev/DevWidgets.swift; `dev.gitStatus` Dev/GitStatusWidget.swift; parsing in Dev/DevParsing.swift |
  | Fun | `fun.dice`, `fun.eightBall` Fun/FunWidgets.swift |

- **Bar tracker state before migration (UserDefaults):**
  - `productivity.water.day` and `.count`; the water goal is a per-tile setting (`Settings.goal`, default 8).
  - `productivity.note.text` and `.edited`.
  - `productivity.todo.items` (JSON `[{id,title}]`).
  - `productivity.stopwatch.start`, `.banked`, `.lapMark`, `.lastLap`, `.laps`.
  - `productivity.pomodoro.end`, `productivity.timer.end`.
  - `Countdown.start` schedules a `UNNotification` and asks for Notifications permission on first start.

### 5.4 Services (`SuperDock/Services/`)

| Service | Notes |
|---|---|
| `AIUsageService`, `AgentSessionService` | Desktop widgets read the AI files directly |
| `NowPlayingService` | `NowPlayingAdapter` runs `Vendor/MediaRemoteAdapter` through `/usr/bin/perl`. `Command` enum and `send(_:)`; artwork from MediaRemote, or AppleScript for Music and Spotify. **Not available inside the sandboxed extension, so Now Playing is app-fed** |
| `NowPlayingView` | `NowPlayingView(track: NowPlayingTrack?, send: (NowPlayingService.Command) -> Void)`. `NowPlayingTrack { title, artist, album, isPlaying, artwork: Image?, art: [Color], progress: Double?, time: String? }` |
| `SystemStatsService` | Samples every **2 s** while subscribed (`subscribe(_ metric:)`); battery is event-driven |
| `WeatherService` | Open-Meteo geocoding and forecast, no key; a pure file already compiled into the tests |
| `ControlsService` | Volume and brightness |
| `ClipboardService` | — |
| `ClaudeStatusLineBridge` | — |

### 5.5 App shell

- `SuperDockApp.swift`: a `MenuBarExtra` (menu style) whose `MenuContent` has a status section, a profile picker, Launchpad, Settings…, Check for Updates and Quit; plus a `Settings` scene.
- `AppDelegate.swift`, in `applicationDidFinishLaunching`:
  1. Gallery hook.
  2. Dock reconcile.
  3. `quitCleanlyOnSIGTERM`.
  4. Onboarding or the Accessibility re-ask.
  5. `NativeDockTracker`, `LimoController`, `BarController`, `WindowFeatures`, `ClipboardFeatures`, `LiveWallpaper`.
  6. `DesktopWidgetReloads.watchPlacedWidgets()`.
  7. Hotkeys: ⌃⌥⌘L Launchpad, ⌃⌥⌘P next layout.

  `applicationWillTerminate` restores the Dock.
- `BarController` (`SuperDock/Dock/BarController.swift`):
  - `layout()` runs on Dock tracker changes, store changes and **every `UserDefaults` change**.
  - `layoutAsDock()` handles replacement mode; there's also hold and tuck-away logic.
  - It owns Limo's agent-alert wiring (`AgentSessionService.shared.onAlert`, `updateLimo()`).
  - `BarPrefs` lives at the top of the file (`bar.position`, `bar.gap`).
- `LimoController.place(above: nil)` puts Limo bottom-centre on the main screen.
- **Onboarding:**
  - `SuperDock/App/Onboarding.swift`: `isNeeded` (key `onboarding.done`), `show()`, `showAccessibilityIfNeeded()`, `finish(StarterSet)`.
  - `Onboarding/OnboardingView.swift`: the `OnboardingStep` enum (moves to `OnboardingFlow.swift` in Part 1), steps, footer, `PageDots`, `PaperButtonStyle`.
  - `Onboarding/OnboardingSteps.swift`: `StepText`, `stepLabel`, the four steps, `PlacementCard`, `StarterSet`.
  - `Onboarding/OnboardingArt.swift`: `OnboardingHeroPanel` and others.
  - `OnboardingGallery.swift`: renders the steps.
- **Settings panes** (`SuperDock/Settings/`): General, Placement, Widgets, Desktop Widgets, Personalization, Limo, Plugins.
- `URL` scheme: none before Part 1; Part 1 adds `superdock://`.

### 5.6 Rules that bind every part

- **Hard rules** (`SUPERDOCK.md` §2):
  - 2: macOS 14 minimum.
  - 4: local-first; network only for widgets that need it, and only while enabled.
  - 7: permissions on demand, with an explanation screen first.
  - 8: never delete user files; move them to the Trash.
  - 9: restore the Dock on quit, on turning the mode off, and on the next launch after a crash.
  - 10: no App Sandbox for the app.
- **Owner's global preferences:**
  - Terse communication.
  - Comments explain *why* only.
  - Never swallow errors; throw typed errors.
  - No new dependency without stating its bundle cost and one alternative.
  - Run typecheck (build) and lint, and report the actual output.
  - **Never commit unless asked.**

---

## 6. Design spec (verbatim copy of `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md`)

### Desktop widgets and widgets-only mode: design

Date: 2026-12-01 · Status: approved in brainstorming, awaiting spec review

#### 1. Goal

SuperDock can run without its bar, as a set of native macOS desktop widgets (WidgetKit). This spec covers three parts, delivered as one plan:

1. **Widgets-only mode.** The bar turns off; SuperDock stays in the menu bar as the data source and keeps its other features.
2. **Port the bar tiles** to desktop widgets: 35 of the 39 not yet ported.
3. **26 new widgets** for calendar, health, habits, focus, information and devices.

With the 3 desktop widgets that exist today (AI Limits, Coding Agents, Date), SuperDock ends up with **64 desktop widgets**.

##### Decisions made in brainstorming

| Question | Decision |
|---|---|
| Phasing | One spec and one plan covering all three parts |
| Health data | macOS has no Health store (`HKHealthStore.isHealthDataAvailable()` is false on macOS 26). Health widgets use **manual logging plus an iPhone Shortcut** that exports to iCloud Drive |
| What runs with the bar off | Clipboard, ⌥Tab, Launchpad, layouts, frozen-app alerts, Dock previews and Limo keep running. Onboarding offers "Desktop widgets only" |
| How widgets write data | **Shared folder** with a read-write sandbox exception. An App Group is ruled out while builds are ad-hoc (no Team ID) |
| New widgets | All 26 in §6 |

##### Non-goals

- An iOS app, iPhone widgets, Lock Screen widgets.
- Control Center controls (`ControlWidget`, macOS 26).
- Typing inside a widget (WidgetKit has no text input). Editing happens in SuperDock.
- Moving to an App Group, Keychain sharing or Developer ID. These wait for a paid account; see §9.
- Ports of Unix Time, Volume, Brightness and File Shelf (reasons in §5).

#### 2. Constraints

- macOS 14 minimum (hard rule 2). Interactive widgets (`Button(intent:)`, `Toggle(isOn:intent:)`) and `Text(timerInterval:)` are available there.
- The widget extension is sandboxed, as WidgetKit requires. The app is not (hard rule 10).
- Reload budget: each widget gets roughly 40–70 app-triggered reloads a day. Reloads after a widget's own button tap don't count against it. Timeline entries computed ahead of time are free.
- Widgets redraw at most once a minute, apart from `Text(date, style:)`, `Text(timerInterval:)` and `ProgressView(timerInterval:)`, which the system animates.
- Hard rule 4: no network traffic unless a widget that needs it is placed. Hard rule 7: ask for permissions only when they're needed, with an explanation first.

#### 3. Architecture

##### 3.1 Shared folder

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

##### 3.2 Three kinds of widget

1. **Self-contained:** computes from the clock or reads and writes its own files. Works with SuperDock closed.
2. **Fetches its own data:** calls Open-Meteo, Frankfurter, CoinGecko, Finnhub or an RSS feed from the extension, with a timeline policy of `.after(30 min)`. Works with SuperDock closed, but needs app-written config such as the location or key.
3. **App-fed:** the app writes a snapshot and reloads that widget kind through `DesktopWidgetReloads`, rate-limited per kind (default: at most one reload every 10 min, urgent cases every 1 min). Each snapshot carries `writtenAt`. If a snapshot is missing, or more than 2× its kind's expected refresh interval old, the widget shows an **"Open SuperDock"** state: the whole widget is a link to `superdock://` and has no buttons.

`DesktopWidgetReloads.subscribe(to:)` grows a case per app-fed kind, which starts that kind's service while the widget is placed. That reuses the existing 15-minute placed-widget check. The `ponytail:` note there (no unsubscribe on removal) still applies.

##### 3.3 Commands (widget → app)

Buttons that need the unsandboxed app (media keys, quick actions, ticking a Reminder, running a Shortcut, calling a contact, opening a file or URL) are `AppIntent`s.
- The intent writes `Commands/<unix-ms>-<uuid>.json` containing `{ "action": "nowPlaying.toggle", "args": {…}, "created": <date> }`.
- The app watches `Commands/`. It runs each file, then deletes it, and processes leftovers at launch.
- Commands older than 60 s are discarded unrun, so a stale play/pause never fires late.
- Opening things: widgets can only open their own app, so links are `superdock://open?url=…`, limited to an allowlist of schemes (https, http, mailto, tel, sms, facetime, facetime-audio, zoommtg, msteams). Opening a file (`?path=…`) arrives with Folder/Smart Stack and App Launcher in Part 2. It opens only paths listed in the app's current `stack.json` or `apps.json`, so a web page can't use the scheme to open arbitrary local files.
- When the app isn't running, app-fed widgets are already in the "Open SuperDock" state (§3.2), so they show no buttons that would silently do nothing.

##### 3.4 Moving bar state into the shared folder

The bar's trackers keep their state in `UserDefaults` today: `productivity.water.*`, `productivity.note.*`, `productivity.todo.items`, `productivity.stopwatch.*`, and the `<id>.end` keys of Pomodoro and Timer. At launch, if a shared file is missing and those keys exist, the app writes them into the file once and leaves the keys alone, so an older SuperDock still works. After that, the bar tiles read and write through `SharedStore`, and the bar and desktop always agree.

##### 3.5 Code reuse and the bundle

- Desktop widgets draw with the bar's own views. Each ported tile is split into a pure view that takes a `Content` value and a reader that builds `Content`, the same pattern `AILimitsView.Content` already uses. Views and readers go into the extension's `sources` in `project.yml`.
- Every desktop widget uses the existing `ThemedProvider`, `ThemedWidgetIntent` and `ThemedWidgetView`. Widgets with their own settings (countdown date, cities, habits, RSS URL, pairs, contacts, Shortcuts, Reminders list) get a configuration intent that also includes the theme parameter.
- Widget kinds are `dev.superdock.<bar id>` (for example `dev.superdock.productivity.water`), so widgets you've already placed keep working.
- The `WidgetBundle` is built from nested bundles per group with at most 10 widgets each, in case `WidgetBundleBuilder` caps how many widgets one bundle can list.

##### 3.6 Permissions

- Calendars (Up Next, Agenda), Reminders, Contacts (Birthdays, Favorite Contacts), Notifications (timers, Break Reminder) and Location for Wi-Fi names are asked for **by the app**, the first time a widget that needs them is found placed.
- Until access is granted, the widget shows **Grant access**, which opens SuperDock's explanation sheet (hard rule 7).
- Settings → Desktop Widgets lists each permission with its state and a button.

#### 4. Widgets-only mode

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

#### 5. Ported bar tiles (35)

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

#### 6. New widgets (26)

##### 6.1 List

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

##### 6.2 iPhone health export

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

#### 7. Error handling

- Readers never crash on bad files. A missing or corrupt file makes the widget fall back to its empty or sample state and logs through `Logger` in the app. Widgets don't throw out of timeline providers.
- Network failures keep the last good value (cached in the timeline entry), show its age, and retry at the next timeline refresh.
- A command that fails is deleted and logged. The app shows a Limo message only for failures you caused directly (for example, a Shortcut that's missing).
- Permission denied: the widget shows **Grant access**, never an empty widget that looks broken.
- Any app-fed widget whose snapshot is too old shows "Open SuperDock" (§3.2).

#### 8. Testing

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

#### 9. Risks and the first task

The plan starts with a **throwaway spike** that settles three risks before anything is built on them:

1. **Read-write exception inside a read-only one.** Can the extension write `…/SuperDock/Widgets/` when its parent folder is read-only to it? Fallback: move the shared folder outside the read-only path (for example `~/Library/Application Support/SuperDock Widgets/`).
2. **Now Playing reload budget.** Measure how many app-triggered reloads macOS 26 allows a widget with WidgetKit developer mode off. Fallback: reload only on track change, at most once every 3 min; the progress bar animates on its own; taps on the widget's own buttons refresh it for free.
3. **64 kinds in one extension.** Confirm the nested `WidgetBundle`s register and that the widget gallery stays usable.

Later, outside this spec: with a Developer ID, move the shared folder to an App Group and the key into a shared Keychain item.

##### Spike findings (2026-12-02)

1. Read-write exception inside a read-only one: works. With `~/Library/Application Support/SuperDock/` present, the sandboxed tool printed `RW-CHILD: write OK` (it created `Widgets/` itself) and `RO-PARENT: write blocked (expected)`. With `SuperDock/` missing it failed (`NSCocoaErrorDomain 513`, "Operation not permitted"): the sandbox can't create the read-only parent. Shared folder: `~/Library/Application Support/SuperDock/Widgets/` (no fallback). Consequence: the app creates the folder at launch (`SharedMigration.run`), and widget writes must log and carry on when it's missing (a widget placed before SuperDock's first launch).
2. Now Playing reload budget: measured in Part 2's Now Playing task.
3. 64 widgets in one flat bundle: compiles (`swiftc -typecheck -target arm64-apple-macos14.0`, exit 0, Xcode 27.0). Bundle shape: flat is allowed; Part 2 may still group per section for readability. Gallery usability with 64 kinds is checked when Part 2 places them.

#### 10. Order of work (one plan)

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

---

## 7. Plan index (verbatim copy of `docs/superpowers/plans/2026-12-01-desktop-widgets-00-index.md`)

### Desktop Widgets: Plan Index

**Spec:** `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md`

The spec is one design, built in four parts. Each part is its own plan file, written in full once the part before it lands, because each one builds on interfaces the previous part creates. No plan file contains placeholders.

| Part | File | Covers (spec §) | Status |
|---|---|---|---|
| 1 | `2026-12-01-desktop-widgets-01-foundation.md` | Spike (§9), shared folder, bar state migration, command channel, `superdock://` links (§3), widgets-only mode and onboarding (§4) | Written |
| 2 | `2026-12-01-desktop-widgets-02-ports.md` | The 35 ported bar tiles (§5); app-fed widgets with the "Open SuperDock" state and reloads per kind (§3.2); opening files and apps (§3.3); Now Playing reload-budget measurement (§9.2) | Done 2026-12-02 (inline); UI checks and the Now Playing budget measurement pending |
| 3 | `…-03-new-widgets.md` | The 26 new widgets (§6.1); permissions flow (§3.6); iPhone health import (§6.2) | Written after Part 2 |
| 4 | `…-04-docs-release.md` | `docs/desktop-widgets.md`, `docs/iphone-health-shortcut.md`, README, 1.2 release notes (§10.6) | Written after Part 3 |

Some plumbing from spec §10.2 is deliberately moved later: the "Open SuperDock" state, reloads per kind and the permissions flow each land in the part that adds the first widget using them, rather than being built before anything needs them.

---

## 8. Plan Part 1: foundation (verbatim copy of `docs/superpowers/plans/2026-12-01-desktop-widgets-01-foundation.md`)

### Desktop Widgets Part 1: Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Lay the groundwork every desktop widget needs (a shared folder both the app and the widgets can write, the bar's trackers moved into it, a widget→app command channel, `superdock://` links), and add widgets-only mode.

**Architecture:**
- The sandboxed widget extension gets read-write access to `~/Library/Application Support/SuperDock/Widgets/`.
- Plain `Codable` files there replace the bar's `UserDefaults` keys for Water, Note, To-Do, Stopwatch and the countdowns.
- An `@Observable` `SharedStore` in the app watches the folder, so a desktop tap shows up on the bar.
- Widget buttons that need the app drop command files, which `CommandInbox` runs.
- Widgets-only mode hides the bar panel. `BarModel.isActive` turns false, which unmounts tiles and stops their services.

**Tech Stack:** Swift 6, SwiftUI, AppKit, WidgetKit, Swift Testing, xcodegen, SwiftLint.

**Spec:** `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md` (§3, §4, §9). Index: `2026-12-01-desktop-widgets-00-index.md`.

#### Global Constraints

- macOS 14.0 deployment target; Swift 6 strict concurrency (`SWIFT_VERSION: "6.0"`).
- `project.yml` is the source of truth. The `.xcodeproj` is generated and gitignored, so run `xcodegen generate` after every `project.yml` change.
- Style:
  - No `any` where `some` or a concrete type works.
  - Named types only.
  - Comments explain *why*, never *what*.
  - Never swallow errors: log through `Logger` or throw a typed error, and no empty `catch`.
  - SwiftLint: lines ≤ 140 characters; identifiers ≥ 3 characters except `ai`, `id`, `uv`.
- Hard rule 9 (restore the Dock) and hard rule 7 (permissions on demand) still apply.
- **Never commit.** The owner reviews and commits; leave changes in the working tree.
- Test command used throughout (one suite):
  `xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd -only-testing:SuperDockTests/<SuiteName> 2>&1 | grep -E "error:|✔|✘|TEST (SUCCEEDED|FAILED)"`
- Lint: `swiftlint lint --quiet <changed files>`. Expected output: nothing.

---

#### File Structure

| File | New? | Responsibility | Compiled into |
|---|---|---|---|
| `SuperDock/DesktopWidgets/SharedFiles.swift` | new | Shared folder paths; `TrackerState`, `NoteState`, `TodoState` models | app, widgets, tests |
| `SuperDock/DesktopWidgets/FolderWatcher.swift` | new | Calls back when files in a folder change | app, tests |
| `SuperDock/DesktopWidgets/SharedMigration.swift` | new | One-time copy of the bar's `UserDefaults` state into the shared folder | app, tests |
| `SuperDock/DesktopWidgets/SharedStore.swift` | new | App-side live copy of the shared files for the bar | app |
| `SuperDock/DesktopWidgets/WidgetCommand.swift` | new | Command file format: send (widget) and drain (app) | app, widgets, tests |
| `SuperDock/DesktopWidgets/CommandInbox.swift` | new | Runs commands through registered handlers | app |
| `SuperDock/DesktopWidgets/SuperDockLink.swift` | new | `superdock://` link parsing and building, with a scheme allowlist | app, widgets, tests |
| `SuperDock/Dock/BarVisibility.swift` | new | Bar or widgets only; turning the bar off ends replacement mode | app, tests |
| `SuperDock/App/Onboarding/OnboardingFlow.swift` | new | `OnboardingStep` + `sequence(showsBar:)` | app, tests |
| `SuperDock/Widgets/Productivity/ProductivityWidgets.swift` | modify | Tiles read and write `SharedStore` instead of `@AppStorage` | app |
| `SuperDock/App/AppDelegate.swift` | modify | Migration, store, inbox, links, widgets-only launch | app |
| `SuperDock/App/SuperDockApp.swift` | modify | **Show Bar** menu toggle | app |
| `SuperDock/Dock/BarController.swift` | modify | Hide the panel when the bar is off | app |
| `SuperDock/Settings/PlacementSettings.swift` | modify | "Show SuperDock as" picker | app |
| `SuperDock/App/Onboarding/OnboardingView.swift`, `OnboardingSteps.swift` | modify | Widgets card, add-widgets step, step counts | app |
| `SuperDock/Resources/Info.plist` | modify | Register the `superdock` URL scheme | app |
| `project.yml` | modify | Sources, entitlements | — |
| `SuperDockTests/DesktopWidgetSharingTests.swift` | new | Tests for shared files, migration, watcher, commands, links | tests |
| `SuperDockTests/WidgetsOnlyModeTests.swift` | new | Tests for `BarVisibility` and the onboarding sequence | tests |
| `SuperDockTests/Phase7Tests.swift` | modify | Make `FakeDockPrefs` visible to other test files | tests |

---

##### Task 1: Spike: prove the three risky assumptions (throwaway)

**Files:**
- Create (scratch only, outside the repo): `$S/main.swift`, `$S/Info.plist`, `$S/spike.entitlements`, `$S/bundle.swift`, where `S=/private/tmp/claude-501/-Users-apurvamukherjee-Desktop-code-SuperDoc/spike`
- Modify: `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md` (append findings to §9)

**Interfaces:** Produces the go or no-go for spec §9 risks 1 and 3. Risk 2 (the Now Playing reload budget) needs a placed widget and is measured in Part 2's Now Playing task.

- [ ] **Step 1: Write a sandboxed command-line tool with the widget's exact file exceptions**

```bash
S=/private/tmp/claude-501/-Users-apurvamukherjee-Desktop-code-SuperDoc/spike; mkdir -p "$S"
cat > "$S/main.swift" <<'EOF'
import Foundation
guard let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir else { fatalError("no home") }
let home = String(cString: dir)
let target = URL(fileURLWithPath: home + "/Library/Application Support/SuperDock/Widgets/spike.json")
do {
    try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("{}".utf8).write(to: target, options: .atomic)
    print("RW-CHILD: write OK")
} catch { print("RW-CHILD: write FAILED \(error)") }
let parent = URL(fileURLWithPath: home + "/Library/Application Support/SuperDock/spike-parent.json")
do { try Data("{}".utf8).write(to: parent); print("RO-PARENT: write ALLOWED (unexpected)") } catch { print("RO-PARENT: write blocked (expected)") }
EOF
cat > "$S/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>dev.superdock.spike</string></dict></plist>
EOF
cat > "$S/spike.entitlements" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>com.apple.security.app-sandbox</key><true/>
  <key>com.apple.security.temporary-exception.files.home-relative-path.read-only</key>
  <array><string>/Library/Application Support/SuperDock/</string></array>
  <key>com.apple.security.temporary-exception.files.home-relative-path.read-write</key>
  <array><string>/Library/Application Support/SuperDock/Widgets/</string></array>
</dict></plist>
EOF
xcrun swiftc "$S/main.swift" -o "$S/spike" -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker "$S/Info.plist"
codesign --force --sign - --entitlements "$S/spike.entitlements" "$S/spike"
```

- [ ] **Step 2: Run it**

Run: `"$S/spike"; rm -f ~/Library/Application\ Support/SuperDock/Widgets/spike.json`
Expected: `RW-CHILD: write OK` and `RO-PARENT: write blocked (expected)`.
If `RW-CHILD` fails, use the spec's fallback: change `SharedFiles.folder` in Task 2 to `DesktopWidgetFiles.home.appending(path: "Library/Application Support/SuperDock Widgets", directoryHint: .isDirectory)` and the entitlement path in Task 3 to `/Library/Application Support/SuperDock Widgets/`. Then re-run this step with that path.

- [ ] **Step 3: Typecheck one flat `WidgetBundle` with 64 widgets**

```bash
{ echo 'import SwiftUI'; echo 'import WidgetKit'
  echo 'struct E: TimelineEntry { let date: Date }'
  echo 'struct P: TimelineProvider {'
  echo '  func placeholder(in context: Context) -> E { E(date: .now) }'
  echo '  func getSnapshot(in context: Context, completion: @escaping (E) -> Void) { completion(E(date: .now)) }'
  echo '  func getTimeline(in context: Context, completion: @escaping (Timeline<E>) -> Void) { completion(Timeline(entries: [E(date: .now)], policy: .never)) }'
  echo '}'
  for i in $(seq 1 64); do echo "struct W$i: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: \"w$i\", provider: P()) { _ in Text(\"$i\") } } }"; done
  echo 'struct Flat: WidgetBundle { var body: some Widget {'; for i in $(seq 1 64); do echo "  W$i()"; done; echo '} }'
} > "$S/bundle.swift"
xcrun swiftc -typecheck -parse-as-library -target arm64-apple-macos14.0 -sdk "$(xcrun --show-sdk-path --sdk macosx)" "$S/bundle.swift"; echo "exit $?"
```

Expected: either `exit 0` (no limit; Part 2 may list widgets flat) or an error about extra arguments to `buildBlock` (keep the nested bundles from spec §3.5).

- [ ] **Step 4: Record the findings**

Append to spec §9:

```markdown
### Spike findings (YYYY-MM-DD)

1. Read-write exception inside a read-only one: <RW-CHILD / RO-PARENT output>. Shared folder: <path used>.
2. Now Playing reload budget: measured in Part 2's Now Playing task.
3. 64 widgets in one flat bundle: <compiles / buildBlock error>. Bundle shape: <flat / nested per group>.
```

---

##### Task 2: Shared folder and its data models

**Files:**
- Create: `SuperDock/DesktopWidgets/SharedFiles.swift`
- Create: `SuperDockTests/DesktopWidgetSharingTests.swift`
- Modify: `project.yml`: add `SuperDock/DesktopWidgets/SharedFiles.swift` to the `SuperDockWidgets` sources (after `SuperDock/DesktopWidgets/DesktopWidgetViews.swift`) and the `SuperDockTests` sources (after `SuperDock/DesktopWidgets/DesktopWidgetTheme.swift`)

**Interfaces:**
- Consumes: `DesktopWidgetFiles.support` (`SuperDock/DesktopWidgets/DesktopWidgetTheme.swift:26`), `JSONFile.load/save` (`SuperDock/Widgets/Core/JSONFile.swift`).
- Produces:
  - `SharedFiles.folder: URL`, `SharedFiles.commands: URL`
  - `SharedFiles.Name` (`.trackers`, `.note`, `.todos`) and `SharedFiles.url(_ name: Name, in base: URL = SharedFiles.folder) -> URL`
  - `TrackerState { water: Water; stopwatch: Stopwatch; countdownEnds: [String: Date] }` and `static func dayKey(for: Date, timeZone: TimeZone = .current) -> String`
  - `TrackerState.Water { day: String; count: Int; func glasses(on: String) -> Int; mutating func add(on: String) }`
  - `TrackerState.Stopwatch { start: Date?; banked, lapMark, lastLap: TimeInterval; laps: Int; func elapsed(at: Date) -> TimeInterval; mutating func toggle(at: Date); mutating func takeLap(at: Date) }`
  - `NoteState { text: String; edited: Date? }`
  - `TodoState { items: [Todo] }` and `TodoState.Todo { id: UUID; title: String }`
  - All are `Codable, Equatable, Sendable`, and decode files that are missing keys or have extra ones.

- [ ] **Step 1: Write the failing tests**

Create `SuperDockTests/DesktopWidgetSharingTests.swift`:

```swift
import Foundation
import Testing

private func temporaryFolder() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "superdock-\(UUID().uuidString)", directoryHint: .isDirectory)
}

struct SharedFilesTests {
    @Test func filesFromAnotherVersionStillLoad() throws {
        let decoded = try JSONDecoder().decode(TrackerState.self, from: Data(#"{"water":{"count":2},"future":true}"#.utf8))
        #expect(decoded.water.count == 2)
        #expect(decoded.water.day == "")
        #expect(decoded.stopwatch == TrackerState.Stopwatch())
        #expect(try JSONDecoder().decode(TodoState.self, from: Data("{}".utf8)).items.isEmpty)
        #expect(try JSONDecoder().decode(NoteState.self, from: Data("{}".utf8)) == NoteState())
    }

    @Test func waterStartsAtZeroOnANewDay() {
        var water = TrackerState.Water(day: "2026-11-30", count: 5)
        #expect(water.glasses(on: "2026-12-01") == 0)
        water.add(on: "2026-12-01")
        #expect(water == TrackerState.Water(day: "2026-12-01", count: 1))
    }

    @Test func dayKeyUsesTheLocalDay() throws {
        let date = try Date("2026-12-01T00:30:00+05:30", strategy: .iso8601)
        #expect(TrackerState.dayKey(for: date, timeZone: try #require(TimeZone(identifier: "Asia/Kolkata"))) == "2026-12-01")
        #expect(TrackerState.dayKey(for: date, timeZone: .gmt) == "2026-11-30")
    }

    @Test func stopwatchBanksTimeAcrossPauses() {
        var watch = TrackerState.Stopwatch()
        let zero = Date(timeIntervalSince1970: 1_000)
        watch.toggle(at: zero)
        watch.toggle(at: zero + 10)
        watch.toggle(at: zero + 20)
        #expect(watch.elapsed(at: zero + 25) == 15)
        watch.takeLap(at: zero + 25)
        #expect(watch.lastLap == 15)
        #expect(watch.laps == 1)
    }

    @Test func filesLiveInTheWidgetsFolder() {
        #expect(SharedFiles.url(.trackers).lastPathComponent == "trackers.json")
        #expect(SharedFiles.url(.trackers).deletingLastPathComponent() == SharedFiles.folder)
        #expect(SharedFiles.commands.deletingLastPathComponent() == SharedFiles.folder)
    }
}
```

- [ ] **Step 2: Add the source to `project.yml`, regenerate, and run the tests to see them fail**

Run: `xcodegen generate && <test command> SharedFilesTests`
Expected: build failure, `cannot find 'TrackerState' in scope`.

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/SharedFiles.swift`**

```swift
import Foundation

/// The files the app and the desktop widgets share. The sandboxed widget extension may write only inside `folder`
/// (`SuperDockWidgets.entitlements`), so this is where anything a widget changes lives. Spelled from the real home
/// folder for the same reason as `DesktopWidgetFiles`.
enum SharedFiles {
    enum Name: String, CaseIterable {
        case trackers = "trackers.json"
        case note = "notes.json"
        case todos = "todos.json"
    }

    static let folder = DesktopWidgetFiles.support.appending(path: "Widgets", directoryHint: .isDirectory)
    static let commands = folder.appending(path: "Commands", directoryHint: .isDirectory)

    static func url(_ name: Name, in base: URL = SharedFiles.folder) -> URL {
        base.appending(path: name.rawValue)
    }
}

/// Water, stopwatch and countdowns, shared by the bar tiles and the desktop widgets.
struct TrackerState: Codable, Equatable, Sendable {
    struct Water: Codable, Equatable, Sendable {
        /// `TrackerState.dayKey` of the day `count` belongs to.
        var day = ""
        var count = 0

        func glasses(on today: String) -> Int { day == today ? count : 0 }

        mutating func add(on today: String) {
            count = glasses(on: today) + 1
            day = today
        }
    }

    struct Stopwatch: Codable, Equatable, Sendable {
        /// nil while stopped.
        var start: Date?
        /// Seconds from earlier runs.
        var banked: TimeInterval = 0
        /// Elapsed time when the current lap began.
        var lapMark: TimeInterval = 0
        var lastLap: TimeInterval = 0
        var laps = 0

        func elapsed(at date: Date) -> TimeInterval {
            banked + (start.map { date.timeIntervalSince($0) } ?? 0)
        }

        mutating func toggle(at date: Date) {
            if let start {
                banked += date.timeIntervalSince(start)
                self.start = nil
            } else {
                start = date
            }
        }

        mutating func takeLap(at date: Date) {
            let now = elapsed(at: date)
            lastLap = now - lapMark
            lapMark = now
            laps += 1
        }
    }

    var water = Water()
    var stopwatch = Stopwatch()
    /// Bar widget id ("productivity.pomodoro") → when its countdown ends.
    var countdownEnds: [String: Date] = [:]

    /// "2026-12-01" in the user's time zone. The bar used UTC before 1.2, which rolled water over at 05:30 in India.
    static func dayKey(for date: Date, timeZone: TimeZone = .current) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day())
    }
}

struct NoteState: Codable, Equatable, Sendable {
    var text = ""
    var edited: Date?
}

struct TodoState: Codable, Equatable, Sendable {
    /// Same shape as the bar's pre-1.2 `[{id, title}]`, so migrated lists decode unchanged.
    struct Todo: Codable, Equatable, Identifiable, Sendable {
        var id = UUID()
        var title: String
    }

    var items: [Todo] = []
}

// Decoders that fall back to defaults, so a file written by an older or newer SuperDock still loads. They live in
// extensions to keep the memberwise initialisers.

extension TrackerState {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        water = try values.decodeIfPresent(Water.self, forKey: .water) ?? Water()
        stopwatch = try values.decodeIfPresent(Stopwatch.self, forKey: .stopwatch) ?? Stopwatch()
        countdownEnds = try values.decodeIfPresent([String: Date].self, forKey: .countdownEnds) ?? [:]
    }
}

extension TrackerState.Water {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        day = try values.decodeIfPresent(String.self, forKey: .day) ?? ""
        count = try values.decodeIfPresent(Int.self, forKey: .count) ?? 0
    }
}

extension TrackerState.Stopwatch {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        start = try values.decodeIfPresent(Date.self, forKey: .start)
        banked = try values.decodeIfPresent(TimeInterval.self, forKey: .banked) ?? 0
        lapMark = try values.decodeIfPresent(TimeInterval.self, forKey: .lapMark) ?? 0
        lastLap = try values.decodeIfPresent(TimeInterval.self, forKey: .lastLap) ?? 0
        laps = try values.decodeIfPresent(Int.self, forKey: .laps) ?? 0
    }
}

extension NoteState {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        text = try values.decodeIfPresent(String.self, forKey: .text) ?? ""
        edited = try values.decodeIfPresent(Date.self, forKey: .edited)
    }
}

extension TodoState {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        items = try values.decodeIfPresent([Todo].self, forKey: .items) ?? []
    }
}

extension TodoState.Todo {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try values.decodeIfPresent(String.self, forKey: .title) ?? ""
    }
}
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `<test command> SharedFilesTests`
Expected: 5 tests passed, `TEST SUCCEEDED`.

- [ ] **Step 5: Lint**

Run: `swiftlint lint --quiet SuperDock/DesktopWidgets/SharedFiles.swift SuperDockTests/DesktopWidgetSharingTests.swift`
Expected: no output.

---

##### Task 3: Widget entitlements (read-write shared folder and network)

**Files:**
- Modify: `project.yml` (the `SuperDockWidgets` → `entitlements.properties` block)
- Generated by xcodegen: `SuperDockWidgets/SuperDockWidgets.entitlements`

**Interfaces:** Produces the sandbox permissions that Parts 2–3 rely on. Writing inside `SharedFiles.folder` and outgoing network connections are allowed from the extension.

- [ ] **Step 1: Edit `project.yml`**

Replace the `SuperDockWidgets` `entitlements.properties` block with:

```yaml
      properties:
        com.apple.security.app-sandbox: true
        # Read-only, and only what the widgets show: SuperDock's support folder (themes, pictures, Claude limits),
        # Claude Code's session status files and Codex's session logs (metadata only; see docs/ai-data-sources.md).
        # Paths are relative to the home folder.
        com.apple.security.temporary-exception.files.home-relative-path.read-only:
          - /Library/Application Support/SuperDock/
          - /.claude/sessions/
          - /.codex/sessions/
        # The one folder widgets write: trackers they change and commands for the app (SharedFiles).
        com.apple.security.temporary-exception.files.home-relative-path.read-write:
          - /Library/Application Support/SuperDock/Widgets/
        # Weather, rates, headlines and prices fetch their own data (spec §3.2), only while such a widget is placed.
        com.apple.security.network.client: true
```

If Task 1 chose the fallback folder, use `/Library/Application Support/SuperDock Widgets/` as the read-write path.

- [ ] **Step 2: Regenerate and build**

Run: `xcodegen generate && xcodebuild build -project SuperDock.xcodeproj -scheme SuperDock -configuration Debug -derivedDataPath build/dd 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)"`
Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Check that the built extension carries the entitlements**

Run: `codesign -d --entitlements - build/dd/Build/Products/Debug/SuperDock.app/Contents/PlugIns/SuperDockWidgets.appex 2>&1 | grep -E "read-write|network.client|Widgets/"`
Expected: lines containing `read-write`, `/Library/Application Support/SuperDock/Widgets/` and `network.client`.

---

##### Task 4: Folder watcher

**Files:**
- Create: `SuperDock/DesktopWidgets/FolderWatcher.swift`
- Modify: `SuperDockTests/DesktopWidgetSharingTests.swift` (add a suite)
- Modify: `project.yml`: add `SuperDock/DesktopWidgets/FolderWatcher.swift` to `SuperDockTests` sources

**Interfaces:**
- Produces: `final class FolderWatcher { init(_ folder: URL, queue: DispatchQueue = .main, onChange: @escaping @Sendable () -> Void) throws }`. It creates the folder if missing, stops watching when released, and throws `FolderWatcherError.cannotOpen(URL, errno: Int32)`.

- [ ] **Step 1: Write the failing test** (append to `DesktopWidgetSharingTests.swift`)

```swift
struct FolderWatcherTests {
    @Test(.timeLimit(.minutes(1))) func seesAtomicSaves() async throws {
        let folder = temporaryFolder()
        let (changes, continuation) = AsyncStream<Void>.makeStream()
        let watcher = try FolderWatcher(folder, queue: DispatchQueue(label: "watcher-test")) { continuation.yield() }
        JSONFile.save(NoteState(text: "hi"), to: SharedFiles.url(.note, in: folder))
        var iterator = changes.makeAsyncIterator()
        #expect(await iterator.next() != nil)
        withExtendedLifetime(watcher) {}
    }
}
```

- [ ] **Step 2: Run it to see it fail**

Run: `xcodegen generate && <test command> FolderWatcherTests`
Expected: build failure, `cannot find 'FolderWatcher' in scope`.

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/FolderWatcher.swift`**

```swift
import Foundation

enum FolderWatcherError: Error {
    case cannotOpen(URL, errno: Int32)
}

/// Calls `onChange` on `queue` when a file in `folder` is added, removed or replaced. An atomic save replaces the
/// file, which shows up as a write to the folder itself, so watching the folder catches every save.
final class FolderWatcher: @unchecked Sendable {   // `source` is set once in init and only cancelled in deinit
    private let source: any DispatchSourceFileSystemObject

    init(_ folder: URL, queue: DispatchQueue = .main, onChange: @escaping @Sendable () -> Void) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { throw FolderWatcherError.cannotOpen(folder, errno: errno) }
        source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .rename, .delete],
                                                           queue: queue)
        source.setEventHandler(handler: onChange)
        source.setCancelHandler { close(descriptor) }
        source.resume()
    }

    deinit {
        source.cancel()
    }
}
```

- [ ] **Step 4: Run the test to see it pass**

Run: `<test command> FolderWatcherTests`
Expected: 1 test passed.

- [ ] **Step 5: Lint** `SuperDock/DesktopWidgets/FolderWatcher.swift`. Expected: no output.

---

##### Task 5: Copy the bar's trackers into the shared folder (migration)

**Files:**
- Create: `SuperDock/DesktopWidgets/SharedMigration.swift`
- Modify: `SuperDockTests/DesktopWidgetSharingTests.swift` (add a suite)
- Modify: `project.yml`: add `SuperDock/DesktopWidgets/SharedMigration.swift` to `SuperDockTests` sources

**Interfaces:**
- Consumes: Task 2's models, `JSONFile`.
- Produces: `SharedMigration.run(defaults: UserDefaults = .standard, folder: URL = SharedFiles.folder)`. It writes each shared file only if that file is missing, and never touches the old keys.

The old keys, from `ProductivityWidgets.swift`:
- `productivity.water.day` (String), `productivity.water.count` (Int)
- `productivity.note.text` (String), `productivity.note.edited` (Double, seconds since 1970, 0 = never)
- `productivity.todo.items` (Data, JSON `[{id, title}]`)
- `productivity.stopwatch.start` (Double since 1970, 0 = stopped), `.banked`, `.lapMark`, `.lastLap` (Double), `.laps` (Int)
- `productivity.pomodoro.end`, `productivity.timer.end` (Double since 1970, 0 = idle)

- [ ] **Step 1: Write the failing test** (append)

```swift
struct SharedMigrationTests {
    @Test func copiesBarStateOnceAndLeavesItAfterwards() throws {
        let defaults = try #require(UserDefaults(suiteName: "migration-\(UUID().uuidString)"))
        defaults.set("2026-12-01", forKey: "productivity.water.day")
        defaults.set(3, forKey: "productivity.water.count")
        defaults.set(1_800_000_000.0, forKey: "productivity.pomodoro.end")
        defaults.set(1_700_000_000.0, forKey: "productivity.stopwatch.start")
        defaults.set(12.5, forKey: "productivity.stopwatch.banked")
        defaults.set(2, forKey: "productivity.stopwatch.laps")
        defaults.set(try JSONEncoder().encode([TodoState.Todo(title: "Ship 1.2")]), forKey: "productivity.todo.items")
        defaults.set("Buy milk", forKey: "productivity.note.text")
        let folder = temporaryFolder()

        SharedMigration.run(defaults: defaults, folder: folder)

        let trackers = try #require(JSONFile.load(TrackerState.self, from: SharedFiles.url(.trackers, in: folder)))
        #expect(trackers.water == TrackerState.Water(day: "2026-12-01", count: 3))
        #expect(trackers.countdownEnds == ["productivity.pomodoro": Date(timeIntervalSince1970: 1_800_000_000)])
        #expect(trackers.stopwatch.start == Date(timeIntervalSince1970: 1_700_000_000))
        #expect(trackers.stopwatch.banked == 12.5)
        #expect(trackers.stopwatch.laps == 2)
        #expect(JSONFile.load(TodoState.self, from: SharedFiles.url(.todos, in: folder))?.items.map(\.title) == ["Ship 1.2"])
        #expect(JSONFile.load(NoteState.self, from: SharedFiles.url(.note, in: folder))?.text == "Buy milk")

        defaults.set(9, forKey: "productivity.water.count")
        SharedMigration.run(defaults: defaults, folder: folder)
        #expect(JSONFile.load(TrackerState.self, from: SharedFiles.url(.trackers, in: folder))?.water.count == 3)
    }

    @Test func freshInstallGetsEmptyFiles() throws {
        let defaults = try #require(UserDefaults(suiteName: "migration-\(UUID().uuidString)"))
        let folder = temporaryFolder()
        SharedMigration.run(defaults: defaults, folder: folder)
        #expect(JSONFile.load(TrackerState.self, from: SharedFiles.url(.trackers, in: folder)) == TrackerState())
        #expect(JSONFile.load(TodoState.self, from: SharedFiles.url(.todos, in: folder)) == TodoState())
    }
}
```

- [ ] **Step 2: Run it to see it fail**

Run: `xcodegen generate && <test command> SharedMigrationTests`
Expected: build failure, `cannot find 'SharedMigration' in scope`.

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/SharedMigration.swift`**

```swift
import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "shared-files")

/// Before 1.2 the bar kept its trackers in UserDefaults, where the sandboxed desktop widgets can't see them. Copies
/// them into the shared folder once. The old keys stay, so an older SuperDock still finds them.
enum SharedMigration {
    static func run(defaults: UserDefaults = .standard, folder: URL = SharedFiles.folder) {
        saveIfMissing(trackers(from: defaults), as: .trackers, in: folder)
        saveIfMissing(note(from: defaults), as: .note, in: folder)
        saveIfMissing(todos(from: defaults), as: .todos, in: folder)
    }

    private static func saveIfMissing(_ value: some Encodable, as name: SharedFiles.Name, in folder: URL) {
        let url = SharedFiles.url(name, in: folder)
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        JSONFile.save(value, to: url)
    }

    private static func date(_ key: String, in defaults: UserDefaults) -> Date? {
        let seconds = defaults.double(forKey: key)
        return seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil
    }

    private static func trackers(from defaults: UserDefaults) -> TrackerState {
        var state = TrackerState()
        state.water = TrackerState.Water(day: defaults.string(forKey: "productivity.water.day") ?? "",
                                         count: defaults.integer(forKey: "productivity.water.count"))
        state.stopwatch = TrackerState.Stopwatch(start: date("productivity.stopwatch.start", in: defaults),
                                                 banked: defaults.double(forKey: "productivity.stopwatch.banked"),
                                                 lapMark: defaults.double(forKey: "productivity.stopwatch.lapMark"),
                                                 lastLap: defaults.double(forKey: "productivity.stopwatch.lastLap"),
                                                 laps: defaults.integer(forKey: "productivity.stopwatch.laps"))
        for id in ["productivity.pomodoro", "productivity.timer"] {
            state.countdownEnds[id] = date("\(id).end", in: defaults)
        }
        return state
    }

    private static func note(from defaults: UserDefaults) -> NoteState {
        NoteState(text: defaults.string(forKey: "productivity.note.text") ?? "",
                  edited: date("productivity.note.edited", in: defaults))
    }

    private static func todos(from defaults: UserDefaults) -> TodoState {
        guard let data = defaults.data(forKey: "productivity.todo.items"), !data.isEmpty else { return TodoState() }
        do {
            return TodoState(items: try JSONDecoder().decode([TodoState.Todo].self, from: data))
        } catch {
            log.error("Couldn't migrate the to-do list: \(error)")
            return TodoState()
        }
    }
}
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `<test command> SharedMigrationTests`
Expected: 2 tests passed.

- [ ] **Step 5: Lint** `SuperDock/DesktopWidgets/SharedMigration.swift`. Expected: no output.

---

##### Task 6: Bar tiles read and write the shared folder

**Files:**
- Create: `SuperDock/DesktopWidgets/SharedStore.swift`
- Modify: `SuperDock/Widgets/Productivity/ProductivityWidgets.swift`: `Countdown`, `CountdownTile`, `StopwatchTile`, `WaterTile`, `QuickNoteTile`, `TodoWidgetTile`, `StoredTodo`
- Modify: `SuperDock/App/AppDelegate.swift`

**Interfaces:**
- Consumes: Tasks 2, 4 and 5.
- Produces:
  - `@MainActor @Observable final class SharedStore` with `static let shared`
  - `private(set) var trackers: TrackerState`, `note: NoteState`, `todos: TodoState`
  - `func watch() throws`
  - `func updateTrackers(_: (inout TrackerState) -> Void)`, `func updateNote(_: (inout NoteState) -> Void)`, `func updateTodos(_: (inout TodoState) -> Void)`

  Part 2's desktop widgets write the same files from the extension, and `SharedStore` picks those writes up.

- [ ] **Step 1: Write `SuperDock/DesktopWidgets/SharedStore.swift`**

```swift
import Foundation
import Observation

/// The app's live copy of the files it shares with the desktop widgets. Bar tiles read and write through it, and it
/// reloads when a widget changes a file, so the bar and the desktop always agree.
@MainActor @Observable
final class SharedStore {
    static let shared = SharedStore()

    private(set) var trackers: TrackerState
    private(set) var note: NoteState
    private(set) var todos: TodoState
    @ObservationIgnored private let folder: URL
    @ObservationIgnored private var watcher: FolderWatcher?

    init(folder: URL = SharedFiles.folder) {
        self.folder = folder
        trackers = Self.load(.trackers, in: folder) ?? TrackerState()
        note = Self.load(.note, in: folder) ?? NoteState()
        todos = Self.load(.todos, in: folder) ?? TodoState()
    }

    func watch() throws {
        watcher = try FolderWatcher(folder) { [weak self] in
            MainActor.assumeIsolated { self?.reload() }
        }
    }

    func updateTrackers(_ change: (inout TrackerState) -> Void) {
        change(&trackers)
        JSONFile.save(trackers, to: SharedFiles.url(.trackers, in: folder))
    }

    func updateNote(_ change: (inout NoteState) -> Void) {
        change(&note)
        JSONFile.save(note, to: SharedFiles.url(.note, in: folder))
    }

    func updateTodos(_ change: (inout TodoState) -> Void) {
        change(&todos)
        JSONFile.save(todos, to: SharedFiles.url(.todos, in: folder))
    }

    /// Only assigns what changed: our own saves come back through the watcher too, and an equal value must not
    /// redraw the bar.
    private func reload() {
        if let new: TrackerState = Self.load(.trackers, in: folder), new != trackers { trackers = new }
        if let new: NoteState = Self.load(.note, in: folder), new != note { note = new }
        if let new: TodoState = Self.load(.todos, in: folder), new != todos { todos = new }
    }

    private static func load<Value: Decodable>(_ name: SharedFiles.Name, in folder: URL) -> Value? {
        JSONFile.load(Value.self, from: SharedFiles.url(name, in: folder))
    }
}
```

- [ ] **Step 2: Start migration and the store at launch.** In `AppDelegate.applicationDidFinishLaunching`, directly after the two `DockReplacement` reconcile lines, insert:

```swift
        // Before any tile draws: the bar's trackers now live where the desktop widgets can see them.
        SharedMigration.run()
        do {
            try SharedStore.shared.watch()
        } catch {
            log.error("Desktop widget changes won't reach the bar: \(error)")
        }
```

Also add `import os` at the top and, below the imports, `private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "app")`.

- [ ] **Step 3: Countdowns.** In `ProductivityWidgets.swift`:
  - Replace the doc comment of `private enum Countdown` with `/// Countdown end times kept in the shared folder (not the view), so they survive the bar hiding and the desktop widgets see them too. A system notification scheduled at start fires even if the tile isn't on screen.`
  - Mark the enum `@MainActor`.
  - Delete `endKey(_:)`.
  - In `start`, replace `UserDefaults.standard.set(end.timeIntervalSince1970, forKey: endKey(id))` with `SharedStore.shared.updateTrackers { $0.countdownEnds[id] = end }`.
  - In `stop`, replace `UserDefaults.standard.removeObject(forKey: endKey(id))` with `SharedStore.shared.updateTrackers { $0.countdownEnds[id] = nil }`.

  In `CountdownTile`, replace

```swift
    @AppStorage private var end: Double

    init(id: String, label: String, minutes: Double, doneTitle: String, tint: Color) {
        (self.id, self.label, self.minutes, self.doneTitle, self.tint) = (id, label, minutes, doneTitle, tint)
        _end = AppStorage(wrappedValue: 0, Countdown.endKey(id))
    }
```

with

```swift
    /// Seconds since 1970, 0 when idle: the shape the code below was written against.
    private var end: Double { SharedStore.shared.trackers.countdownEnds[id]?.timeIntervalSince1970 ?? 0 }
```

- [ ] **Step 4: Stopwatch.** Replace all of `private struct StopwatchTile` with:

```swift
private struct StopwatchTile: View {
    private var store: SharedStore { .shared }
    private var watch: TrackerState.Stopwatch { store.trackers.stopwatch }

    var body: some View {
        if watch.start != nil {
            // Tenths tick only while running; a paused stopwatch is static.
            TimelineView(.periodic(from: .now, by: 0.1)) { face(at: $0.date) }
        } else {
            face(at: .now)
        }
    }

    private func face(at date: Date) -> StopwatchFace {
        let lap = StopwatchText.format(watch.lastLap)
        return StopwatchFace(elapsed: watch.elapsed(at: date), isRunning: watch.start != nil,
                             lastLap: watch.laps > 0 ? String(localized: "Lap \(watch.laps) · \(lap.main)\(lap.fraction)") : nil,
                             onToggle: { store.updateTrackers { $0.stopwatch.toggle(at: .now) } },
                             onLap: { store.updateTrackers { $0.stopwatch.takeLap(at: .now) } },
                             onReset: { store.updateTrackers { $0.stopwatch = TrackerState.Stopwatch() } })
    }
}
```

- [ ] **Step 5: Water.** Replace all of `private struct WaterTile` with:

```swift
private struct WaterTile: View {
    let goal: Int
    private var store: SharedStore { .shared }

    var body: some View {
        let today = TrackerState.dayKey(for: .now)
        Button {
            store.updateTrackers { $0.water.add(on: today) }
        } label: {
            WaterFace(glasses: store.trackers.water.glasses(on: today), goal: goal)
        }
        .buttonStyle(.plain)
    }
}
```

- [ ] **Step 6: Quick Note.** In `QuickNoteTile`:
  - Replace the two `@AppStorage` lines with `private var store: SharedStore { .shared }`.
  - In `body`, replace `if tile.size == .large, edited > 0 {` and the line after it with:

```swift
            if tile.size == .large, let edited = store.note.edited {
                TimelineView(.everyMinute) { note(age: ShortAge.text(since: edited, now: $0.date)) }
```

  - Replace `note(age:)` with:

```swift
    private func note(age: String?) -> NoteTile {
        NoteTile(text: Binding(get: { store.note.text },
                               set: { text in store.updateNote { $0 = NoteState(text: text, edited: .now) } }),
                 edited: age)
    }
```

- [ ] **Step 7: To-Do.** Delete `private struct StoredTodo` and its doc comment. Replace all of `private struct TodoWidgetTile` with:

```swift
private struct TodoWidgetTile: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Ticked items stay a moment, showing the tick, before they leave the list. Tapping again in that moment undoes.
    @State private var checked: Set<UUID> = []
    private var store: SharedStore { .shared }

    var body: some View {
        TodoListTile(items: store.todos.items.map { TodoItem(id: $0.id, title: $0.title, isDone: checked.contains($0.id)) },
                     onToggle: toggle,
                     onAdd: { title in store.updateTodos { $0.items.append(TodoState.Todo(title: title)) } })
    }

    private func toggle(_ id: UUID) {
        guard checked.insert(id).inserted else {
            checked.remove(id)
            return
        }
        Task {
            do {
                try await Task.sleep(for: .seconds(1.1))
            } catch {
                return   // the tile went away mid-tick; the item stays on the list
            }
            guard checked.contains(id) else { return }
            withAnimation(reduceMotion ? Motion.reduced : Motion.settle) {
                store.updateTodos { state in state.items.removeAll { $0.id == id } }
                checked.remove(id)
            }
        }
    }
}
```

- [ ] **Step 8: Build and run all tests**

Run: `xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd 2>&1 | grep -E "error:|✘|TEST (SUCCEEDED|FAILED)"`
Expected: `** TEST SUCCEEDED **`, no `✘`.

- [ ] **Step 9: Manual check that the bar and the shared file agree**

Steps:
1. Launch `build/dd/Build/Products/Debug/SuperDock.app` with a Water tile on the bar.
2. Tap it twice.
3. Run `cat ~/Library/Application\ Support/SuperDock/Widgets/trackers.json`. Expected: `"count" : 2` with today's `day`.
4. Edit the file by hand to `"count" : 5` and save. Expected: the bar shows 5 within a second.

- [ ] **Step 10: Lint** `SharedStore.swift`, `ProductivityWidgets.swift`, `AppDelegate.swift`. Expected: no output.

---

##### Task 7: Command channel (widget → app)

**Files:**
- Create: `SuperDock/DesktopWidgets/WidgetCommand.swift`
- Create: `SuperDock/DesktopWidgets/CommandInbox.swift`
- Modify: `SuperDockTests/DesktopWidgetSharingTests.swift` (add a suite)
- Modify: `project.yml`: add `WidgetCommand.swift` to `SuperDockWidgets` and `SuperDockTests` sources
- Modify: `SuperDock/App/AppDelegate.swift`

**Interfaces:**
- Produces:
  - `struct WidgetCommand: Codable, Equatable, Sendable { var action: String; var args: [String: String] = [:]; var created: Date = .now }`
  - `static let lifetime: TimeInterval = 60`
  - `func send(to: URL = SharedFiles.commands) throws`, throwing `WidgetCommandError.unwritable(URL, underlying:)`
  - `static func drain(_ folder: URL = SharedFiles.commands, now: Date = .now) -> [WidgetCommand]`
  - `@MainActor final class CommandInbox { static let shared; func handle(_ action: String, with: @escaping (WidgetCommand) -> Void); func start() throws }`
- Part 2 rule: register every handler **before** `CommandInbox.shared.start()`, which `AppDelegate` calls last in `applicationDidFinishLaunching`.

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct WidgetCommandTests {
    @Test func oldestFirstAndExpiredOnesDropped() throws {
        let folder = temporaryFolder()
        let now = Date(timeIntervalSince1970: 2_000_000)
        try WidgetCommand(action: "second", created: now - 5).send(to: folder)
        try WidgetCommand(action: "first", args: ["id": "42"], created: now - 10).send(to: folder)
        try WidgetCommand(action: "stale", created: now - 61).send(to: folder)

        let drained = WidgetCommand.drain(folder, now: now)

        #expect(drained.map(\.action) == ["first", "second"])
        #expect(drained.first?.args == ["id": "42"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test func unreadableCommandIsDeleted() throws {
        let folder = temporaryFolder()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appending(path: "0000000000001-x.json"))
        #expect(WidgetCommand.drain(folder).isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test func missingFolderMeansNoCommands() {
        #expect(WidgetCommand.drain(temporaryFolder()).isEmpty)
    }
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `xcodegen generate && <test command> WidgetCommandTests`
Expected: build failure, `cannot find 'WidgetCommand' in scope`.

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/WidgetCommand.swift`**

```swift
import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "widget-commands")

enum WidgetCommandError: Error {
    case unwritable(URL, underlying: any Error)
}

/// A desktop-widget button asking the app to do what the sandboxed widget can't (play/pause, run a Shortcut…).
/// The widget leaves one file per command in `SharedFiles.commands`; the app runs it and deletes it.
struct WidgetCommand: Codable, Equatable, Sendable {
    /// Older commands are dropped unrun, so a play/pause tapped while SuperDock was closed never fires later.
    static let lifetime: TimeInterval = 60

    var action: String
    var args: [String: String] = [:]
    var created: Date = .now

    func isExpired(at now: Date) -> Bool { now.timeIntervalSince(created) > Self.lifetime }

    /// File names start with the creation time in zero-padded milliseconds, so name order is age order.
    func send(to folder: URL = SharedFiles.commands) throws {
        let millis = Int64(created.timeIntervalSince1970 * 1_000)
        let url = folder.appending(path: String(format: "%013lld-%@.json", millis, UUID().uuidString))
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(self).write(to: url, options: .atomic)
        } catch {
            throw WidgetCommandError.unwritable(url, underlying: error)
        }
    }

    /// Every waiting command, oldest first. Each file is deleted as it's read; expired and unreadable ones are left out.
    static func drain(_ folder: URL = SharedFiles.commands, now: Date = .now) -> [WidgetCommand] {
        guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
        let files: [URL]
        do {
            files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "json" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            log.error("Couldn't list widget commands: \(error)")
            return []
        }
        return files.compactMap { url in
            defer { remove(url) }
            do {
                let command = try JSONDecoder().decode(WidgetCommand.self, from: Data(contentsOf: url))
                return command.isExpired(at: now) ? nil : command
            } catch {
                log.error("Unreadable widget command \(url.lastPathComponent): \(error)")
                return nil
            }
        }
    }

    private static func remove(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            log.error("Couldn't delete widget command \(url.lastPathComponent): \(error)")
        }
    }
}
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `<test command> WidgetCommandTests`
Expected: 3 tests passed.

- [ ] **Step 5: Write `SuperDock/DesktopWidgets/CommandInbox.swift`**

```swift
import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "widget-commands")

/// Runs the commands desktop widgets leave in `SharedFiles.commands`. Each feature registers a handler for its actions.
@MainActor
final class CommandInbox {
    static let shared = CommandInbox()

    private var handlers: [String: (WidgetCommand) -> Void] = [:]
    private var watcher: FolderWatcher?

    func handle(_ action: String, with handler: @escaping (WidgetCommand) -> Void) {
        handlers[action] = handler
    }

    /// Runs whatever arrived in the last minute while SuperDock was closed, then follows the folder.
    func start() throws {
        watcher = try FolderWatcher(SharedFiles.commands) { [weak self] in
            MainActor.assumeIsolated { self?.drain() }
        }
        drain()
    }

    private func drain() {
        for command in WidgetCommand.drain() {
            guard let handler = handlers[command.action] else {
                log.error("No handler for widget command \(command.action)")
                continue
            }
            handler(command)
        }
    }
}
```

- [ ] **Step 6: Start the inbox last at launch.** At the very end of `AppDelegate.applicationDidFinishLaunching`, add:

```swift
        // Last, so every feature has registered its command handlers first.
        do {
            try CommandInbox.shared.start()
        } catch {
            log.error("Desktop widget buttons won't reach SuperDock: \(error)")
        }
```

- [ ] **Step 7: Build, run the full tests, lint**

Run the full test command from Task 6 Step 8, then lint `WidgetCommand.swift`, `CommandInbox.swift` and `AppDelegate.swift`.
Expected: `TEST SUCCEEDED`; no lint output.

---

##### Task 8: `superdock://` links

**Files:**
- Create: `SuperDock/DesktopWidgets/SuperDockLink.swift`
- Modify: `SuperDockTests/DesktopWidgetSharingTests.swift` (add a suite)
- Modify: `project.yml`: add `SuperDockLink.swift` to `SuperDockWidgets` and `SuperDockTests` sources
- Modify: `SuperDock/Resources/Info.plist`
- Modify: `SuperDock/App/AppDelegate.swift`

**Interfaces:**
- Produces:
  - `enum SuperDockLink: Equatable { case app; case open(URL) }`
  - `init?(_ url: URL)`, which rejects anything outside the allowlist
  - `var url: URL?`, for widgets building links
  - `static let openableSchemes: Set<String>`
- Part 2 adds `case openPath(String)`, limited to paths in the app's current snapshots.

- [ ] **Step 1: Write the failing tests** (append)

```swift
struct SuperDockLinkTests {
    @Test func linksRoundTrip() throws {
        let meeting = try #require(URL(string: "https://meet.google.com/abc-defg-hij"))
        let link = try #require(SuperDockLink.open(meeting).url)
        #expect(link.scheme == "superdock")
        #expect(SuperDockLink(link) == .open(meeting))
        #expect(SuperDockLink(try #require(SuperDockLink.app.url)) == .app)
    }

    @Test func refusesUnsafeTargets() throws {
        for target in ["javascript:alert(1)", "file:///Applications/Calculator.app", "x-apple.systempreferences:"] {
            var components = URLComponents()
            components.scheme = "superdock"
            components.host = "open"
            components.queryItems = [URLQueryItem(name: "url", value: target)]
            #expect(SuperDockLink(try #require(components.url)) == nil)
        }
        #expect(SuperDockLink(try #require(URL(string: "superdock://delete?path=/"))) == nil)
        #expect(SuperDockLink(try #require(URL(string: "https://example.com"))) == nil)
    }
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `xcodegen generate && <test command> SuperDockLinkTests`
Expected: build failure, `cannot find 'SuperDockLink' in scope`.

- [ ] **Step 3: Write `SuperDock/DesktopWidgets/SuperDockLink.swift`**

```swift
import Foundation

/// Links desktop widgets use to reach the app: a widget can open only its own app, so a "Join" button links to
/// `superdock://open?url=…` and SuperDock opens the meeting. Any web page can fire these links too, so only an
/// allowlist of schemes is ever opened.
enum SuperDockLink: Equatable {
    /// Just launches SuperDock (the "Open SuperDock" state of an app-fed widget).
    case app
    case open(URL)

    static let scheme = "superdock"
    static let openableSchemes: Set<String> = ["https", "http", "mailto", "tel", "sms", "facetime", "facetime-audio",
                                               "zoommtg", "msteams"]

    init?(_ url: URL) {
        guard url.scheme == Self.scheme else { return nil }
        switch url.host() ?? "" {
        case "":
            self = .app
        case "open":
            let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "url" }?.value
            guard let target = value.flatMap(URL.init(string:)), let scheme = target.scheme?.lowercased(),
                  Self.openableSchemes.contains(scheme) else { return nil }
            self = .open(target)
        default:
            return nil
        }
    }

    var url: URL? {
        var components = URLComponents()
        components.scheme = Self.scheme
        switch self {
        case .app:
            components.host = ""
        case let .open(target):
            components.host = "open"
            components.queryItems = [URLQueryItem(name: "url", value: target.absoluteString)]
        }
        return components.url
    }
}
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `<test command> SuperDockLinkTests`
Expected: 2 tests passed.

- [ ] **Step 5: Register the scheme.** In `SuperDock/Resources/Info.plist`, before `</dict>`, add:

```xml
	<!-- Desktop widgets reach the app through superdock:// links (SuperDockLink). -->
	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleURLName</key>
			<string>dev.superdock.SuperDock</string>
			<key>CFBundleURLSchemes</key>
			<array>
				<string>superdock</string>
			</array>
		</dict>
	</array>
```

- [ ] **Step 6: Handle links in `AppDelegate`.** Add the method:

```swift
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            switch SuperDockLink(url) {
            case .app:
                continue   // launching SuperDock was the point, and it's running now
            case let .open(target):
                NSWorkspace.shared.open(target)
            case nil:
                log.error("Ignored a link SuperDock doesn't open: \(url.absoluteString, privacy: .private)")
            }
        }
    }
```

- [ ] **Step 7: Check it manually**

Steps:
1. Build and launch `build/dd/Build/Products/Debug/SuperDock.app`.
2. Run `open 'superdock://open?url=https%3A%2F%2Fexample.com'`. Expected: example.com opens in your browser.
3. Run `open 'superdock://open?url=file%3A%2F%2F%2FApplications'`. Expected: nothing opens.
4. Quit SuperDock, then run `open superdock://`. Expected: SuperDock launches.

If step 2 does nothing (the SwiftUI app didn't pass the URL to the delegate), add this to `AppDelegate`, and also call it from `application(_:open:)`, which can then be deleted:

```swift
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleGetURL(_:reply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass),
                                                     andEventID: AEEventID(kAEGetURL))
    }

    @objc private func handleGetURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let text = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue, let url = URL(string: text) else { return }
        application(NSApp, open: [url])
    }
```

- [ ] **Step 8: Lint** `SuperDockLink.swift` and `AppDelegate.swift`. Expected: no output.

---

##### Task 9: Widgets-only mode

**Files:**
- Create: `SuperDock/Dock/BarVisibility.swift`
- Create: `SuperDockTests/WidgetsOnlyModeTests.swift`
- Modify: `SuperDockTests/Phase7Tests.swift:4` (`private final class FakeDockPrefs` → `final class FakeDockPrefs`)
- Modify: `project.yml`: add `SuperDock/Dock/BarVisibility.swift` to `SuperDockTests` sources
- Modify: `SuperDock/Dock/BarController.swift` (`layout()`)
- Modify: `SuperDock/App/AppDelegate.swift`
- Modify: `SuperDock/App/SuperDockApp.swift` (`MenuContent`)
- Modify: `SuperDock/Settings/PlacementSettings.swift`

**Interfaces:**
- Consumes: `DockReplacement` (`SuperDock/Dock/DockReplacement.swift`), including `reconcile(enabled:) -> Bool` from the Dock fix.
- Produces:
  - `enum BarVisibility { static let key = "bar.visible" }`
  - `static func isVisible(_ defaults: UserDefaults = .standard) -> Bool`, `true` unless set
  - `static func set(_ visible: Bool, defaults: UserDefaults = .standard, replacement: DockReplacement = .standard)`

- [ ] **Step 1: Write the failing tests**

Make `FakeDockPrefs` internal by deleting `private` on `SuperDockTests/Phase7Tests.swift:4`. Then create `SuperDockTests/WidgetsOnlyModeTests.swift`:

```swift
import Foundation
import Testing

struct WidgetsOnlyModeTests {
    @Test func barIsVisibleUntilTurnedOff() throws {
        let defaults = try #require(UserDefaults(suiteName: "bar-\(UUID().uuidString)"))
        #expect(BarVisibility.isVisible(defaults))
        BarVisibility.set(false, defaults: defaults, replacement: replacement(FakeDockPrefs()))
        #expect(!BarVisibility.isVisible(defaults))
    }

    @Test func hidingTheBarEndsReplacementModeAndRestoresTheDock() throws {
        let defaults = try #require(UserDefaults(suiteName: "bar-\(UUID().uuidString)"))
        let prefs = FakeDockPrefs()
        prefs.values = ["autohide": false]
        let replacement = replacement(prefs)
        defaults.set(true, forKey: DockReplacement.enabledKey)
        replacement.apply()

        BarVisibility.set(false, defaults: defaults, replacement: replacement)

        #expect(!defaults.bool(forKey: DockReplacement.enabledKey))
        #expect(prefs.values["autohide"] as? Bool == false)
        #expect(!replacement.isApplied)
    }

    @Test func showingTheBarLeavesReplacementAlone() throws {
        let defaults = try #require(UserDefaults(suiteName: "bar-\(UUID().uuidString)"))
        defaults.set(true, forKey: DockReplacement.enabledKey)
        BarVisibility.set(true, defaults: defaults, replacement: replacement(FakeDockPrefs()))
        #expect(defaults.bool(forKey: DockReplacement.enabledKey))
    }

    private func replacement(_ prefs: FakeDockPrefs) -> DockReplacement {
        DockReplacement(prefs: prefs, flagFile: FileManager.default.temporaryDirectory
            .appending(path: "superdock-bar-\(UUID().uuidString)/dock-replaced.json"))
    }
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `xcodegen generate && <test command> WidgetsOnlyModeTests`
Expected: build failure, `cannot find 'BarVisibility' in scope`.

- [ ] **Step 3: Write `SuperDock/Dock/BarVisibility.swift`**

```swift
import Foundation

/// The bar beside the Dock, or desktop widgets only (spec §4). The bar is on unless the user turns it off.
enum BarVisibility {
    static let key = "bar.visible"

    static func isVisible(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: key) as? Bool ?? true
    }

    /// Turning the bar off also ends Dock replacement: a hidden Dock with no bar would leave no Dock at all.
    static func set(_ visible: Bool, defaults: UserDefaults = .standard, replacement: DockReplacement = .standard) {
        defaults.set(visible, forKey: key)
        guard !visible else { return }
        replacement.restore()
        defaults.set(false, forKey: DockReplacement.enabledKey)
    }
}
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `<test command> WidgetsOnlyModeTests`
Expected: 3 tests passed.

- [ ] **Step 5: Hide the bar.** In `BarController.swift`, make the first line of `private func layout()`:

```swift
        guard BarVisibility.isVisible() else { return hideBar() }
```

and add below `layout()`:

```swift
    /// Widgets-only mode. Hiding the panel turns `bar.isActive` off, which unmounts every tile and so stops the
    /// services behind them.
    private func hideBar() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        updateActivity()
    }
```

`layout()` already runs on every `UserDefaults` change, so the toggle takes effect immediately.

- [ ] **Step 6: Launch behaviour.** In `AppDelegate.applicationDidFinishLaunching`:
  - Change the reconcile line to `let replaces = DockReplacement.standard.reconcile(enabled: DockReplacement.isEnabled && BarVisibility.isVisible())`.
  - Replace `if Onboarding.isNeeded { Onboarding.show() } else { Onboarding.showAccessibilityIfNeeded() }` with:

```swift
        // Widgets-only mode needs no Accessibility at launch; features that use it ask on first use.
        if Onboarding.isNeeded {
            Onboarding.show()
        } else if BarVisibility.isVisible() {
            Onboarding.showAccessibilityIfNeeded()
        }
```

- [ ] **Step 7: Menu toggle.** In `SuperDockApp.swift` `MenuContent`, add the property `@AppStorage(BarVisibility.key) private var showsBar = true`, and add this as the first item inside the existing `Section`:

```swift
            Toggle("Show Bar", isOn: Binding(get: { showsBar }, set: { BarVisibility.set($0) }))
```

- [ ] **Step 8: Settings picker.** In `PlacementSettings`:
  - Add `@AppStorage(BarVisibility.key) private var showsBar = true`.
  - Make this the first section of the `Form`:

```swift
                Section {
                    Picker("Show SuperDock as", selection: Binding(get: { showsBar }, set: { BarVisibility.set($0) })) {
                        Text("Bar beside the Dock").tag(true)
                        Text("Desktop widgets only").tag(false)
                    }
                    .pickerStyle(.radioGroup)
                    if !showsBar {
                        Text("Add widgets: right-click the desktop, choose Edit Widgets, and search for SuperDock.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
```

  - Wrap the three existing sections (diagram, position and gap, replace the Dock) in `Group { … }.disabled(!showsBar)`.

- [ ] **Step 9: Build, run all tests, check manually**

Run the full test command from Task 6 Step 8. Expected: `TEST SUCCEEDED`.

Manual check:
1. Launch the Debug app with tiles on the bar.
2. Menu bar → untick **Show Bar**. Expected: the bar disappears immediately, and Activity Monitor shows SuperDock's CPU settling near 0%.
3. Press ⌥Tab. Expected: the switcher still works.
4. Settings → Placement shows "Desktop widgets only" selected, with the rest of the pane greyed out.
5. Tick **Show Bar**. Expected: the bar is back.
6. Turn on "Replace the system Dock", then untick **Show Bar**. Expected: the system Dock comes back.

- [ ] **Step 10: Lint** every file changed in this task. Expected: no output.

---

##### Task 10: Onboarding offers "Desktop widgets only"

**Files:**
- Create: `SuperDock/App/Onboarding/OnboardingFlow.swift`
- Modify: `SuperDock/App/Onboarding/OnboardingView.swift` (delete the `OnboardingStep` enum at lines 4–6; state, footer, step switch, button, select)
- Modify: `SuperDock/App/Onboarding/OnboardingSteps.swift` (`stepLabel`, placement step, new cards and step)
- Modify: `SuperDockTests/WidgetsOnlyModeTests.swift`
- Modify: `project.yml`: add `SuperDock/App/Onboarding/OnboardingFlow.swift` to `SuperDockTests` sources

**Interfaces:**
- Consumes: `BarVisibility` (Task 9).
- Produces:
  - `enum OnboardingStep: Int, CaseIterable { case welcome, placement, accessibility, starter, addWidgets }`
  - `static func sequence(showsBar: Bool) -> [OnboardingStep]`
  - `func stepLabel(_ step: OnboardingStep, in sequence: [OnboardingStep] = OnboardingStep.sequence(showsBar: true)) -> String`

- [ ] **Step 1: Write the failing test** (append inside `WidgetsOnlyModeTests`)

```swift
    @Test func onboardingSkipsAccessibilityAndStarterForWidgetsOnly() {
        #expect(OnboardingStep.sequence(showsBar: true) == [.welcome, .placement, .accessibility, .starter])
        #expect(OnboardingStep.sequence(showsBar: false) == [.welcome, .placement, .addWidgets])
    }
```

- [ ] **Step 2: Run it to see it fail**

Run: `xcodegen generate && <test command> WidgetsOnlyModeTests`
Expected: build failure, `type 'OnboardingStep' has no member 'sequence'` (or `cannot find 'OnboardingStep'`).

- [ ] **Step 3: Write `SuperDock/App/Onboarding/OnboardingFlow.swift`, and delete the enum from `OnboardingView.swift`**

```swift
enum OnboardingStep: Int, CaseIterable {
    case welcome, placement, accessibility, starter, addWidgets

    /// Widgets only skips Accessibility (only the bar needs it at first launch) and the starter bar.
    static func sequence(showsBar: Bool) -> [OnboardingStep] {
        showsBar ? [.welcome, .placement, .accessibility, .starter] : [.welcome, .placement, .addWidgets]
    }
}
```

- [ ] **Step 4: Run the test to see it pass**

Run: `<test command> WidgetsOnlyModeTests`
Expected: 4 tests passed.

- [ ] **Step 5: Step labels.** In `OnboardingSteps.swift`, replace `private func stepLabel` with:

```swift
private func stepLabel(_ step: OnboardingStep, in sequence: [OnboardingStep] = OnboardingStep.sequence(showsBar: true)) -> String {
    let number = (sequence.firstIndex(of: step) ?? 0) + 1
    return String(localized: "Step \(number) of \(sequence.count)").uppercased()
}
```

- [ ] **Step 6: Placement step with a fourth "Widgets" card.** Replace `struct OnboardingPlacementStep` with:

```swift
struct OnboardingPlacementStep: View {
    let position: BarPosition
    let showsBar: Bool
    let select: (BarPosition) -> Void
    let selectWidgetsOnly: () -> Void

    private static let options: [(BarPosition, String)] = [
        (.leading, String(localized: "Left")), (.trailing, String(localized: "Right")), (.outside, String(localized: "Above"))
    ]

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                OnboardingHeroPanel()
                if showsBar {
                    OnboardingPlacementPreview(position: position)
                    OnboardingLivePreviewChip()
                } else {
                    OnboardingWidgetsPreview().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(height: OnboardingTheme.heroHeight)
            StepText(label: stepLabel(.placement, in: OnboardingStep.sequence(showsBar: showsBar)),
                     heading: String(localized: "Where should I sit?"),
                     copy: String(localized: "Next to your Dock, or only as widgets on your desktop. You can change this any time in Settings.")) {
                HStack(spacing: 8) {
                    ForEach(Self.options, id: \.0) { option, title in
                        let selected = showsBar && option == position
                        Button { select(option) } label: {
                            PlacementCard(option: option, title: title, selected: selected)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                    Button(action: selectWidgetsOnly) { WidgetsOnlyCard(selected: !showsBar) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(showsBar ? [] : .isSelected)
                }
                .padding(.top, 14)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct WidgetsOnlyCard: View {
    let selected: Bool

    var body: some View {
        VStack(spacing: 0) {
            Grid(horizontalSpacing: 2.5, verticalSpacing: 2.5) {
                GridRow { square(Palette.coral); square(OnboardingTheme.pill) }
                GridRow { square(OnboardingTheme.pill); square(Palette.coral) }
            }
            .frame(height: 20)
            .padding(.top, 19)
            Text("Widgets")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(OnboardingTheme.ink)
                .frame(height: 16)
                .padding(.top, 5)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 66.5, alignment: .top)
        .onboardingCard(radius: 14, selected: selected)
        .contentShape(Rectangle())
    }

    private func square(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 2.5, style: .continuous).fill(color).frame(width: 9, height: 8.75)
    }
}

/// Four desktop widgets in the hero panel: what widgets-only mode gives you.
struct OnboardingWidgetsPreview: View {
    var body: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow { tile(Palette.coral); tile(Color(rgb: 0x3263BA)) }
            GridRow { tile(Color(rgb: 0x2E8583)); tile(Color(rgb: 0x8A4C82)) }
        }
    }

    private func tile(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(color.gradient).frame(width: 64, height: 64)
    }
}

// MARK: 3b · Add widgets (widgets only)

struct OnboardingAddWidgetsStep: View {
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                OnboardingHeroPanel()
                OnboardingWidgetsPreview()
            }
            .frame(height: OnboardingTheme.heroHeight)
            StepText(label: stepLabel(.addWidgets, in: OnboardingStep.sequence(showsBar: false)),
                     heading: String(localized: "Put me on your desktop"),
                     copy: String(localized: """
                        Right-click your desktop, choose Edit Widgets and search for SuperDock. Add as many as you like; \
                        I'll keep them up to date from the menu bar.
                        """))
            Spacer(minLength: 0)
        }
    }
}
```

- [ ] **Step 7: Wire up `OnboardingView`**

1. Add the state `@State private var showsBar: Bool`. In `init`, add the parameter `showsBar: Bool = BarVisibility.isVisible()` after `position`, and `_showsBar = State(initialValue: showsBar)`.
2. Add the computed property `private var sequence: [OnboardingStep] { OnboardingStep.sequence(showsBar: showsBar) }`.
3. In `footer`, replace the `PageDots(...)` line with:

```swift
            if onAccessGranted == nil { PageDots(current: sequence.firstIndex(of: step) ?? 0, count: sequence.count) }
```

4. In `stepView`, replace the `.placement` case and add an `.addWidgets` case:

```swift
        case .placement:
            OnboardingPlacementStep(position: position, showsBar: showsBar, select: select, selectWidgetsOnly: selectWidgetsOnly)
        case .addWidgets: OnboardingAddWidgetsStep()
```

5. In `primaryButton`, replace the `.placement` case and add an `.addWidgets` case; the button fill becomes `step == .starter || step == .addWidgets ? Palette.coral : OnboardingTheme.ink`:

```swift
        case .placement: (String(localized: "Continue"), { go(to: showsBar ? .accessibility : .addWidgets) })
        case .addWidgets: (String(localized: "Finish"), finish)
```

6. In `select(_:)`, add as the first line `showsBar = true; BarVisibility.set(true)` (as two statements), and add:

```swift
    private func selectWidgetsOnly() {
        withAnimation(animation(Motion.settle)) { showsBar = false }
        BarVisibility.set(false)
    }
```

7. In `finish()`, change `onFinish(starter)` to `onFinish(showsBar ? starter : .justMe)`, so a later switch back to the bar starts empty, with its "Add widgets" invitation.

- [ ] **Step 8: Build, run all tests, check manually**

Run the full test command. Expected: `TEST SUCCEEDED`.

Manual check:
1. Run `defaults delete dev.superdock.SuperDock onboarding.done; defaults delete dev.superdock.SuperDock bar.visible`, then launch the Debug app.
2. Expected: 4 page dots. Placement shows Left / Right / Above / Widgets.
3. Pick **Widgets**. Expected: the dots become 3 and the hero shows four tiles.
4. Continue. Expected: "Put me on your desktop", labelled "STEP 3 OF 3".
5. Finish. Expected: no Accessibility prompt and no bar.
6. Repeat, picking **Right**. Expected: the old 4-step flow, unchanged.
7. Settings → onboarding gallery, if `GalleryRenderer` is used: still renders.

- [ ] **Step 9: Lint** `OnboardingFlow.swift`, `OnboardingView.swift`, `OnboardingSteps.swift` and the test file. Expected: no output.

---

##### Task 11: Part 1 verification

- [ ] **Step 1: Full test run.** Run: `xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd 2>&1 | grep -E "error:|✘|Test run with|TEST (SUCCEEDED|FAILED)"`. Expected: `TEST SUCCEEDED`, with the count including the new suites (`SharedFilesTests` 5, `FolderWatcherTests` 1, `SharedMigrationTests` 2, `WidgetCommandTests` 3, `SuperDockLinkTests` 2, `WidgetsOnlyModeTests` 4).
- [ ] **Step 2: Whole-repo lint.** Run: `swiftlint lint --quiet`. Expected: no new warnings compared with `git stash; swiftlint lint --quiet; git stash pop` (spot-check the files touched in Part 1).
- [ ] **Step 3: Existing desktop widgets still work.** With the Debug build running, the AI Limits, Coding Agents and Date desktop widgets still render, and Edit Widget still lists themes. This confirms the entitlement change broke nothing.
- [ ] **Step 4: Release-style build.** Run `scripts/release.sh 1.2.0-test` (ad-hoc), then launch `build/dist/SuperDock.app`. Expected: it launches, and `codesign -d --entitlements - build/dist/SuperDock.app/Contents/PlugIns/SuperDockWidgets.appex` shows the read-write exception (release.sh re-signs with `SuperDockWidgets/SuperDockWidgets.entitlements`, which xcodegen regenerated in Task 3).
- [ ] **Step 5: Report** to the owner: test and lint output, the spike findings, the manual-check results, and the list of uncommitted files. Then write Part 2 (`2026-12-01-desktop-widgets-02-ports.md`) using the interfaces above.

---

## 9. Outlines for Parts 2–4 (write each in full before running it)

These outlines list what each part must cover, plus the problems already spotted, so nothing is forgotten. Each must become a full plan file in the same format as Part 1 (exact files, interfaces, failing test first, code, commands, expected output), written once the part before it has landed and its real interfaces are known.

### 9.1 Part 2: ports (`2026-12-01-desktop-widgets-02-ports.md`)

1. **Plumbing for app-fed widgets:**
   - `Snapshot<Value: Codable & Sendable> { writtenAt: Date; value: Value }` with `isFresh(now:every:)`, where stale means older than 2× the kind's interval.
   - `OpenSuperDockView`: the whole widget links to `SuperDockLink.app.url`, with no buttons.
   - Per-kind gaps in `DesktopWidgetReloads`, plus a `subscribe(to:)` case per app-fed kind.
2. **Bundle shape:** flat or nested per group, following the Part 1 spike. New kinds are named `dev.superdock.<bar id>`.
3. **Pattern for splitting views:** for each tile, pull a pure `View` taking a `Content` value out of the `SuperWidget` wrapper (as `AILimitsView.Content` does), and add the view files to the `SuperDockWidgets` sources in `project.yml`.
4. **Time (7):** Clock, World Clock, Analog (one entry per minute), Progress, Week Number, Moon Phase, Month Calendar (with an L size). All self-contained.
5. **Productivity (6):** `AppIntent`s that run in the extension and write the shared files with `JSONFile`:
   - `AddWaterIntent`, `ToggleStopwatchIntent`, `LapStopwatchIntent`, `ResetStopwatchIntent`, `StartCountdownIntent(id, minutes)`, `StopCountdownIntent(id)`, `CompleteTodoIntent(id)`.
   - The water goal is a configuration parameter (default 8).
   - Quick Note: tapping opens the note editor in SuperDock. That needs a new `SuperDockLink` case or a command, plus a small editor window in the app.

   **Problem to solve:** today `Countdown.start` schedules the "done" notification, and a timer started from a widget wouldn't get one. Move the scheduling into the app. `SharedStore` sees `countdownEnds` change, then schedules or cancels the `UNNotificationRequest`, so the bar and the widget behave the same.
6. **Fun/Dev self-contained (4):**
   - Dice and 8 Ball: an intent re-rolls and saves state to a new shared file.
   - UUID and Password: an intent copies the value. Check that `NSPasteboard.general` works in the sandboxed extension; if not, send a `clipboard.copy` command to the app.
7. **Weather (4):**
   - Compile `WeatherService` into the extension.
   - The app writes `weather-location.json` from Settings.
   - Uses the `network.client` entitlement from Part 1.
   - Timeline `.after(30 min)`; on failure, keep the last good value with its age.
8. **System (7):**
   - Battery (IOKit power sources), Disk and Uptime (`sysctl kern.boottime`, `Text(style: .relative)`) are self-contained.
   - Thermal, CPU, Memory and Network are app-fed. A new `SystemHistory` recorder samples once a minute while those widgets are placed and keeps 60 points in `system-history.json`; reload about every 30 min.
9. **Media/controls (3):**
   - Now Playing: the app writes `now-playing.json` + `artwork.jpg` (downsized) on track change; the widget draws `NowPlayingView`; commands `nowPlaying.toggle`, `.next`, `.previous`; progress via `ProgressView(timerInterval:)`.
   - **Measure the reload budget** (spec §9 risk 2) with WidgetKit developer mode off. Fallback: at most one reload every 3 min.
   - Quick Actions: one command per action.
   - Wi-Fi: snapshot (needs Location for the network name).
10. **Files (2):**
    - `stack.json` and `apps.json`, with icons cached as PNGs in the shared folder.
    - Add `SuperDockLink.openPath(String)`, accepted only when the path is in the current snapshot.
11. **Dev app-fed (2):** Ports (`lsof`) and Git Status (the repo path from the tile's settings).
12. **Gallery:** extend `GalleryRenderer` to render every desktop widget at every size and theme, for review against `design/mockups`.
13. **Verification:** place each widget, and tap everything with the app both running and quit.

### 9.2 Part 3: new widgets (`…-03-new-widgets.md`)

1. **Permissions flow** (spec §3.6):
   - When a placed widget needs Calendars, Reminders, Contacts, Notifications or Location, the app shows an explanation sheet, then the system prompt.
   - Until access is granted, the widget shows **Grant access**.
   - Settings → Desktop Widgets lists each permission and its state.
   - New `Info.plist` usage strings: `NSCalendarsFullAccessUsageDescription`, `NSRemindersFullAccessUsageDescription`, `NSContactsUsageDescription`, `NSLocationWhenInUseUsageDescription` (for the Wi-Fi name).
2. **Focus:**
   - Top 3 Today: `top3.json`, edited from a small menu-bar window.
   - Focus Stats: `focus-log.json`, appended once per session id by whoever first sees the end.
   - App Time Today: `NSWorkspace` activation tracking; idle pause after 2 min (`CGEventSource.secondsSinceLastEventType`) and while locked; 30 days kept.
   - Shortcuts Launcher: `shortcuts list` writes `shortcuts.json`; command `shortcuts.run`, which runs `/usr/bin/shortcuts run <name>`.
   - Favorite Contacts: `contacts.json`; commands open `tel:`, `facetime:` and `sms:`.
3. **Habits and Mood:** `habits.json` (habit names come from the widget configuration; ticks per date; streak maths unit-tested); `mood.json`.
4. **Calendar:**
   - EventKit in the app writes `calendar.json` (the next 48 h).
   - Up Next shows a live countdown and a Join link detected in the URL, location or notes (Zoom, Meet, Teams; unit-tested).
   - Agenda.
   - Reminders: `reminders.json` plus the `reminders.complete` command.
   - Countdown: configuration intent with title and date.
   - Birthdays: `birthdays.json`, storing only names and month/day.
   - Time-Zone Planner: overlap maths unit-tested.
5. **Info:**
   - Headlines: RSS 2.0 and Atom via `XMLParser`, with fixtures.
   - Currency: Frankfurter.
   - Air Quality: Open-Meteo `air-quality-api`; pollen only when returned.
   - Quote of the Day: 365 public-domain quotes as a bundled JSON.
   - Stocks & Crypto: CoinGecko, plus Finnhub using the key from `keys.json`.
   - Photo Frame: `Photos/`, up to 20 JPEGs of ≤ 800 px, one timeline entry per hour.
6. **Health:**
   - Read `health.json` from iCloud Drive (`startDownloadingUbiquitousItem`) and copy it into the shared folder; manual sleep and weight go to `health-manual.json`.
   - Widgets: Steps, Sleep, Heart Rate, Activity, Weight, each showing "as of HH:mm".
   - Break Reminder: interval configuration, the app sends the alert, and a skip button.
7. **Devices:** `ioreg -r -k BatteryPercent` (HID devices) plus `system_profiler SPBluetoothDataType -json` (AirPods), at most every 10 min, written to `devices.json`.

### 9.3 Part 4: docs and release (`…-04-docs-release.md`)

- `docs/desktop-widgets.md`: every widget, its data source, and what works with SuperDock closed.
- `docs/iphone-health-shortcut.md`: step-by-step Shortcut build (Find Health Samples → Dictionary → Save File to `iCloud Drive/SuperDock/health.json`, overwrite) plus the Personal Automation, using the JSON format from spec §6.2.
- README section, and 1.2 release notes (`packaging/release-notes.md`): widgets-only mode, 61 new desktop widgets, the Dock crash-recovery fix, and the Finnhub key note.
- Bump `MARKETING_VERSION` through `scripts/release.sh 1.2.0`; update the Homebrew cask checksum after publishing.

---

## 10. How to resume

### 10.1 First decision: how to run Part 1

1. **Inline (recommended):** one session runs the tasks in order with `superpowers:executing-plans`, with a checkpoint after each task.
2. **Subagent-driven:** one fresh subagent per task with review in between (`superpowers:subagent-driven-development`). Slower and costs more, since each agent starts with no context.

### 10.2 Prompt for a fresh session

> Read `docs/superpowers/desktop-widgets-full-plan.md`. Check `git status` against §1.3. Then run Part 1 (`docs/superpowers/plans/2026-12-01-desktop-widgets-01-foundation.md`) inline with superpowers:executing-plans, starting at Task 1 (the spike). Don't commit. After each task, report the actual test and lint output.

### 10.3 Commands

```bash
# Regenerate the Xcode project after project.yml changes
xcodegen generate

# Build (Debug)
xcodebuild build -project SuperDock.xcodeproj -scheme SuperDock -configuration Debug -derivedDataPath build/dd 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)"

# All tests
xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd 2>&1 | grep -E "error:|✘|Test run with|TEST (SUCCEEDED|FAILED)"

# One suite
xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd -only-testing:SuperDockTests/<Suite>

# Lint
swiftlint lint --quiet

# Launchable local build (ad-hoc, re-signed) → build/dist/SuperDock.app
scripts/release.sh 1.2.0-test

# If the Dock ever disappears again
defaults delete com.apple.dock autohide-delay; defaults delete com.apple.dock autohide; killall Dock
```

### 10.4 Where things live

| What | Path |
|---|---|
| This record | `docs/superpowers/desktop-widgets-full-plan.md` |
| Spec (working copy) | `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md` |
| Plan index | `docs/superpowers/plans/2026-12-01-desktop-widgets-00-index.md` |
| Part 1 plan | `docs/superpowers/plans/2026-12-01-desktop-widgets-01-foundation.md` |
| Product spec for the whole app | `SUPERDOCK.md` |
| Design mockups (the source of truth for visuals) | `design/mockups/` |
| Crash reports from the incident | `~/Library/Logs/DiagnosticReports/SuperDock-2026-12-01-22*.ips` |
