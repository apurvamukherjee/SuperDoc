import SwiftUI

// Mood, Habits and Water's week. Buttons come in as TileActions so the gallery can show the same views inert.

/// Mood. Small: today's face, or five to pick from. Medium: the five, and the week as faces.
struct MoodView: View {
    @Environment(\.tile) private var tile
    static let faces = ["😞", "🙁", "😐", "🙂", "😄"]

    var log: MoodLog
    var now: Date
    var pick: (Int) -> TileAction = { _ in .run {} }

    var body: some View {
        let keys = WeekDays.keys(endingOn: now)
        let today = log.mood(on: keys.last ?? "")
        VStack(alignment: .leading, spacing: 6 * tile.scale) {
            Text("Mood").tileStyle(.label, color: Palette.amber)
            if tile.isCompact, let today {
                Spacer(minLength: 0)
                Text(Self.faces[today - 1]).font(.system(size: 44 * tile.scale)).frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else {
                if tile.isCompact { Text("How are you?").tileStyle(.title) }
                Spacer(minLength: 0)
                HStack(spacing: 2 * tile.scale) {
                    ForEach(1...5, id: \.self) { mood in
                        TileActionButton(action: pick(mood)) {
                            Text(Self.faces[mood - 1]).font(.system(size: (tile.isCompact ? 20 : 24) * tile.scale))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 3 * tile.scale)
                                .background(Circle().fill(today == mood ? Palette.amber.opacity(0.3) : .clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if !tile.isCompact {
                Spacer(minLength: 0)
                HStack(spacing: 4 * tile.scale) {
                    ForEach(keys, id: \.self) { key in
                        Text(log.mood(on: key).map { Self.faces[$0 - 1] } ?? "·")
                            .font(.system(size: 13 * tile.scale)).foregroundStyle(tile.surface.tertiary)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}

struct HabitRow: Identifiable {
    var name: String
    var week: [Bool]
    var streak: Int

    var id: String { name }
}

/// Habits (medium): up to four rows of name, the week as dots (today last, tappable) and the streak.
struct HabitsView: View {
    @Environment(\.tile) private var tile
    var rows: [HabitRow]
    var toggle: (String) -> TileAction = { _ in .run {} }

    var body: some View {
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            Text("Habits").tileStyle(.label, color: Palette.good)
            ForEach(rows) { row in
                HStack(spacing: 6 * tile.scale) {
                    Text(row.name).tileStyle(.body).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Array(row.week.dropLast().enumerated()), id: \.offset) { _, done in
                        Circle().fill(done ? Palette.good : tile.surface.track).frame(width: 8 * tile.scale, height: 8 * tile.scale)
                    }
                    TileActionButton(action: toggle(row.name)) {
                        Image(systemName: row.week.last == true ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 16 * tile.scale, weight: .medium)).foregroundStyle(Palette.good)
                    }
                    .buttonStyle(.plain)
                    Text(row.streak > 0 ? "🔥\(row.streak)" : "").tileStyle(.detail).frame(width: 30 * tile.scale, alignment: .trailing)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct WaterDay: Identifiable {
    var key: String
    var label: String
    var glasses: Int

    var id: String { key }
}

/// Water, medium: today's count and add button on the left, the week as bars against the goal.
struct WaterWeekView: View {
    @Environment(\.tile) private var tile
    var days: [WaterDay]
    var goal: Int
    var add: TileAction = .run {}

    var body: some View {
        HStack(spacing: 14 * tile.scale) {
            TileActionButton(action: add) {
                VStack(alignment: .leading, spacing: 3 * tile.scale) {
                    Text("Water").tileStyle(.label, color: Palette.water)
                    Spacer(minLength: 0)
                    HeroText(value: "\(days.last?.glasses ?? 0)", unit: "/\(goal)")
                    Text("Tap to add a glass").tileStyle(.detail)
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(alignment: .bottom, spacing: 5 * tile.scale) {
                ForEach(days) { day in
                    VStack(spacing: 3 * tile.scale) {
                        GeometryReader { geo in
                            VStack {
                                Spacer(minLength: 0)
                                Capsule().fill(day.glasses >= goal ? Palette.water : Palette.water.opacity(0.45))
                                    .frame(height: max(4, geo.size.height * min(Double(day.glasses) / Double(max(goal, 1)), 1)))
                            }
                        }
                        Text(day.label).tileStyle(.detail)
                    }
                }
            }
        }
    }
}

/// Top 3 Today. Small: the three, tickable. Medium adds how many are done. Empty: a prompt to set them.
struct Top3View: View {
    @Environment(\.tile) private var tile
    var items: [Top3State.Item]
    var tick: (Int) -> TileAction = { _ in .run {} }

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * tile.scale) {
            HStack {
                Text("Top 3 Today").tileStyle(.label, color: Palette.coral)
                Spacer(minLength: 0)
                if !tile.isCompact, !items.isEmpty {
                    Text("\(items.filter(\.done).count)/\(items.count)").tileStyle(.label)
                }
            }
            if items.isEmpty {
                Spacer(minLength: 0)
                Text("Click to set today's three").tileStyle(.body, color: tile.surface.secondary)
            }
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                TileActionButton(action: tick(index)) {
                    HStack(spacing: 7 * tile.scale) {
                        Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 14 * tile.scale, weight: .medium)).foregroundStyle(Palette.coral)
                        Text(item.title).tileStyle(.body, color: item.done ? tile.surface.tertiary : nil)
                            .strikethrough(item.done).lineLimit(tile.isCompact ? 1 : 2)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Focus Stats. Small: today's finished Pomodoros. Medium: the week as bars.
struct FocusStatsView: View {
    @Environment(\.tile) private var tile
    var week: [FocusDay]

    var body: some View {
        let today = week.last?.sessions ?? 0
        if tile.isCompact {
            SlotStack(label: String(localized: "Focus"), badge: nil, badgeColor: nil) {
                HeroText(value: "\(today)", unit: String(localized: "today"), color: Palette.coral)
            } bottom: {
                Text("\(week.map(\.sessions).reduce(0, +)) this week").tileStyle(.detail)
            }
        } else {
            let most = max(week.map(\.sessions).max() ?? 0, 1)
            HStack(alignment: .bottom, spacing: 14 * tile.scale) {
                VStack(alignment: .leading, spacing: 3 * tile.scale) {
                    Text("Focus").tileStyle(.label, color: Palette.coral)
                    Spacer(minLength: 0)
                    HeroText(value: "\(today)", unit: String(localized: "today"))
                    Text("\(week.map(\.sessions).reduce(0, +)) this week").tileStyle(.detail)
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
                HStack(alignment: .bottom, spacing: 5 * tile.scale) {
                    ForEach(week) { day in
                        VStack(spacing: 3 * tile.scale) {
                            GeometryReader { geo in
                                VStack {
                                    Spacer(minLength: 0)
                                    Capsule().fill(Palette.coral.opacity(day.id == week.last?.id ? 1 : 0.5))
                                        .frame(height: max(4, geo.size.height * Double(day.sessions) / Double(most)))
                                }
                            }
                            Text(TimeText.weekday(day.day, .narrow, calendar: .current)).tileStyle(.detail)
                        }
                    }
                }
            }
        }
    }
}

/// Break Reminder (small). Off: tap to start. On: the next break, counting down, and Skip.
struct BreakView: View {
    @Environment(\.tile) private var tile
    var state: BreakState
    var now: Date
    var start: TileAction = .run {}
    var skip: TileAction = .run {}

    var body: some View {
        if let next = state.next(after: now) {
            VStack(alignment: .leading, spacing: 4 * tile.scale) {
                HStack {
                    Image(systemName: state.kind.symbol).foregroundStyle(Palette.good)
                    Text(state.kind.title).tileStyle(.label, color: Palette.good)
                }
                Spacer(minLength: 0)
                Text(timerInterval: now...next, countsDown: true).tileStyle(.hero).monospacedDigit()
                HStack {
                    Text("every \(Int(state.interval)) min").tileStyle(.detail)
                    Spacer(minLength: 0)
                    TileActionButton(action: skip) { Text("Skip").tileStyle(.detail, color: Palette.good) }.buttonStyle(.plain)
                }
            }
        } else {
            TileActionButton(action: start) {
                VStack(alignment: .leading, spacing: 4 * tile.scale) {
                    Text("Breaks").tileStyle(.label, color: Palette.good)
                    Spacer(minLength: 0)
                    TileSymbol(name: state.kind.symbol, color: Palette.good).frame(height: 30 * tile.scale)
                    Spacer(minLength: 0)
                    Text("Tap to start").tileStyle(.title)
                    Text("every \(Int(state.interval)) min").tileStyle(.detail)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// App Time Today (medium): today's total and the top four apps as bars.
struct AppTimeView: View {
    @Environment(\.tile) private var tile
    var top: [(app: String, minutes: Int)]
    var total: Int

    var body: some View {
        let most = max(top.first?.minutes ?? 0, 1)
        HStack(alignment: .top, spacing: 14 * tile.scale) {
            VStack(alignment: .leading, spacing: 3 * tile.scale) {
                Text("App Time").tileStyle(.label, color: Palette.progress)
                Spacer(minLength: 0)
                HeroText(value: Self.duration(total), unit: nil)
                Text("today").tileStyle(.detail)
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 5 * tile.scale) {
                if top.isEmpty { Text("Nothing yet today").tileStyle(.body, color: tile.surface.tertiary) }
                ForEach(top.prefix(4), id: \.app) { row in
                    VStack(alignment: .leading, spacing: 2 * tile.scale) {
                        HStack {
                            Text(row.app).tileStyle(.body).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(Self.duration(row.minutes)).tileStyle(.detail)
                        }
                        Meter(fraction: Double(row.minutes) / Double(most), color: Palette.progress)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    static func duration(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }
}

/// Shortcuts Launcher. Small: two, medium: six, as buttons.
struct ShortcutsView: View {
    @Environment(\.tile) private var tile
    var names: [String]
    var run: (String) -> TileAction = { _ in .run {} }

    var body: some View {
        let shown = Array(names.prefix(tile.isCompact ? 2 : 6))
        if shown.isEmpty {
            TileStateView(state: .empty(title: String(localized: "No shortcuts"), detail: String(localized: "Pick some in Edit Widget")))
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6 * tile.scale), count: tile.isCompact ? 1 : 2),
                      spacing: 6 * tile.scale) {
                ForEach(shown, id: \.self) { name in
                    TileActionButton(action: run(name)) {
                        HStack(spacing: 6 * tile.scale) {
                            Image(systemName: "square.stack.3d.up.fill").foregroundStyle(Palette.note)
                            Text(name).tileStyle(.body).lineLimit(2)
                            Spacer(minLength: 0)
                        }
                        .padding(6 * tile.scale)
                        .frame(maxWidth: .infinity, minHeight: 34 * tile.scale)
                        .background(RoundedRectangle(cornerRadius: 10 * tile.scale).fill(tile.surface.chipFill))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Favorite Contacts. Small: one person with call, FaceTime and message. Medium: four faces; a click calls.
struct ContactsView: View {
    @Environment(\.tile) private var tile
    var people: [ContactsFile.Person]
    var image: (ContactsFile.Person) -> NSImage? = { _ in nil }
    var link: (URL?) -> TileAction = { _ in .run {} }

    var body: some View {
        if people.isEmpty {
            TileStateView(state: .empty(title: String(localized: "No favorites"),
                                        detail: String(localized: "Pick them in SuperDock Settings → Appearance")))
        } else if tile.isCompact, let person = people.first {
            let links = ContactsFile.links(for: person)
            VStack(spacing: 6 * tile.scale) {
                face(person, size: 56)
                Text(person.name).tileStyle(.title).lineLimit(1)
                HStack(spacing: 10 * tile.scale) {
                    button("phone.fill", links.call)
                    button("video.fill", links.video)
                    button("message.fill", links.message)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: 8 * tile.scale) {
                ForEach(people.prefix(4)) { person in
                    let links = ContactsFile.links(for: person)
                    TileActionButton(action: link(links.call ?? links.video)) {
                        VStack(spacing: 5 * tile.scale) {
                            face(person, size: 52)
                            Text(person.name.components(separatedBy: " ").first ?? person.name).tileStyle(.detail).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func face(_ person: ContactsFile.Person, size: CGFloat) -> some View {
        ZStack {
            Circle().fill(Palette.progress.opacity(0.3))
            if let picture = image(person) {
                Image(nsImage: picture).resizable().scaledToFill().clipShape(Circle())
            } else {
                Text(person.name.prefix(1)).font(.system(size: size * 0.4 * tile.scale, weight: .semibold))
                    .foregroundStyle(tile.surface.primary)
            }
        }
        .frame(width: size * tile.scale, height: size * tile.scale)
    }

    private func button(_ symbol: String, _ url: URL?) -> some View {
        TileActionButton(action: link(url)) {
            Image(systemName: symbol).font(.system(size: 13 * tile.scale, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 30 * tile.scale, height: 30 * tile.scale)
                .background(Circle().fill(url == nil ? tile.surface.tertiary : Palette.done))
        }
        .buttonStyle(.plain)
        .disabled(url == nil)
    }
}
