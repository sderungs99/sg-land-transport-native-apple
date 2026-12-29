import SwiftUI

struct ArrivalsScreen: View {
    let stop: BusStop
    let openStop: (BusStop) -> Void

    @Environment(AppModel.self) private var app
    @State private var arrivals = LiveData<[ServiceArrivals]>()
    @State private var selection: ServiceSelection?

    var body: some View {
        LiveList(data: arrivals, refresh: refresh) {
        } rows: { services in
            if services.isEmpty {
                ContentUnavailableView("No Services", systemImage: "bus", description: Text("No bus services call at this stop."))
                    .asListMessage()
            } else {
                Section {
                    ForEach(services) { service in
                        ArrivalRow(stop: stop, arrivals: service, now: arrivals.checkedAt) { selection = $0 }
                    }
                } footer: {
                    LoadLegend()
                }
            }
        }
        .navigationTitle(stop.name)
        .navigationSubtitle("\(stop.code) | \(stop.road)")
        .navigationBarTitleDisplayMode(.inline)
        .serviceDetails($selection, openStop: openStop)
        .whileVisible(isPaused: selection != nil) { await poll { await refresh() } }
    }

    private func refresh() async {
        await arrivals.refresh(now: app.now) { try await app.arrivals(at: stop) }
    }
}
