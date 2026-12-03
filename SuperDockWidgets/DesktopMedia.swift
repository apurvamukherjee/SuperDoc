import AppIntents
import AppKit
import SwiftUI
import WidgetKit

// Now Playing, Quick Actions and Wi-Fi need SuperDock: it knows what's playing (MediaRemote isn't reachable from the
// sandbox) and runs what their buttons ask (SendCommandIntent → CommandInbox).

struct NowPlayingValue {
    var track: NowPlayingFile.Track?
    var artwork: NSImage?

    static var sample: NowPlayingValue {
        NowPlayingValue(track: NowPlayingFile.Track(title: "Night Drive", artist: "Sora Vale", album: "Low Tide",
                                                    isPlaying: true, duration: 252, position: 84, positionDate: .now,
                                                    art: ["#3B2A6B", "#C2547A"], hasArtwork: false))
    }
}

struct NowPlayingDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.nowPlaying, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: MediaReads.sampleNowPlaying, read: MediaReads.nowPlaying)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.nowPlaying) { data, date in
                AppFedView(data: data) { value in
                    NowPlayingView(track: value.track.map { MediaReads.track($0, artwork: value.artwork, at: date) },
                                   action: { .intent(SendCommandIntent("nowPlaying", value: $0.rawValue, result: .nowPlaying)) })
                }
            }
        }
        .configurationDisplayName("Now Playing")
        .description("What's playing in any app, with play/pause and skip. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

enum MediaReads {
    static var sampleNowPlaying: AppFed<NowPlayingValue> { .ready(NowPlayingValue.sample) }

    /// While playing: a minute at a time for the next hour, so the progress bar moves. A track change reloads it sooner
    /// (NowPlayingFeed).
    static func nowPlaying(now: Date) -> [(date: Date, value: AppFed<NowPlayingValue>)] {
        let data = AppFed.read(.nowPlaying, as: NowPlayingFile.self, now: now).map { file in
            let artwork = file.track?.hasArtwork == true ? NSImage(contentsOf: SharedFiles.images.appending(path: "artwork.jpg")) : nil
            return NowPlayingValue(track: file.track, artwork: artwork)
        }
        guard case let .ready(value) = data, value.track?.isPlaying == true else { return data.entries(from: now, after: 60) }
        return EntryDates.minutes(from: now, count: 60).map { ($0, data) }
    }

    static func track(_ track: NowPlayingFile.Track, artwork: NSImage?, at date: Date) -> NowPlayingTrack {
        let position = track.position.flatMap { seconds in track.positionDate.map { (seconds: seconds, date: $0) } }
        let timing = NowPlayingTrack.timing(position: position, duration: track.duration, isPlaying: track.isPlaying, at: date)
        return NowPlayingTrack(title: track.title, artist: track.artist, album: track.album, isPlaying: track.isPlaying,
                               artwork: artwork.map { Image(nsImage: $0) },
                               art: track.art.isEmpty ? NowPlayingTrack.fallbackArt : track.art.compactMap(Color.init(hex:)),
                               progress: timing.progress, time: timing.time)
    }
}

extension QuickAction: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Action"
    static let caseDisplayRepresentations: [QuickAction: DisplayRepresentation] = [
        .lock: "Lock Screen", .sleepDisplays: "Sleep Displays", .screenshot: "Screenshot", .emptyTrash: "Empty Trash",
        .hiddenFiles: "Show/Hide Hidden Files", .darkMode: "Toggle Dark Mode"
    ]
}

struct QuickActionsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Quick Actions"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Actions", default: [.lock, .screenshot, .darkMode]) var actions: [QuickAction]
}

struct QuickActionsValue {
    var actions: [QuickAction]
    var lit: Set<QuickAction>
}

struct QuickActionsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.quickActions, intent: QuickActionsWidgetIntent.self,
                               provider: ThemedProvider(sample: MediaReads.sampleQuickActions, read: MediaReads.quickActions)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.quickActions) { data, _ in
                AppFedView(data: data) { value in
                    QuickActionsView(items: value.actions.map { action in
                        QuickActionsView.Item(id: action.rawValue, symbol: action.symbol, label: action.title,
                                              isOn: value.lit.contains(action),
                                              action: .intent(SendCommandIntent("quickAction", value: action.rawValue)))
                    })
                }
            }
        }
        .configurationDisplayName("Quick Actions")
        .description("Lock, screenshot, Dark Mode and more. Pick them in Edit Widget. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WiFiDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.wifi, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: AppFed.ready(WiFiFile(isOn: true)), read: MediaReads.wifi)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.wifi) { data, _ in
                AppFedView(data: data) { file in
                    WiFiView(isOn: file.isOn, toggle: .intent(SendCommandIntent("wifi.toggle", result: .wifi)))
                }
            }
        }
        .configurationDisplayName("Wi-Fi")
        .description("Turn Wi-Fi on or off. Needs SuperDock running.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

extension MediaReads {
    static var sampleQuickActions: AppFed<QuickActionsValue> {
        .ready(QuickActionsValue(actions: [.lock, .screenshot, .darkMode], lit: [.darkMode]))
    }

    /// Not a file: the buttons only need SuperDock running to work.
    static func quickActions(_ intent: QuickActionsWidgetIntent, now: Date) -> [(date: Date, value: AppFed<QuickActionsValue>)] {
        let data: AppFed<QuickActionsValue> = AppAlive.isRunning(at: now)
            ? .ready(QuickActionsValue(actions: intent.actions, lit: QuickAction.lit()))
            : .closed
        return data.entries(from: now, after: 30)
    }

    static func wifi(now: Date) -> [(date: Date, value: AppFed<WiFiFile>)] {
        AppFed.read(.wifi, as: WiFiFile.self, now: now).entries(from: now, after: 30)
    }
}
