import Foundation

nonisolated struct BusStop: Hashable, Identifiable, Sendable {
    let code: String
    let road: String
    let name: String
    let latitude: Double
    let longitude: Double

    var id: String { code }
    var position: Coordinate { Coordinate(latitude: latitude, longitude: longitude) }
}

nonisolated struct BusService: Hashable, Sendable {
    let number: String
    let direction: Int
    let operatorCode: String
    let category: String
    let originCode: String
    let destinationCode: String
    let frequency: Frequency

    /// Minutes between buses, as published, such as "08-12".
    struct Frequency: Hashable, Sendable {
        let morningPeak: String
        let daytime: String
        let eveningPeak: String
        let night: String
    }
}

/// One call of a service at a stop.
nonisolated struct RouteCall: Hashable, Sendable {
    let service: String
    let direction: Int
    let sequence: Int
    let stopCode: String
}

/// The rest of a bus's trip, seen from the stop where someone waits for it.
nonisolated struct Trip: Hashable, Sendable {
    let service: BusService?
    let previousStops: Int
    let stops: [BusStop]
}

nonisolated struct Coordinate: Equatable, Sendable {
    let latitude: Double
    let longitude: Double

    /// Haversine distance in metres, on the same sphere as the Flutter app so that the 500 m limit selects the same stops.
    func distance(to other: Coordinate) -> Double {
        let radians = Double.pi / 180
        let latitudeDelta = (other.latitude - latitude) * radians
        let longitudeDelta = (other.longitude - longitude) * radians
        let a = pow(sin(latitudeDelta / 2), 2)
            + pow(sin(longitudeDelta / 2), 2) * cos(latitude * radians) * cos(other.latitude * radians)
        return 2 * 6_378_137 * asin(sqrt(a))
    }
}

nonisolated struct NearbyStop: Hashable, Identifiable, Sendable {
    let stop: BusStop
    let metres: Int

    var id: String { stop.id }

    static let radius = 500.0

    static func within(_ radius: Double = radius, of position: Coordinate, in stops: some Sequence<BusStop>) -> [NearbyStop] {
        stops
            .compactMap { stop in
                let distance = position.distance(to: stop.position)
                return distance <= radius ? NearbyStop(stop: stop, metres: Int(distance.rounded())) : nil
            }
            .sorted { ($0.metres, $0.stop.code) < ($1.metres, $1.stop.code) }
    }
}
