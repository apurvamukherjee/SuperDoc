import Foundation
import Testing

struct WidgetsOnlyModeTests {
    @Test func barIsVisibleUntilTurnedOff() throws {
        let defaults = try #require(UserDefaults(suiteName: "bar-\(UUID().uuidString)"))
        #expect(BarVisibility.isVisible(defaults))
        BarVisibility.set(false, defaults: defaults, replacement: replacement(FakeDockPrefs()))
        #expect(!BarVisibility.isVisible(defaults))
    }

    @Test func hidingTheBarEndsReplacementModeAndRestoresTheDock() throws {
        let defaults = try #require(UserDefaults(suiteName: "bar-\(UUID().uuidString)"))
        let prefs = FakeDockPrefs()
        prefs.values = ["autohide": false]
        let replacement = replacement(prefs)
        defaults.set(true, forKey: DockReplacement.enabledKey)
        replacement.apply()

        BarVisibility.set(false, defaults: defaults, replacement: replacement)

        #expect(!defaults.bool(forKey: DockReplacement.enabledKey))
        #expect(prefs.values["autohide"] as? Bool == false)
        #expect(!replacement.isApplied)
    }

    @Test func showingTheBarLeavesReplacementAlone() throws {
        let defaults = try #require(UserDefaults(suiteName: "bar-\(UUID().uuidString)"))
        defaults.set(true, forKey: DockReplacement.enabledKey)
        BarVisibility.set(true, defaults: defaults, replacement: replacement(FakeDockPrefs()))
        #expect(defaults.bool(forKey: DockReplacement.enabledKey))
    }

    @Test func onboardingSkipsAccessibilityAndStarterForWidgetsOnly() {
        #expect(OnboardingStep.sequence(showsBar: true) == [.welcome, .placement, .accessibility, .starter])
        #expect(OnboardingStep.sequence(showsBar: false) == [.welcome, .placement, .addWidgets])
    }

    private func replacement(_ prefs: FakeDockPrefs) -> DockReplacement {
        DockReplacement(prefs: prefs, flagFile: FileManager.default.temporaryDirectory
            .appending(path: "superdock-bar-\(UUID().uuidString)/dock-replaced.json"))
    }
}
