import Foundation

/// Reads what the Flutter version of the app stored on the device. It never changes or deletes those values.
enum FlutterImport {
    /// shared_preferences puts this in front of every key.
    private static let prefix = "flutter."

    static func favorites(in defaults: UserDefaults, network: NetworkDatabase) -> Set<FavoriteService> {
        let services = defaults.stringArray(forKey: prefix + "favouriteServiceNoKey") ?? []
        // Early versions saved whole stops. Version 21 turns each one into its services, and so does this.
        let stops = defaults.stringArray(forKey: prefix + "favouriteBusStopsKey") ?? []
        return Set(services.compactMap(FavoriteService.init(stored:)))
            .union(stops.flatMap { stop in network.services(atStop: stop).map { FavoriteService(stopCode: stop, service: $0) } })
    }

    /// Carries over the last used section and the launch count, unless this app already has its own values.
    static func settings(in defaults: UserDefaults) {
        func adopt(_ value: Any?, forKey key: String) {
            if defaults.object(forKey: key) == nil, let value { defaults.set(value, forKey: key) }
        }
        let sections: [RootView.Section] = [.nearby, .favorites]
        let index = defaults.object(forKey: prefix + "bottomBarIndex") as? Int
        adopt(index.flatMap { sections.indices.contains($0) ? sections[$0].rawValue : nil }, forKey: RootView.Section.key)
        let firstLaunch = defaults.object(forKey: prefix + "firstLaunchKey") as? Int
        adopt(firstLaunch.map { Date(timeIntervalSince1970: Double($0) / 1000) }, forKey: ReviewPrompt.firstLaunchKey)
        adopt(defaults.object(forKey: prefix + "launchCountKey") as? Int, forKey: ReviewPrompt.launchCountKey)
    }
}
