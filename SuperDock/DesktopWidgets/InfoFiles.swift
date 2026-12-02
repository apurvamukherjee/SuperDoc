import Foundation

/// A fetching widget's data: fresh, from the cache (`asOf` set once it's older than the widget's refresh), or nothing.
enum Fetched<Value> {
    case ready(Value, asOf: Date?)
    case offline
    /// The widget needs something set first (a city in Settings).
    case needsSetup
}

struct FeedItem: Codable, Equatable, Sendable {
    var title: String
    var link: URL?
    var date: Date?
}

struct FeedFile: Codable, Equatable, Sendable {
    var title: String
    var items: [FeedItem]
}

/// RSS 2.0 (`item`, `pubDate`) and Atom (`entry`, `link href`, `updated`/`published`).
enum FeedReader {
    static func parse(_ data: Data) -> FeedFile? {
        let delegate = FeedParserDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse(), delegate.sawFeed else { return nil }
        return FeedFile(title: delegate.feedTitle, items: delegate.items)
    }

    static func date(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let date = try? Date(trimmed, strategy: .iso8601) { return date }
        return rfc822.date(from: trimmed)
    }

    private static let rfc822: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        return formatter
    }()
}

private final class FeedParserDelegate: NSObject, XMLParserDelegate {
    var feedTitle = ""
    var items: [FeedItem] = []
    var sawFeed = false
    private var current: FeedItem?
    private var text = ""

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String] = [:]) {
        text = ""
        switch element {
        case "rss", "feed": sawFeed = true
        case "item", "entry": current = FeedItem(title: "")
        case "link" where current != nil:
            // Atom: the link is an attribute; take the page, not "self" or "enclosure".
            if let href = attributes["href"], (attributes["rel"] ?? "alternate") == "alternate" { current?.link = URL(string: href) }
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, foundCDATA data: Data) { text += String(bytes: data, encoding: .utf8) ?? "" }

    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch element {
        case "title":
            if current != nil { current?.title = value } else if feedTitle.isEmpty { feedTitle = value }
        case "link" where current != nil && !value.isEmpty:
            current?.link = URL(string: value)
        case "pubDate", "updated", "published":
            if current?.date == nil { current?.date = FeedReader.date(value) }
        case "item", "entry":
            if let item = current { items.append(item) }
            current = nil
        default: break
        }
        text = ""
    }
}

/// Frankfurter (ECB reference rates, updated once a working day). No key.
struct RatesResponse: Codable, Equatable, Sendable {
    var base: String
    var date: String
    var rates: [String: Double]

    static func url(base: String, symbols: [String]) -> URL? {
        URL(string: "https://api.frankfurter.dev/v1/latest?base=\(base)&symbols=\(symbols.joined(separator: ","))")
    }

    /// "eur, inr" → ["EUR", "INR"], without the base itself.
    static func symbols(from text: String, base: String) -> [String] {
        text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).uppercased() }
            .filter { $0.count == 3 && $0 != base.uppercased() }
    }
}

/// Open-Meteo's air-quality API. No key.
struct AirQualityResponse: Codable, Equatable, Sendable {
    struct Current: Codable, Equatable, Sendable {
        var usAQI: Int?
        var pm25: Double?
        var grassPollen: Double?
        var birchPollen: Double?

        enum CodingKeys: String, CodingKey {
            case usAQI = "us_aqi"
            case pm25 = "pm2_5"
            case grassPollen = "grass_pollen"
            case birchPollen = "birch_pollen"
        }
    }

    var current: Current

    static func url(latitude: Double, longitude: Double) -> URL? {
        URL(string: "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=\(latitude)&longitude=\(longitude)"
            + "&current=us_aqi,pm2_5,grass_pollen,birch_pollen")
    }
}

/// The US AQI's six bands.
enum AirBand: Equatable {
    case good, moderate, sensitive, unhealthy, veryUnhealthy, hazardous

    init(usAQI: Int) {
        self = switch usAQI {
        case ..<51: .good
        case ..<101: .moderate
        case ..<151: .sensitive
        case ..<201: .unhealthy
        case ..<301: .veryUnhealthy
        default: .hazardous
        }
    }

    var title: String {
        switch self {
        case .good: String(localized: "Good")
        case .moderate: String(localized: "Moderate")
        case .sensitive: String(localized: "Unhealthy for some")
        case .unhealthy: String(localized: "Unhealthy")
        case .veryUnhealthy: String(localized: "Very unhealthy")
        case .hazardous: String(localized: "Hazardous")
        }
    }
}

struct Quote: Equatable, Sendable {
    var text: String
    var author: String
}

enum Quotes {
    /// The same quote all day, a new one at midnight; the list comes round again every 60 days.
    static func pick(for date: Date, calendar: Calendar = .current) -> Quote {
        let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        return all[(day - 1) % all.count]
    }

