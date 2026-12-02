import AppKit
import SwiftUI
import WidgetKit

struct PhotoFrameDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.photos, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: PhotosFile(folder: "", files: []),
                                                        read: DeviceReads.photos)) { entry in
            ThemedWidgetView(entry: entry) { file, date in
                PhotoFrameView(image: file.pick(at: date).flatMap { NSImage(contentsOf: SharedFiles.images.appending(path: $0)) })
            }
        }
        .configurationDisplayName("Photo Frame")
        .description("Photos from a folder you choose in SuperDock Settings, a new one each hour.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct DeviceBatteriesDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.devices, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: DeviceReads.sampleDevices, read: DeviceReads.devices)) { entry in
            ThemedWidgetView(entry: entry) { data, _ in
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
    static func photos(now: Date) -> [(date: Date, value: PhotosFile)] {
        let file = JSONFile.load(PhotosFile.self, from: SharedFiles.url(.photos)) ?? PhotosFile(folder: "", files: [])
        let hour = Calendar.current.dateInterval(of: .hour, for: now)?.start ?? now
        return [(now, file)] + (1...6).map { (hour.addingTimeInterval(Double($0) * 3600), file) }
    }

    static func devices(now: Date) -> [(date: Date, value: AppFed<DevicesFile>)] {
        AppFed.read(.devices, as: DevicesFile.self, now: now).entries(from: now, after: 30)
    }
}
