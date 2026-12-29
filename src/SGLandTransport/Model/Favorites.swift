import Foundation
import Observation

nonisolated struct FavoriteService: Hashable, Sendable {
    let stopCode: String
    let service: String

    init(stopCode: String, service: String) {
        self.stopCode = stopCode
        self.service = service
    }

    /// The format the Flutter app uses, such as "01012~7". Kept for new favorites too.
    init?(stored: String) {
        let parts = stored.split(separator: "~", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
        self.init(stopCode: String(parts[0]), service: String(parts[1]))
    }

    var stored: String { "\(stopCode)~\(service)" }
}

@Observable
final class Favorites {
    private(set) var services: Set<FavoriteService>

    @ObservationIgnored private let defaults: UserDefaults
    static let key = "favorites"

    /// `previous` supplies the favorites of the Flutter app. It is only asked until this app has saved its own list.
    init(defaults: UserDefaults, previous: () -> Set<FavoriteService>) {
        self.defaults = defaults
        if let saved = defaults.stringArray(forKey: Self.key) {
            services = Set(saved.compactMap(FavoriteService.init(stored:)))
        } else {
            services = previous()
            // Finding nothing is not saved, so that a failed read cannot end the import for good.
            if !services.isEmpty { save() }
        }
    }

    func toggle(_ favorite: FavoriteService) {
        if services.remove(favorite) == nil { services.insert(favorite) }
        save()
    }

    private func save() {
        defaults.set(services.map(\.stored).sorted(), forKey: Self.key)
    }
}
