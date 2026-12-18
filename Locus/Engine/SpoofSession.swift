import CoreLocation
import Foundation
import MapKit
import UIKit
import UserNotifications

enum TravelMode: String, CaseIterable, Identifiable {
    case walk, run, cycle, drive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .walk: return "Walk"
        case .run: return "Run"
        case .cycle: return "Cycle"
        case .drive: return "Drive"
        }
    }

    var icon: String {
        switch self {
        case .walk: return "figure.walk"
        case .run: return "figure.run"
        case .cycle: return "bicycle"
        case .drive: return "car.fill"
        }
    }

    /// Base meters per second before natural variation.
    var baseSpeed: CLLocationSpeed {
        switch self {
        case .walk: return 1.4
        case .run: return 3.3
        case .cycle: return 6.5
        case .drive: return 13.4
        }
    }

    var mkTransportType: MKDirectionsTransportType {
        switch self {
        case .walk, .run: return .walking
        case .cycle, .drive: return .automobile
        }
    }
}

enum SpoofStatus: Equatable {
    case idle
    case connecting
    case active
    case reconnecting
    case dropped(String)

    var label: String {
        switch self {
        case .idle: return "Not Spoofing"
        case .connecting: return "Starting…"
        case .active: return "Spoofing"
        case .reconnecting: return "Reconnecting…"
        case .dropped: return "Interrupted"
        }
    }

    var isDropped: Bool {
        if case .dropped = self { return true }
        return false
    }
}

struct CameraRequest: Equatable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D

    static func == (lhs: CameraRequest, rhs: CameraRequest) -> Bool {
        lhs.id == rhs.id
    }
}

enum SpoofSessionError: LocalizedError {
    case missingPairingFile
    case noFavoriteSaved
    case vpnNotConnected

    var errorDescription: String? {
        switch self {
        case .missingPairingFile:
            return "Import an RPPairing file in Settings first."
        case .noFavoriteSaved:
            return "No favorite place saved yet. Open Locus and star a location first."
        case .vpnNotConnected:
            return "LocalDevVPN is not connected. Connect LocalDevVPN and try again."
        }
    }
}

@MainActor
final class SpoofSession: ObservableObject {
    static let shared = SpoofSession()

    @Published var status: SpoofStatus = .idle
    @Published var pin: CLLocationCoordinate2D?
    @Published var simulated: CLLocationCoordinate2D?
    @Published var travelMode: TravelMode = .walk
    @Published var mapStyleIndex: Int = 0
    @Published var lastError: String?
    @Published var isBusy = false
    @Published var joystickActive = false

    @Published var favorites: [SavedPlace] = []
    @Published var recents: [SavedPlace] = []
    @Published var defaultFavoriteID: String?
    @Published var cameraRequest: CameraRequest?
    @Published var pendingQuickStartPlace: SavedPlace?

    private var resendTimer: Timer?
    private var healthTimer: Timer?
    private var joystickTimer: Timer?
    private var routeTask: Task<Void, Never>?
    private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    private var joystickVector: CGVector = .zero
    private let locationKeeper = BackgroundKeepAlive()
    private var consecutiveReconnectFailures = 0
    private let maxReconnectFailures = 3
    private var hasPostedDropNotification = false

    init() {
        favorites = SavedPlace.load(key: SavedPlace.favoritesKey)
        recents = SavedPlace.load(key: SavedPlace.recentsKey)
        defaultFavoriteID = UserDefaults.standard.string(forKey: SavedPlace.defaultFavoriteIDKey)
    }

    var isSpoofing: Bool {
        if case .active = status { return true }
        if case .reconnecting = status { return true }
        return false
    }

    var quickStartPlace: SavedPlace? {
        if let defaultFavoriteID,
           let match = favorites.first(where: { $0.id == defaultFavoriteID }) {
            return match
        }
        return favorites.first
    }

    func setDefaultFavorite(_ place: SavedPlace?) {
        defaultFavoriteID = place?.id
        if let id = place?.id {
            UserDefaults.standard.set(id, forKey: SavedPlace.defaultFavoriteIDKey)
        } else {
            UserDefaults.standard.removeObject(forKey: SavedPlace.defaultFavoriteIDKey)
        }
    }

