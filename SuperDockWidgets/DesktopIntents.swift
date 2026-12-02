import AppIntents
import Foundation

/// A desktop-widget button that needs the app (spec §3.3). WidgetKit reloads the widget the moment this returns, so it
/// waits briefly for the app to rewrite `result` and the reload shows what the tap did.
struct SendCommandIntent: AppIntent {
    static let title: LocalizedStringResource = "Send to SuperDock"
    static let isDiscoverable = false

    @Parameter(title: "Action") var action: String
    @Parameter(title: "Value") var value: String
    /// A `SharedFiles.Name` raw value the app rewrites after this command; empty for none.
    @Parameter(title: "Result file") var result: String

    init() {}

    init(_ action: String, value: String = "", result: SharedFiles.Name? = nil) {
        self.action = action
        self.value = value
        self.result = result?.rawValue ?? ""
    }

    func perform() async throws -> some IntentResult {
        let watched = SharedFiles.Name(rawValue: result).map { SharedFiles.url($0) }
        let before = watched.flatMap(Self.modified)
        try WidgetCommand(action: action, args: value.isEmpty ? [:] : ["value": value]).send()
        guard let watched else { return .result() }
        for _ in 0..<15 {
            try await Task.sleep(for: .milliseconds(100))
            if Self.modified(watched) != before { break }
        }
        return .result()
    }

    private static func modified(_ url: URL) -> Date? {
        do {
            return try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date
        } catch {
            return nil   // not written yet; its first write counts as the change
        }
    }
}
