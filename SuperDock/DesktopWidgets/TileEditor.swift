import AppKit
import SwiftUI

/// Desktop widgets can't take typing (WidgetKit has no text input), so clicking Quick Note or To-Do opens the bar's own
/// tile, large, in a small window. It edits the same shared files, so the widget follows (`SharedStore.onChange`).
@MainActor
enum TileEditor {
    private static var windows: [String: NSWindow] = [:]

    static func show(_ widgetID: String) {
        if let window = windows[widgetID] { return present(window) }
        guard let widget = WidgetRegistry.widget(widgetID) else { return }
        let context = TileContext(unit: 120, size: .large, surface: SurfaceTokens(.solidDark))
        let content = widget.tileView(size: .large, settings: nil)
            .padding(context.padding)
            .frame(width: context.frame.width, height: context.frame.height)
            .background(context.surface.barFill)
            .tileContext(context)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: context.frame), styleMask: [.titled, .closable],
                              backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: content)
        window.title = widget.name
        window.isReleasedWhenClosed = false
        window.center()
        windows[widgetID] = window
        present(window)
    }

    private static func present(_ window: NSWindow) {
        NSApp.activate()   // SuperDock is never frontmost on its own, so the window would open behind other apps
        window.makeKeyAndOrderFront(nil)
    }
}