    func requestCameraFocus(on coordinate: CLLocationCoordinate2D) {
        cameraRequest = CameraRequest(coordinate: coordinate)
    }

    func teleport(to coordinate: CLLocationCoordinate2D, pairing: PairingStore) {
        guard pairing.hasPairingFile else {
            lastError = SpoofSessionError.missingPairingFile.localizedDescription
            return
        }
        pin = coordinate
        apply(coordinate, pairing: pairing, markRecent: true)
    }

    func teleportAsync(
        to coordinate: CLLocationCoordinate2D,
        placeName: String? = nil,
        pairing: PairingStore,
        waitForVPNSeconds: Double = 5.0,
        maxAttempts: Int = 5
    ) async -> Result<Void, Error> {
        pairing.refresh()
        guard pairing.hasPairingFile else {
            let err = SpoofSessionError.missingPairingFile
            lastError = err.localizedDescription
            return .failure(err)
        }

        routeTask?.cancel()
        routeTask = nil
        stopJoystick()

        pin = coordinate
        requestCameraFocus(on: coordinate)
        lastError = nil
        isBusy = true
        if status == .idle || status.isDropped {
            status = .connecting
        }

        if waitForVPNSeconds > 0, !LocalDevVPN.isConnected {
            let deadline = Date().addingTimeInterval(waitForVPNSeconds)
            while !LocalDevVPN.isConnected && Date() < deadline {
                try? await Task.sleep(nanoseconds: 300_000_000)
            }
        }

        let lat = coordinate.latitude
        let lon = coordinate.longitude
        let pairingPath = pairing.pairingPath
        let deviceIP = TunnelConfig.targetIP
        let totalAttempts = max(1, maxAttempts)

        for attempt in 1...totalAttempts {
            let result = await Task.detached(priority: .userInitiated) {
                LocationEngine.set(
                    latitude: lat,
                    longitude: lon,
                    pairingPath: pairingPath,
                    deviceIP: deviceIP
                )
            }.value

            switch result {
            case .success:
                isBusy = false
                handleApplySuccess(coordinate, pairing: pairing, markRecent: true, placeName: placeName)
                return .success(())
            case .failure(let error):
                if (error == .tunnelCreate || error == .remoteServer) && attempt < totalAttempts {
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    continue
                }
                isBusy = false
                handleApplyFailure(error)
                return .failure(error)
            }
        }

        isBusy = false
        let fallbackError = LocationEngineError.tunnelCreate
        handleApplyFailure(fallbackError)
        return .failure(fallbackError)
    }

    func stop(pairing: PairingStore) {
        Task {
            _ = await stopAsync(pairing: pairing)
        }
    }

    func stopAsync(pairing: PairingStore) async -> Result<Void, Error> {
        routeTask?.cancel()
        routeTask = nil
        stopJoystick()
        stopResend()
        stopHealth()
        consecutiveReconnectFailures = 0
        hasPostedDropNotification = false
        pendingQuickStartPlace = nil
        isBusy = true

        pairing.refresh()
        let pairingPath: String? = pairing.hasPairingFile ? pairing.pairingPath : nil
        let deviceIP = TunnelConfig.targetIP

        let result = await Task.detached(priority: .userInitiated) {
            LocationEngine.clear(pairingPath: pairingPath, deviceIP: deviceIP)
        }.value

        isBusy = false
        switch result {
        case .success:
            simulated = nil
            status = .idle
            lastError = nil
            endBackground()
            // Only keep foreground location updates running while the app is open.
            if UIApplication.shared.applicationState == .active {
                locationKeeper.start(allowBackground: false)
            } else {
                locationKeeper.stop()
            }
            return .success(())
        case .failure(let error):
            lastError = error.localizedDescription
            status = .dropped(error.localizedDescription)
            postDropNotification(error.localizedDescription)
            return .failure(error)
        }
    }

