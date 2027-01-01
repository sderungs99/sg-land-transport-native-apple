import SwiftUI

struct FavoritesScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(Favorites.self) private var favorites
    @Environment(UserLocation.self) private var location
    @State private var opened = OpenedDetail()
    @State private var arrivals = LiveData<[String: [ServiceArrivals]]>()

    var body: some View {
        DetailSplitView(opened: $opened) {
            content
                .cityHeader()
                .navigationTitle("Favorite Buses")
                .toolbar { AboutMenu() }
                .whileVisible(isPaused: opened.sheet != nil) { await location.follow() }
                .whileVisible(isPaused: favorites.services.isEmpty || opened.sheet != nil) { await poll { await refresh() } }
        } placeholder: {
            ContentUnavailableView("No Bus Selected", systemImage: "bus")
        }
    }

    /// One list with or without favorites. A second one would restart the skyline when the last favorite is removed.
    private var content: some View {
        SelectionList(selection: $opened.column) {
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
                                let row = ArrivalRow(stop: group.stop, arrivals: service, now: arrivals.checkedAt) { opened.root = .bus($0) }
                                if let heading = service.heading {
                                    row
                                        .tag(ServiceSelection(service: service.service, stop: group.stop, heading: heading))
                                        .selectionDisabled(opened.isCompact)
                                } else {
                                    row.selectionDisabled()
                                }
                            }
                        } header: {
                            BusStopRow(stop: group.stop, metres: group.metres)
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
