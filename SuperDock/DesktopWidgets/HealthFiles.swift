import Foundation

enum HealthImportError: Error, Equatable {
    case unsupportedVersion(Int)
    case unreadable(String)
}

/// What the iPhone Shortcut saves (spec §6.2). Flat, because Shortcuts handles nested data badly. Every metric is
/// optional: a missing key hides that metric, and unknown keys are ignored.
struct HealthExport: Codable, Equatable, Sendable {
    var version: Int
    var exportedAt: Date
    var stepsToday: Double?
    var activeEnergyKcalToday: Double?
    var exerciseMinutesToday: Double?
    var standHoursToday: Double?
    /// Oldest first; the last is last night.
    var sleepHoursLast7: [Double]?
    var restingHeartRateLast7: [Double]?
    /// Readings over the last 30 days, oldest first. Not one per day: people weigh themselves when they like.
    var weightKgLast30: [Double]?

    static func parse(_ data: Data) throws(HealthImportError) -> HealthExport {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let export: HealthExport
        do {
            export = try decoder.decode(HealthExport.self, from: data)
        } catch {
            throw .unreadable(String(describing: error))
        }
        guard export.version == 1 else { throw .unsupportedVersion(export.version) }
        return export
    }
}

struct DayValue: Codable, Equatable, Sendable {
    /// `TrackerState.dayKey`, e.g. "2026-12-02".
    var day: String
    var value: Double
}

/// Sleep and weight typed in Settings, by day.
struct HealthManual: Codable, Equatable, Sendable {
    var sleepHours: [String: Double] = [:]
    var weightKg: [String: Double] = [:]

    mutating func set(_ value: Double, on day: String, in series: WritableKeyPath<Self, [String: Double]>) {
        self[keyPath: series][day] = value
        self[keyPath: series] = self[keyPath: series].keepingNewest(60)
    }
}

/// What the health widgets draw: the export, with manual entries merged in.
struct HealthSnapshot: Equatable, Sendable {
    /// nil with manual entries only.
    var exportedAt: Date?
    var steps: Double?
    var activeEnergy: Double?
    var exerciseMinutes: Double?
    var standHours: Double?
    /// By night, oldest first.
    var sleep: [DayValue] = []
    var restingHeartRate: [Double] = []
    var weightKg: [Double] = []

    var isEmpty: Bool { exportedAt == nil && sleep.isEmpty && weightKg.isEmpty }

    /// Sleep nights are dated back from the export's day, so a manual entry replaces its night. Weight readings have
    /// no dates: a manual entry on the export's day replaces the export's latest reading, and later ones follow it.
    static func make(export: HealthExport?, manual: HealthManual, calendar: Calendar = .current) -> HealthSnapshot {
        var snapshot = HealthSnapshot(exportedAt: export?.exportedAt, steps: export?.stepsToday,
                                      activeEnergy: export?.activeEnergyKcalToday, exerciseMinutes: export?.exerciseMinutesToday,
                                      standHours: export?.standHoursToday, restingHeartRate: export?.restingHeartRateLast7 ?? [])
        var nights: [String: Double] = [:]
        var exportDay = ""
        if let export {
            exportDay = TrackerState.dayKey(for: export.exportedAt, timeZone: calendar.timeZone)
            let hours = export.sleepHoursLast7 ?? []
            let keys = WeekDays.keys(endingOn: export.exportedAt, count: hours.count, calendar: calendar)
            nights = Dictionary(zip(keys, hours), uniquingKeysWith: { _, last in last })
        }
        nights.merge(manual.sleepHours) { _, typed in typed }
        snapshot.sleep = nights.map { DayValue(day: $0.key, value: $0.value) }.sorted { $0.day < $1.day }

        var weights = export?.weightKgLast30 ?? []
        if let sameDay = manual.weightKg[exportDay], !weights.isEmpty { weights[weights.count - 1] = sameDay }
        weights += manual.weightKg.filter { $0.key > exportDay }.sorted { $0.key < $1.key }.map(\.value)
        snapshot.weightKg = Array(weights.suffix(30))
        return snapshot
    }
}
