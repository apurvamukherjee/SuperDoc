import AppIntents
import SwiftUI
import WidgetKit

// Dice, Magic 8 Ball, UUID and Password. Results live in toys.json, so a redraw shows the same throw. A password is
// copied and never written down, so the desktop never shows one.

struct RollIntent: AppIntent {
    static let title: LocalizedStringResource = "Roll"
    static let isDiscoverable = false

    @Parameter(title: "Toy") var toy: String
    @Parameter(title: "Sides") var sides: Int

    init() {}

    init(_ toy: Toy, sides: Int = 6) {
        self.toy = toy.rawValue
        self.sides = sides
    }

    func perform() async throws -> some IntentResult {
        guard let toy = Toy(rawValue: toy) else { return .result() }
        var generator = SystemRandomNumberGenerator()
        SharedFiles.update(.toys, empty: ToyState()) {
            $0.roll(toy, sides: sides, answers: EightBallWidget.answers.count, using: &generator)
        }
        return .result()
    }
}

struct CopyIntent: AppIntent {
    static let title: LocalizedStringResource = "Copy"
    static let isDiscoverable = false

    @Parameter(title: "What") var what: String
    @Parameter(title: "Length") var length: Int

    init() {}

    init(_ toy: Toy, length: Int = 20) {
        what = toy.rawValue
        self.length = length
    }

    func perform() async throws -> some IntentResult {
        let toy = Toy(rawValue: what) ?? .uuid
        let value = toy == .password ? DevParsing.password(length: length) : UUID().uuidString.lowercased()
        await copyToPasteboard(value, concealed: toy == .password)
        SharedFiles.update(.toys, empty: ToyState()) { state in
            if toy == .uuid { state.uuid = value }
            state.copied = ToyState.Copied(toy: toy, date: .now)
        }
        return .result()
    }
}

extension DiceWidget.Mode: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Mode"
    static let caseDisplayRepresentations: [DiceWidget.Mode: DisplayRepresentation] = [.dice: "Dice", .coin: "Coin"]
}

struct DiceWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Dice"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Mode", default: .dice) var mode: DiceWidget.Mode
    @Parameter(title: "Sides", default: 6, inclusiveRange: (2, 100)) var sides: Int
}

struct PasswordWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Password Generator"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Length", default: 20, inclusiveRange: (8, 64)) var length: Int
}

struct DiceValue {
    var mode: DiceWidget.Mode
    var sides: Int
    var toys: ToyState
}

struct CopyValue {
    var uuid: String?
    var copied: Bool
    var length = 20
}

