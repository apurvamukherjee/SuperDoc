import AppKit
import SwiftUI
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Settings → Appearance → Desktop widget themes: the user's own looks. Built-ins aren't listed; they're always there.
struct DesktopWidgetThemesSection: View {
    @State private var themes = DesktopWidgetTheme.custom()
    /// What the widgets were last told about; starts as what's on disk, which they already read.
    @State private var reloadedFor = DesktopWidgetTheme.custom()
    @State private var importFailed = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Section {
            ForEach($themes) { $theme in
                DesktopThemeRow(theme: $theme, isDark: colorScheme == .dark) { delete(theme) }
            }
            HStack {
                Button("Add Picture…", action: addPicture)
                Button("Add Color") {
                    themes.append(DesktopWidgetTheme(id: UUID().uuidString, name: String(localized: "Color \(themes.count + 1)"),
                                                     surface: .solidDark, colors: ["#4C8DFF", "#B69CFF"]))
                }
            }
            if importFailed {
                Text("That picture couldn't be read. Try a JPEG, PNG or HEIC.").font(.caption).foregroundStyle(.red)
            }
        } header: {
            Text("Desktop widget themes")
        } footer: {
            Text("""
                Add SuperDock widgets with Edit Widgets on the desktop, then pick a theme in each widget's Edit Widget \
                menu. Pictures and colors show when Widget style is Full-color (System Settings → Desktop & Dock).
                """)
                .font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: themes) { _, themes in
            DesktopWidgetTheme.saveCustom(themes)
        }
        // Sliders and colour wells change every frame, and each reload re-runs every widget's timeline: reload once
        // the edit settles, or when the pane closes first.
        .task(id: themes) {
            guard themes != reloadedFor else { return }
            do {
                try await Task.sleep(for: .milliseconds(400))
            } catch {
                return   // cancelled by a newer edit, which reloads instead
            }
            reloadWidgets()
        }
        .onDisappear {
            if themes != reloadedFor { reloadWidgets() }
        }
    }

    private func reloadWidgets() {
        reloadedFor = themes
        DesktopWidgetReloads.themesChanged()
    }

    private func addPicture() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let file = try DesktopWidgetTheme.importImage(url)
            themes.append(DesktopWidgetTheme(id: UUID().uuidString, name: url.deletingPathExtension().lastPathComponent,
                                             surface: .solidDark, image: file, dim: 0.25))
            importFailed = false
        } catch {
            log.error("Picture import failed: \(error)")
            importFailed = true
        }
    }

    private func delete(_ theme: DesktopWidgetTheme) {
        themes.removeAll { $0.id == theme.id }
        theme.deleteImage()
    }
}

private struct DesktopThemeRow: View {
    @Binding var theme: DesktopWidgetTheme
    let isDark: Bool
    let delete: () -> Void
    /// Read once: the picture never changes for a theme, and body runs on every slider tick.
    @State private var image: NSImage?

    init(theme: Binding<DesktopWidgetTheme>, isDark: Bool, delete: @escaping () -> Void) {
        _theme = theme
        self.isDark = isDark
        self.delete = delete
        _image = State(initialValue: theme.wrappedValue.imageURL().flatMap(NSImage.init(contentsOf:)))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            DesktopWidgetPreview(theme: theme, isDark: isDark, image: image) { DateWidgetView(date: .now) }
                .scaleEffect(0.5)
                .frame(width: 85, height: 85)   // half a small widget
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                TextField("Name", text: $theme.name)
                Picker("Text", selection: $theme.surface) {
                    Text("Light").tag(SurfaceStyle?.some(.solidDark))
                    Text("Dark").tag(SurfaceStyle?.some(.solidLight))
                }
                .pickerStyle(.segmented)
                if theme.image == nil { colors }
                LabeledContent("Dim") { Slider(value: $theme.dim, in: 0...0.6) }
            }
            Button(role: .destructive, action: delete) { Image(systemName: "minus.circle") }
                .buttonStyle(.borderless)
                .accessibilityLabel("Delete \(theme.name)")
        }
        .padding(.vertical, 4)
    }

    private var colors: some View {
        HStack(spacing: 8) {
            ForEach(theme.colors.indices, id: \.self) { index in
                ColorPicker("Color \(index + 1)", selection: Binding(
                    get: { Color(hex: theme.colors[index]) ?? .black },
                    set: { theme.colors[index] = $0.hexString ?? theme.colors[index] }
                ), supportsOpacity: false)
                .labelsHidden()
            }
            Toggle("Gradient", isOn: Binding(
                get: { theme.colors.count > 1 },
                set: { gradient in
                    let first = theme.colors.first ?? "#4C8DFF"
                    theme.colors = gradient ? [first, first] : [first]
                }
            ))
        }
    }
}

