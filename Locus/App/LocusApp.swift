import CoreLocation
import SwiftUI

@main
struct LocusApp: App {
    @StateObject private var session = SpoofSession.shared
    @StateObject private var pairing = PairingStore.shared
    @AppStorage(SetupGate.defaultsKey) private var setupComplete = false

    /// Map when setup finished, or when already paired outside this walkthrough.
    private var showMap: Bool {
        setupComplete || (pairing.hasPairingFile && !SetupGate.isInProgress)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if showMap {
                    RootView()
                } else {
                    SetupFlowView(initialStep: SetupGate.initialStep(hasPairingFile: pairing.hasPairingFile)) {
                        SetupGate.markComplete()
                        setupComplete = true
                    }
                }
            }
            .environmentObject(session)
            .environmentObject(pairing)
            .preferredColorScheme(.dark)
            .onOpenURL { url in
                handleIncoming(url)
            }
            .onAppear {
                if !setupComplete, pairing.hasPairingFile, !SetupGate.isInProgress {
                    SetupGate.markComplete()
                    setupComplete = true
                }
            }
        }
    }

    private func handleIncoming(_ url: URL) {
        if url.scheme?.lowercased() == "locus" {
            handleLocusURL(url)
            return
        }

        let ext = url.pathExtension.lowercased()
        if ["plist", "mobiledevicepairing", "mobiledevicepair"].contains(ext) {
            try? pairing.importPairing(from: url)
        } else if ext == "gpx" {
            NotificationCenter.default.post(name: .locusImportGPX, object: url)
        }
    }

    private func handleLocusURL(_ url: URL) {
        let action = (url.host ?? "").lowercased()
        if action.isEmpty {
            session.resumePendingQuickStartIfNeeded(pairing: pairing)
            return
        }

        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let queryValue: (String) -> String? = { key in
            items.first(where: { $0.name.lowercased() == key })?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        switch action {
        case "start", "teleport":
            if let latStr = queryValue("lat"),
               let lonStr = queryValue("lon"),
               let lat = Double(latStr),
               let lon = Double(lonStr) {
                let rawName = queryValue("name")
                let label = (rawName?.isEmpty == false)
                    ? rawName!
                    : String(format: "%.5f, %.5f", lat, lon)
                let place = SavedPlace(name: label, latitude: lat, longitude: lon)
                session.quickStart(place: place, pairing: pairing)
            } else if let favQuery = queryValue("favorite") ?? queryValue("name"), !favQuery.isEmpty {
                if let match = session.favorites.first(where: {
                    $0.name.caseInsensitiveCompare(favQuery) == .orderedSame || $0.id == favQuery
                }) {
                    session.quickStart(place: match, pairing: pairing)
                } else {
                    session.lastError = "No favorite matching \"\(favQuery)\" was found."
                }
            } else {
                session.quickStart(pairing: pairing)
            }
        case "stop":
            session.stop(pairing: pairing)
        default:
            break
        }
    }
}

extension Notification.Name {
    static let locusImportGPX = Notification.Name("locusImportGPX")
}
