import SwiftUI

/// 8 · Glyph, with the glyph being a fan of the newest files. C: the fan. M: fan, name, count, age of the newest.
struct StackFace: View {
    @Environment(\.tile) private var tile
    var title: String
    /// Newest first; at most three are drawn. Empty draws a blank card while previews load.
    var thumbnails: [FileThumbnail]
    var count: Int
    /// "Newest 2m ago".
    var newest: String?

    var body: some View {
        if tile.isCompact {
            StackFan(thumbnails: thumbnails).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if tile.isPortrait {
            VStack(spacing: tile.rowSpacing) {
                StackFan(thumbnails: thumbnails).frame(height: tile.contentSize.width)
                Text(title).tileStyle(.title).minimumScaleFactor(0.8)
                Text(countText).tileStyle(.detail)
                Spacer(minLength: 0)
            }
        } else {
            HStack(spacing: 8 * tile.scale) {
                StackFan(thumbnails: thumbnails).frame(width: tile.unit * 0.62)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).tileStyle(.title)
                    Text(countText).tileStyle(.detail)
                    if let newest, tile.showsDetail { Text(newest).tileStyle(.detail) }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var countText: String {
        count == 1 ? String(localized: "1 item") : String(localized: "\(count) items")
    }
}

/// Up to three file previews fanned like a hand of cards, newest on top.
struct StackFan: View {
    @Environment(\.tile) private var tile
    var thumbnails: [FileThumbnail]

    /// Rotation and offset per card, front to back, in points at the design unit.
    private static let poses: [(angle: Double, offset: CGSize)] = [
        (-3, CGSize(width: -1, height: -1)), (-11, CGSize(width: -5, height: 3)), (9, CGSize(width: 5, height: 3))
    ]

    var body: some View {
        let height = tile.unit * 0.52
        let width = height * 0.84
        // Keyed by position so a new newest file slides the fan along instead of re-dealing it.
        ZStack {
            ForEach((0..<min(max(thumbnails.count, 1), 3)).reversed(), id: \.self) { index in
                let pose = Self.poses[index]
                card(index < thumbnails.count ? thumbnails[index].image : nil, width: width, height: height)
                    .rotationEffect(.degrees(pose.angle))
                    .offset(x: pose.offset.width * tile.scale, y: pose.offset.height * tile.scale)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .tileAnimation(Motion.settle, value: thumbnails.map(\.id))
        .accessibilityHidden(true)
    }

    private func card(_ image: Image?, width: CGFloat, height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4 * tile.scale, style: .continuous)
        return ZStack {
            shape.fill(tile.surface.skeleton)
            if let image { image.resizable().scaledToFill() }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(tile.surface.isDark ? 0.18 : 0.7), lineWidth: 0.75))
        .shadow(color: .black.opacity(0.28), radius: 2.5 * tile.scale, y: 1)
    }
}

struct FileThumbnail: Identifiable {
    var id: URL
    var image: Image
}
