import SwiftUI
import WidgetKit

/// An app-fed widget's body: its content, a skeleton while SuperDock writes the first data, or "Open SuperDock", where
/// the whole widget launches the app.
struct AppFedView<Value, Content: View>: View {
    let data: AppFed<Value>
    @ViewBuilder let content: (Value) -> Content

    var body: some View {
        switch data {
        case let .ready(value):
            content(value)
        case .waiting:
            TileStateView(state: .loading)
        case .closed:
            TileStateView(state: .needsSetup(verb: String(localized: "Open"), title: String(localized: "Open SuperDock"),
                                             detail: String(localized: "It keeps this widget up to date")))
                .widgetURL(SuperDockLink.app.url)
        }
    }
}