    static let all: [Quote] = [
        Quote(text: "Well done is better than well said.", author: "Benjamin Franklin"), // Poor Richard, 1737
        Quote(text: "Lost time is never found again.", author: "Benjamin Franklin"), // Poor Richard, 1748
        Quote(text: "Little strokes fell great oaks.", author: "Benjamin Franklin"), // Poor Richard, 1750
        Quote(text: "Time is money.", author: "Benjamin Franklin"), // Advice to a Young Tradesman, 1748
        Quote(text: "Diligence is the mother of good luck.", author: "Benjamin Franklin"), // Poor Richard, 1736
        Quote(text: "One to-day is worth two to-morrows.", author: "Benjamin Franklin"), // The Way to Wealth, 1758
        Quote(text: "Brevity is the soul of wit.", author: "William Shakespeare"), // Hamlet II.2
        Quote(text: "The better part of valour is discretion.", author: "William Shakespeare"), // Henry IV Part 1, V.4
        Quote(text: "We know what we are, but know not what we may be.", author: "William Shakespeare"), // Hamlet IV.5
        Quote(text: "Our doubts are traitors, and make us lose the good we oft might win, by fearing to attempt.",
              author: "William Shakespeare"), // Measure for Measure I.4
        Quote(text: "The fault, dear Brutus, is not in our stars, but in ourselves.", author: "William Shakespeare"), // Julius Caesar I.2
        Quote(text: "There is nothing either good or bad, but thinking makes it so.", author: "William Shakespeare"), // Hamlet II.2
        // De Brevitate Vitae 1
        Quote(text: "It is not that we have a short space of time, but that we waste much of it.", author: "Seneca"),
        Quote(text: "While we are postponing, life speeds by.", author: "Seneca"), // Letters 1
        Quote(text: "If one advances confidently in the direction of his dreams, he will meet with a success unexpected in common hours.",
              author: "Henry David Thoreau"), // Walden, Conclusion
        Quote(text: "Our life is frittered away by detail. Simplify, simplify.", author: "Henry David Thoreau"), // Walden, ch. 2
        Quote(text: "Rather than love, than money, than fame, give me truth.", author: "Henry David Thoreau"), // Walden, Conclusion
        Quote(text: "It is not enough to be busy; so are the ants. The question is: What are we busy about?",
              author: "Henry David Thoreau"), // Letter to H. G. O. Blake, 1857
        Quote(text: "Things do not change; we change.", author: "Henry David Thoreau"), // Walden, Conclusion
        Quote(text: "Heaven is under our feet as well as over our heads.", author: "Henry David Thoreau"), // Walden, ch. 16
        Quote(text: "Nothing great was ever achieved without enthusiasm.", author: "Ralph Waldo Emerson"), // Circles, 1841
        Quote(text: "To be great is to be misunderstood.", author: "Ralph Waldo Emerson"), // Self-Reliance, 1841
        Quote(text: "Trust thyself: every heart vibrates to that iron string.", author: "Ralph Waldo Emerson"), // Self-Reliance, 1841
        Quote(text: "The only way to have a friend is to be one.", author: "Ralph Waldo Emerson"), // Friendship, 1841
        Quote(text: "Hitch your wagon to a star.", author: "Ralph Waldo Emerson"), // Civilization, 1870
        Quote(text: "The journey of a thousand miles begins with a single step.", author: "Lao Tzu"), // Tao Te Ching 64
        Quote(text: "Knowledge is power.", author: "Francis Bacon"), // Meditationes Sacrae, 1597
        Quote(text: "Reading maketh a full man; conference a ready man; and writing an exact man.", author: "Francis Bacon"), // Of Studies
        Quote(text: "I have made this longer than usual because I have not had time to make it shorter.",
              author: "Blaise Pascal"), // Provincial Letters 16
        Quote(text: "The heart has its reasons which reason knows nothing of.", author: "Blaise Pascal"), // Pensées 277
        Quote(text: "The best is the enemy of the good.", author: "Voltaire"), // La Bégueule, 1772
        Quote(text: "We must cultivate our garden.", author: "Voltaire"), // Candide, ch. 30
        Quote(text: "He who has a why to live can bear almost any how.", author: "Friedrich Nietzsche"), // Twilight of the Idols, 1889
        Quote(text: "Hope is the thing with feathers that perches in the soul.", author: "Emily Dickinson"), // Poem 254
        Quote(text: "Two roads diverged in a wood, and I— I took the one less traveled by, and that has made all the difference.",
              author: "Robert Frost"), // The Road Not Taken, 1916
        Quote(text: "The woods are lovely, dark and deep, but I have promises to keep.", author: "Robert Frost"), // Stopping by Woods, 1923
        Quote(text: "Hope springs eternal in the human breast.", author: "Alexander Pope"), // An Essay on Man, 1734
        Quote(text: "To err is human, to forgive divine.", author: "Alexander Pope"), // An Essay on Criticism, 1711
        Quote(text: "A little learning is a dangerous thing.", author: "Alexander Pope"), // An Essay on Criticism, 1711
        Quote(text: "A thing of beauty is a joy for ever.", author: "John Keats"), // Endymion, 1818
        Quote(text: "The pen is mightier than the sword.", author: "Edward Bulwer-Lytton"), // Richelieu, 1839
        Quote(text: "Whatever is worth doing at all is worth doing well.", author: "Lord Chesterfield"), // Letters to his Son, 1746
        Quote(text: "Procrastination is the thief of time.", author: "Edward Young"), // Night-Thoughts, 1742
        Quote(text: "First say to yourself what you would be; and then do what you have to do.", author: "Epictetus"), // Discourses III.23
        Quote(text: "No man is free who is not master of himself.", author: "Epictetus"), // Fragments
        Quote(text: "Men are disturbed not by things, but by the views which they take of them.", author: "Epictetus"), // Enchiridion 5
        Quote(text: "Waste no more time arguing about what a good man should be. Be one.", author: "Marcus Aurelius"), // Meditations X.16
        Quote(text: "Very little is needed to make a happy life.", author: "Marcus Aurelius"), // Meditations VII.67
        Quote(text: "To know that we know what we know, and that we do not know what we do not know, that is true knowledge.",
              author: "Confucius"), // Analects II.17, as Thoreau gives it
        Quote(text: "The unexamined life is not worth living.", author: "Socrates"), // Plato, Apology 38a
        Quote(text: "I think, therefore I am.", author: "René Descartes"), // Discourse on the Method, 1637
        Quote(text: "Fortune favours the brave.", author: "Terence"), // Phormio, 161 BC
        Quote(text: "Make haste slowly.", author: "Augustus"), // Suetonius, Augustus 25
        Quote(text: "Know thyself.", author: "Delphic maxim"),
        Quote(text: "Nothing in excess.", author: "Delphic maxim"),
        Quote(text: "Fall seven times, stand up eight.", author: "Japanese proverb"),
        Quote(text: "Be not afraid of going slowly; be afraid only of standing still.", author: "Chinese proverb"),
        Quote(text: "Rome was not built in a day.", author: "Proverb"),
        Quote(text: "Well begun is half done.", author: "Proverb"),
        Quote(text: "Many hands make light work.", author: "Proverb")
    ]
}

