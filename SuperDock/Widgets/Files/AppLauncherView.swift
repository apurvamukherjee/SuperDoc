import AppKit
import SwiftUI

/// One app on the App Launcher widget.
struct LauncherApp {
    var name: String
    var icon: NSImage?
    var action: TileAction
}

/// App Launcher (desktop only): the apps pinned in your Dock, two rows of four. Each opens through SuperDock.
struct AppLauncherView: View {
    @Environment(\.tile) private var tile
    var apps: [LauncherApp]

    var body: some View {
        if apps.isEmpty {
            TileStateView(state: .empty(title: String(localized: "No apps"), detail: String(localized: "Pin apps in your Dock")))
        } else {
            Grid(horizontalSpacing: 10 * tile.scale, verticalSpacing: 8 * tile.scale) {
                ForEach(0..<2, id: \.self) { row in
                    GridRow {
                        ForEach(0..<4, id: \.self) { column in
                            let index = row * 4 + column
                            if apps.indices.contains(index) { cell(apps[index]) } else { Color.clear }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func cell(_ app: LauncherApp) -> some View {
        TileActionButton(action: app.action) {
            Group {
                if let icon = app.icon {
                    Image(nsImage: icon).resizable().scaledToFit()
                } else {
                    RoundedRectangle(cornerRadius: 8 * tile.scale, style: .continuous).fill(tile.surface.chipFill)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .help(app.name)
        .accessibilityLabel(app.name)
    }
}
