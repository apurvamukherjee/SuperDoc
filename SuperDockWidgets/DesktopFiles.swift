import AppIntents
import AppKit
import SwiftUI
import WidgetKit

// Folder/Smart Stack and App Launcher: SuperDock lists the files and apps (the sandbox can't read Downloads or the Dock)
// and a click opens through superdock://open?path=, which SuperDock only honours for what it put on a widget.

extension StackFile.Source: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Stack"
    static let caseDisplayRepresentations: [StackFile.Source: DisplayRepresentation] = [
        .downloads: "Downloads", .screenshots: "Screenshots", .recent: "Recent Files"
    ]
}

struct StackWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Stack"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Show", default: .downloads) var source: StackFile.Source
}

struct StackValue {
    var stack: StackFile.Stack
    var thumbnails: [FileThumbnail]
}

struct StackDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.stack, intent: StackWidgetIntent.self,
                               provider: ThemedProvider(sample: FilesReads.sampleStack, read: FilesReads.stack)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.stack, folder: { data in
                if case let .ready(value) = data { value.stack.folder } else { nil }
            }, content: { data, date in
                AppFedView(data: data) { value in StackDesktopFace(value: value, date: date) }
            })
        }
        .configurationDisplayName("Folder / Smart Stack")
        .description("The newest files in Downloads, Screenshots or Recent Files. Click to open. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

private struct StackDesktopFace: View {
    let value: StackValue
    let date: Date

    var body: some View {
        let stack = value.stack
        if stack.unreadable {
            TileStateView(state: .needsPermission(detail: String(localized: "SuperDock can't read \(stack.title)")))
        } else if stack.total == 0 {
            TileStateView(state: .empty(title: stack.title, detail: String(localized: "Nothing here yet")))
        } else {
            StackFace(title: stack.title, thumbnails: value.thumbnails, count: stack.total,
                      newest: stack.newestDate.map { String(localized: "Newest \(ShortAge.text(since: $0, now: date))") })
        }
    }
}

struct AppLauncherDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.apps, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: FilesReads.sampleApps, read: FilesReads.apps)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.apps) { data, _ in
                AppFedView(data: data) { apps in AppLauncherView(apps: apps) }
            }
        }
        .configurationDisplayName("App Launcher")
        .description("The apps pinned in your Dock. Click one to open it. Needs SuperDock running.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

enum FilesReads {
    static var sampleStack: AppFed<StackValue> {
        .ready(StackValue(stack: StackFile.Stack(title: "Downloads", folder: nil, total: 24, newestDate: .now, newest: []),
                          thumbnails: []))
    }

    static var sampleApps: AppFed<[LauncherApp]> {
        .ready(["Safari", "Mail", "Notes", "Music"].map { LauncherApp(name: $0, icon: nil, action: .run {}) })
    }

    static func stack(_ intent: StackWidgetIntent, now: Date) -> [(date: Date, value: AppFed<StackValue>)] {
        let source = intent.source
        // Tell SuperDock which stack this widget shows, so it only reads folders someone asked for.
        SharedFiles.update(.stackWants, empty: StackWants()) { $0[source.rawValue] = now }
        let data: AppFed<StackValue>
        switch AppFed.read(.stack, as: StackFile.self, now: now) {
        case .closed:
            data = .closed
        case .waiting:
            data = .waiting
        case let .ready(file):
            if let stack = file.stacks[source.rawValue] {
                data = .ready(StackValue(stack: stack, thumbnails: thumbnails(stack.newest, prefix: "stack-\(source.rawValue)")))
            } else {
                data = .waiting   // SuperDock reads a newly asked-for stack within a minute
            }
        }
        return data.entries(from: now, after: 30)
    }

    static func apps(now: Date) -> [(date: Date, value: AppFed<[LauncherApp]>)] {
        AppFed.read(.apps, as: AppsFile.self, now: now).map { file in
            file.apps.compactMap { app in
                SuperDockLink.openPath(app.path).url.map { link in
                    LauncherApp(name: app.name, icon: NSImage(contentsOf: SharedFiles.images.appending(path: app.icon)),
                                action: .link(link))
                }
            }
        }
        .entries(from: now, after: 60)
    }

    private static func thumbnails(_ paths: [String], prefix: String) -> [FileThumbnail] {
        paths.indices.compactMap { index in
            NSImage(contentsOf: SharedFiles.images.appending(path: "\(prefix)-\(index).png")).map {
                FileThumbnail(id: URL(fileURLWithPath: paths[index]), image: Image(nsImage: $0))
            }
        }
    }
}