struct MarketQuote: Equatable, Sendable {
    var symbol: String
    var price: Double
    /// Percent over 24 hours (crypto) or since the last close (stocks).
    var change: Double?

    /// In the order asked for; coins CoinGecko didn't return are left out.
    static func fromCoinGecko(_ data: Data, symbols: [(symbol: String, id: String)]) throws -> [MarketQuote] {
        let prices = try JSONDecoder().decode([String: [String: Double]].self, from: data)
        return symbols.compactMap { coin in
            prices[coin.id]?["usd"].map { MarketQuote(symbol: coin.symbol, price: $0, change: prices[coin.id]?["usd_24h_change"]) }
        }
    }

    static func fromFinnhub(_ data: Data, symbol: String) throws -> MarketQuote? {
        struct Response: Decodable {
            var price: Double?
            var percent: Double?

            enum CodingKeys: String, CodingKey {
                case price = "c"
                case percent = "dp"
            }
        }
        let response = try JSONDecoder().decode(Response.self, from: data)
        guard let price = response.price, price > 0 else { return nil }
        return MarketQuote(symbol: symbol, price: price, change: response.percent)
    }
}

/// Crypto goes to CoinGecko (no key); anything else is a stock, for Finnhub (needs a free key).
enum MarketSymbols {
    static let coins = ["BTC": "bitcoin", "ETH": "ethereum", "SOL": "solana", "DOGE": "dogecoin", "ADA": "cardano",
                        "XRP": "ripple", "LTC": "litecoin", "DOT": "polkadot", "AVAX": "avalanche-2", "USDT": "tether"]

    static func split(_ text: String) -> (crypto: [(symbol: String, id: String)], stocks: [String]) {
        let symbols = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).uppercased() }.filter { !$0.isEmpty }
        return (symbols.compactMap { symbol in coins[symbol].map { (symbol, $0) } }, symbols.filter { coins[$0] == nil })
    }

    static func coinGeckoURL(_ coins: [(symbol: String, id: String)]) -> URL? {
        guard !coins.isEmpty else { return nil }
        return URL(string: "https://api.coingecko.com/api/v3/simple/price?ids=\(coins.map(\.id).joined(separator: ","))"
                   + "&vs_currencies=usd&include_24hr_change=true")
    }

    static func finnhubURL(_ symbol: String, key: String) -> URL? {
        var components = URLComponents(string: "https://finnhub.io/api/v1/quote")
        components?.queryItems = [URLQueryItem(name: "symbol", value: symbol), URLQueryItem(name: "token", value: key)]
        return components?.url
    }
}

/// API keys typed in Settings. Plain text, and Settings says so (spec §3.1): the widget extension has to read it, and
/// a keychain item shared with a sandboxed extension needs an access group this unsigned build can't have.
struct KeysFile: Codable, Equatable, Sendable {
    var finnhub = ""
}
