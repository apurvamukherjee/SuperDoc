import SwiftUI

// Pure Date tile, on its own so the desktop widget extension can compile it without the other calendar widgets.

/// Compact is a tear-off leaf; M is a coral stub torn along a dashed perforation.
struct DateWidgetView: View {
    @Environment(\.tile) private var tile
    var date: Date
    var calendar = Calendar.current

    var body: some View {
        Group {
            if tile.isCompact {
                leaf
            } else if tile.isPortrait {
                VStack(spacing: 8 * tile.scale) {
                    stub.frame(height: 0.72 * tile.unit)
                        .background { Palette.today.tileBleed([.top, .horizontal]) }
                        .overlay(alignment: .bottom) { perforation(.horizontal).tileBleed(.horizontal) }
                    lines(alignment: .center).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
            } else {
                HStack(spacing: 12 * tile.scale) {
                    stub.frame(width: 0.72 * tile.unit - tile.padding)
                        .background { Palette.today.tileBleed([.leading, .vertical]) }
                        .overlay(alignment: .trailing) { perforation(.vertical).tileBleed(.vertical) }
                    lines(alignment: .leading)
                    Spacer(minLength: 0)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TimeText.string(date, .dateTime.weekday(.wide).day().month(.wide), calendar: calendar))
    }

    /// Same leaf as the kit's `CalendarTile`, except the coral band runs to the tile's edges as in the mockup
    /// (the kit's leaf stays inside the padding).
    private var leaf: some View {
        VStack(spacing: 0) {
            Text(TimeText.weekday(date, .abbreviated, calendar: calendar))
                .tileStyle(.label, color: .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 1.5 * tile.scale)
                .background { Palette.today.tileBleed([.top, .horizontal]) }
            Text("\(calendar.component(.day, from: date))").tileStyle(.display)
                .frame(maxHeight: .infinity)
        }
    }

    private var stub: some View {
        VStack(spacing: -2 * tile.scale) {
            Text(TimeText.string(date, .dateTime.month(.abbreviated), calendar: calendar))
                .tileStyle(.label, color: .white.opacity(0.9))
            Text("\(calendar.component(.day, from: date))").tileStyle(.display, color: .white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func lines(alignment: HorizontalAlignment) -> some View {
        let left = TimeMath.daysLeft(in: .year, at: date, calendar: calendar)
        return VStack(alignment: alignment, spacing: 2 * tile.scale) {
            Text(TimeText.weekday(date, calendar: calendar)).tileStyle(.title)
            Text(String(localized: "Week \(TimeMath.isoWeek(of: date, timeZone: calendar.timeZone).week)")).tileStyle(.detail)
            Text(left == 0 ? String(localized: "Last day of the year")
                 : left == 1 ? String(localized: "1 day left") : String(localized: "\(left) days left"))
                .tileStyle(.detail)
        }
    }

    private func perforation(_ axis: Axis) -> some View {
        let dash = StrokeStyle(lineWidth: 1.5 * tile.scale, dash: [3 * tile.scale, 2.5 * tile.scale])
        return Canvas { context, size in
            var path = Path()
            path.move(to: .zero)
            path.addLine(to: axis == .vertical ? CGPoint(x: 0, y: size.height) : CGPoint(x: size.width, y: 0))
            context.stroke(path, with: .color(Palette.ink.opacity(0.55)), style: dash)
        }
        .frame(width: axis == .vertical ? dash.lineWidth : nil, height: axis == .horizontal ? dash.lineWidth : nil)
    }
}
