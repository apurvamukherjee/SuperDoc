import SwiftUI

// Calendar desktop widgets: plain values in, the kit's type scale out. Desktop-only, so `tile.size` is the widget
// family: compact = small, medium, large.

/// Up Next. Small: when, what, how long until. Medium adds the end time, the place and a Join button.
struct UpNextView: View {
    @Environment(\.tile) private var tile
    var event: CalendarFile.Event?
    var now: Date
    /// The Join button; nil when the event has no Zoom, Meet or Teams link.
    var join: TileAction?

    var body: some View {
        if let event {
            let started = event.start <= now
            VStack(alignment: .leading, spacing: 3 * tile.scale) {
                HStack(spacing: 5 * tile.scale) {
                    Capsule().fill(Color(hex: event.color) ?? Palette.progress).frame(width: 3 * tile.scale, height: 11 * tile.scale)
                    Text(started ? String(localized: "Now") : event.start.formatted(date: .omitted, time: .shortened))
                        .tileStyle(.label, color: started ? Palette.coral : nil)
                    if !tile.isCompact {
                        Text("– \(event.end.formatted(date: .omitted, time: .shortened))").tileStyle(.label)
                    }
                    Spacer(minLength: 0)
                    if !tile.isCompact, let join { joinButton(join) }
                }
                Text(event.title).tileStyle(.title).lineLimit(2)
                if !tile.isCompact, let location = event.location, !location.isEmpty {
                    Text(location).tileStyle(.detail).lineLimit(1)
                }
                Spacer(minLength: 0)
                Group {
                    if started {
                        Text("ends in \(Text(event.end, style: .relative))")
                    } else {
                        Text("in \(Text(event.start, style: .relative))")
                    }
                }
                .tileStyle(.detail, color: started || event.start.timeIntervalSince(now) < 600 ? Palette.coral : nil)
                if tile.isCompact, let join { joinButton(join) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            TileStateView(state: .empty(title: String(localized: "Nothing next"),
                                        detail: String(localized: "No events in the next two days")))
        }
    }

    private func joinButton(_ action: TileAction) -> some View {
        TileActionButton(action: action) {
            Text("Join").font(.system(size: 11 * tile.scale, weight: .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 9 * tile.scale).padding(.vertical, 3 * tile.scale)
                .background(Capsule().fill(Palette.done))
        }
        .buttonStyle(.plain)
    }
}

/// Agenda. Medium: what's left today (four rows). Large: today and tomorrow (nine rows, tomorrow under its own label).
struct AgendaView: View {
    @Environment(\.tile) private var tile
    var file: CalendarFile
    var now: Date
    var calendar = Calendar.current

    var body: some View {
        let isLarge = tile.size == .large
        let events = Array(file.agenda(at: now, extraDays: isLarge ? 1 : 0, calendar: calendar).prefix(isLarge ? 9 : 4))
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            Text(TimeText.string(now, .dateTime.weekday(.wide).day().month(.wide), calendar: calendar)).tileStyle(.label)
            if events.isEmpty {
                Text("Nothing else today").tileStyle(.body, color: tile.surface.tertiary)
            }
            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                if index > 0, !calendar.isDate(event.start, inSameDayAs: events[index - 1].start) {
                    Text(TimeText.weekday(event.start, calendar: calendar)).tileStyle(.label).padding(.top, 3 * tile.scale)
                }
                row(event)
            }
            Spacer(minLength: 0)
        }
    }

    private func row(_ event: CalendarFile.Event) -> some View {
        HStack(spacing: 6 * tile.scale) {
            Circle().fill(Color(hex: event.color) ?? Palette.progress).frame(width: 6 * tile.scale, height: 6 * tile.scale)
            Text(event.isAllDay ? String(localized: "All day") : event.start.formatted(date: .omitted, time: .shortened))
                .tileStyle(.detail)
                .frame(width: 56 * tile.scale, alignment: .leading)
            Text(event.title).tileStyle(.body).lineLimit(1)
            Spacer(minLength: 0)
        }
    }
}

/// Reminders. Medium: four, large: nine, each with a tick that completes it in Reminders.
struct RemindersListView: View {
    @Environment(\.tile) private var tile
    var title: String
    var color: Color
    var items: [RemindersFile.Item]
    var tick: (RemindersFile.Item) -> TileAction = { _ in .run {} }

