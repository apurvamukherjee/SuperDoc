import Foundation

/// Photo Frame's pictures: downsized copies the app made from one folder added in Settings. `photos.json` holds one
/// per folder, so each widget shows the folder it picked.
struct PhotosFile: Codable, Equatable, Sendable {
    /// The folder they came from, so a new pick is noticed.
    var folder: String
    /// File names in the widgets' Images folder. The app deletes only these, never the originals.
    var files: [String]

    /// A different photo each hour.
    func pick(at date: Date) -> String? {
        files.isEmpty ? nil : files[Int(date.timeIntervalSince1970 / 3600) % files.count]
    }
}

struct Device: Codable, Equatable, Sendable {
    var name: String
    var percent: Int
    var symbol: String
}

struct DevicesFile: Codable, Equatable, Sendable {
    var devices: [Device] = []
}

/// Two sources: the I/O Registry has Apple's own keyboards, mice and trackpads; System Profiler has Bluetooth audio.
enum DeviceParsers {
    /// `ioreg -r -a -k BatteryPercent`: a plist array of dictionaries.
    static func fromIORegistry(_ data: Data) -> [Device] {
        let entries: [[String: Any]]
        do {
            entries = try PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]] ?? []
        } catch {
            return []   // ioreg prints nothing at all when no device reports a battery: not an error
        }
        return entries.compactMap { entry in
            guard let name = entry["Product"] as? String, let percent = entry["BatteryPercent"] as? Int else { return nil }
            return Device(name: name, percent: percent, symbol: symbol(for: name))
        }
    }

    /// `system_profiler SPBluetoothDataType -json`. AirPods report each bud and the case: the lower bud counts, or the
    /// case when the buds are in it.
    static func fromBluetooth(_ data: Data) -> [Device] {
        let report: BluetoothReport
        do {
            report = try JSONDecoder().decode(BluetoothReport.self, from: data)
        } catch {
            return []   // System Profiler printed nothing (Bluetooth off) or a shape we don't know: show no Bluetooth devices
        }
        let entries = report.sections.flatMap { $0.connected ?? [] }.flatMap { $0 }
        return entries.compactMap { name, properties in
            func level(_ key: String) -> Int? { properties["device_batteryLevel\(key)"].flatMap { Int($0.dropLast()) } }
            let buds = [level("Left"), level("Right")].compactMap(\.self)
            guard let percent = buds.min() ?? level("Main") ?? level("Case") else { return nil }
            return Device(name: name, percent: percent, symbol: symbol(for: name))
        }
    }

    /// First match wins, so "AirPods Pro" is checked before "AirPods".
    private static let symbols = [("airpods pro", "airpodspro"), ("airpods max", "airpodsmax"), ("airpods", "airpods"),
                                  ("keyboard", "keyboard"), ("trackpad", "rectangle.and.hand.point.up.left"),
                                  ("mouse", "magicmouse"), ("headphone", "headphones"), ("beats", "headphones")]

    static func symbol(for name: String) -> String {
        let lower = name.lowercased()
        return symbols.first { lower.contains($0.0) }?.1 ?? "battery.75percent"
    }
}

/// `system_profiler SPBluetoothDataType -json`: each connected device is a one-key dictionary of string properties.
private struct BluetoothReport: Decodable {
    var sections: [BluetoothSection]

    enum CodingKeys: String, CodingKey { case sections = "SPBluetoothDataType" }
}

private struct BluetoothSection: Decodable {
    var connected: [[String: [String: String]]]?

    enum CodingKeys: String, CodingKey { case connected = "device_connected" }
}
