import AppKit
import SwiftUI
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Feeds the Now Playing widget: what's playing, written whenever the track, play state, position or artwork changes.
@MainActor
enum NowPlayingFeed {
    private static var lastFile: NowPlayingFile?
    private static var lastArtwork: NSImage?

    static func start() {
        NowPlayingService.shared.subscribe()
        keepObserving({ file() }, onChange: { file in write(file) })
    }

    private static func file() -> NowPlayingFile {
        let service = NowPlayingService.shared
        guard let track = service.track else { return NowPlayingFile() }
        return NowPlayingFile(track: NowPlayingFile.Track(
            title: track.title, artist: track.artist, album: track.album, isPlaying: track.isPlaying,
            duration: track.duration, position: service.position?.seconds, positionDate: service.position?.date,
            art: service.artworkColors.compactMap { Color(nsColor: $0).hexString }, hasArtwork: service.artwork != nil))
    }

    private static func write(_ file: NowPlayingFile) {
        let artwork = NowPlayingService.shared.artwork
        let artworkChanged = artwork !== lastArtwork
        if artworkChanged {
            lastArtwork = artwork
            if let artwork { saveArtwork(artwork) }
        }
        guard file != lastFile || artworkChanged else { return }
        lastFile = file
        JSONFile.save(file, to: SharedFiles.url(.nowPlaying))
        // ponytail: one reload per 3 minutes at most (spec §9 fallback); Task 15 measures what the budget really allows.
        DesktopWidgetReloads.reload(DesktopWidgetKind.nowPlaying, minimumGap: 180)
    }

    private static func saveArtwork(_ image: NSImage) {
        guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
              let jpeg = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.8]) else {
            return log.error("Couldn't encode the artwork for the Now Playing widget")
        }
        do {
            try FileManager.default.createDirectory(at: SharedFiles.images, withIntermediateDirectories: true)
            try jpeg.write(to: SharedFiles.images.appending(path: "artwork.jpg"), options: .atomic)
        } catch {
            log.error("Couldn't save the artwork for the Now Playing widget: \(error)")
        }
    }
}
