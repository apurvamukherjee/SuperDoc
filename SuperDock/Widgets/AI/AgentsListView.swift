import SwiftUI

/// The desktop widget's agents list: flat, editor-like rows in SF Mono. A header with live counts, then two lines per
/// session (project, then tool · session · where it runs) with a live timer while working. Small and empty fall back to
/// the board. Widgets can't loop animations, so the life is in what WidgetKit can move: ticking timers, rings that sweep
/// each minute, rolling counts, and rows that slide when a session changes place between reloads.
struct AgentsListView: View {
    @Environment(\.tile) private var tile
    var agents: [AgentItem]
    var now = Date()
    /// Only the desktop widget passes true: offscreen renders (gallery, Settings snapshots) can't draw timer-driven
    /// views and paint a placeholder instead.
    var live = false

    private var rowCount: Int { tile.size == .large ? 7 : 3 }

    var body: some View {
        if agents.isEmpty || tile.isCompact {
            AgentsBoardView(agents: agents, now: now)
        } else {
            let visible = agents.count > rowCount ? rowCount - 1 : agents.count
            VStack(alignment: .leading, spacing: 0) {
                AgentsHeader(agents: agents)
                    .padding(.bottom, 4)
                ForEach(Array(agents.prefix(visible).enumerated()), id: \.element.id) { index, agent in
                    if index > 0 { RowDivider() }
                    AgentRow(agent: agent, now: now, live: live)
                        .transition(.asymmetric(insertion: .push(from: .bottom), removal: .opacity))
                }
                if agents.count > visible {
                    RowDivider()
                    Text("+\(agents.count - visible) more").font(AgentType.meta).foregroundStyle(tile.surface.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .padding(.leading, AgentRow.iconSide + AgentRow.gap)
                }
                // Fewer sessions than rows keep each row its full height, top-aligned, like the system's lists.
                ForEach(0..<max(rowCount - agents.count, 0), id: \.self) { _ in Color.clear }
            }
            .animation(.smooth, value: agents)
        }
    }
}

private enum AgentType {
    static let header = Font.system(size: 10.5, weight: .bold, design: .monospaced)
    static let name = Font.system(size: 13, weight: .semibold, design: .monospaced)
    static let meta = Font.system(size: 10.5, weight: .regular, design: .monospaced)
    static let value = Font.system(size: 11.5, weight: .semibold, design: .monospaced)
    static let tag = Font.system(size: 9.5, weight: .bold, design: .monospaced)
}

private struct AgentsHeader: View {
    @Environment(\.tile) private var tile
    let agents: [AgentItem]

    var body: some View {
        HStack(spacing: 10) {
            Text("AGENTS").font(AgentType.header).tracking(1.2).foregroundStyle(tile.surface.secondary)
            Spacer(minLength: 4)
            ForEach([AgentStatus.needsInput, .working, .done], id: \.self) { status in
                let count = agents.count { $0.status == status }
                if count > 0 {
                    HStack(spacing: 4) {
                        Circle().fill(status.tint).frame(width: 6, height: 6)
                        Text("\(count)").font(AgentType.value).foregroundStyle(tile.surface.primary)
                            .contentTransition(.numericText(value: Double(count)))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(count) \(status.title)")
                }
            }
        }
    }
}

private struct RowDivider: View {
    @Environment(\.tile) private var tile

    var body: some View {
        Rectangle().fill(tile.surface.divider).frame(height: 0.5)
            .padding(.leading, AgentRow.iconSide + AgentRow.gap)
    }
}

private struct AgentRow: View {
    static let iconSide: CGFloat = 22
    static let gap: CGFloat = 10

    @Environment(\.tile) private var tile
    let agent: AgentItem
    let now: Date
    let live: Bool

    private var quiet: Bool { agent.status == .idle }

    var body: some View {
        HStack(spacing: Self.gap) {
            StatusRing(status: agent.status, minute: now, side: Self.iconSide, live: live)
                .id(agent.status)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            VStack(alignment: .leading, spacing: 2) {
                Text(agent.project).font(AgentType.name)
                    .foregroundStyle(quiet ? tile.surface.secondary : tile.surface.primary)
                    .lineLimit(1)
                meta.lineLimit(1)
            }
            Spacer(minLength: 4)
            trailing
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([agent.project, agent.tool.title, agent.status.title, agent.waitingFor].compactMap(\.self)
            .joined(separator: ", "))
    }

    /// "claude · superdock-a9 · VS Code", the tool in its colour; needs-you swaps the session name for the reason.
    private var meta: Text {
        let lead = agent.status == .needsInput ? (agent.waitingFor ?? String(localized: "waiting for you")) : agent.name
        let rest = [lead, agent.client].compactMap(\.self).map { " · \($0)" }.joined()
        let tool = Text(agent.tool == .claude ? "claude" : "codex").fontWeight(.semibold)
            .foregroundStyle(agent.tool.tint.opacity(quiet ? 0.5 : 1))
        return Text("\(tool)\(Text(rest).foregroundStyle(tile.surface.secondary))").font(AgentType.meta)
    }

    @ViewBuilder private var trailing: some View {
        switch agent.status {
        case .needsInput:
            Text("NEEDS YOU").font(AgentType.tag).tracking(0.6).foregroundStyle(Palette.coral)
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(Palette.coral.opacity(0.16), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
        case .working:
            if let since = agent.since {
                // Counts up every second on the desktop without a reload.
                Text(since, style: .timer).font(AgentType.value).foregroundStyle(Palette.working)
                    .multilineTextAlignment(.trailing).frame(maxWidth: 70, alignment: .trailing)
            } else {
                Text("running").font(AgentType.value).foregroundStyle(Palette.working)
            }
        case .done:
            Text(["done", AgentFormat.elapsed(since: agent.since, now: now)].compactMap(\.self).joined(separator: " "))
                .font(AgentType.value).foregroundStyle(tile.surface.good)
        case .idle:
            Text(["idle", AgentFormat.elapsed(since: agent.since, now: now)].compactMap(\.self).joined(separator: " "))
                .font(AgentType.value).foregroundStyle(tile.surface.tertiary)
        }
    }
}

/// A thin flat ring with a dot or mark in the middle. Live, working and needs-you sweep the ring once a minute from the
/// timeline entry's minute: WidgetKit has no repeating animation, but a timer-driven progress ring keeps moving between
/// entries, and each entry starts the next turn.
private struct StatusRing: View {
    @Environment(\.tile) private var tile
    let status: AgentStatus
    let minute: Date
    let side: CGFloat
    let live: Bool

    private var color: Color { status == .idle ? tile.surface.tertiary : status.tint }

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.25), lineWidth: 1.5)
            switch status {
            case .working, .needsInput:
                if live {
                    ProgressView(timerInterval: minute...minute.addingTimeInterval(60), countsDown: false) { EmptyView() }
                        currentValueLabel: { EmptyView() }
                        .progressViewStyle(.circular)
                        .tint(color)
                } else {
                    Circle().trim(from: 0, to: 0.7).stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                Circle().fill(color).frame(width: side * 0.3, height: side * 0.3)
            case .done:
                Image(systemName: "checkmark").font(.system(size: side * 0.42, weight: .bold)).foregroundStyle(color)
            case .idle:
                Circle().fill(color).frame(width: side * 0.22, height: side * 0.22)
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}
