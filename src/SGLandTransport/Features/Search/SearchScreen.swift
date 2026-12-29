import SwiftUI

struct SearchScreen: View {
    @Environment(AppModel.self) private var app
    @State private var path: [BusStop] = []
    @State private var text = ""
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationStack(path: $path) {
            SearchResults(stops: app.network.stops(matching: text), text: text)
                .navigationTitle("Search")
                .navigationDestination(for: BusStop.self) { stop in
                    ArrivalsScreen(stop: stop) { path.append($0) }
                }
        }
        // The automatic place on iPad is a second search button, one tap further away than the field.
        .searchable(
            text: $text, placement: width == .regular ? .navigationBarDrawer(displayMode: .always) : .automatic, prompt: "Search for bus stops"
        )
        .autocorrectionDisabled()
    }
}

private struct SearchResults: View {
    let stops: [BusStop]
    let text: String

    var body: some View {
        if text.isEmpty {
            ContentUnavailableView("Search for bus stops", systemImage: "magnifyingglass", description: Text("Enter a name, road or bus stop code."))
        } else if stops.isEmpty {
            ContentUnavailableView.search(text: text)
        } else {
            List(stops) { stop in
                NavigationLink(value: stop) {
                    BusStopRow(stop: stop, highlight: text)
                }
            }
        }
    }
}