/// Settings → Appearance → Desktop widget data: the weather city widgets use when Edit Widget names none, and the
/// repositories Git Status widgets pick from (Edit Widget can't browse for a folder).
struct DesktopWidgetDataSection: View {
    @State private var prefs = JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()

    var body: some View {
        Section {
            WeatherSettings(settings: Binding(get: { WeatherWidget.Settings(place: prefs.place, unit: prefs.unit) },
                                              set: { prefs.place = $0.place; prefs.unit = $0.unit }))
            FolderList(title: String(localized: "Git repositories"), folders: $prefs.gitRepositories)
        } header: {
            Text("Desktop widget data")
        } footer: {
            Text("Weather widgets show this city unless you pick another in Edit Widget. "
                 + "Each Git Status widget picks one of these repositories in Edit Widget.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: prefs) { _, prefs in
            SharedFiles.update(.prefs, empty: DesktopWidgetPrefs()) {
                $0.place = prefs.place
                $0.unit = prefs.unit
                $0.gitRepositories = prefs.gitRepositories
            }
            DesktopWidgetReloads.prefsChanged()
        }
    }
}

/// Folders widgets pick from in Edit Widget, which can't browse for one: each with Remove, and Add… below.
struct FolderList: View {
    let title: String
    @Binding var folders: [String]

    var body: some View {
        LabeledContent(title) {
            Button("Add…", action: add)
        }
        ForEach(folders, id: \.self) { folder in
            HStack {
                Text((folder as NSString).lastPathComponent)
                Text((folder as NSString).deletingLastPathComponent).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
                Spacer()
                Button("Remove") { folders.removeAll { $0 == folder } }
            }
        }
    }

    private func add() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        guard panel.runModal() == .OK, let path = panel.url?.path, !folders.contains(path) else { return }
        folders.append(path)
    }
}

#if DEBUG
extension GallerySheets {
    /// `-renderGallery`: each widget, small and medium, in every built-in theme plus a dark and a light gradient.
    @MainActor static var desktopWidgets: AnyView? { AnyView(DesktopWidgetsSheet()) }
}

private struct DesktopWidgetsSheet: View {
    private let now = Date(timeIntervalSince1970: 1_796_220_000)   // a fixed afternoon, so renders are repeatable
    private let rows: [(DesktopWidgetTheme, Bool)] = DesktopWidgetTheme.builtIn.map { ($0, true) } + [
        (DesktopWidgetTheme(id: "g1", name: "Dusk", surface: .solidDark, colors: ["#2A2540", "#B4508C"], dim: 0.15), true),
        (DesktopWidgetTheme(id: "g2", name: "Peach", surface: .solidLight, colors: ["#FFE1C4", "#FFB547"]), true),
        (.automatic, false)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            ForEach(rows.indices, id: \.self) { index in
                let (theme, isDark) = rows[index]
                HStack(spacing: 20) {
                    Text("\(theme.name) · \(isDark ? "dark" : "light")").frame(width: 110, alignment: .leading)
                    ForEach([TileSize.compact, .medium], id: \.self) { size in
                        DesktopWidgetPreview(theme: theme, isDark: isDark, size: size) { AILimitsView(content: .sample) }
                    }
                    ForEach([TileSize.compact, .medium], id: \.self) { size in
                        DesktopWidgetPreview(theme: theme, isDark: isDark, size: size) {
                            AgentsListView(agents: AgentItem.samples(now: now), now: now)
                        }
                    }
                    ForEach([TileSize.compact, .medium], id: \.self) { size in
                        DesktopWidgetPreview(theme: theme, isDark: isDark, size: size) { DateWidgetView(date: now) }
                    }
                }
            }
            HStack(spacing: 20) {
                Text("Empty states").frame(width: 110, alignment: .leading)
                DesktopWidgetPreview(theme: .automatic, isDark: true) { AILimitsView(content: .noData) }
                DesktopWidgetPreview(theme: .automatic, isDark: true) { AILimitsView(content: .connect) }
                DesktopWidgetPreview(theme: .automatic, isDark: true, size: .medium) { AgentsListView(agents: []) }
                DesktopWidgetPreview(theme: .automatic, isDark: true, size: .large) {
                    AgentsListView(agents: AgentItem.samples(now: now) + AgentItem.samples(now: now).map {
                        var copy = $0
                        copy.id += "b"
                        copy.status = .idle
                        return copy
                    } + AgentItem.samples(now: now).map {
                        var copy = $0
                        copy.id += "c"
                        return copy
                    }, now: now)
                }
            }
        }
        .padding(32)
        .background(LinearGradient(colors: [Color(rgb: 0x3B4A6B), Color(rgb: 0x9AA7BF)], startPoint: .top, endPoint: .bottom))
    }
}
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
#endif