    func quickStart(place: SavedPlace? = nil, pairing: PairingStore) {
        guard let target = place ?? quickStartPlace else {
            lastError = SpoofSessionError.noFavoriteSaved.localizedDescription
            return
        }
        pairing.refresh()
        guard pairing.hasPairingFile else {
            lastError = SpoofSessionError.missingPairingFile.localizedDescription
            return
        }

        pin = target.coordinate
        requestCameraFocus(on: target.coordinate)

        if LocalDevVPN.isConnected {
            Task {
                _ = await teleportAsync(
                    to: target.coordinate,
                    placeName: target.name,
                    pairing: pairing,
                    waitForVPNSeconds: 2.0,
                    maxAttempts: 4
                )
            }
        } else {
            pendingQuickStartPlace = target
            LocalDevVPN.openOrInstall()
        }
    }

    func resumePendingQuickStartIfNeeded(pairing: PairingStore) {
        guard let target = pendingQuickStartPlace else { return }
        pendingQuickStartPlace = nil
        Task {
            _ = await teleportAsync(
                to: target.coordinate,
                placeName: target.name,
                pairing: pairing,
                waitForVPNSeconds: 5.0,
                maxAttempts: 5
            )
        }
    }

    /// Best-known real device coordinate (not the teleport pin).
    var realCoordinate: CLLocationCoordinate2D? {
        locationKeeper.lastKnownCoordinate
    }

    /// Start lightweight GPS updates for the map puck / locate button.
    func startLocationUpdates() {
        locationKeeper.start(allowBackground: isSpoofing)
    }

    /// Stop background GPS keep-alive when idle so standby power drain stays zero.
    func stopLocationUpdatesIfIdle() {
        guard !isSpoofing, status != .connecting else { return }
        locationKeeper.stop()
        endBackground()
    }

