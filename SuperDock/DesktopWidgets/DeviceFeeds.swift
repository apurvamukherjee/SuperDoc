import Foundation
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-widgets")

/// Photo Frame: 20 random photos from each folder added in Settings, downsized into the widgets' folder; new sets every
/// 6 hours.
@MainActor
enum PhotosFeed {
    nonisolated static let extensions: Set<String> = ["jpg", "jpeg", "png", "heic", "tiff", "gif"]
    private static var lastWrite = Date.distantPast

    static func write(force: Bool = false, now: Date = .now) {
        let folders = (JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs())
            .photoFolders
        // 1.2 wrote a single set; read it too so its copies are cleaned up.
        let url = SharedFiles.url(.photos)
        let old = JSONFile.load([PhotosFile].self, from: url) ?? JSONFile.load(PhotosFile.self, from: url).map { [$0] } ?? []
        guard force || old.map(\.folder) != folders || now.timeIntervalSince(lastWrite) > 6 * 3600 else { return }
        lastWrite = now
        Task {
            let sets = await Task.detached(priority: .utility) {
                folders.map { PhotosFile(folder: $0, files: copies(from: $0)) }
            }.value
            JSONFile.save(sets, to: url)
            let kept = Set(sets.flatMap(\.files))
            // Only our own downsized copies from the last sets (hard rule 8).
            for name in old.flatMap(\.files) where !kept.contains(name) {
                do {
                    try FileManager.default.removeItem(at: SharedFiles.images.appending(path: name))
                } catch {
                    log.error("Couldn't remove an old photo copy: \(error)")
                }
            }
            DesktopWidgetReloads.reload(DesktopWidgetKind.photos, minimumGap: 0)
        }
    }

    private nonisolated static func copies(from folder: String) -> [String] {
        guard !folder.isEmpty else { return [] }
        let photos: [URL]
        do {
            photos = try FileManager.default.contentsOfDirectory(at: URL(filePath: folder), includingPropertiesForKeys: nil,
                                                                 options: [.skipsHiddenFiles])
                .filter { extensions.contains($0.pathExtension.lowercased()) }
        } catch {
            log.error("Couldn't list the photo folder: \(error)")
            return []
        }
        return photos.shuffled().prefix(20).compactMap { photo in
            do {
                return try DesktopWidgetTheme.importImage(photo, into: SharedFiles.images, maxPixels: 800)
            } catch {
                log.error("Couldn't copy a photo: \(error)")
                return nil
            }
        }
    }
}

/// Device Batteries: the I/O Registry each minute; System Profiler (slow, about a second) at most every 10 minutes.
@MainActor
enum DevicesFeed {
    private static var bluetooth: [Device] = []
    private static var bluetoothRead = Date.distantPast
    private static var last: DevicesFile?

    static func write(now: Date = .now) {
        let readBluetooth = now.timeIntervalSince(bluetoothRead) > 10 * 60
        if readBluetooth { bluetoothRead = now }
        Task {
            let registry = await runCommand("/usr/sbin/ioreg", ["-r", "-a", "-k", "BatteryPercent"])
            if readBluetooth, let output = await runCommand("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json"]) {
                bluetooth = DeviceParsers.fromBluetooth(Data(output.utf8))
            }
            let devices = DeviceParsers.fromIORegistry(Data((registry ?? "").utf8))
            let file = DevicesFile(devices: devices + bluetooth.filter { device in !devices.contains { $0.name == device.name } })
            guard file != last else { return }
            last = file
            JSONFile.save(file, to: SharedFiles.url(.devices))
            DesktopWidgetReloads.reload(DesktopWidgetKind.devices, minimumGap: 600)
        }
    }
}