    var body: some View {
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            HStack {
                Text(title).tileStyle(.label, color: color)
                Spacer(minLength: 0)
                Text("\(items.count)").tileStyle(.label)
            }
            if items.isEmpty {
                Text("All done").tileStyle(.body, color: tile.surface.tertiary)
            }
            ForEach(items.prefix(tile.size == .large ? 9 : 4)) { item in
                TileActionButton(action: tick(item)) {
                    HStack(spacing: 7 * tile.scale) {
                        Image(systemName: "circle").font(.system(size: 13 * tile.scale, weight: .medium)).foregroundStyle(color)
                        Text(item.title).tileStyle(.body).lineLimit(1)
                        Spacer(minLength: 0)
                        if let due = item.due {
                            Text(due.formatted(.dateTime.day().month(.abbreviated)))
                                .tileStyle(.detail, color: due < Date.now ? tile.surface.danger : nil)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Birthdays. Small: the next one. Medium: the next five.
struct BirthdaysView: View {
    @Environment(\.tile) private var tile
    var upcoming: [(person: BirthdaysFile.Person, date: Date)]
    var now: Date
    var calendar = Calendar.current

    var body: some View {
        if let first = upcoming.first {
            if tile.isCompact {
                VStack(alignment: .leading, spacing: 3 * tile.scale) {
                    Text("Birthday").tileStyle(.label, color: Palette.coral)
                    Spacer(minLength: 0)
                    Image(systemName: "gift.fill").font(.system(size: 20 * tile.scale)).foregroundStyle(Palette.coral)
                    Text(first.person.name).tileStyle(.title).lineLimit(2)
                    Text(when(first.date)).tileStyle(.detail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 5 * tile.scale) {
                    Text("Birthdays").tileStyle(.label, color: Palette.coral)
                    ForEach(Array(upcoming.prefix(5).enumerated()), id: \.offset) { _, entry in
                        HStack {
                            Text(entry.person.name).tileStyle(.body).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(when(entry.date))
                                .tileStyle(.detail, color: calendar.isDate(entry.date, inSameDayAs: now) ? Palette.coral : nil)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        } else {
            TileStateView(state: .empty(title: String(localized: "No birthdays"), detail: String(localized: "None in your contacts")))
        }
    }

    private func when(_ date: Date) -> String {
        switch calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: date).day ?? 0 {
        case 0: String(localized: "Today")
        case 1: String(localized: "Tomorrow")
        default: date.formatted(.dateTime.day().month(.abbreviated))
        }
    }
}

/// Countdown: days to a date set in Edit Widget.
struct CountdownDayView: View {
    @Environment(\.tile) private var tile
    var title: String
    var date: Date?
    var now: Date

    var body: some View {
        if let date {
            let days = DayCount.days(until: date, from: now)
            SlotStack(label: title, badge: nil, badgeColor: nil) {
                HeroText(value: days == 0 ? String(localized: "Today") : "\(abs(days))",
                         unit: days == 0 ? nil : (days > 0 ? String(localized: "days to go") : String(localized: "days ago")),
                         style: .hero, color: days == 0 ? Palette.coral : nil)
            } bottom: {
                Text(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())).tileStyle(.detail)
            }
        } else {
            TileStateView(state: .empty(title: String(localized: "Pick a date"), detail: String(localized: "In Edit Widget")))
        }
    }
}

/// Time-Zone Planner: you, then a row per city, each with its time and its working hours on your day; a line marks now.
struct TimeZonePlannerView: View {
    @Environment(\.tile) private var tile
    var zones: [TimeZone]
    var now: Date
    var home: TimeZone = .current

    var body: some View {
        let nowHour = TimeZonePlanner.hour(of: now, home: home)
        VStack(alignment: .leading, spacing: 4 * tile.scale) {
            ForEach([home] + zones, id: \.identifier) { zone in
                HStack(spacing: 8 * tile.scale) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(zone == home ? String(localized: "You") : WorldClockWidget.city(zone.identifier))
                            .tileStyle(.detail).lineLimit(1)
                        Text(now.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone))).tileStyle(.body)
                    }
                    .frame(width: 78 * tile.scale, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(tile.surface.divider)
                            ForEach(TimeZonePlanner.workingSpans(in: zone, home: home, at: now), id: \.lowerBound) { span in
                                Capsule().fill(Palette.good.opacity(0.75))
                                    .frame(width: geo.size.width * (span.upperBound - span.lowerBound) / 24)
                                    .offset(x: geo.size.width * span.lowerBound / 24)
                            }
                            Rectangle().fill(Palette.coral).frame(width: 2)
                                .offset(x: geo.size.width * nowHour / 24 - 1)
                        }
                    }
                    .frame(height: 8 * tile.scale)
                }
            }
            Spacer(minLength: 0)
        }
    }
}
