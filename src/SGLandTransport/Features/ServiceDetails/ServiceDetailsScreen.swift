import SwiftUI

/// The service and the rest of its route, seen from one stop.
struct ServiceDetailsScreen: View {
    let selection: ServiceSelection
    let openStop: (BusStop) -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        Group {
            if let trip = app.network.trip(of: selection.service, from: selection.stop.code, heading: selection.heading) {
                List {
                    ServiceSummary(number: selection.service, trip: trip)
                    if let frequency = trip.service?.frequency { FrequencySection(frequency: frequency, now: app.now) }
                    RouteSection(trip: trip, open: openStop)
                }
            } else {
                ContentUnavailableView("No Route Information", systemImage: "bus", description: Text("LTA has not published a route for this service."))
            }
        }
        .navigationTitle("Bus \(selection.service) Details")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Starts like the service's row on the arrivals screen.
private struct ServiceSummary: View {
    let number: String
    let trip: Trip

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            title
            if let service = trip.service {
                Text("\(service.operatorName) · \(service.categoryName)").font(.subheadline).foregroundStyle(.detail)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var title: Text {
        let bus = Text(number).font(.title3.bold())
        guard let destination = trip.stops.last else { return bus }
        return Text("\(bus)  \(Text("to \(destination.name)").foregroundStyle(.detail))")
    }
}

private extension BusService {
    var operatorName: String {
        switch operatorCode {
        case "SBST": "SBS Transit"
        case "TTS": "Tower Transit"
        case "GAS": "Go-Ahead Singapore"
        default: operatorCode
        }
    }

    /// DataMall sends "CITY_LINK".
    var categoryName: String { category.replacing("_", with: " ").capitalized }
}
