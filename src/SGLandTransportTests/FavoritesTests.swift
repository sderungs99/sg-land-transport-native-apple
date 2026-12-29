import Foundation
import Testing
@testable import SGLandTransport

@MainActor
final class FavoritesTests {
    private let suite = "FavoritesTests.\(UUID())"
    private let defaults: UserDefaults
    private let network = NetworkFiles().newest()

    init() { defaults = UserDefaults(suiteName: suite)! }
    deinit { UserDefaults.standard.removePersistentDomain(forName: suite) }

    private func open() -> Favorites {
        Favorites(defaults: defaults) { FlutterImport.favorites(in: defaults, network: network) }
    }

    @Test func importsServicesOnceAndKeepsTheOldValues() {
        let old = ["01012~7", "83139~15"]
        defaults.set(old, forKey: "flutter.favouriteServiceNoKey")

        let first = open()
        #expect(first.services == [.init(stopCode: "01012", service: "7"), .init(stopCode: "83139", service: "15")])
        first.toggle(.init(stopCode: "01012", service: "7"))

        #expect(open().services == [.init(stopCode: "83139", service: "15")], "A second launch must not bring back a removed favorite")
        #expect(defaults.stringArray(forKey: "flutter.favouriteServiceNoKey") == old)
    }

    /// Before a device is first unlocked, stored values read as missing.
    @Test func findingNothingDoesNotEndTheImport() {
        #expect(open().services.isEmpty)
        defaults.set(["01012~7"], forKey: "flutter.favouriteServiceNoKey")
        #expect(open().services == [.init(stopCode: "01012", service: "7")])
    }

    @Test func legacyStopFavourites() {
        defaults.set(["01012"], forKey: "flutter.favouriteBusStopsKey")
        defaults.set(["01012~7"], forKey: "flutter.favouriteServiceNoKey")

        let services = open().services
        #expect(Set(services.map(\.service)) == network.services(atStop: "01012"))
        #expect(services.count > 1)
        #expect(defaults.stringArray(forKey: "flutter.favouriteBusStopsKey") == ["01012"])
    }

    @Test func removingEverythingStaysRemoved() {
        defaults.set(["01012~7"], forKey: "flutter.favouriteServiceNoKey")
        open().toggle(.init(stopCode: "01012", service: "7"))
        #expect(open().services.isEmpty)
    }

    @Test func ignoresDamagedValues() {
        defaults.set(["", "01012", "~7", "01012~", "01012~7"], forKey: "flutter.favouriteServiceNoKey")
        #expect(open().services == [.init(stopCode: "01012", service: "7")])
    }

    @Test func groupsSortByDistanceOrElseByCode() {
        let favorites: Set = [FavoriteService(stopCode: "83139", service: "15"), FavoriteService(stopCode: "01012", service: "7")]
        let board = ["83139": [ServiceArrivals(service: "15", status: .notInOperation)], "01012": [ServiceArrivals(service: "7", status: .notInOperation)]]
        let near83139 = network.stop("83139")!.position

        #expect(FavoriteGroup.groups(of: favorites, board: board, from: nil, in: network).map(\.stop.code) == ["01012", "83139"])
        #expect(FavoriteGroup.groups(of: favorites, board: board, from: near83139, in: network).map(\.stop.code) == ["83139", "01012"])
    }
}
