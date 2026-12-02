import AppKit
import SwiftUI

struct NowPlayingWidget: SuperWidget {
    typealias Settings = NoSettings
    static let id = "media.nowPlaying"
    static var name: String { String(localized: "Now Playing") }
    static let category = WidgetCategory.media
    static let symbol = "play.circle"
    static let supportedSizes: [TileSize] = [.compact, .medium, .wide, .large]

    static func view(size: TileSize, settings: Settings) -> some View {
        NowPlayingTile()
    }
}

private struct NowPlayingTile: View {
    private let service = NowPlayingService.shared

    var body: some View {
        content
            .onAppear { service.subscribe() }
            .onDisappear { service.unsubscribe() }
    }

    @ViewBuilder private var content: some View {
        if let track = service.track, track.isPlaying, track.duration != nil, service.position != nil {
            // Ticks only while something plays; paused or unknown length, the tile rests.
            TimelineView(.periodic(from: .now, by: 1)) { context in
                NowPlayingView(track: model(track, at: context.date), action: { command in .run { service.send(command) } })
            }
        } else {
            NowPlayingView(track: service.track.map { model($0, at: .now) }, action: { command in .run { service.send(command) } })
        }
    }

    private func model(_ track: NowPlayingService.Track, at date: Date) -> NowPlayingTrack {
        let timing = NowPlayingTrack.timing(position: service.position.map { (seconds: $0.seconds, date: $0.date) },
                                            duration: track.duration, isPlaying: track.isPlaying, at: date)
        return NowPlayingTrack(
            title: track.title, artist: track.artist, album: track.album, isPlaying: track.isPlaying,
            artwork: service.artwork.map { Image(nsImage: $0) },
            art: service.artworkColors.isEmpty ? NowPlayingTrack.fallbackArt : service.artworkColors.map { Color(nsColor: $0) },
            progress: timing.progress, time: timing.time)
    }
}

// MARK: - Quick Actions

struct QuickActionsWidget: SuperWidget {
    struct Settings: Codable, Equatable {
        var actions: [QuickAction] = [.lock, .screenshot, .darkMode, .emptyTrash]
    }
    static let id = "controls.quickActions"
    static var name: String { String(localized: "Quick Actions") }
    static let category = WidgetCategory.controls
    static let symbol = "bolt.circle"
    static let supportedSizes: [TileSize] = [.compact, .medium, .wide]
    static var defaultSettings: Settings { Settings() }

    static func view(size: TileSize, settings: Settings) -> some View {
        QuickActionsTile(actions: settings.actions)
    }

    static func settingsView(_ settings: Binding<Settings>) -> AnyView? {
        AnyView(VStack(alignment: .leading) {
            ForEach(QuickAction.allCases, id: \.self) { action in
                Toggle(isOn: Binding(
                    get: { settings.wrappedValue.actions.contains(action) },
                    set: { isOn in
                        settings.wrappedValue.actions.removeAll { $0 == action }
                        if isOn { settings.wrappedValue.actions.append(action) }
                    }
                )) { Label(action.title, systemImage: action.symbol) }
            }
            Text("Empty Trash and Dark Mode ask for permission to control Finder / System Events the first time.")
                .font(.caption).foregroundStyle(.secondary)
        })
    }
}

private struct QuickActionsTile: View {
    let actions: [QuickAction]
    @State private var lit = QuickAction.lit()

    var body: some View {
        QuickActionsView(items: actions.map { action in
            QuickActionsView.Item(id: action.rawValue, symbol: action.symbol, label: action.title,
                                  isOn: lit.contains(action), action: .run {
                action.run()
                lit = QuickAction.lit()
            })
        })
        // Dark Mode can change elsewhere while the tile is hidden.
        .onAppear { lit = QuickAction.lit() }
    }
}

// MARK: - Control Center

struct VolumeWidget: SuperWidget {
    typealias Settings = NoSettings
    static let id = "controls.volume"
    static var name: String { String(localized: "Volume") }
    static let category = WidgetCategory.controls
    static let symbol = "speaker.wave.2"
    static let supportedSizes: [TileSize] = [.compact, .medium, .wide]

    static func view(size: TileSize, settings: Settings) -> some View {
        VolumeTile()
    }
}

private struct VolumeTile: View {
    private let audio = AudioService.shared

    var body: some View {
        VolumeView(level: Double(audio.volume), isMuted: audio.isMuted, isAdjustable: audio.hasVolume,
                   setLevel: { audio.setVolume(Float($0)) }, toggleMute: audio.toggleMute)
    }
}

struct BrightnessWidget: SuperWidget {
    typealias Settings = NoSettings
    static let id = "controls.brightness"
    static var name: String { String(localized: "Brightness") }
    static let category = WidgetCategory.controls
    static let symbol = "sun.max"
    static let supportedSizes: [TileSize] = [.medium, .wide]

    static func view(size: TileSize, settings: Settings) -> some View {
        BrightnessTile()
    }
}

private struct BrightnessTile: View {
    @State private var value = BrightnessControl.brightness

    var body: some View {
        BrightnessView(level: value.map(Double.init)) { level in
            value = Float(level)
            BrightnessControl.set(Float(level))
        }
        // Re-read when shown, since brightness keys change it behind our back.
        .onAppear { value = BrightnessControl.brightness }
    }
}

struct WiFiWidget: SuperWidget {
    typealias Settings = NoSettings
    static let id = "controls.wifi"
    static var name: String { String(localized: "Wi-Fi") }
    static let category = WidgetCategory.controls
    static let symbol = "wifi"
    static let supportedSizes: [TileSize] = [.compact]

    static func view(size: TileSize, settings: Settings) -> some View {
        WiFiTile()
    }
}

private struct WiFiTile: View {
    @State private var isOn = WiFiControl.isOn

    var body: some View {
        WiFiView(isOn: isOn, toggle: .run {
            guard let isOn else { return }
            WiFiControl.setPower(!isOn)
            self.isOn = WiFiControl.isOn
        })
        .onAppear { isOn = WiFiControl.isOn }
    }
}
