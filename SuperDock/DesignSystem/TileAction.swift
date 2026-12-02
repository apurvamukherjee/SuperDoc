import AppIntents
import SwiftUI

/// What a tile's button does. The bar runs closures; a desktop widget can only run an App Intent (WidgetKit performs
/// it in the widget's process) or follow a link (which opens SuperDock, the only app a widget may open).
enum TileAction {
    case run(() -> Void)
    case intent(any AppIntent)
    case link(URL)
}

/// A button for any `TileAction`, with the caller's label. Styles applied outside reach every case.
struct TileActionButton<Label: View>: View {
    let action: TileAction
    @ViewBuilder let label: Label

    var body: some View {
        switch action {
        case let .run(perform): Button(action: perform) { label }
        case let .intent(intent): button(intent)
        case let .link(url): Link(destination: url) { label }
        }
    }

    /// `Button(intent:)` is generic over the intent type, so the existential is opened here.
    private func button(_ intent: some AppIntent) -> Button<Label> {
        Button(intent: intent) { label }
    }
}
