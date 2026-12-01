import Foundation
import Observation

/// Claude and Codex limit windows, refreshed every few seconds while a limits tile is on screen.
@MainActor @Observable
final class AIUsageService {
    static let shared = AIUsageService()

    typealias Usage = AIUsage

    private(set) var usage: [AIProvider: Usage] = [:]

    private static let interval: TimeInterval = 5
    private static let codexRoot = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".codex/sessions")

    @ObservationIgnored private var subscribers = 0
    @ObservationIgnored private var timer: Timer?

    func subscribe() {
        subscribers += 1
        guard subscribers == 1 else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func unsubscribe() {
        subscribers -= 1
        guard subscribers == 0 else { return }
        timer?.invalidate()
        timer = nil
    }

    private func refresh() {
        let next: [AIProvider: Usage] = [
            .claude: AIUsageReader.claude(limitsFile: ClaudeStatusLineBridge.standard.limitsFile),
            .codex: AIUsageReader.codex(sessionsRoot: Self.codexRoot)
        ].compactMapValues { $0 }
        guard next != usage else { return }
        usage = next
        DesktopWidgetReloads.limitsChanged()
    }
}
