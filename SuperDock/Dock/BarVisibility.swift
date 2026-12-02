import Foundation

/// The bar beside the Dock, or desktop widgets only (spec §4). The bar is on unless the user turns it off.
enum BarVisibility {
    static let key = "bar.visible"

    static func isVisible(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: key) as? Bool ?? true
    }

    /// Turning the bar off also ends Dock replacement: a hidden Dock with no bar would leave no Dock at all.
    static func set(_ visible: Bool, defaults: UserDefaults = .standard, replacement: DockReplacement = .standard) {
        defaults.set(visible, forKey: key)
        guard !visible else { return }
        replacement.restore()
        defaults.set(false, forKey: DockReplacement.enabledKey)
    }
}
