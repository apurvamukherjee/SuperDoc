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
        #expect(water == TrackerState.Water(day: "2026-12-01", count: 1, history: ["2026-11-30": 5]))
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

struct SuperDockLinkTests {
    @Test func widgetClicksRoundTripAndRefuseOtherInput() throws {
        let weather = SuperDockLink.tap(kind: "dev.superdock.weather.current", path: nil)
        #expect(SuperDockLink(try #require(weather.url)) == weather)
        let git = SuperDockLink.tap(kind: "dev.superdock.dev.gitStatus", path: "/Users/me/my repo")
        #expect(SuperDockLink(try #require(git.url)) == git)
        // Only SuperDock's own kinds, and only absolute paths (which `open` then checks against SuperDock's lists).
        #expect(SuperDockLink(try #require(URL(string: "superdock://tap?kind=com.evil.thing"))) == nil)
        #expect(SuperDockLink(try #require(URL(string: "superdock://tap?kind=dev.superdock.photos&path=relative"))) ==
                .tap(kind: "dev.superdock.photos", path: nil))
    }

    @Test func clicksOpenTheRightKindOfThing() {
        #expect(WidgetTaps.target(for: DesktopWidgetKind.upNext) == .app("com.apple.iCal"))
        #expect(WidgetTaps.target(for: DesktopWidgetKind.bar("weather.current")) == .app("com.apple.weather"))
        #expect(WidgetTaps.target(for: DesktopWidgetKind.battery) == .settings("com.apple.Battery-Settings.extension"))
        #expect(WidgetTaps.target(for: DesktopWidgetKind.note) == .note)
        #expect(WidgetTaps.target(for: DesktopWidgetKind.git) == .folder)
        #expect(WidgetTaps.target(for: DesktopWidgetKind.pomodoro) == .superDock)
        #expect(WidgetTaps.target(for: "dev.superdock.unknown") == .superDock)
    }

    @Test func placesSurviveTheEditWidgetID() throws {
        let place = WeatherService.Place(name: "Portland, Oregon, United States", latitude: 45.52, longitude: -122.68)
        #expect(WeatherService.Place(id: place.id) == place)
        #expect(WeatherService.Place(id: "not a place") == nil)
    }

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
