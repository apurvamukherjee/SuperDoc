import AppIntents
import os
import SwiftUI
import WidgetKit

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "desktop-info")

/// The last good answer per URL, shared by every fetching widget, so a widget that can't reach the network shows the
/// last one with "as of", and two widgets with the same source fetch once.
struct FetchCache: Codable {
    struct Entry: Codable {
        var data: Data
        var fetched: Date
    }

    var entries: [String: Entry] = [:]
}

enum Fetcher {
    /// The response for `url`: from the cache when younger than `maxAge`, else fetched (and cached), else the cached
    /// one however old. `asOf` is set when the answer is older than `maxAge`.
    static func data(_ url: URL, maxAge: TimeInterval, now: Date) async -> (data: Data, asOf: Date?)? {
        let key = url.absoluteString
        let cached = JSONFile.load(FetchCache.self, from: SharedFiles.url(.fetchCache))?.entries[key]
        if let cached, now.timeIntervalSince(cached.fetched) < maxAge { return (cached.data, nil) }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            SharedFiles.update(.fetchCache, empty: FetchCache()) { cache in
                cache.entries[key] = FetchCache.Entry(data: data, fetched: now)
                cache.entries = cache.entries.filter { now.timeIntervalSince($0.value.fetched) < 2 * 86_400 }
            }
            return (data, nil)
        } catch {
            log.error("Fetch failed for \(url.host() ?? "?"): \(error)")
            return cached.map { ($0.data, $0.fetched) }
        }
    }

    static func decode<Value: Decodable>(_ type: Value.Type, from url: URL?, maxAge: TimeInterval,
                                         now: Date) async -> Fetched<Value> {
        guard let url, let result = await data(url, maxAge: maxAge, now: now) else { return .offline }
        do {
            return .ready(try JSONDecoder().decode(type, from: result.data), asOf: result.asOf)
        } catch {
            log.error("Couldn't decode \(url.host() ?? "?"): \(error)")
            return .offline
        }
    }
}

struct HeadlinesWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Headlines"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Feed URL", default: "https://news.ycombinator.com/rss") var feed: String
}

struct HeadlinesDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.headlines, intent: HeadlinesWidgetIntent.self,
                               provider: ThemedProvider(sample: InfoReads.sampleFeed, read: InfoReads.headlines)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.headlines) { data, date in
                FetchedView(data: data) { feed, asOf in
                    HeadlinesView(feed: feed, asOf: asOf, now: date,
                                  open: { url in url.flatMap { SuperDockLink.open($0).url }.map(TileAction.link) ?? .run {} })
                }
            }
        }
        .configurationDisplayName("Headlines")
        .description("The latest from any RSS or Atom feed. Set the feed in Edit Widget.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct RatesWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Currency Rates"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "From", default: "USD") var base: String
    @Parameter(title: "To (comma-separated)", default: "EUR, GBP, INR, JPY") var symbols: String
}

struct RatesValue {
    var base: String
    var rates: [(code: String, value: Double)]
}

struct RatesDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.rates, intent: RatesWidgetIntent.self,
                               provider: ThemedProvider(sample: InfoReads.sampleRates, read: InfoReads.rates)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.rates) { data, _ in
                FetchedView(data: data) { value, asOf in RatesView(base: value.base, rates: value.rates, asOf: asOf) }
            }
        }
        .configurationDisplayName("Currency Rates")
        .description("Exchange rates from the European Central Bank, updated each working day.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct AirValue {
    var air: AirQualityResponse.Current
    var place: String
}

