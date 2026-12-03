import Foundation

/// Feeds Local Ports and Git Status: the app runs `lsof` and `git`, which the sandboxed widget can't.
@MainActor
enum DevFeed {
    private static var lastPorts: PortsFile?
    private static var lastGit: GitFile?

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

    /// `gap` is 0 when the user has just added a repository in Settings.
    static func writeGit(gap: TimeInterval = 600) {
        let repos = (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()).gitRepositories
        Task {
            var file = GitFile()
            for repo in repos {
                file.repos[repo] = await GitPhase.poll(repository: repo, wantsLineCounts: false)
            }
            guard file != lastGit else { return }
            lastGit = file
            JSONFile.save(file, to: SharedFiles.url(.git))
            DesktopWidgetReloads.reload(DesktopWidgetKind.git, minimumGap: gap)
        }
    }
}
