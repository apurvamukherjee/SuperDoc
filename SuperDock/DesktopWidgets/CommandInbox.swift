import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "widget-commands")

/// Runs the commands desktop widgets leave in `SharedFiles.commands`. Each feature registers a handler for its actions.
@MainActor
final class CommandInbox {
    static let shared = CommandInbox()

    private var handlers: [String: (WidgetCommand) -> Void] = [:]
    private var watcher: FolderWatcher?

    func handle(_ action: String, with handler: @escaping (WidgetCommand) -> Void) {
        handlers[action] = handler
    }

    /// Runs whatever arrived in the last minute while SuperDock was closed, then follows the folder.
    func start() throws {
        watcher = try FolderWatcher(SharedFiles.commands) { [weak self] in
            MainActor.assumeIsolated { self?.drain() }
        }
        drain()
    }

    private func drain() {
        for command in WidgetCommand.drain() {
            guard let handler = handlers[command.action] else {
                log.error("No handler for widget command \(command.action)")
                continue
            }
            handler(command)
        }
    }
}
