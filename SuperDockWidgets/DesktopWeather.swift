import AppIntents
import SwiftUI
import WidgetKit
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-weather")

// Weather widgets fetch Open-Meteo themselves (spec §3.2) for the city picked in Edit Widget, or else the one in SuperDock
// Settings, at most every half hour: widgets showing the same city share one cached report.
// A failed fetch shows the last good report with its time (spec §7).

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

struct WeatherDetailWidgetIntent: WeatherIntent {
    static let title: LocalizedStringResource = "Weather Detail"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Show", default: .feelsLike) var metric: WeatherDetailWidget.Metric
    @Parameter(title: "City") var city: CityEntity?
    @Parameter(title: "Units") var units: WeatherUnitChoice?
}

struct WeatherDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.current"), intent: WeatherWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample) { await WeatherReads.timeline($0, now: $1) }
                              ) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("weather.current")) { value, date in
                WeatherStateView(load: value.load, noCityDetail: WeatherReads.setCityHint) { report, place in
                    CurrentWeatherView(report: report, city: place.city, now: date)
                }
            }
        }
        .configurationDisplayName("Weather")
        .description("The weather for any city. Pick it in Edit Widget.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct SevenDayDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.sevenDay"), intent: WeatherWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample) { await WeatherReads.timeline($0, now: $1) }
                              ) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("weather.sevenDay"), mediumSize: .wide) { value, _ in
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
        AppIntentConfiguration(kind: DesktopWidgetKind.bar("weather.sun"), intent: WeatherWidgetIntent.self,
                               provider: ThemedProvider(sample: WeatherValue.sample) { await WeatherReads.timeline($0, now: $1) }
                              ) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("weather.sun")) { value, date in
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
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.bar("weather.detail")) { value, _ in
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
    static let setCityHint = String(localized: "Pick one in Edit Widget")

    /// An entry a minute for half an hour (day and night, the sun's arc move with the clock), then a fresh read.
    static func timeline(_ intent: some WeatherIntent, now: Date) async -> [(date: Date, value: WeatherValue)] {
        let value = await load(intent.resolved(), now: now)
        return EntryDates.minutes(from: now, count: 30).map { ($0, value) }
    }

    static func detail(_ intent: WeatherDetailWidgetIntent, now: Date) async -> [(date: Date, value: WeatherValue)] {
        let metric = intent.metric
        return await timeline(intent, now: now).map { entry in
            var value = entry.value
            value.metric = metric
            return (entry.date, value)
        }
    }

    private static func load(_ choice: (place: WeatherService.Place?, unit: WeatherService.Unit), now: Date) async -> WeatherValue {
        let unit = choice.unit
        guard let place = choice.place else { return WeatherValue(load: .noCity, unit: unit) }
        let key = WeatherService.key(place, unit)
        let url = SharedFiles.url(.weather)
        let cached = JSONFile.load([String: WeatherService.Report].self, from: url)?[key]
        // Widgets showing the same city reload together; the first fetch serves the rest.
        if let cached, now.timeIntervalSince(cached.fetchedAt) < 25 * 60 {
            return WeatherValue(load: .ready(cached, place, staleSince: nil), unit: unit)
        }
        do {
            let report = try await WeatherService.fetchReport(place, unit: unit)
            // One report per city and unit, so widgets showing different cities don't evict each other. Reports
            // older than a day go, which keeps the file small after a city is changed.
            var all = (JSONFile.load([String: WeatherService.Report].self, from: url) ?? [:])
                .filter { now.timeIntervalSince($0.value.fetchedAt) < 86_400 }
            all[key] = report
            JSONFile.save(all, to: url)
            return WeatherValue(load: .ready(report, place, staleSince: nil), unit: unit)
        } catch {
            log.error("Weather fetch failed: \(error)")
            guard let cached else { return WeatherValue(load: .offline, unit: unit) }
            let since = cached.fetchedAt.formatted(date: .omitted, time: .shortened)
            return WeatherValue(load: .ready(cached, place, staleSince: since), unit: unit)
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
