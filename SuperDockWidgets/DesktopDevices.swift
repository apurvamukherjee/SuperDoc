import AppKit
import SwiftUI
import WidgetKit

struct PhotoFrameDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.photos, intent: PhotoFrameWidgetIntent.self,
                               provider: ThemedProvider(sample: PhotosFile(folder: "", files: []),
                                                        read: DeviceReads.photos)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.photos,
                             folder: { $0.folder.isEmpty ? nil : $0.folder }, content: { file, date in
                PhotoFrameView(image: file.pick(at: date).flatMap { NSImage(contentsOf: SharedFiles.images.appending(path: $0)) })
            })
        }
        .configurationDisplayName("Photo Frame")
        .description("A new photo each hour. Add folders in SuperDock Settings, pick one in Edit Widget.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct DeviceBatteriesDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.devices, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: DeviceReads.sampleDevices, read: DeviceReads.devices)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.devices) { data, _ in
                AppFedView(data: data) { file in DeviceBatteriesView(devices: file.devices) }
            }
        }
        .configurationDisplayName("Device Batteries")
        .description("Your keyboard, mouse, trackpad and AirPods. Needs SuperDock running.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

enum DeviceReads {
    static var sampleDevices: AppFed<DevicesFile> {
        .ready(DevicesFile(devices: [Device(name: "Magic Keyboard", percent: 71, symbol: "keyboard"),
                                     Device(name: "AirPods Pro", percent: 46, symbol: "airpodspro"),
                                     Device(name: "Magic Mouse", percent: 12, symbol: "magicmouse")]))
    }

    /// An entry each hour for six hours, each with its own photo; the app swaps the set every six hours.
    static func photos(_ intent: PhotoFrameWidgetIntent, now: Date) -> [(date: Date, value: PhotosFile)] {
        let folder = intent.path ?? ""
        let file = (JSONFile.load([PhotosFile].self, from: SharedFiles.url(.photos)) ?? []).first { $0.folder == folder }
            ?? PhotosFile(folder: folder, files: [])
        let hour = Calendar.current.dateInterval(of: .hour, for: now)?.start ?? now
        return [(now, file)] + (1...6).map { (hour.addingTimeInterval(Double($0) * 3600), file) }
    }

    static func devices(now: Date) -> [(date: Date, value: AppFed<DevicesFile>)] {
        AppFed.read(.devices, as: DevicesFile.self, now: now).entries(from: now, after: 30)
    }
}
