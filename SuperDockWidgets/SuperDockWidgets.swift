import AppIntents
import AppKit
import SwiftUI
import WidgetKit

@main
struct SuperDockWidgets: WidgetBundle {
    var body: some Widget {
        AILimitsDesktopWidget()
        AgentsDesktopWidget()
        DateDesktopWidget()
        ClockDesktopWidget()
        WorldClockDesktopWidget()
        AnalogClockDesktopWidget()
        ProgressDesktopWidget()
        WeekNumberDesktopWidget()
        MoonDesktopWidget()
        MonthCalendarDesktopWidget()
        PomodoroDesktopWidget()
        TimerDesktopWidget()
        StopwatchDesktopWidget()
        WaterDesktopWidget()
        NoteDesktopWidget()
        TodoDesktopWidget()
        DiceDesktopWidget()
        EightBallDesktopWidget()
        UUIDDesktopWidget()
        PasswordDesktopWidget()
        WeatherDesktopWidget()
        SevenDayDesktopWidget()
        SunDesktopWidget()
        WeatherDetailDesktopWidget()
        BatteryDesktopWidget()
        DiskDesktopWidget()
        UptimeDesktopWidget()
        ThermalDesktopWidget()
        CPUDesktopWidget()
        MemoryDesktopWidget()
        NetworkDesktopWidget()
        NowPlayingDesktopWidget()
        QuickActionsDesktopWidget()
        WiFiDesktopWidget()
        StackDesktopWidget()
        AppLauncherDesktopWidget()
        PortsDesktopWidget()
        GitDesktopWidget()
        UpNextDesktopWidget()
        AgendaDesktopWidget()
        RemindersDesktopWidget()
        BirthdaysDesktopWidget()
        CountdownDesktopWidget()
        TimeZonesDesktopWidget()
        MoodDesktopWidget()
        HabitsDesktopWidget()
        Top3DesktopWidget()
        FocusStatsDesktopWidget()
        BreakDesktopWidget()
        AppTimeDesktopWidget()
        ShortcutsDesktopWidget()
        ContactsDesktopWidget()
        HeadlinesDesktopWidget()
        RatesDesktopWidget()
        AirQualityDesktopWidget()
        QuoteDesktopWidget()
        MarketsDesktopWidget()
        StepsDesktopWidget()
        SleepDesktopWidget()
        HeartRateDesktopWidget()
        ActivityDesktopWidget()
        WeightDesktopWidget()
        PhotoFrameDesktopWidget()
        DeviceBatteriesDesktopWidget()
    }
}

// MARK: - Widgets

struct AILimitsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.aiLimits, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: AILimitsView.Content.sample, read: Self.read)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.aiLimits) { content, _ in AILimitsView(content: content) }
        }
        .configurationDisplayName("AI Limits")
        .description("Claude and Codex usage limits, in your own theme.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }

    /// An entry a minute keeps the reset countdowns right: entries are free, reloads come out of a daily budget.
    nonisolated static func read(now: Date) -> [(date: Date, value: AILimitsView.Content)] {
        let usage: [AIProvider: AIUsage] = [
            .claude: AIUsageReader.claude(limitsFile: DesktopWidgetFiles.claudeLimits),
            .codex: AIUsageReader.codex(sessionsRoot: DesktopWidgetFiles.codexSessions)
        ].compactMapValues { $0 }
        return EntryDates.minutes(from: now, count: 30).map { date in
            // The widget can't see Claude's settings, so it only asks to connect when there's no data at all.
            (date, AILimitsView.Content(usage: usage, providers: AIProvider.allCases, claudeConnected: !usage.isEmpty, now: date))
        }
    }
}

struct AgentsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.agents, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: AgentItem.samples(now: .now), read: Self.read)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.agents) { agents, date in
                AgentsListView(agents: agents, now: date, live: true)
            }
        }
        .configurationDisplayName("Coding Agents")
        .description("Your Claude Code and Codex sessions: who's working and who needs you.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }

    /// Statuses are read once per reload and later entries only move "12m" along; SuperDock reloads the widget when
    /// a status changes.
    nonisolated static func read(now: Date) -> [(date: Date, value: [AgentItem])] {
        let sessions = AgentSessionReader.claude(sessionsFolder: DesktopWidgetFiles.claudeSessions, now: now)
            + AgentSessionReader.codex(root: DesktopWidgetFiles.codexSessions, now: now)
        let agents = AgentSessionReader.sorted(sessions).map(AgentItem.init)
        return EntryDates.minutes(from: now, count: 30).map { ($0, agents) }
    }
}

struct DateDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.date, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Date.now, read: Self.read)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.date) { date, _ in DateWidgetView(date: date) }
        }
        .configurationDisplayName("Date")
        .description("Today's date as a tear-off leaf, in your own theme.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }

    nonisolated static func read(now: Date) -> [(date: Date, value: Date)] {
        EntryDates.days(from: now, count: 7).map { ($0, $0) }
    }
}

// MARK: - Configuration

/// Every SuperDock widget's configuration has a theme; some add their own parameters (minutes, city, metric…).
protocol ThemedIntent: WidgetConfigurationIntent {
    var theme: ThemeEntity? { get }
}

struct ThemedWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Theme"
    static let description = IntentDescription("Make your own themes in SuperDock Settings → Appearance.")

    @Parameter(title: "Theme")
    var theme: ThemeEntity?
}

/// A theme as the Edit Widget menu lists it: built-ins first, then the user's own, read fresh each time.
struct ThemeEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Theme"
    static let defaultQuery = ThemeQuery()

    let id: String
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ theme: DesktopWidgetTheme) {
        id = theme.id
        name = theme.name
    }
}

struct ThemeQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ThemeEntity] {
        DesktopWidgetTheme.all().filter { identifiers.contains($0.id) }.map(ThemeEntity.init)
    }

    func suggestedEntities() async throws -> [ThemeEntity] {
        DesktopWidgetTheme.all().map(ThemeEntity.init)
    }

    func defaultResult() async -> ThemeEntity? {
        ThemeEntity(.automatic)
    }
}

// MARK: - Timeline

struct ThemedEntry<Value>: TimelineEntry {
    let date: Date
    let value: Value
    let theme: DesktopWidgetTheme
    let image: NSImage?
}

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

// MARK: - View

struct ThemedWidgetView<Value, Content: View>: View {
    let entry: ThemedEntry<Value>
    /// A click outside the widget's buttons opens what this kind is about (`WidgetTaps` in the app).
    let kind: String
    /// The bar layout a medium widget draws: `.wide` for tiles whose bar sizes start at W (Month Calendar, 7-Day).
    var mediumSize = TileSize.medium
    /// The folder a click opens, for widgets that show one (Stack, Git Status, Photo Frame).
    var folder: ((Value) -> String?)?
    @ViewBuilder let content: (Value, Date) -> Content
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // Out of full colour (Liquid Glass clear/tinted, the monochrome desktop) the system drops the background and
        // recolours the content by brightness, which only reads if the content was drawn light-on-dark.
        let style = renderingMode == .fullColor ? entry.theme.surface(isDark: colorScheme == .dark) : .glassDark
        let surface = SurfaceTokens(style)
        let size: TileSize = family == .systemSmall ? .compact : family == .systemLarge ? .large : mediumSize
        DesktopTile(size: size, surface: surface) { content(entry.value, entry.date) }
            .containerBackground(for: .widget) {
                DesktopThemeBackground(theme: entry.theme, surface: surface, image: entry.image)
            }
            .widgetURL(SuperDockLink.tap(kind: kind, path: folder?(entry.value)).url)
    }
}
