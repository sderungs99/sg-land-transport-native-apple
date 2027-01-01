import Foundation
import Testing
@testable import SGLandTransport

/// Writes what each screen would show for the recorded responses, in the format of tools/parity/parity_test.dart.
/// Only runs from tools/parity/run.sh.
@MainActor
struct ParityDump {
    private struct Plan: Decodable {
        struct Favourites: Decodable { let services, legacy: [String]?; let position: [Double]? }
        let now: Date
        let stops, searches: [String]
        let positions: [[Double]]
        let details: [[String]]
        let favourites: [Favourites]
    }

    nonisolated private static let recorded = ProcessInfo.processInfo.environment["PARITY_RECORDED"]

    @Test(.enabled(if: recorded != nil)) func dump() async throws {
        let recorded = URL(filePath: try #require(Self.recorded))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let plan = try decoder.decode(Plan.self, from: Data(contentsOf: recorded.appending(path: "plan.json")))

        // The recorded pages go through the same download as in the app, so this also covers the import.
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let client = try Self.client(recorded)
        let files = NetworkFiles(downloaded: directory.appending(path: "Network.sqlite"))
        let network = try await files.download(with: client, at: .distantFuture)

        func app(_ defaults: UserDefaults) -> AppModel {
            AppModel(client: client, files: files, defaults: defaults, location: UserLocation { .init { $0.finish() } }, now: { plan.now })
        }
        let counts = network.counts()
        var result: [String: Any] = [
            "counts": ["table_bus_stops": counts.stops, "table_bus_services": counts.services, "table_bus_routes": counts.calls],
            "nearby": plan.positions.map { position in
                network.stops(of: Coordinate(latitude: position[0], longitude: position[1])).map { "\($0.stop.code) \($0.metres)" }
            },
            "search": Dictionary(uniqueKeysWithValues: plan.searches.map { ($0, network.stops(matching: $0).map(\.code)) }),
        ]

        let shared = app(UserDefaults(suiteName: "ParityDump")!)
        var arrivals: [String: Any] = [:]
        for code in plan.stops {
            let stop = network.stop(code) ?? BusStop(code: code, road: "", name: "", latitude: 0, longitude: 0)
            arrivals[code] = try await shared.arrivals(at: stop).map { card($0, now: plan.now) }
        }
        result["arrivals"] = arrivals

        result["details"] = Dictionary(uniqueKeysWithValues: plan.details.map { detail in
            let heading = ServiceArrivals.Heading(stopCode: detail[2], stopName: nil, visit: 1)
            let trip = network.trip(of: detail[0], from: detail[1], heading: heading)
            let info = trip?.service.map {
                [$0.operatorCode, $0.category, $0.frequency.morningPeak, $0.frequency.daytime, $0.frequency.eveningPeak, $0.frequency.night]
            }
            let previous = trip.map { $0.previousStops.isEmpty ? [] : ["\($0.previousStops.count) previous stops"] } ?? []
            return (detail.joined(separator: "/"), ["info": info ?? [], "route": previous + (trip?.stops.map(\.code) ?? [])] as [String: Any])
        })

        var favourites: [Any] = []
        for (index, set) in plan.favourites.enumerated() {
            let suite = "ParityDump.\(index)"
            let defaults = UserDefaults(suiteName: suite)!
            defaults.removePersistentDomain(forName: suite)
            defer { defaults.removePersistentDomain(forName: suite) }
            defaults.set(set.services, forKey: "flutter.favouriteServiceNoKey")
            defaults.set(set.legacy, forKey: "flutter.favouriteBusStopsKey")
            let app = app(defaults)
            let chosen = app.favorites.services
            let position = set.position.map { Coordinate(latitude: $0[0], longitude: $0[1]) }
            let groups = FavoriteGroup.groups(of: chosen, board: try await app.arrivals(of: chosen), from: position, in: network)
            favourites.append([
                "stored": defaults.stringArray(forKey: Favorites.key) ?? [],
                "groups": groups.map { group in
                    ["stop": group.stop.code, "distance": group.metres as Any? ?? NSNull(), "services": group.services.map { card($0, now: plan.now) }]
                },
            ] as [String: Any])
        }
        result["favourites"] = favourites

        let json = try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys])
        try json.write(to: recorded.appending(path: "swift.json"))
    }

    private func card(_ arrivals: ServiceArrivals, now: Date) -> [String: Any] {
        guard case .operating(let heading, let buses) = arrivals.status else {
            return ["service": arrivals.service, "inService": false, "destination": NSNull(), "times": NSNull(), "load": NSNull()]
        }
        let colours: [ServiceArrivals.Load: String] = [.seats: "green", .standing: "amber", .limitedStanding: "red"]
        return [
            "service": arrivals.service, "inService": true, "destination": heading.stopName as Any? ?? NSNull(),
            "times": buses.map { bus in
                switch bus.map({ Countdown(to: $0.arrival, from: now) }) {
                case nil: "n/a"
                case .arriving: "Arr"
                case .minutes(let minutes): "\(minutes)min"
                }
            },
            "load": buses.map { $0?.load.flatMap { colours[$0] } ?? NSNull() as Any },
        ]
    }

    /// Serves the recordings the way DataMall does, 500 rows at a time.
    private static func client(_ recorded: URL) throws -> DataMallClient {
        nonisolated(unsafe) let pages = try ["BusStops", "BusServices", "BusRoutes"].reduce(into: [String: [Any]]()) { pages, name in
            let json = try JSONSerialization.jsonObject(with: Data(contentsOf: recorded.appending(path: "\(name).json"))) as? [String: Any]
            pages[name] = json?["value"] as? [Any]
        }
        return DataMallClient(apiKey: "test") { request in
            let url = request.url!
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            let body = if let rows = pages[url.lastPathComponent] {
                try JSONSerialization.data(withJSONObject: ["value": Array(rows.dropFirst(Int(query[0].value!)!).prefix(500))])
            } else {
                try Data(contentsOf: recorded.appending(path: "arrivals/\(query[0].value!).json"))
            }
            return (body, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
    }
}
