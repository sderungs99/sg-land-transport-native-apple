import SwiftUI

struct NearbyScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(UserLocation.self) private var location
    @State private var opened = OpenedDetail()

    var body: some View {
        let stops = location.position.map { app.network.stops(of: $0) } ?? []
        DetailSplitView(opened: $opened, suggestion: stops.first?.stop) {
            SelectionList(selection: $opened.stop) {
                switch location.state {
                case .searching:
                    ProgressView("Looking for nearby bus stops...").asListMessage()
                case .notFound:
                    ContentUnavailableView(
                        "Can't Find Your Location", systemImage: "location.magnifyingglass",
                        description: Text("Nearby bus stops appear as soon as your location is known.")
                    )
                    .asListMessage()
                case .unavailable:
                    LocationUnavailableView().asListMessage()
                case .at:
                    NearbyStops(stops: stops)
                }
            }
            .cityHeader()
            .navigationTitle("Nearby Stops")
            .toolbar { AboutMenu() }
            .whileVisible { await location.follow() }
        } placeholder: {
            ContentUnavailableView("No Bus Stop Selected", systemImage: "bus")
        }
    }
}

private struct NearbyStops: View {
    let stops: [NearbyStop]

    var body: some View {
        if stops.isEmpty {
            ContentUnavailableView(
                "No Bus Stops Nearby", systemImage: "mappin.slash", description: Text("There are no bus stops within 500 m of you.")
            )
            .asListMessage()
        } else {
            Section {
                ForEach(stops) { nearby in
                    NavigationLink(value: nearby.stop) {
                        BusStopRow(stop: nearby.stop, metres: nearby.metres)
                    }
                }
            }
        }
    }
}

private struct LocationUnavailableView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        ContentUnavailableView {
            Label("Location Is Off", systemImage: "location.slash")
        } description: {
            Text("Turning on location allows us to show you nearby bus stops")
        } actions: {
            Button("Open Settings") {
                if let settings = URL(string: UIApplication.openSettingsURLString) { openURL(settings) }
            }
        }
    }
}
