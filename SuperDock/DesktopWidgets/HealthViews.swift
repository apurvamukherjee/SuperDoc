import SwiftUI

// Health widgets. Every one shows "as of" (spec §6.2); it turns amber once the export is a day old.

/// `AreaChart` draws from zero, which flattens a weight or heart-rate trend; shift the values so the chart shows the
/// range they move in.
private func zoomed(_ values: [Double]) -> [Double] {
    guard let low = values.min(), let high = values.max() else { return values }
    let floor = low - max(high - low, 1)
    return values.map { $0 - floor }
}

struct HealthAsOf: View {
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        if let date = snapshot.exportedAt {
            let old = now.timeIntervalSince(date) > 86_400
            Text("as of \(date.formatted(old ? .dateTime.day().month(.abbreviated) : .dateTime.hour().minute()))")
                .tileStyle(.detail, color: old ? Palette.amber : nil)
        }
    }
}

/// Steps (small): the export's count against the goal, as a ring.
struct StepsView: View {
    @Environment(\.tile) private var tile
    var snapshot: HealthSnapshot
    var goal: Int
    var now: Date

    var body: some View {
        let steps = snapshot.steps ?? 0
        VStack(alignment: .leading, spacing: 4 * tile.scale) {
            Text("Steps").tileStyle(.label, color: Palette.good)
            ZStack {
                RingGauge(rings: [.init(fraction: min(steps / Double(max(goal, 1)), 1), color: Palette.good)], lineWidth: 8)
                VStack(spacing: 0) {
                    Text(snapshot.steps.map { Int($0).formatted() } ?? "–").tileStyle(.title).monospacedDigit()
                    Text("of \(goal.formatted())").tileStyle(.detail)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HealthAsOf(snapshot: snapshot, now: now)
        }
    }
}

/// Sleep. Small: last night. Medium adds seven nights as bars against eight hours.
struct SleepView: View {
    @Environment(\.tile) private var tile
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        let nights = Array(snapshot.sleep.suffix(7))
        HStack(alignment: .bottom, spacing: 14 * tile.scale) {
            SlotStack(label: String(localized: "Sleep"), badge: nil, badgeColor: nil) {
                HeroText(value: nights.last.map { Self.hours($0.value) } ?? "–", unit: nil, color: Palette.note)
            } bottom: {
                VStack(alignment: .leading, spacing: 1) {
                    Text("last night").tileStyle(.detail)
                    HealthAsOf(snapshot: snapshot, now: now)
                }
            }
            if !tile.isCompact {
                HStack(alignment: .bottom, spacing: 5 * tile.scale) {
                    ForEach(nights, id: \.day) { night in
                        GeometryReader { geo in
                            VStack {
                                Spacer(minLength: 0)
                                Capsule().fill(Palette.note.opacity(night.value >= 7 ? 1 : 0.5))
                                    .frame(height: max(4, geo.size.height * min(night.value / 8, 1)))
                            }
                        }
                    }
                }
            }
        }
    }

    static func hours(_ value: Double) -> String {
        let minutes = Int((value * 60).rounded())
        return "\(minutes / 60)h \(minutes % 60)m"
    }
}

/// Heart Rate (small): the latest resting rate and its 7-day trend.
struct HeartRateView: View {
    @Environment(\.tile) private var tile
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 3 * tile.scale) {
            Text("Heart rate").tileStyle(.label, color: Palette.hot)
            HeroText(value: snapshot.restingHeartRate.last.map { "\(Int($0))" } ?? "–", unit: String(localized: "bpm resting"))
            if snapshot.restingHeartRate.count > 1 {
                AreaChart(series: [.init(values: zoomed(snapshot.restingHeartRate), color: Palette.hot)])
            } else {
                Spacer(minLength: 0)
            }
            HealthAsOf(snapshot: snapshot, now: now)
        }
    }
}

/// Activity. Small: move, exercise and stand rings. Medium adds the numbers. The goals are fixed: the export has none.
struct ActivityView: View {
    @Environment(\.tile) private var tile
    static let goals = (move: 500.0, exercise: 30.0, stand: 12.0)
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        let move = snapshot.activeEnergy ?? 0
        let exercise = snapshot.exerciseMinutes ?? 0
        let stand = snapshot.standHours ?? 0
        HStack(spacing: 14 * tile.scale) {
            RingGauge(rings: [.init(fraction: min(move / Self.goals.move, 1), color: Palette.hot),
                              .init(fraction: min(exercise / Self.goals.exercise, 1), color: Palette.good),
                              .init(fraction: min(stand / Self.goals.stand, 1), color: Palette.water)], lineWidth: 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !tile.isCompact {
                VStack(alignment: .leading, spacing: 4 * tile.scale) {
                    Text("Move \(Int(move))/\(Int(Self.goals.move)) kcal").tileStyle(.body, color: Palette.hot)
                    Text("Exercise \(Int(exercise))/\(Int(Self.goals.exercise)) min").tileStyle(.body, color: Palette.good)
                    Text("Stand \(Int(stand))/\(Int(Self.goals.stand)) h").tileStyle(.body, color: Palette.water)
                    HealthAsOf(snapshot: snapshot, now: now)
                }
            }
        }
    }
}

/// Weight. Small: the latest reading and the change over the 30 days. Medium adds the trend line.
struct WeightView: View {
    @Environment(\.tile) private var tile
    var snapshot: HealthSnapshot
    var now: Date

    var body: some View {
        let readings = snapshot.weightKg
        let change = (readings.last ?? 0) - (readings.first ?? 0)
        HStack(spacing: 14 * tile.scale) {
            SlotStack(label: String(localized: "Weight"), badge: nil, badgeColor: nil) {
                HeroText(value: readings.last.map(Self.format) ?? "–", unit: nil)
            } bottom: {
                VStack(alignment: .leading, spacing: 1) {
                    if readings.count > 1 {
                        Text((change >= 0 ? "+" : "−") + Self.format(abs(change))).tileStyle(.detail)
                    }
                    HealthAsOf(snapshot: snapshot, now: now)
                }
            }
            if !tile.isCompact, readings.count > 1 {
                AreaChart(series: [.init(values: zoomed(readings), color: Palette.progress)])
            }
        }
    }

    /// In kg or lb by region. `.asProvided`, because `.personWeight` shows a small change as "700 g".
    static func format(_ kilograms: Double) -> String {
        let unit: UnitMass = Locale.current.measurementSystem == .us ? .pounds : .kilograms
        return Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unit)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                    numberFormatStyle: .number.precision(.fractionLength(1))))
    }
}