struct DiceDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("fun.dice"), intent: DiceWidgetIntent.self,
                               provider: ThemedProvider(sample: DiceValue(mode: .dice, sides: 6, toys: ToyState(die: 5))) { intent, now in
                                   FunDevReads.dice(mode: intent.mode, sides: intent.sides, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("fun.dice")) { value, _ in
                Button(intent: RollIntent(value.mode == .coin ? .coin : .dice, sides: value.sides)) {
                    if value.mode == .coin {
                        CoinView(heads: value.toys.heads ?? true)
                    } else {
                        DieView(face: value.toys.die ?? 5)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .configurationDisplayName("Dice / Coin Flip")
        .description("Tap to roll a die or flip a coin.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct EightBallDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("fun.eightBall"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: ToyState(), read: FunDevReads.toys)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("fun.eightBall")) { toys, _ in
                Button(intent: RollIntent(.eightBall)) {
                    EightBallView(answer: FunDevReads.answer(toys.answer), asks: toys.rolls)
                }
                .buttonStyle(.plain)
            }
        }
        .configurationDisplayName("Magic 8 Ball")
        .description("Think of a question, then tap.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct UUIDDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.uuid, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: CopyValue(uuid: nil, copied: false), read: FunDevReads.uuid)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.uuid) { value, _ in
                Button(intent: CopyIntent(.uuid)) { UUIDView(value: value.uuid, copied: value.copied) }
                    .buttonStyle(.plain)
            }
        }
        .configurationDisplayName("UUID")
        .description("Tap to copy a fresh UUID.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct PasswordDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.password, intent: PasswordWidgetIntent.self,
                               provider: ThemedProvider(sample: CopyValue(uuid: nil, copied: false)) { intent, now in
                                   FunDevReads.copied(.password, length: intent.length, now: now)
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.password) { value, _ in
                Button(intent: CopyIntent(.password, length: value.length)) {
                    PasswordView(length: value.length, password: nil, copied: value.copied)
                }
                .buttonStyle(.plain)
            }
        }
        .configurationDisplayName("Password Generator")
        .description("Tap to copy a strong password. It's never shown or saved.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

enum FunDevReads {
    private static var state: ToyState {
        JSONFile.load(ToyState.self, from: SharedFiles.url(.toys)) ?? ToyState()
    }

    static func toys(now: Date) -> [(date: Date, value: ToyState)] {
        let toys = state
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, toys) }
    }

    static func dice(mode: DiceWidget.Mode, sides: Int, now: Date) -> [(date: Date, value: DiceValue)] {
        let toys = state
        return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, DiceValue(mode: mode, sides: sides, toys: toys)) }
    }

    static func uuid(now: Date) -> [(date: Date, value: CopyValue)] {
        copied(.uuid, length: 0, now: now)
    }

    /// "Copied" shows until a minute after the tap: the bar's 1.5 s flash, at a widget's pace.
    static func copied(_ toy: Toy, length: Int, now: Date) -> [(date: Date, value: CopyValue)] {
        let toys = state
        let value = CopyValue(uuid: toys.uuid, copied: false, length: length)
        guard let copied = toys.copied, copied.toy == toy, now.timeIntervalSince(copied.date) < 60 else {
            return EntryDates.refresh(from: now, after: 24 * 60).map { ($0, value) }
        }
        var flash = value
        flash.copied = true
        let clear = copied.date.addingTimeInterval(60)
        return [(now, flash), (clear, value), (clear.addingTimeInterval(86_400), value)]
    }

    static func answer(_ index: Int?) -> EightBallWidget.Answer? {
        guard let index, EightBallWidget.answers.indices.contains(index) else { return nil }
        return EightBallWidget.answers[index]
    }
}

struct PortsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.ports, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: DevReads.samplePorts, read: DevReads.ports)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.ports) { data, _ in
                AppFedView(data: data) { file in PortsView(ports: file.ports, open: DevReads.localhost) }
            }
        }
        .configurationDisplayName("Local Ports")
        .description("What's listening on this Mac. Click a port to open it. Needs SuperDock running.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct GitDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.git, intent: GitWidgetIntent.self,
                               provider: ThemedProvider(sample: DevReads.sampleGit, read: DevReads.git)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.git, folder: \.folder) { data, date in
                AppFedView(data: data.value) { phase in GitStatusView(phase: phase, now: date) }
            }
        }
        .configurationDisplayName("Git Status")
        .description("Branch, changes and last commit. Add repositories in SuperDock Settings, pick one in Edit Widget.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

enum DevReads {
    static var samplePorts: AppFed<PortsFile> {
        .ready(PortsFile(ports: [.init(port: 3000, process: "node"), .init(port: 5173, process: "vite"),
                                 .init(port: 8080, process: "java")]))
    }

    static var sampleGit: InFolder<AppFed<GitPhase>> {
        let status = DevParsing.GitStatus(branch: "main", changed: 3, ahead: 1, behind: 0)
        return InFolder(folder: nil, value: .ready(.ready(GitSnapshot(repo: "superdock", status: status))))
    }

    static func ports(now: Date) -> [(date: Date, value: AppFed<PortsFile>)] {
        AppFed.read(.ports, as: PortsFile.self, now: now).entries(from: now, after: 30)
    }

    static func git(_ intent: GitWidgetIntent, now: Date) -> [(date: Date, value: InFolder<AppFed<GitPhase>>)] {
        let repo = intent.path
        let fed = AppFed.read(.git, as: GitFile.self, now: now).map { file in
            // A repository added a moment ago has no status yet; the app polls it within a minute.
            repo.map { file.repos[$0] ?? .loading } ?? .chooseRepo
        }
        return fed.entries(from: now, after: 30).map { ($0.date, InFolder(folder: repo, value: $0.value)) }
    }

    /// A port opens through SuperDock, the only app a widget can open.
    static func localhost(_ port: DevParsing.ListeningPort) -> TileAction {
        guard let target = URL(string: "http://localhost:\(port.port)"), let link = SuperDockLink.open(target).url else {
            return .run {}
        }
        return .link(link)
    }
}
