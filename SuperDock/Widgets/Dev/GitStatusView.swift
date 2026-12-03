import SwiftUI

/// One poll's worth of `git status`, `git log -1` and (at W) `git diff --shortstat`.
struct GitSnapshot: Codable, Equatable {
    var repo: String
    var status: DevParsing.GitStatus
    var commit: DevParsing.Commit?
    var insertions: Int?
    var deletions: Int?
}

enum GitPhase: Codable, Equatable {
    case chooseRepo
    case notARepo(folder: String)
    case loading
    case ready(GitSnapshot)
}

/// Git Status desktop widgets: a status for each repository added in Settings, so each widget shows the one it picked.
struct GitFile: Codable, Equatable {
    var repos: [String: GitPhase] = [:]
}

/// Terminal-chic: all mono. Branch on top, working-tree state in the middle, last commit at the bottom.
struct GitStatusView: View {
    @Environment(\.tile) private var tile
    var phase: GitPhase
    var now: Date
    var onChooseRepo: () -> Void = {}

    var body: some View {
        switch phase {
        case .chooseRepo:
            TileStateView(state: .needsSetup(verb: "Choose repo", title: "Choose a repo", detail: "Pick a folder to watch"),
                          action: onChooseRepo)
        case let .notARepo(folder):
            TileStateView(state: .needsSetup(verb: "Choose repo", title: "Not a git repo", detail: folder), action: onChooseRepo)
        case .loading:
            TileStateView(state: .loading)
        case let .ready(snapshot):
            ready(snapshot)
        }
    }

    private func mono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size * tile.scale, weight: weight, design: .monospaced)
    }

    private var isWide: Bool { tile.size != .medium && !tile.isPortrait }

    private func ready(_ snapshot: GitSnapshot) -> some View {
        let status = snapshot.status
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5 * tile.scale) {
                Image(systemName: "arrow.triangle.branch").font(.system(size: 11 * tile.scale, weight: .semibold))
                    .foregroundStyle(tile.surface.good)
                Text(status.branch).font(mono(12.5, .semibold)).foregroundStyle(tile.surface.primary)
                    .lineLimit(1).truncationMode(.middle)
                if !tile.isPortrait {
                    Spacer(minLength: 4)
                    Text(snapshot.repo).font(mono(10.5)).foregroundStyle(tile.surface.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if tile.isPortrait {
                VStack(alignment: .leading, spacing: 2 * tile.scale) { changes(snapshot) }
            } else {
                HStack(spacing: 7 * tile.scale) { changes(snapshot) }
            }
            Spacer(minLength: 0)
            footer(snapshot).font(mono(10.5, .regular)).foregroundStyle(tile.surface.secondary).lineLimit(1)
        }
        .padding(.horizontal, 2 * tile.scale)
        .padding(.vertical, 1 * tile.scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(snapshot))
    }

    /// Dirty is a dot plus the word "changed"; clean is a check plus "clean", so colour is never the only cue.
    @ViewBuilder private func changes(_ snapshot: GitSnapshot) -> some View {
        let status = snapshot.status
        let dirty = tile.surface.isDark ? Palette.hot : tile.surface.warning
        if status.changed == 0 {
            HStack(spacing: 4 * tile.scale) { Image(systemName: "checkmark"); Text("clean") }
                .font(mono(12)).foregroundStyle(tile.surface.good)
        } else if isWide, let insertions = snapshot.insertions, let deletions = snapshot.deletions {
            Text("+\(insertions)").font(mono(12)).foregroundStyle(tile.surface.good)
            Text("-\(deletions)").font(mono(12)).foregroundStyle(tile.surface.danger)
            Text("\(status.changed) \(status.changed == 1 ? "file" : "files")").font(mono(12)).foregroundStyle(dirty)
        } else {
            HStack(spacing: 5 * tile.scale) {
                Circle().fill(dirty).frame(width: 6 * tile.scale, height: 6 * tile.scale)
                Text(tile.isPortrait ? "\(status.changed)" : "\(status.changed) changed").font(mono(12)).foregroundStyle(dirty)
            }
            if tile.isPortrait { Text("changed").font(mono(10.5)).foregroundStyle(dirty) }
        }
        if isWide { Spacer(minLength: 4) }
        if status.ahead > 0 || status.behind > 0 || isWide {
            let sync = (isWide ? ["↑\(status.ahead)", "↓\(status.behind)"]
                               : [status.ahead > 0 ? "↑\(status.ahead)" : nil, status.behind > 0 ? "↓\(status.behind)" : nil]
                                .compactMap(\.self))
            Text(sync.joined(separator: " ")).font(mono(12))
                .foregroundStyle(tile.surface.isDark ? Palette.progress : Color(rgb: 0x1D6AD8)).lineLimit(1).fixedSize()
        }
    }

    @ViewBuilder private func footer(_ snapshot: GitSnapshot) -> some View {
        if let commit = snapshot.commit {
            if isWide {
                Text("\(commit.hash) \(commit.subject)")
            } else {
                Text("\(GitStatusView.age(from: commit.date, to: now)) \(tile.isPortrait ? "ago" : "since commit")")
            }
        } else {
            Text("no commits yet")
        }
    }

    private func accessibilityText(_ snapshot: GitSnapshot) -> String {
        let status = snapshot.status
        var parts = ["\(snapshot.repo), branch \(status.branch)",
                     status.changed == 0 ? "clean" : "\(status.changed) changed"]
        if status.ahead > 0 { parts.append("\(status.ahead) ahead") }
        if status.behind > 0 { parts.append("\(status.behind) behind") }
        return parts.joined(separator: ", ")
    }

    /// "12m", "3h", "2d": a terminal prompt's terse age.
    static func age(from date: Date, to now: Date) -> String {
        let minutes = max(Int(now.timeIntervalSince(date) / 60), 0)
        if minutes < 60 { return "\(minutes)m" }
        return minutes < 60 * 24 ? "\(minutes / 60)h" : "\(minutes / (60 * 24))d"
    }
}

extension GitPhase {
    /// One poll of `git status`, `git log -1` and, when asked, `git diff --shortstat` for `repository`.
    static func poll(repository: String, wantsLineCounts: Bool) async -> GitPhase {
        let folder = (repository as NSString).lastPathComponent
        guard let output = await runCommand("/usr/bin/git", ["-C", repository, "status", "--porcelain=v1", "-b"]),
              let status = DevParsing.gitStatus(fromPorcelain: output) else { return .notARepo(folder: folder) }
        var snapshot = GitSnapshot(repo: folder, status: status)
        if let log = await runCommand("/usr/bin/git", ["-C", repository, "log", "-1", "--format=\(DevParsing.commitFormat)"]) {
            snapshot.commit = DevParsing.lastCommit(fromLog: log)
        }
        // The diff walks every changed file, so only the size that shows line counts pays for it.
        if wantsLineCounts, let stat = await runCommand("/usr/bin/git", ["-C", repository, "diff", "--shortstat", "HEAD"]) {
            let lines = DevParsing.lineChanges(fromShortstat: stat)
            (snapshot.insertions, snapshot.deletions) = (lines.insertions, lines.deletions)
        }
        return .ready(snapshot)
    }
}
