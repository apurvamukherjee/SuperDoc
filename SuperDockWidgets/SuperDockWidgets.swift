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
    }
}

// MARK: - Widgets

struct AILimitsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.aiLimits, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: AILimitsView.Content.sample, read: Self.read)) { entry in
            ThemedWidgetView(entry: entry) { content, _ in AILimitsView(content: content) }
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
            ThemedWidgetView(entry: entry) { agents, date in AgentsBoardView(agents: agents, now: date) }
        }
        .configurationDisplayName("Coding Agents")
        .description("Your Claude Code and Codex sessions: who's working and who needs you.")
        .supportedFamilies([.systemSmall, .systemMedium])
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
            ThemedWidgetView(entry: entry) { date, _ in DateWidgetView(date: date) }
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
}

// MARK: - Configuration

struct ThemedWidgetIntent: WidgetConfigurationIntent {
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
struct ThemedProvider<Value>: AppIntentTimelineProvider {
    /// Shown in the widget gallery and as the placeholder.
    let sample: Value
    /// Reads the data once and returns the entries from `now` on; the timeline reloads when they run out.
    let read: @Sendable (Date) -> [(date: Date, value: Value)]

    func placeholder(in context: Context) -> ThemedEntry<Value> {
        ThemedEntry(date: .now, value: sample, theme: .automatic, image: nil)
    }

    func snapshot(for configuration: ThemedWidgetIntent, in context: Context) async -> ThemedEntry<Value> {
        let value = context.isPreview ? sample : read(.now).first?.value ?? sample
        return entries(configuration, [(.now, value)])[0]
    }

    func timeline(for configuration: ThemedWidgetIntent, in context: Context) async -> Timeline<ThemedEntry<Value>> {
        Timeline(entries: entries(configuration, read(.now)), policy: .atEnd)
    }

    private func entries(_ configuration: ThemedWidgetIntent, _ values: [(date: Date, value: Value)]) -> [ThemedEntry<Value>] {
        let theme = DesktopWidgetTheme.named(configuration.theme?.id)
        let image = theme.imageURL().flatMap(NSImage.init(contentsOf:))
        return values.map { ThemedEntry(date: $0.date, value: $0.value, theme: theme, image: image) }
    }
}

// MARK: - View

struct ThemedWidgetView<Value, Content: View>: View {
    let entry: ThemedEntry<Value>
    @ViewBuilder let content: (Value, Date) -> Content
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // Out of full colour (Liquid Glass clear/tinted, the monochrome desktop) the system drops the background and
        // recolours the content by brightness, which only reads if the content was drawn light-on-dark.
        let style = renderingMode == .fullColor ? entry.theme.surface(isDark: colorScheme == .dark) : .glassDark
        let surface = SurfaceTokens(style)
        DesktopTile(size: family == .systemSmall ? .compact : .medium, surface: surface) { content(entry.value, entry.date) }
            .containerBackground(for: .widget) {
                DesktopThemeBackground(theme: entry.theme, surface: surface, image: entry.image)
            }
    }
}
