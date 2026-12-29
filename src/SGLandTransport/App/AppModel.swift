import Foundation
import Observation

/// What the screens share: reference data, live arrivals, favorites and the user's position.
@Observable
final class AppModel {
    private(set) var network: NetworkDatabase
    let client: DataMallClient
    let favorites: Favorites
    let location: UserLocation
    let defaults: UserDefaults
    let now: () -> Date

    @ObservationIgnored private let files: NetworkFiles

    init(client: DataMallClient, files: NetworkFiles, defaults: UserDefaults, location: UserLocation, now: @escaping () -> Date = { .now }) {
        self.client = client
        self.files = files
        self.location = location
        self.now = now
        let network = files.newest()
        self.network = network
        self.defaults = defaults
        FlutterImport.settings(in: defaults)
        favorites = Favorites(defaults: defaults) { FlutterImport.favorites(in: defaults, network: network) }
    }

    static func launch() -> AppModel {
        #if DEBUG
        if let scenario = UITestScenario.current { return scenario.makeApp() }
        #endif
        return AppModel(client: DataMallClient(), files: NetworkFiles(), defaults: .standard, location: UserLocation())
    }

    /// Downloads the reference data again when the copy in use is older than 30 days. The old copy stays in use until the new one is complete.
    func refreshNetworkIfOld() async {
        guard now().timeIntervalSince(network.downloadedAt) > 30 * 24 * 60 * 60 else { return }
        if let newer = try? await files.download(with: client, at: now()) {
            network = newer
        }
    }

    /// Arrivals for every service that calls at the stop, including those with no bus on the road.
    func arrivals(at stop: BusStop) async throws -> [ServiceArrivals] {
        let rows = try await client.arrivals(atStop: stop.code)
        return ServiceArrivals.board(rows: rows, scheduled: network.services(atStop: stop.code), stopName: { self.network.stop($0)?.name })
    }

    /// Arrivals for the favorites, by stop code. One request per stop covers all of its services.
    func arrivals(of favorites: Set<FavoriteService>) async throws -> [String: [ServiceArrivals]] {
        let chosen = Dictionary(grouping: favorites, by: \.stopCode).mapValues { Set($0.map(\.service)) }
        let rows = try await client.arrivals(atStops: chosen.keys.sorted())
        return chosen.reduce(into: [:]) { board, favorite in
            let (stop, services) = favorite
            board[stop] = ServiceArrivals.board(
                rows: rows[stop, default: []].filter { services.contains($0.ServiceNo) }, scheduled: services,
                stopName: { self.network.stop($0)?.name }
            )
        }
    }
}
