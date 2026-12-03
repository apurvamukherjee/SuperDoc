import AppIntents
import Foundation

// Choices in a widget's Edit Widget menu that used to be one setting for every widget in SuperDock Settings. Each
// falls back to that setting when left unset, so widgets placed before 1.3 look the same.

private func savedPrefs() -> DesktopWidgetPrefs {
    JSONFile.load(DesktopWidgetPrefs.self, from: SharedFiles.url(.prefs)) ?? DesktopWidgetPrefs()
}

// MARK: - City and units

struct CityEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "City"
    static let defaultQuery = CityQuery()

    let place: WeatherService.Place
    var id: String { place.id }
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(place.name)") }
}

/// Type a city in Edit Widget and pick from Open-Meteo's matches; the city set in Settings is offered first.
struct CityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [CityEntity] {
        identifiers.compactMap(WeatherService.Place.init(id:)).map(CityEntity.init)
    }

    func entities(matching string: String) async throws -> [CityEntity] {
        let text = string.trimmingCharacters(in: .whitespaces)
        guard text.count >= 2 else { return [] }
        return try await WeatherService.places(matching: text, count: 8).map(CityEntity.init)
    }

    func suggestedEntities() async throws -> [CityEntity] {
        savedPrefs().place.map { [CityEntity(place: $0)] } ?? []
    }
}

enum WeatherUnitChoice: String, AppEnum {
    case celsius, fahrenheit

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Units"
    static let caseDisplayRepresentations: [WeatherUnitChoice: DisplayRepresentation] = [.celsius: "°C", .fahrenheit: "°F"]

    var unit: WeatherService.Unit { self == .celsius ? .celsius : .fahrenheit }
}

/// Weather widgets that take a city and units: the widget's own choice, else Settings'.
protocol WeatherIntent: ThemedIntent {
    var city: CityEntity? { get }
    var units: WeatherUnitChoice? { get }
}

extension WeatherIntent {
    func resolved() -> (place: WeatherService.Place?, unit: WeatherService.Unit) {
        let prefs = savedPrefs()
        return (city?.place ?? prefs.place, units?.unit ?? prefs.unit)
    }
}

struct WeatherWidgetIntent: WeatherIntent {
    static let title: LocalizedStringResource = "Weather"
    static let description = IntentDescription("Leave City empty to use the one in SuperDock Settings.")
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "City") var city: CityEntity?
    @Parameter(title: "Units") var units: WeatherUnitChoice?
}

// MARK: - Folders picked from Settings' lists

/// Edit Widget can't browse for a folder, so Settings adds Git repositories and photo folders and each widget picks one.
struct GitRepositoryEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Repository"
    static let defaultQuery = GitRepositoryQuery()

    let id: String
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\((id as NSString).lastPathComponent)", subtitle: "\(id)")
    }
}

struct GitRepositoryQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [GitRepositoryEntity] { identifiers.map(GitRepositoryEntity.init) }
    func suggestedEntities() async throws -> [GitRepositoryEntity] { savedPrefs().gitRepositories.map(GitRepositoryEntity.init) }
}

struct PhotoFolderEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Folder"
    static let defaultQuery = PhotoFolderQuery()

    let id: String
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\((id as NSString).lastPathComponent)", subtitle: "\(id)")
    }
}

struct PhotoFolderQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [PhotoFolderEntity] { identifiers.map(PhotoFolderEntity.init) }
    func suggestedEntities() async throws -> [PhotoFolderEntity] { savedPrefs().photoFolders.map(PhotoFolderEntity.init) }
}

struct GitWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Git Status"
    static let description = IntentDescription("Add repositories in SuperDock Settings → Appearance.")
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Repository") var repository: GitRepositoryEntity?

    var path: String? { repository?.id ?? savedPrefs().gitRepositories.first }
}

struct PhotoFrameWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Photo Frame"
    static let description = IntentDescription("Add folders in SuperDock Settings → Appearance.")
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Folder") var folder: PhotoFolderEntity?

    var path: String? { folder?.id ?? savedPrefs().photoFolders.first }
}

/// A widget's value with the folder it shows, which a click opens.
struct InFolder<Value> {
    var folder: String?
    var value: Value
}

// MARK: - People and goals

/// Favorite Contacts picks among the favorites chosen in Settings: the widget can't search Contacts itself.
struct FavoriteContactEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Person"
    static let defaultQuery = FavoriteContactQuery()

    let id: String
    let name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct FavoriteContactQuery: EntityQuery {
    private func all() -> [FavoriteContactEntity] {
        (JSONFile.load(ContactsFile.self, from: SharedFiles.url(.contacts))?.people ?? [])
            .map { FavoriteContactEntity(id: $0.id, name: $0.name) }
    }

    func entities(for identifiers: [String]) async throws -> [FavoriteContactEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [FavoriteContactEntity] { all() }
}

struct ContactsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Favorite Contacts"
    static let description = IntentDescription("Leave People empty to show every favorite from SuperDock Settings.")
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "People") var people: [FavoriteContactEntity]?
}

struct StepsWidgetIntent: ThemedIntent {
    static let title: LocalizedStringResource = "Steps"
    static let description = IntentDescription("Leave the goal empty to use the one in SuperDock Settings.")
    @Parameter(title: "Theme") var theme: ThemeEntity?
    @Parameter(title: "Daily goal", inclusiveRange: (1000, 100_000)) var goal: Int?
}
