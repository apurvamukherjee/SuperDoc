import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "widget-commands")

enum WidgetCommandError: Error {
    case unwritable(URL, underlying: any Error)
}

/// A desktop-widget button asking the app to do what the sandboxed widget can't (play/pause, run a Shortcut…).
/// The widget leaves one file per command in `SharedFiles.commands`; the app runs it and deletes it.
struct WidgetCommand: Codable, Equatable, Sendable {
    /// Older commands are dropped unrun, so a play/pause tapped while SuperDock was closed never fires later.
    static let lifetime: TimeInterval = 60

    var action: String
    var args: [String: String] = [:]
    var created: Date = .now

    func isExpired(at now: Date) -> Bool { now.timeIntervalSince(created) > Self.lifetime }

    /// File names start with the creation time in zero-padded milliseconds, so name order is age order.
    func send(to folder: URL = SharedFiles.commands) throws {
        let millis = Int64(created.timeIntervalSince1970 * 1_000)
        let url = folder.appending(path: String(format: "%013lld-%@.json", millis, UUID().uuidString))
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(self).write(to: url, options: .atomic)
        } catch {
            throw WidgetCommandError.unwritable(url, underlying: error)
        }
    }

    /// Every waiting command, oldest first. Each file is deleted as it's read; expired and unreadable ones are left out.
    static func drain(_ folder: URL = SharedFiles.commands, now: Date = .now) -> [WidgetCommand] {
        guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
        let files: [URL]
        do {
            files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "json" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            log.error("Couldn't list widget commands: \(error)")
            return []
        }
        return files.compactMap { url in
            defer { remove(url) }
            do {
                let command = try JSONDecoder().decode(WidgetCommand.self, from: Data(contentsOf: url))
                return command.isExpired(at: now) ? nil : command
            } catch {
                log.error("Unreadable widget command \(url.lastPathComponent): \(error)")
                return nil
            }
        }
    }

    private static func remove(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            log.error("Couldn't delete widget command \(url.lastPathComponent): \(error)")
        }
    }
}
