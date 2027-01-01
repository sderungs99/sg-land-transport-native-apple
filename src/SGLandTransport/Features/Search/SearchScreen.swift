import SwiftUI

struct SearchScreen: View {
    @Environment(AppModel.self) private var app
    @State private var opened = OpenedDetail()
    @State private var text = ""
    @FocusState private var isTyping: Bool
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        DetailSplitView(opened: $opened) {
            SearchResults(stops: app.network.stops(matching: text), text: text, selection: $opened.stop)
                .navigationTitle("Search")
        } placeholder: {
            ContentUnavailableView("No Bus Stop Selected", systemImage: "bus")
        }
        // The automatic place on iPad is a second search button, one tap further away than the field.
        .searchable(
            text: $text, placement: width == .regular ? .navigationBarDrawer(displayMode: .always) : .automatic, prompt: "Search for bus stops"
        )
        .searchFocused($isTyping)
        .autocorrectionDisabled()
        // The keyboard would cover half of the arrivals next to the results.
        .onChange(of: opened.stop) { if width == .regular { isTyping = false } }
    }
}

private struct SearchResults: View {
    let stops: [BusStop]
    let text: String
    @Binding var selection: BusStop?

    var body: some View {
        if text.isEmpty {
            ContentUnavailableView("Search for bus stops", systemImage: "magnifyingglass", description: Text("Enter a name, road or bus stop code."))
        } else if stops.isEmpty {
            ContentUnavailableView.search(text: text)
        } else {
            SelectionList(selection: $selection) {
                ForEach(stops) { stop in
                    NavigationLink(value: stop) {
                        BusStopRow(stop: stop, highlight: text)
                    }
                }
            }
        }
    }
}