struct AirQualityDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.airQuality, intent: WeatherWidgetIntent.self,
                               provider: ThemedProvider(sample: InfoReads.sampleAir, read: InfoReads.air)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.airQuality) { data, _ in
                FetchedView(data: data) { value, asOf in AirQualityView(air: value.air, place: value.place, asOf: asOf) }
            }
        }
        .configurationDisplayName("Air Quality")
        .description("The air and pollen for any city. Pick it in Edit Widget.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

enum InfoReads {
    static var sampleMarkets: Fetched<MarketsValue> {
        .ready(MarketsValue(quotes: [MarketQuote(symbol: "BTC", price: 59_698, change: -2.6),
                                     MarketQuote(symbol: "ETH", price: 2_410.5, change: 1.2),
                                     MarketQuote(symbol: "AAPL", price: 231.4, change: 0.9)], needsKey: false), asOf: nil)
    }

    /// One CoinGecko call for every coin, one Finnhub call per stock (its free tier has no batch quote). The oldest
    /// cached answer sets "as of".
    static func markets(_ intent: MarketsWidgetIntent, now: Date) async -> [(date: Date, value: Fetched<MarketsValue>)] {
        let split = MarketSymbols.split(intent.symbols)
        let key = JSONFile.load(KeysFile.self, from: SharedFiles.url(.keys))?.finnhub
            .trimmingCharacters(in: .whitespaces) ?? ""
        var quotes: [MarketQuote] = []
        var asOf: Date?
        var reached = false
        if let url = MarketSymbols.coinGeckoURL(split.crypto), let result = await Fetcher.data(url, maxAge: 10 * 60, now: now) {
            reached = true
            asOf = result.asOf
            do {
                quotes += try MarketQuote.fromCoinGecko(result.data, symbols: split.crypto)
            } catch {
                log.error("Couldn't decode CoinGecko: \(error)")
            }
        }
        if !key.isEmpty {
            for symbol in split.stocks.prefix(4) {
                guard let url = MarketSymbols.finnhubURL(symbol, key: key),
                      let result = await Fetcher.data(url, maxAge: 10 * 60, now: now) else { continue }
                reached = true
                asOf = [asOf, result.asOf].compactMap(\.self).min()
                do {
                    if let quote = try MarketQuote.fromFinnhub(result.data, symbol: symbol) { quotes.append(quote) }
                } catch {
                    log.error("Couldn't decode Finnhub for \(symbol): \(error)")
                }
            }
        }
        let needsKey = key.isEmpty && !split.stocks.isEmpty
        let value: Fetched<MarketsValue> = reached || needsKey
            ? .ready(MarketsValue(quotes: quotes, needsKey: needsKey), asOf: asOf) : .offline
        return EntryDates.refresh(from: now, after: 15).map { ($0, value) }
    }

    static var sampleFeed: Fetched<FeedFile> {
        .ready(FeedFile(title: "Hacker News", items: [
            FeedItem(title: "Show HN: A tiny desktop widget kit", date: .now - 1200),
            FeedItem(title: "The quiet return of RSS", date: .now - 3 * 3600),
            FeedItem(title: "How compilers inline", date: .now - 5 * 3600)
        ]), asOf: nil)
    }

    static var sampleRates: Fetched<RatesValue> {
        .ready(RatesValue(base: "USD", rates: [("EUR", 0.917), ("GBP", 0.79), ("INR", 92.5), ("JPY", 151.2)]), asOf: nil)
    }

    static var sampleAir: Fetched<AirValue> {
        .ready(AirValue(air: AirQualityResponse.Current(usAQI: 42, pm25: 9.8, grassPollen: 3), place: "Lisbon, Portugal"), asOf: nil)
    }

    static func headlines(_ intent: HeadlinesWidgetIntent, now: Date) async -> [(date: Date, value: Fetched<FeedFile>)] {
        let value: Fetched<FeedFile>
        if let url = URL(string: intent.feed.trimmingCharacters(in: .whitespaces)),
           let result = await Fetcher.data(url, maxAge: 30 * 60, now: now) {
            value = FeedReader.parse(result.data).map { .ready($0, asOf: result.asOf) } ?? .offline
        } else {
            value = .offline
        }
        return EntryDates.refresh(from: now, after: 30).map { ($0, value) }
    }

    static func rates(_ intent: RatesWidgetIntent, now: Date) async -> [(date: Date, value: Fetched<RatesValue>)] {
        let base = intent.base.trimmingCharacters(in: .whitespaces).uppercased()
        let symbols = RatesResponse.symbols(from: intent.symbols, base: base)
        let fetched = await Fetcher.decode(RatesResponse.self, from: RatesResponse.url(base: base, symbols: symbols),
                                           maxAge: 6 * 3600, now: now)
        let value: Fetched<RatesValue> = switch fetched {
        case let .ready(response, asOf):
            .ready(RatesValue(base: base, rates: symbols.compactMap { code in response.rates[code].map { (code, $0) } }), asOf: asOf)
        case .offline: .offline
        case .needsSetup: .needsSetup
        }
        return EntryDates.refresh(from: now, after: 60).map { ($0, value) }
    }

    static func air(_ intent: WeatherWidgetIntent, now: Date) async -> [(date: Date, value: Fetched<AirValue>)] {
        let value: Fetched<AirValue>
        if let place = intent.resolved().place {
            let url = AirQualityResponse.url(latitude: place.latitude, longitude: place.longitude)
            value = switch await Fetcher.decode(AirQualityResponse.self, from: url, maxAge: 3600, now: now) {
            case let .ready(response, asOf): .ready(AirValue(air: response.current, place: place.name), asOf: asOf)
            case .offline: .offline
            case .needsSetup: .needsSetup
            }
        } else {
            value = .needsSetup
        }
        return EntryDates.refresh(from: now, after: 60).map { ($0, value) }
    }
}

struct QuoteDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.quote, intent: ThemedWidgetIntent.self,
                               provider: ThemedProvider(sample: Quotes.all[0]) { now in
                                   EntryDates.days(from: now, count: 7).map { ($0, Quotes.pick(for: $0)) }
                               }) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.quote) { quote, _ in QuoteView(quote: quote) }
        }
        .configurationDisplayName("Quote of the Day")
        .description("A new quote each morning.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

struct MarketsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Stocks & Crypto"
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Symbols (comma-separated)", default: "BTC, ETH, AAPL, MSFT") var symbols: String
}

struct MarketsValue {
    var quotes: [MarketQuote]
    var needsKey: Bool
}

struct MarketsDesktopWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: DesktopWidgetKind.markets, intent: MarketsWidgetIntent.self,
                               provider: ThemedProvider(sample: InfoReads.sampleMarkets, read: InfoReads.markets)) { entry in
            ThemedWidgetView(entry: entry, kind: DesktopWidgetKind.markets) { data, _ in
                FetchedView(data: data) { value, asOf in MarketsView(quotes: value.quotes, needsKey: value.needsKey, asOf: asOf) }
            }
        }
        .configurationDisplayName("Stocks & Crypto")
        .description("Prices for the symbols you pick. Crypto works as is; stocks need a free Finnhub key in Settings.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
