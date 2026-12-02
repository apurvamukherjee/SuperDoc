import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Copies the iPhone's export from iCloud Drive into the widgets' folder (the sandboxed widget can't read iCloud
/// Drive). Checked every 15 minutes while a health widget is placed.
@MainActor
enum HealthFeed {
    static let source = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Mobile Documents/com~apple~CloudDocs/SuperDock/health.json")
    private static var lastCheck = Date.distantPast
    private static var lastExported: Date?
    private static var warned = false

    static func importExport(now: Date = .now) {
        guard now.timeIntervalSince(lastCheck) > 15 * 60 else { return }
        lastCheck = now
        // iCloud may hold only a placeholder until the file is asked for: ask, and look again in a minute.
        let placeholder = source.deletingLastPathComponent().appending(path: ".health.json.icloud")
        if FileManager.default.fileExists(atPath: placeholder.path) {
            do {
                try FileManager.default.startDownloadingUbiquitousItem(at: source)
            } catch {
                log.error("Couldn't download the health export: \(error)")
            }
            lastCheck = now - 14 * 60
            return
        }
        guard FileManager.default.fileExists(atPath: source.path) else { return }
        do {
            let export = try HealthExport.parse(try Data(contentsOf: source))
            guard export.exportedAt != lastExported else { return }
            lastExported = export.exportedAt
            JSONFile.save(export, to: SharedFiles.url(.healthExport))
            for kind in DesktopWidgetKind.health { DesktopWidgetReloads.reload(kind, minimumGap: 600) }
        } catch {
            log.error("Couldn't import the health export: \(error)")
            if !warned {
                warned = true
                DesktopWidgetFeeds.say?(String(localized: "Your iPhone's health export couldn't be read."))
            }
        }
    }
}
