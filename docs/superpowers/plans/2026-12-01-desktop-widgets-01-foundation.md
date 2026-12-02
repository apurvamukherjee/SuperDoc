# Desktop Widgets Part 1: Foundation Implementation Plan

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

## Global Constraints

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

## File Structure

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

### Task 1: Spike: prove the three risky assumptions (throwaway)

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

### Task 2: Shared folder and its data models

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

### Task 3: Widget entitlements (read-write shared folder and network)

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

### Task 4: Folder watcher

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

### Task 5: Copy the bar's trackers into the shared folder (migration)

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

### Task 6: Bar tiles read and write the shared folder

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

### Task 7: Command channel (widget → app)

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

### Task 8: `superdock://` links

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

### Task 9: Widgets-only mode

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

### Task 10: Onboarding offers "Desktop widgets only"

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

### Task 11: Part 1 verification

- [ ] **Step 1: Full test run.** Run: `xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd 2>&1 | grep -E "error:|✘|Test run with|TEST (SUCCEEDED|FAILED)"`. Expected: `TEST SUCCEEDED`, with the count including the new suites (`SharedFilesTests` 5, `FolderWatcherTests` 1, `SharedMigrationTests` 2, `WidgetCommandTests` 3, `SuperDockLinkTests` 2, `WidgetsOnlyModeTests` 4).
- [ ] **Step 2: Whole-repo lint.** Run: `swiftlint lint --quiet`. Expected: no new warnings compared with `git stash; swiftlint lint --quiet; git stash pop` (spot-check the files touched in Part 1).
- [ ] **Step 3: Existing desktop widgets still work.** With the Debug build running, the AI Limits, Coding Agents and Date desktop widgets still render, and Edit Widget still lists themes. This confirms the entitlement change broke nothing.
- [ ] **Step 4: Release-style build.** Run `scripts/release.sh 1.2.0-test` (ad-hoc), then launch `build/dist/SuperDock.app`. Expected: it launches, and `codesign -d --entitlements - build/dist/SuperDock.app/Contents/PlugIns/SuperDockWidgets.appex` shows the read-write exception (release.sh re-signs with `SuperDockWidgets/SuperDockWidgets.entitlements`, which xcodegen regenerated in Task 3).
- [ ] **Step 5: Report** to the owner: test and lint output, the spike findings, the manual-check results, and the list of uncommitted files. Then write Part 2 (`2026-12-01-desktop-widgets-02-ports.md`) using the interfaces above.
