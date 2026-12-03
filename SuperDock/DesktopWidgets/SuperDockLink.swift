import Foundation

/// Links desktop widgets use to reach the app: a widget can open only its own app, so a "Join" button links to
/// `superdock://open?url=…` and SuperDock opens the meeting. Any web page can fire these links too, so only an
/// allowlist of schemes is ever opened.
enum SuperDockLink: Equatable {
    /// Just launches SuperDock (the "Open SuperDock" state of an app-fed widget).
    case app
    case open(URL)
    /// Quick Note and To-Do: a widget can't take typing, so a click opens the bar's tile in an editor window.
    case note
    case todo
    /// Top 3 Today: typed in the app, like Quick Note.
    case top3
    /// A file or app the Stack or App Launcher widget shows; the app opens it only if a widget showed it.
    case openPath(String)
    /// A widget's "Grant access": asks for the permission, or opens System Settings once it was denied.
    case grant(WidgetPermission)
    /// A click on a widget outside its buttons: SuperDock opens what the widget is about (`WidgetTaps`). `path` is the
    /// folder a Git Status or Photo Frame widget shows, opened only if it's one of SuperDock's own.
    case tap(kind: String, path: String?)

    static let scheme = "superdock"
    static let openableSchemes: Set<String> = ["https", "http", "mailto", "tel", "sms", "facetime", "facetime-audio",
                                               "zoommtg", "msteams"]
    /// Links with no arguments.
    private static let plainHosts: [String: Self] = ["": .app, "note": .note, "todo": .todo, "top3": .top3]

    init?(_ url: URL) {
        guard url.scheme == Self.scheme else { return nil }
        let host = url.host() ?? ""
        if let plain = Self.plainHosts[host] {
            self = plain
            return
        }
        switch host {
        case "open":
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if let path = items.first(where: { $0.name == "path" })?.value, path.hasPrefix("/") {
                self = .openPath(path)
            } else if let target = items.first(where: { $0.name == "url" })?.value.flatMap(URL.init(string:)),
                      let scheme = target.scheme?.lowercased(), Self.openableSchemes.contains(scheme) {
                self = .open(target)
            } else {
                return nil
            }
        case "tap":
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            guard let kind = items.first(where: { $0.name == "kind" })?.value, kind.hasPrefix("dev.superdock.") else { return nil }
            self = .tap(kind: kind, path: items.first { $0.name == "path" }?.value.flatMap { $0.hasPrefix("/") ? $0 : nil })
        case "grant":
            let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "permission" }?.value
            guard let permission = value.flatMap(WidgetPermission.init(rawValue:)) else { return nil }
            self = .grant(permission)
        default:
            return nil
        }
    }

    var url: URL? {
        var components = URLComponents()
        components.scheme = Self.scheme
        switch self {
        case .app:
            components.host = ""
        case .note: components.host = "note"
        case .todo: components.host = "todo"
        case .top3: components.host = "top3"
        case let .open(target):
            components.host = "open"
            components.queryItems = [URLQueryItem(name: "url", value: target.absoluteString)]
        case let .openPath(path):
            components.host = "open"
            components.queryItems = [URLQueryItem(name: "path", value: path)]
        case let .tap(kind, path):
            components.host = "tap"
            components.queryItems = [URLQueryItem(name: "kind", value: kind)] + (path.map { [URLQueryItem(name: "path", value: $0)] } ?? [])
        case let .grant(permission):
            components.host = "grant"
            components.queryItems = [URLQueryItem(name: "permission", value: permission.rawValue)]
        }
        return components.url
    }
}