    func startJoystick(pairing: PairingStore) {
        guard pairing.hasPairingFile else {
            lastError = "Import an RPPairing file in Settings first."
            return
        }
        let start = simulated ?? pin ?? locationKeeper.lastKnownCoordinate
        guard let start else {
            lastError = "Drop a pin or teleport somewhere before using the joystick."
            return
        }
        if simulated == nil {
            apply(start, pairing: pairing, markRecent: false)
        }
        joystickActive = true
        joystickTimer?.invalidate()
        joystickTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickJoystick(pairing: pairing)
            }
        }
    }

    func updateJoystick(vector: CGVector) {
        joystickVector = vector
    }

    func stopJoystick() {
        joystickActive = false
        joystickVector = .zero
        joystickTimer?.invalidate()
        joystickTimer = nil
    }

    func followRoute(_ coordinates: [CLLocationCoordinate2D], pairing: PairingStore) {
        guard pairing.hasPairingFile, coordinates.count >= 2 else { return }
        routeTask?.cancel()
        stopJoystick()
        let mode = travelMode
        routeTask = Task { [weak self] in
            guard let self else { return }
            var previous = coordinates[0]
            await MainActor.run {
                self.apply(previous, pairing: pairing, markRecent: true)
            }
            for next in coordinates.dropFirst() {
                if Task.isCancelled { break }
                let distance = CLLocation(latitude: previous.latitude, longitude: previous.longitude)
                    .distance(from: CLLocation(latitude: next.latitude, longitude: next.longitude))
                var speed = mode.baseSpeed * Double.random(in: 0.88...1.12)
                speed = max(0.8, speed)
                let stepMeters: CLLocationDistance = min(12, max(4, speed * 0.5))
                let steps = max(1, Int(ceil(distance / stepMeters)))
                for i in 1...steps {
                    if Task.isCancelled { break }
                    let t = Double(i) / Double(steps)
                    let coord = CLLocationCoordinate2D(
                        latitude: previous.latitude + (next.latitude - previous.latitude) * t,
                        longitude: previous.longitude + (next.longitude - previous.longitude) * t
                    )
                    let delay = stepMeters / speed
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    await MainActor.run {
                        self.apply(coord, pairing: pairing, markRecent: false)
                    }
                }
                previous = next
            }
        }
    }

    func addFavorite(name: String, coordinate: CLLocationCoordinate2D) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = SavedPlace(
            name: trimmed.isEmpty ? Self.coordinateLabel(coordinate) : trimmed,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
        // Don't let a generic star overwrite a named favorite for the same spot.
        if let existing = favorites.first(where: { $0.id == place.id }),
           Self.isGenericFavoriteName(place.name),
           !Self.isGenericFavoriteName(existing.name) {
            return
        }
        favorites.removeAll { $0.id == place.id }
        favorites.insert(place, at: 0)
        SavedPlace.save(favorites, key: SavedPlace.favoritesKey)
    }

    func renameFavorite(_ place: SavedPlace, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = favorites.firstIndex(where: { $0.id == place.id }) else { return }
        favorites[index].name = trimmed
        SavedPlace.save(favorites, key: SavedPlace.favoritesKey)
    }

    func removeFavorite(_ place: SavedPlace) {
        favorites.removeAll { $0.id == place.id }
        SavedPlace.save(favorites, key: SavedPlace.favoritesKey)
        if defaultFavoriteID == place.id {
            setDefaultFavorite(nil)
        }
    }

    func removeRecent(_ place: SavedPlace) {
        recents.removeAll { $0.id == place.id }
        SavedPlace.save(recents, key: SavedPlace.recentsKey)
    }

    /// Best display name for starring the current pin (search title, matching recent, etc.).
    func suggestedFavoriteName(for coordinate: CLLocationCoordinate2D, fallback: String? = nil) -> String {
        if let fallback, !fallback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return fallback.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let favorite = favorites.first(where: { $0.id == SavedPlace(name: "", latitude: coordinate.latitude, longitude: coordinate.longitude).id }),
           !Self.isGenericFavoriteName(favorite.name) {
            return favorite.name
        }
        if let recent = recents.first(where: {
            abs($0.latitude - coordinate.latitude) < 0.00015 && abs($0.longitude - coordinate.longitude) < 0.00015
        }), !Self.isGenericFavoriteName(recent.name) {
            return recent.name
        }
        return Self.coordinateLabel(coordinate)
    }

    private static func coordinateLabel(_ coordinate: CLLocationCoordinate2D) -> String {
        String(format: "%.5f, %.5f", coordinate.latitude, coordinate.longitude)
    }

    private static func isGenericFavoriteName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "Favorite" { return true }
        // Coordinate-looking labels from older teleports.
        let parts = trimmed.split(separator: ",")
        if parts.count == 2,
           Double(parts[0].trimmingCharacters(in: .whitespaces)) != nil,
           Double(parts[1].trimmingCharacters(in: .whitespaces)) != nil {
            return true
        }
        return false
    }

    private func apply(_ coordinate: CLLocationCoordinate2D, pairing: PairingStore, markRecent: Bool) {
        if status == .idle || status.isDropped {
            status = .connecting
        }
        isBusy = true
        let result = LocationEngine.set(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            pairingPath: pairing.pairingPath,
            deviceIP: TunnelConfig.targetIP
        )
        isBusy = false
        switch result {
        case .success:
            handleApplySuccess(coordinate, pairing: pairing, markRecent: markRecent, placeName: nil)
        case .failure(let error):
            handleApplyFailure(error)
        }
    }

    private func handleApplySuccess(
        _ coordinate: CLLocationCoordinate2D,
        pairing: PairingStore,
        markRecent: Bool,
        placeName: String?
    ) {
        simulated = coordinate
        pin = coordinate
        status = .active
        lastError = nil
        consecutiveReconnectFailures = 0
        hasPostedDropNotification = false
        beginBackground()
        locationKeeper.start(allowBackground: true)
        startResend(pairing: pairing)
        startHealth(pairing: pairing)
        if markRecent {
            if let placeName, !placeName.isEmpty {
                pushNamedRecent(name: placeName, coordinate: coordinate)
            } else {
                pushRecent(coordinate)
            }
        }
    }

    private func handleApplyFailure(_ error: Error) {
        lastError = error.localizedDescription
        if simulated != nil {
            consecutiveReconnectFailures += 1
            status = .dropped(error.localizedDescription)
            if !hasPostedDropNotification {
                hasPostedDropNotification = true
                postDropNotification(error.localizedDescription)
            }
            if consecutiveReconnectFailures >= maxReconnectFailures {
                haltBackgroundActivity()
            }
        } else {
            status = .idle
            endBackground()
            if UIApplication.shared.applicationState != .active {
                locationKeeper.stop()
            }
        }
    }

    private func haltBackgroundActivity() {
        stopResend()
        stopHealth()
        stopJoystick()
        endBackground()
        if UIApplication.shared.applicationState != .active {
            locationKeeper.stop()
        }
    }

    private func tickJoystick(pairing: PairingStore) {
        guard joystickActive, let current = simulated else { return }
        let magnitude = hypot(joystickVector.dx, joystickVector.dy)
        guard magnitude > 0.08 else { return }
        let nx = joystickVector.dx / magnitude
        let ny = -joystickVector.dy / magnitude
        let speed = travelMode.baseSpeed * min(1.0, magnitude) * Double.random(in: 0.9...1.1)
        let dt = 0.25
        let meters = speed * dt
        let next = offset(coordinate: current, eastMeters: nx * meters, northMeters: ny * meters)
        apply(next, pairing: pairing, markRecent: false)
    }

    private func startResend(pairing: PairingStore) {
        resendTimer?.invalidate()
        resendTimer = Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isSpoofing, let sim = self.simulated, LocalDevVPN.isConnected else { return }
                _ = LocationEngine.set(
                    latitude: sim.latitude,
                    longitude: sim.longitude,
                    pairingPath: pairing.pairingPath,
                    deviceIP: TunnelConfig.targetIP
                )
            }
        }
    }

    private func stopResend() {
        resendTimer?.invalidate()
        resendTimer = nil
    }

    private func startHealth(pairing: PairingStore) {
        healthTimer?.invalidate()
        healthTimer = Timer.scheduledTimer(withTimeInterval: 12, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let sim = self.simulated else { return }
                if self.consecutiveReconnectFailures >= self.maxReconnectFailures {
                    self.haltBackgroundActivity()
                    return
                }
                let needsReconnect: Bool
                if case .dropped = self.status {
                    needsReconnect = true
                } else {
                    needsReconnect = !LocationEngine.isSessionActive && self.isSpoofing
                }
                guard needsReconnect else { return }
                guard LocalDevVPN.isConnected else {
                    self.handleApplyFailure(LocationEngineError.tunnelCreate)
                    return
                }
                self.status = .reconnecting
                self.apply(sim, pairing: pairing, markRecent: false)
            }
        }
    }

    private func stopHealth() {
        healthTimer?.invalidate()
        healthTimer = nil
    }

    private func pushRecent(_ coordinate: CLLocationCoordinate2D) {
        pushNamedRecent(
            name: Self.coordinateLabel(coordinate),
            coordinate: coordinate
        )
    }

    func pushNamedRecent(name: String, coordinate: CLLocationCoordinate2D) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = SavedPlace(
            name: trimmed.isEmpty ? Self.coordinateLabel(coordinate) : trimmed,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
        recents.removeAll {
            abs($0.latitude - place.latitude) < 0.00015 && abs($0.longitude - place.longitude) < 0.00015
        }
        recents.insert(place, at: 0)
        if recents.count > 20 { recents = Array(recents.prefix(20)) }
        SavedPlace.save(recents, key: SavedPlace.recentsKey)
    }

    private func beginBackground() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            self?.endBackground()
        }
    }

    private func endBackground() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func postDropNotification(_ message: String) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        let content = UNMutableNotificationContent()
        content.title = "Locus spoof dropped"
        content.body = message
        content.sound = .default
        let request = UNNotificationRequest(identifier: "locus.spoof.dropped", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    private func offset(coordinate: CLLocationCoordinate2D, eastMeters: Double, northMeters: Double) -> CLLocationCoordinate2D {
        let earth = 6378137.0
        let dLat = northMeters / earth * (180 / .pi)
        let dLon = eastMeters / (earth * cos(coordinate.latitude * .pi / 180)) * (180 / .pi)
        return CLLocationCoordinate2D(latitude: coordinate.latitude + dLat, longitude: coordinate.longitude + dLon)
    }
}
