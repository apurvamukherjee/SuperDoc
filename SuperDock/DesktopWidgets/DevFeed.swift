import Foundation

/// Feeds Local Ports and Git Status: the app runs `lsof` and `git`, which the sandboxed widget can't.
@MainActor
enum DevFeed {
    private static var lastPorts: PortsFile?
    private static var lastGit: GitPhase?

    static func writePorts() {
        Task {
            // lsof exits non-zero when nothing listens, which runCommand reports as nil.
            let output = await runCommand("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN"])
            let file = PortsFile(ports: output.map(DevParsing.listeningPorts(fromLsof:)) ?? [])
            guard file != lastPorts else { return }
            lastPorts = file
            JSONFile.save(file, to: SharedFiles.url(.ports))
            DesktopWidgetReloads.reload(DesktopWidgetKind.ports, minimumGap: 600)
        }
    }

    /// `gap` is 0 when the user has just picked a repository in Settings.
    static func writeGit(gap: TimeInterval = 600) {
        let prefs = JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()
        Task {
            let phase: GitPhase
            if prefs.gitRepository.isEmpty {
                phase = .chooseRepo
            } else {
                phase = await GitPhase.poll(repository: prefs.gitRepository, wantsLineCounts: false)
            }
            guard phase != lastGit else { return }
            lastGit = phase
            JSONFile.save(phase, to: SharedFiles.url(.git))
            DesktopWidgetReloads.reload(DesktopWidgetKind.git, minimumGap: gap)
        }
    }
}
