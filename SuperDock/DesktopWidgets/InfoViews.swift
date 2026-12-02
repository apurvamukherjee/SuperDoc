import SwiftUI

/// "as of 09:41" under a fetching widget showing its cached answer.
struct AsOfText: View {
    var date: Date?

    var body: some View {
        if let date {
            Text("as of \(date.formatted(date: .omitted, time: .shortened))").tileStyle(.detail, color: Palette.amber)
        }
    }
}

/// Wraps a fetching widget's content in its offline and setup states.
struct FetchedView<Value, Content: View>: View {
    var data: Fetched<Value>
    var setup = String(localized: "Set a city in SuperDock Settings → Appearance")
    @ViewBuilder var content: (Value, Date?) -> Content

    var body: some View {
        switch data {
        case let .ready(value, asOf): content(value, asOf)
        case .offline: TileStateView(state: .offline(detail: String(localized: "Will try again soon")))
        case .needsSetup: TileStateView(state: .empty(title: String(localized: "Not set up"), detail: setup))
        }
    }
}

/// Headlines. Medium: three, large: nine. Each opens its page (through SuperDock).
struct HeadlinesView: View {
    @Environment(\.tile) private var tile
    var feed: FeedFile
    var asOf: Date?
    var now: Date
    var open: (URL?) -> TileAction = { _ in .run {} }

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * tile.scale) {
            HStack {
                Text(feed.title).tileStyle(.label, color: Palette.coral).lineLimit(1)
                Spacer(minLength: 4)
                AsOfText(date: asOf)
            }
            ForEach(Array(feed.items.prefix(tile.size == .large ? 9 : 3).enumerated()), id: \.offset) { _, item in
                TileActionButton(action: open(item.link)) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title).tileStyle(.body).lineLimit(tile.size == .large ? 2 : 1)
                        if let date = item.date {
                            Text(date, format: .relative(presentation: .named)).tileStyle(.detail)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Currency Rates. Small: two, medium: five.
struct RatesView: View {
    @Environment(\.tile) private var tile
    var base: String
    var rates: [(code: String, value: Double)]
    var asOf: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            HStack {
                Text("1 \(base)").tileStyle(.label, color: Palette.good)
                Spacer(minLength: 4)
                AsOfText(date: asOf)
            }
            Spacer(minLength: 0)
            ForEach(rates.prefix(tile.isCompact ? 2 : 5), id: \.code) { rate in
                HStack(alignment: .firstTextBaseline) {
                    Text(rate.code).tileStyle(.detail)
                    Spacer(minLength: 4)
                    Text(rate.value.formatted(.number.precision(.significantDigits(4))))
                        .tileStyle(tile.isCompact ? .title : .body).monospacedDigit()
                }
            }
        }
    }
}

/// Air Quality (small): the US AQI, its band and PM2.5; pollen when it's in season.
struct AirQualityView: View {
    @Environment(\.tile) private var tile
    var air: AirQualityResponse.Current
    var place: String
    var asOf: Date?

    var body: some View {
        let band = AirBand(usAQI: air.usAQI ?? 0)
        let color: Color = switch band {
        case .good: Palette.good
        case .moderate: Palette.amber
        case .sensitive, .unhealthy: Palette.coral
        case .veryUnhealthy, .hazardous: Palette.hot
        }
        SlotStack(label: String(localized: "Air"), badge: nil, badgeColor: nil) {
            HeroText(value: air.usAQI.map(String.init) ?? "–", unit: "AQI", color: color)
        } bottom: {
            VStack(alignment: .leading, spacing: 1) {
                Text(band.title).tileStyle(.body, color: color)
                Text(place).tileStyle(.detail).lineLimit(1)
                if let pollen = [air.grassPollen, air.birchPollen].compactMap(\.self).max(), pollen > 0 {
                    Text("Pollen \(Int(pollen)) grains/m³").tileStyle(.detail)
                }
                AsOfText(date: asOf)
            }
        }
    }
}

/// Quote of the Day. Small: the quote, shrinking to fit. Medium: room for the longer ones.
struct QuoteView: View {
    @Environment(\.tile) private var tile
    var quote: Quote

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * tile.scale) {
            Image(systemName: "quote.opening").font(.system(size: 14 * tile.scale, weight: .bold)).foregroundStyle(Palette.coral)
            Text(quote.text).font(.system(size: (tile.isCompact ? 14 : 16) * tile.scale, weight: .medium, design: .serif))
                .foregroundStyle(tile.surface.primary).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Text("— \(quote.author)").tileStyle(.detail).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Stocks & Crypto. Small: two, medium: four; price and change, green up, red down.
struct MarketsView: View {
    @Environment(\.tile) private var tile
    var quotes: [MarketQuote]
    /// Stock symbols asked for with no Finnhub key set.
    var needsKey: Bool
    var asOf: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 5 * tile.scale) {
            HStack {
                Text("Markets").tileStyle(.label, color: Palette.progress)
                Spacer(minLength: 4)
                AsOfText(date: asOf)
            }
            Spacer(minLength: 0)
            ForEach(quotes.prefix(tile.isCompact ? 2 : 4), id: \.symbol) { quote in
                HStack(alignment: .firstTextBaseline) {
                    Text(quote.symbol).tileStyle(.body)
                    Spacer(minLength: 4)
                    Text(quote.price.formatted(.currency(code: "USD").precision(.significantDigits(2...6))))
                        .tileStyle(.body).monospacedDigit()
                    if let change = quote.change, !tile.isCompact {
                        Text(change.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always())) + "%")
                            .tileStyle(.detail, color: change >= 0 ? Palette.good : Palette.hot)
                            .frame(width: 50 * tile.scale, alignment: .trailing)
                    }
                }
            }
            if needsKey {
                Text("Stocks need a Finnhub key in SuperDock Settings").tileStyle(.detail).lineLimit(2)
            }
        }
    }
}
