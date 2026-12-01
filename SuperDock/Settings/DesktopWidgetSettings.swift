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
                            AgentsBoardView(agents: AgentItem.samples(now: now), now: now)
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
                DesktopWidgetPreview(theme: .automatic, isDark: true, size: .medium) { AgentsBoardView(agents: []) }
            }
        }
        .padding(32)
        .background(LinearGradient(colors: [Color(rgb: 0x3B4A6B), Color(rgb: 0x9AA7BF)], startPoint: .top, endPoint: .bottom))
    }
}
#endif
