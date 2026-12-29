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

    @ViewBuilder private var content: some View {
        if favorites.services.isEmpty {
            List {
                CityHeaderSection()
                ContentUnavailableView(
                    "No Favorites", systemImage: "heart",
                    description: Text("Tap the favorites icon on any bus arrival to add a bus to your favorites")
                )
                .asListMessage()
            }
        } else {
            LiveList(data: arrivals, refresh: refresh) {
                CityHeaderSection()
            } rows: { board in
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

    private func refresh() async {
        await arrivals.refresh(now: app.now) { try await app.arrivals(of: favorites.services) }
    }
}
