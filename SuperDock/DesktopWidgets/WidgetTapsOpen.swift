import AppKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

extension WidgetTaps {
    @MainActor
    static func open(kind: String, path: String?) {
        switch target(for: kind) {
        case let .app(bundleID):
            guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
                return log.error("\(bundleID) isn't installed; a click on \(kind) opened SuperDock")
            }
            NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
        case let .settings(pane):
            guard let url = URL(string: "x-apple.systempreferences:\(pane)") else { return }
            NSWorkspace.shared.open(url)
        case .note: TileEditor.show("productivity.note")
        case .todo: TileEditor.show("productivity.todo")
        case .top3: Top3Editor.show()
        case .folder:
            if let path { DesktopWidgetFeeds.open(path) }
        case .superDock:
            break   // the link launched SuperDock, which was the point
        }
    }
}
