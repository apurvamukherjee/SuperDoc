#if DEBUG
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
#endif
