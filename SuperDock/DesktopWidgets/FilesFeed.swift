import AppKit
import ImageIO
import QuickLookThumbnailing
import UniformTypeIdentifiers
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Feeds Folder/Smart Stack and App Launcher: the newest files of each stack a placed widget asked for (with
/// thumbnails) and the apps pinned in the Dock (with icons). Polled each minute; written only when something changed.
@MainActor
enum FilesFeed {
    private static var lastStacks: StackFile?
    private static var lastApps: AppsFile?
    private static var reading = false

    static func writeStacks(now: Date = .now) {
        guard !reading else { return }   // Recent Files' Spotlight query can outlast a minute on a busy disk
        let wants = JSONFile.load(StackWants.self, from: SharedFiles.url(.stackWants)) ?? [:]
        let asked = StackFile.Source.allCases.filter { wants[$0.rawValue].map { now.timeIntervalSince($0) < 86_400 } ?? false }
        reading = true
        Task {
            defer { reading = false }
            var file = StackFile()
            for source in asked {
                file.stacks[source.rawValue] = await read(source)
            }
            guard file != lastStacks else { return }
            for (key, stack) in file.stacks where stack.newest != lastStacks?.stacks[key]?.newest {
                await writeThumbnails(stack.newest, prefix: "stack-\(key)")
            }
            lastStacks = file
            JSONFile.save(file, to: SharedFiles.url(.stack))
            DesktopWidgetReloads.reload(DesktopWidgetKind.stack, minimumGap: 600)
        }
    }

    static func writeApps() {
        let pinned = AppStrip.shared.items.filter(\.isPinned).prefix(8).map(\.url)
        let file = AppsFile(apps: pinned.enumerated().map { index, url in
            AppsFile.App(name: FileManager.default.displayName(atPath: url.path), path: url.path, icon: "app-\(index).png")
        })
        guard file != lastApps else { return }
        lastApps = file
        for (index, url) in pinned.enumerated() {
            if let image = icon(for: url.path) { savePNG(image, as: "app-\(index).png") }
        }
        JSONFile.save(file, to: SharedFiles.url(.apps))
        DesktopWidgetReloads.reload(DesktopWidgetKind.apps, minimumGap: 600)
    }

    private static func read(_ source: StackFile.Source) async -> StackFile.Stack {
        let bar: StackWidget.Source = switch source {
        case .downloads: .downloads
        case .screenshots: .screenshots
        case .recent: .recent
        }
        do {
            let snapshot = try await Task.detached(priority: .utility) { try StackContents.snapshot(bar) }.value
            return StackFile.Stack(title: bar.title, folder: StackContents.folder(bar)?.path, total: snapshot.total,
                                   newestDate: snapshot.newestDate, newest: snapshot.newest.map(\.path))
        } catch {
            log.error("Couldn't read \(bar.title) for the Stack widget: \(error)")
            return StackFile.Stack(title: bar.title, folder: nil, total: 0, newestDate: nil, newest: [], unreadable: true)
        }
    }

    /// Quick Look previews (the file's icon when there's none), as PNGs the widget can load.
    private static func writeThumbnails(_ paths: [String], prefix: String) async {
        for (index, path) in paths.enumerated() {
            let url = URL(fileURLWithPath: path)
            let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 96, height: 96), scale: 2,
                                                       representationTypes: .all)
            let image: CGImage?
            do {
                image = try await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).cgImage
            } catch {
                log.error("No preview for \(url.lastPathComponent): \(error)")
                image = icon(for: path)
            }
            if let image { savePNG(image, as: "\(prefix)-\(index).png") }
        }
    }

    private static func icon(for path: String) -> CGImage? {
        var rect = NSRect(x: 0, y: 0, width: 128, height: 128)
        return NSWorkspace.shared.icon(forFile: path).cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }

    private static func savePNG(_ image: CGImage, as name: String) {
        do {
            try FileManager.default.createDirectory(at: SharedFiles.images, withIntermediateDirectories: true)
        } catch {
            return log.error("Couldn't create the widget images folder: \(error)")
        }
        let url = SharedFiles.images.appending(path: name)
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            return log.error("Couldn't write \(name)")
        }
        CGImageDestinationAddImage(destination, image, nil)
        if !CGImageDestinationFinalize(destination) { log.error("Couldn't write \(name)") }
    }
}
