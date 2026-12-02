import SwiftUI
import WidgetKit

/// What a permission-gated widget shows until SuperDock may read its data (spec §3.6, §7): never an empty widget that
/// looks broken. Clicking it asks, or opens System Settings once access was denied.
struct GrantAccessView: View {
    let permission: WidgetPermission

    var body: some View {
        TileStateView(state: .needsPermission(detail: String(localized: "Allow \(permission.title) in SuperDock")))
            .widgetURL(SuperDockLink.grant(permission).url)
    }
}

/// `AppFedView` for data that also needs a permission.
struct GatedView<Value, Content: View>: View {
    let data: AppFed<Gated<Value>>
    @ViewBuilder let content: (Value) -> Content

    var body: some View {
        AppFedView(data: data) { gated in
            switch gated {
            case let .needs(permission): GrantAccessView(permission: permission)
            case let .ready(value): content(value)
            }
        }
    }
}
