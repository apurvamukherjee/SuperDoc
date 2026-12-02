import Foundation

/// Feeds the CPU, Memory and Network desktop widgets. Once a minute it borrows the bar's sampler for a few seconds (CPU
/// and network are deltas between two samples 2 s apart) and appends to the last hour. Starts empty each launch, so an
/// old hour never passes for today's.
@MainActor
enum SystemHistoryRecorder {
    private static let metrics: [SystemStatsService.Metric] = [.cpu, .memory, .network]
    private static var history = SystemHistory()
    private static var lastSample = Date.distantPast

    /// Three kinds poll this each minute; the first one samples.
    static func sample(now: Date = .now) {
        guard now.timeIntervalSince(lastSample) > 50 else { return }
        lastSample = now
        let stats = SystemStatsService.shared
        metrics.forEach(stats.subscribe)
        Task {
            defer { metrics.forEach(stats.unsubscribe) }
            do {
                try await Task.sleep(for: .seconds(4.5))   // two sampler ticks
            } catch {
                return   // only cancelled at quit
            }
            history.append(cpu: stats.cpuUsage, download: stats.download, upload: stats.upload)
            history.memoryUsed = stats.memory?.used
            history.memoryTotal = stats.memory?.total
            history.memoryPressure = stats.memory?.pressure.rawValue
            JSONFile.save(history, to: SharedFiles.url(.systemHistory))
            for kind in [DesktopWidgetKind.cpu, DesktopWidgetKind.memory, DesktopWidgetKind.network] {
                DesktopWidgetReloads.reload(kind, minimumGap: 3600)
            }
        }
    }
}
