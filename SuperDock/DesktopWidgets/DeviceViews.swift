import AppKit
import SwiftUI

/// Photo Frame: the picture edge to edge. It ignores the tile padding, so it draws over the margins.
struct PhotoFrameView: View {
    var image: NSImage?

    var body: some View {
        if let image {
            // Color.clear takes exactly the offered size and the photo fills it as an overlay, so the photo's own size
            // can't move the layout. Clip before the negative padding: clipping after it would clip back to the margins.
            Color.clear
                .overlay { Image(nsImage: image).resizable().scaledToFill() }
                .clipped()
                .padding(-DesktopTile<EmptyView>.margin)
        } else {
            TileStateView(state: .empty(title: String(localized: "No photos"),
                                        detail: String(localized: "Choose a folder in SuperDock Settings → Appearance")))
        }
    }
}

/// Device Batteries. Small: two rings. Medium: four rows with meters. Under 20% turns red.
struct DeviceBatteriesView: View {
    @Environment(\.tile) private var tile
    var devices: [Device]

    var body: some View {
        if devices.isEmpty {
            TileStateView(state: .empty(title: String(localized: "No devices"),
                                        detail: String(localized: "Connect a keyboard, mouse or AirPods")))
        } else if tile.isCompact {
            VStack(alignment: .leading, spacing: 6 * tile.scale) {
                Text("Batteries").tileStyle(.label, color: Palette.good)
                HStack(spacing: 10 * tile.scale) {
                    ForEach(devices.prefix(2), id: \.name) { device in
                        VStack(spacing: 4 * tile.scale) {
                            ZStack {
                                RingGauge(rings: [.init(fraction: Double(device.percent) / 100, color: color(device))], lineWidth: 5)
                                Image(systemName: device.symbol).font(.system(size: 15 * tile.scale))
                                    .foregroundStyle(tile.surface.primary)
                            }
                            Text("\(device.percent)%").tileStyle(.detail)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: 6 * tile.scale) {
                Text("Batteries").tileStyle(.label, color: Palette.good)
                ForEach(devices.prefix(4), id: \.name) { device in
                    HStack(spacing: 8 * tile.scale) {
                        Image(systemName: device.symbol).frame(width: 20 * tile.scale).foregroundStyle(tile.surface.secondary)
                        Text(device.name).tileStyle(.body).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        Meter(fraction: Double(device.percent) / 100, color: color(device)).frame(width: 60 * tile.scale)
                        Text("\(device.percent)%").tileStyle(.detail).frame(width: 34 * tile.scale, alignment: .trailing)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func color(_ device: Device) -> Color { device.percent < 20 ? Palette.hot : Palette.good }
}
