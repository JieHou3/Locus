import AppIntents
import CoreLocation
import Foundation

enum LocusIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noFavoriteSaved
    case teleportFailed(String)
    case stopFailed(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noFavoriteSaved:
            return "No favorite place saved yet. Open Locus and star a location first."
        case .teleportFailed(let message):
            return "\(message)"
        case .stopFailed(let message):
            return "\(message)"
        }
    }
}

struct FavoritePlaceEntity: AppEntity, Sendable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Favorite Place"
    static var defaultQuery = FavoritePlaceQuery()

    let id: String
    let name: String
    let latitude: Double
    let longitude: Double

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: "\(String(format: "%.5f, %.5f", latitude, longitude))"
        )
    }

    init(place: SavedPlace) {
        self.id = place.id
        self.name = place.name
        self.latitude = place.latitude
        self.longitude = place.longitude
    }
}

struct FavoritePlaceQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [FavoritePlaceEntity] {
        let wanted = Set(identifiers)
        return SavedPlace.load(key: SavedPlace.favoritesKey)
            .filter { wanted.contains($0.id) }
            .map(FavoritePlaceEntity.init)
    }

    func suggestedEntities() async throws -> [FavoritePlaceEntity] {
        SavedPlace.load(key: SavedPlace.favoritesKey)
            .map(FavoritePlaceEntity.init)
    }

    func defaultResult() async -> FavoritePlaceEntity? {
        let favorites = SavedPlace.load(key: SavedPlace.favoritesKey)
        if let defaultID = UserDefaults.standard.string(forKey: SavedPlace.defaultFavoriteIDKey),
           let match = favorites.first(where: { $0.id == defaultID }) {
            return FavoritePlaceEntity(place: match)
        }
        return favorites.first.map(FavoritePlaceEntity.init)
    }
}

struct QuickStartTeleportIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Teleport"
    static var description = IntentDescription(
        "Teleport to your default favorite place (or a selected favorite). Designed to work with Shortcuts for LocalDevVPN and Cellular Data automation."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "Favorite Place",
        description: "Leave empty to use your default (or first) favorite in Locus."
    )
    var favorite: FavoritePlaceEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Teleport to \(\.$favorite)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let target: (coordinate: CLLocationCoordinate2D, name: String) = try await MainActor.run {
            if let favorite {
                return (
                    CLLocationCoordinate2D(latitude: favorite.latitude, longitude: favorite.longitude),
                    favorite.name
                )
            }
            guard let place = SpoofSession.shared.quickStartPlace else {
                throw LocusIntentError.noFavoriteSaved
            }
            return (place.coordinate, place.name)
        }

        let summary = try await executeTeleport(to: target.coordinate, name: target.name)
        return .result(value: summary, dialog: "\(summary)")
    }
}

struct TeleportCoordinatesIntent: AppIntent {
    static var title: LocalizedStringResource = "Teleport to Coordinates"
    static var description = IntentDescription(
        "Inject custom GPS coordinates directly without opening Locus."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Latitude")
    var latitude: Double

    @Parameter(title: "Longitude")
    var longitude: Double

    @Parameter(title: "Label")
    var label: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Teleport to \(\.$latitude), \(\.$longitude)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let trimmed = label?.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = (trimmed?.isEmpty == false)
            ? trimmed!
            : String(format: "%.5f, %.5f", latitude, longitude)

        let summary = try await executeTeleport(to: coordinate, name: displayName)
        return .result(value: summary, dialog: "\(summary)")
    }
}

struct StopTeleportIntent: AppIntent {
    static var title: LocalizedStringResource = "Stop Teleport"
    static var description = IntentDescription(
        "Stop location spoofing and restore your real GPS location."
    )
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let summary = try await executeStop()
        return .result(value: summary, dialog: "\(summary)")
    }
}

struct GetSpoofStatusIntent: AppIntent {
    static var title: LocalizedStringResource = "Is Spoofing"
    static var description = IntentDescription(
        "Returns true when Locus is actively spoofing your GPS location."
    )
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        let active = await MainActor.run { SpoofSession.shared.isSpoofing }
        return .result(value: active)
    }
}

struct LocusShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QuickStartTeleportIntent(),
            phrases: [
                "Start teleport in \(.applicationName)",
                "Teleport with \(.applicationName)"
            ],
            shortTitle: "Start Teleport",
            systemImageName: "bolt.fill"
        )
        AppShortcut(
            intent: StopTeleportIntent(),
            phrases: [
                "Stop teleport in \(.applicationName)",
                "Stop spoofing in \(.applicationName)"
            ],
            shortTitle: "Stop Teleport",
            systemImageName: "stop.circle.fill"
        )
    }
}

@MainActor
private func executeTeleport(to coordinate: CLLocationCoordinate2D, name: String) async throws -> String {
    let result = await SpoofSession.shared.teleportAsync(
        to: coordinate,
        placeName: name,
        pairing: PairingStore.shared,
        waitForVPNSeconds: 6.0,
        maxAttempts: 5
    )
    switch result {
    case .success:
        return "Teleported to \(name)"
    case .failure(let error):
        throw LocusIntentError.teleportFailed(error.localizedDescription)
    }
}

@MainActor
private func executeStop() async throws -> String {
    let result = await SpoofSession.shared.stopAsync(pairing: PairingStore.shared)
    switch result {
    case .success:
        return "Stopped location spoofing"
    case .failure(let error):
        throw LocusIntentError.stopFailed(error.localizedDescription)
    }
}
