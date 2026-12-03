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

struct EditorLinkTests {
    @Test func editorLinksRoundTrip() throws {
        for link in [SuperDockLink.note, .todo] {
            let url = try #require(link.url)
            #expect(url.absoluteString == "superdock://\(link == .note ? "note" : "todo")")
            #expect(SuperDockLink(url) == link)
        }
    }
}

struct WeatherCacheTests {
    @Test func reportsSurviveTheCache() throws {
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "Fixtures/open-meteo-forecast.json")
        let report = try WeatherService.report(from: Data(contentsOf: fixture), fetchedAt: Date(timeIntervalSince1970: 1_800_000_000))
        let decoded = try JSONDecoder().decode(WeatherService.Report.self, from: JSONEncoder().encode(report))
        #expect(decoded == report)
    }

    @Test func prefsFromAnotherVersionStillLoad() throws {
        let prefs = try JSONDecoder().decode(DesktopWidgetPrefs.self, from: Data(#"{"gitRepository":"/repo","future":1}"#.utf8))
        #expect(prefs.gitRepositories == ["/repo"])
        #expect(prefs.place == nil)
        #expect(prefs.unit == DesktopWidgetPrefs.defaultUnit)
    }

    @Test func singleFoldersFrom12BecomeListsAndStayLists() throws {
        let old = try JSONDecoder().decode(DesktopWidgetPrefs.self,
                                           from: Data(#"{"gitRepository":"","photoFolder":"/pics"}"#.utf8))
        #expect(old.gitRepositories.isEmpty)
        #expect(old.photoFolders == ["/pics"])
        var prefs = old
        prefs.gitRepositories = ["/a", "/b"]
        let again = try JSONDecoder().decode(DesktopWidgetPrefs.self, from: JSONEncoder().encode(prefs))
        #expect(again == prefs)
    }
}

struct AppFedTests {
    @Test func appFedReadsTellClosedWaitingAndReady() {
        let folder = scratchFolder()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(AppFed.read(.wifi, as: WiFiFile.self, now: now, in: folder) == .closed)
        JSONFile.save(AppAlive(date: now - 100), to: SharedFiles.url(.alive, in: folder))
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
