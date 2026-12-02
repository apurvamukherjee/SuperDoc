enum OnboardingStep: Int, CaseIterable {
    case welcome, placement, accessibility, starter, addWidgets

    /// Widgets only skips Accessibility (only the bar needs it at first launch) and the starter bar.
    static func sequence(showsBar: Bool) -> [OnboardingStep] {
        showsBar ? [.welcome, .placement, .accessibility, .starter] : [.welcome, .placement, .addWidgets]
    }
}
