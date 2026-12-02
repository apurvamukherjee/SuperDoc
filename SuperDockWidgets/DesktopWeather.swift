import AppIntents
import SwiftUI
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-weather")

// Weather widgets fetch Open-Meteo themselves (spec §3.2) for the city set in SuperDock Settings, at most every half hour:
// the four widgets share one cached report. A failed fetch shows the last good report with its time (spec §7).

struct WeatherValue {
    var load: WeatherLoad
    var unit: WeatherService.Unit
    var metric = WeatherDetailWidget.Metric.feelsLike
}

extension WeatherDetailWidget.Metric: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Show"
    static let caseDisplayRepresentations: [WeatherDetailWidget.Metric: DisplayRepresentation] = [
        .feelsLike: "Feels Like", .wind: "Wind", .uv: "UV", .rain: "Rain Soon"
    ]
}

struct WeatherDetailWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Weather Detail"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Show", default: .feelsLike) var metric: WeatherDetailWidget.Metric
}

struct WeatherDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.current"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample, read: WeatherReads.timeline)) { entry in
            ThemedWidgetView(entry: entry) { value, date in
                WeatherStateView(load: value.load, noCityDetail: WeatherReads.setCityHint) { report, place in
                    CurrentWeatherView(report: report, city: place.city, now: date)
                }
            }
        }
        .configurationDisplayName("Weather")
        .description("The weather for the city set in SuperDock Settings → Appearance.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct SevenDayDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.sevenDay"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample, read: WeatherReads.timeline)) { entry in
            ThemedWidgetView(entry: entry, mediumSize: .wide) { value, _ in
                WeatherStateView(load: value.load, noCityDetail: WeatherReads.setCityHint) { report, _ in
                    ForecastView(report: report, unit: value.unit)
                }
            }
        }
        .configurationDisplayName("7-Day Forecast")
        .description("The week ahead, high and low.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct SunDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.sun"), intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample, read: WeatherReads.timeline)) { entry in
            ThemedWidgetView(entry: entry) { value, date in
                WeatherStateView(load: value.load, noCityDetail: WeatherReads.setCityHint) { report, _ in
                    SunView(report: report, now: date)
                }
            }
        }
        .configurationDisplayName("Sunrise & Sunset")
        .description("Where the sun is in today's arc.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct WeatherDetailDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.detail"), intent: WeatherDetailWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample, read: WeatherReads.detail)) { entry in
            ThemedWidgetView(entry: entry) { value, _ in
                WeatherStateView(load: value.load, noCityDetail: WeatherReads.setCityHint) { report, _ in
                    WeatherDetailView(metric: value.metric, report: report, unit: value.unit)
                }
            }
        }
        .configurationDisplayName("Feels Like / Wind / UV / Rain")
        .description("One weather detail. Pick which in Edit Widget.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

enum WeatherReads {
    static let setCityHint = String(localized: "In SuperDock Settings → Appearance")

    /// An entry a minute for half an hour (day and night, the sun's arc move with the clock), then a fresh read.
    static func timeline(now: Date) async -> [(date: Date, value: WeatherValue)] {
        let value = await load(now: now)
        return EntryDates.minutes(from: now, count: 30).map { ($0, value) }
    }

    static func detail(_ intent: WeatherDetailWidgetIntent, now: Date) async -> [(date: Date, value: WeatherValue)] {
        let metric = intent.metric
        return await timeline(now: now).map { entry in
            var value = entry.value
            value.metric = metric
            return (entry.date, value)
        }
    }

    private static func load(now: Date) async -> WeatherValue {
        let prefs = JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()
        guard let place = prefs.place else { return WeatherValue(load: .noCity, unit: prefs.unit) }
        let key = WeatherService.key(place, prefs.unit)
        let cached = JSONFile.load([String: WeatherService.Report].self, from: SharedFiles.url(.weather))?[key]
        // The four weather widgets reload together; the first fetch serves the rest.
        if let cached, now.timeIntervalSince(cached.fetchedAt) < 25 * 60 {
            return WeatherValue(load: .ready(cached, place, staleSince: nil), unit: prefs.unit)
        }
        do {
            let report = try await WeatherService.fetchReport(place, unit: prefs.unit)
            JSONFile.save([key: report], to: SharedFiles.url(.weather))
            return WeatherValue(load: .ready(report, place, staleSince: nil), unit: prefs.unit)
        } catch {
            log.error("Weather fetch failed: \(error)")
            guard let cached else { return WeatherValue(load: .offline, unit: prefs.unit) }
            let since = cached.fetchedAt.formatted(date: .omitted, time: .shortened)
            return WeatherValue(load: .ready(cached, place, staleSince: since), unit: prefs.unit)
        }
    }
}

extension WeatherValue {
    /// The widget gallery's preview: a clear afternoon in Lisbon.
    static var sample: WeatherValue {
        let now = Date.now
        let days = (0..<7).map { offset in
            WeatherService.Report.Day(date: now.addingTimeInterval(Double(offset) * 86_400), weatherCode: offset == 2 ? 61 : 0,
                                      high: 22, low: 15, sunrise: now.addingTimeInterval(-6 * 3600),
                                      sunset: now.addingTimeInterval(4 * 3600))
        }
        let report = WeatherService.Report(temperature: 19, feelsLike: 18, windSpeed: 12, uvIndex: 5, rainChance: 10,
                                           weatherCode: 0, days: days, sunrise: days[0].sunrise, sunset: days[0].sunset,
                                           fetchedAt: now)
        let place = WeatherService.Place(name: "Lisbon, Portugal", latitude: 38.72, longitude: -9.14)
        return WeatherValue(load: .ready(report, place, staleSince: nil), unit: .celsius)
    }
}
