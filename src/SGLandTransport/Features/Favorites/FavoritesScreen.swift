import SwiftUI

struct FavoritesScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(Favorites.self) private var favorites
    @Environment(UserLocation.self) private var location
    @State private var path: [BusStop] = []
    @State private var arrivals = LiveData<[String: [ServiceArrivals]]>()
    @State private var selection: ServiceSelection?

    var body: some View {
        NavigationStack(path: $path) {
            content
                .cityHeader()
                .navigationTitle("Favorite Buses")
                .toolbar { AboutMenu() }
                .navigationDestination(for: BusStop.self) { stop in
                    ArrivalsScreen(stop: stop) { path.append($0) }
                }
                .serviceDetails($selection) { path.append($0) }
                .whileVisible(isPaused: selection != nil) { await location.follow() }
                .whileVisible(isPaused: favorites.services.isEmpty || selection != nil) { await poll { await refresh() } }
        }
    }

    /// One list with or without favorites. A second one would restart the skyline when the last favorite is removed.
    private var content: some View {
        List {
            if favorites.services.isEmpty {
                ContentUnavailableView(
                    "No Favorites", systemImage: "heart",
                    description: Text("Tap the favorites icon on any bus arrival to add a bus to your favorites")
                )
                .asListMessage()
            } else {
                LiveRows(data: arrivals, refresh: refresh) { board in
                    ForEach(FavoriteGroup.groups(of: favorites.services, board: board, from: location.position, in: app.network)) { group in
                        Section {
                            ForEach(group.services) { service in
                                ArrivalRow(stop: group.stop, arrivals: service, now: arrivals.checkedAt) { selection = $0 }
                            }
                        } header: {
                            BusStopRow(stop: group.stop, metres: group.metres).foregroundStyle(.primary)
                        }
                    }
                }
            }
        }
        .refreshable { await refresh() }
    }

    private func refresh() async {
        // Pulling the empty list would store an empty board. The next favorite then shows a blank list instead of the loading state.
        guard !favorites.services.isEmpty else { return }
        await arrivals.refresh(now: app.now) { try await app.arrivals(of: favorites.services) }
    }
}
