import Foundation

/// The favorite services at one stop.
struct FavoriteGroup: Identifiable {
    let stop: BusStop
    let metres: Int?
    let services: [ServiceArrivals]

    var id: String { stop.id }

    /// Nearest stop first when the position is known, otherwise by stop code.
    static func groups(
        of favorites: Set<FavoriteService>, board: [String: [ServiceArrivals]], from position: Coordinate?, in network: NetworkDatabase
    ) -> [FavoriteGroup] {
        Dictionary(grouping: favorites, by: \.stopCode)
            .compactMap { code, favorites in
                guard let stop = network.stop(code), let arrivals = board[code] else { return nil }
                let chosen = Set(favorites.map(\.service))
                return FavoriteGroup(
                    stop: stop,
                    metres: position.map { Int($0.distance(to: stop.position).rounded()) },
                    services: arrivals.filter { chosen.contains($0.service) }
                )
            }
            .sorted { ($0.metres ?? 0, $0.stop.code) < ($1.metres ?? 0, $1.stop.code) }
    }
}
