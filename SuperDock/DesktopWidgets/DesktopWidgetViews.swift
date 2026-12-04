import AppKit
import SwiftUI

/// A theme's background: its picture, its colours, or the surface's own fill, with the dim layer on top.
struct DesktopThemeBackground: View {
    let theme: DesktopWidgetTheme
    let surface: SurfaceTokens
    var image: NSImage?

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image).resizable().scaledToFill()
            } else if theme.colors.isEmpty {
                surface.barFill
            } else {
                LinearGradient(colors: theme.colors.compactMap(Color.init(hex:)), startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            if theme.dim > 0 {
                (surface.isDark ? Color.black : Color.white).opacity(theme.dim)
            }
        }
    }
}

/// A bar tile's content laid out as a desktop widget (small = compact tile, medium = medium tile). The widget's
/// margins become the tile padding, so content that bleeds to a tile's edges (the date's coral band) reaches the
/// widget's edges. Widgets using this turn off the system margins (`contentMarginsDisabled`).
struct DesktopTile<Content: View>: View {
    var size: TileSize
    var surface: SurfaceTokens
    @ViewBuilder var content: Content

    static var margin: CGFloat { 16 }

    var body: some View {
        GeometryReader { geo in
            content
                .padding(Self.margin)
                .frame(width: geo.size.width, height: geo.size.height)
                // On the bar, TileChrome paints a tile's tint (weather sky, world-clock sky, art, note paper). A widget
                // has no chrome, so it's painted here, over the theme; text drawn for the sky is unreadable without it.
                .backgroundPreferenceValue(TileAppearanceKey.self) { appearance in
                    if !appearance.tint.isEmpty {
                        LinearGradient(colors: appearance.tint, startPoint: .topLeading, endPoint: .bottomTrailing)
                            .opacity(appearance.tintOpacity)
                    }
                }
                .tileContext(TileContext(unit: geo.size.height, size: size, surface: surface, paddingOverride: Self.margin))
                // Widgets are still pictures; the kit's loops (working pulse) would freeze mid-fade.
                .environment(\.tileIsStill, true)
        }
    }
}

/// A desktop widget as drawn outside WidgetKit (Settings, gallery): the system's widget shape around the real content.
struct DesktopWidgetPreview<Content: View>: View {
    let theme: DesktopWidgetTheme
    let isDark: Bool
    var image: NSImage?
    var size = TileSize.compact
    @ViewBuilder var content: Content

    static var side: CGFloat { 170 }

    var body: some View {
        let surface = SurfaceTokens(theme.surface(isDark: isDark))
        DesktopTile(size: size, surface: surface) { content }
            .frame(width: size == .compact ? Self.side : Self.side * 2 + 24, height: size == .large ? Self.side * 2 + 24 : Self.side)
            .background { DesktopThemeBackground(theme: theme, surface: surface, image: image) }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

// MARK: - Samples (widget gallery, placeholders, previews)

extension AILimitsView.Content {
    /// A busy afternoon with Claude's 5-hour window nearly spent.
    static let sample = Self.limits([
        AILimit(provider: .claude, name: "5h", longName: String(localized: "5-hour"), used: 84, resetsIn: 2 * 3600 + 14 * 60),
        AILimit(provider: .claude, name: String(localized: "Wk"), longName: String(localized: "Weekly"), used: 41,
                resetsIn: 3 * 86_400, resetDay: "Mon", isPrimary: false),
        AILimit(provider: .codex, name: "5h", longName: String(localized: "5-hour"), used: 23, resetsIn: 3600 + 5 * 60),
        AILimit(provider: .codex, name: String(localized: "Wk"), longName: String(localized: "Weekly"), used: 12,
                resetsIn: 5 * 86_400, resetDay: "Thu", isPrimary: false)
    ])
}

extension AgentItem {
    /// One agent waiting on you, one working, one finished.
    static func samples(now: Date) -> [AgentItem] {
        [
            AgentItem(id: "1", project: "superdock", tool: .claude, status: .needsInput, since: now.addingTimeInterval(-120),
                      name: "superdock-a9", client: "VS Code", waitingFor: "permission"),
            AgentItem(id: "2", project: "api", tool: .codex, status: .working, since: now.addingTimeInterval(-12 * 60),
                      client: "Terminal"),
            AgentItem(id: "3", project: "site", tool: .claude, status: .done, since: now.addingTimeInterval(-5 * 60),
                      name: "site-3f", client: "VS Code")
        ]
    }
}
