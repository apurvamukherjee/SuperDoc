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

struct DayCountAndZoneTests {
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
