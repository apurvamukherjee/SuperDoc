import Foundation
import Observation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "agents")

/// Live coding-agent sessions across all projects, for the agents board and Limo alerts.
@MainActor @Observable
final class AgentSessionService {
    static let shared = AgentSessionService()

    typealias Session = AgentSession

    private(set) var sessions: [Session] = []

    /// Fires when a session moves from working to done or needs-input (Limo listens).
    @ObservationIgnored var onAlert: ((Session) -> Void)?

    // ponytail: 1 s poll of a few tiny files while subscribed; FSEvents if the board ever needs to be instant.
    private static let interval: TimeInterval = 1
    private static let claudeSessions = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/sessions")
    private static let codexRoot = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".codex/sessions")

    @ObservationIgnored private var subscribers = 0
    @ObservationIgnored private var timer: Timer?
    private struct CodexEntry {
        var modified: Date
        var cwd: String?
        var lastEvent: String?
    }
    @ObservationIgnored private var codexCache: [URL: CodexEntry] = [:]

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
        let now = Date()
        let next = AgentSessionReader.sorted(AgentSessionReader.claude(sessionsFolder: Self.claudeSessions, now: now)
                                             + codexSessions(now: now))
        let previous = Dictionary(sessions.map { ($0.id, $0.status) }, uniquingKeysWith: { first, _ in first })
        for session in next where previous[session.id] == .working && [.done, .needsInput].contains(session.status) {
            onAlert?(session)
        }
        guard next != sessions else { return }
        let newlyNeedsYou = next.contains { $0.status == .needsInput && previous[$0.id] != .needsInput }
        sessions = next
        DesktopWidgetReloads.agentsChanged(urgent: newlyNeedsYou)
    }

    private func codexSessions(now: Date) -> [Session] {
        let recent = AgentSessionReader.recentCodexRollouts(root: Self.codexRoot, now: now)
        codexCache = codexCache.filter { cached in recent.contains { $0.url == cached.key } }
        return recent.map { rollout in
            if codexCache[rollout.url]?.modified != rollout.modified {
                do {
                    let cwd = try codexCache[rollout.url]?.cwd ?? CodexData.cwd(of: rollout.url)
                    let lastEvent = try CodexData.lastEventType(in: rollout.url)
                    codexCache[rollout.url] = CodexEntry(modified: rollout.modified, cwd: cwd, lastEvent: lastEvent)
                } catch {
                    log.error("Codex rollout unreadable: \(error)")
                }
            }
            let cached = codexCache[rollout.url]
            return AgentSessionReader.codexSession(rollout: rollout.url, modified: rollout.modified, cwd: cached?.cwd,
                                                   lastEvent: cached?.lastEvent, now: now)
        }
    }
}
