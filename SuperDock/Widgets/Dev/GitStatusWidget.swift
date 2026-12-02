import AppKit
import SwiftUI

struct GitStatusWidget: SuperWidget {
    struct Settings: Codable, Equatable { var repository = "" }
    static let id = "dev.gitStatus"
    static var name: String { String(localized: "Git Status") }
    static let category = WidgetCategory.dev
    static let symbol = "arrow.triangle.branch"
    static let supportedSizes: [TileSize] = [.medium, .wide]
    static var defaultSettings: Settings { Settings() }

    static func view(size: TileSize, settings: Settings) -> some View {
        GitStatusTile(repository: settings.repository, wantsLineCounts: size != .medium)
    }

    static func settingsView(_ settings: Binding<Settings>) -> AnyView? {
        AnyView(HStack {
            let repository = settings.wrappedValue.repository
            Text(repository.isEmpty ? "No repository" : (repository as NSString).lastPathComponent)
            Button("Choose Folder…") {
                let panel = NSOpenPanel()
                panel.canChooseDirectories = true
                panel.canChooseFiles = false
                if panel.runModal() == .OK, let url = panel.url { settings.wrappedValue.repository = url.path }
            }
        })
    }
}

/// Polls git for the chosen folder and hands plain values to `GitStatusView`.
private struct GitStatusTile: View {
    let repository: String
    let wantsLineCounts: Bool
    @State private var phase = GitPhase.loading
    @State private var now = Date()
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        GitStatusView(phase: repository.isEmpty ? .chooseRepo : phase, now: now, onChooseRepo: openWidgetSettings)
            .task(id: repository) {
                guard !repository.isEmpty else { return }
                phase = .loading
                while !Task.isCancelled {
                    phase = await GitPhase.poll(repository: repository, wantsLineCounts: wantsLineCounts)
                    now = Date()
                    do {
                        try await Task.sleep(for: .seconds(30))
                    } catch {
                        return
                    }
                }
            }
    }

    private func openWidgetSettings() {
        UserDefaults.standard.set(SettingsTab.widgets.rawValue, forKey: SettingsTab.storageKey)
        NSApp.activate()   // agent apps are never frontmost, so Settings would open behind other apps
        openSettings()
    }
}
