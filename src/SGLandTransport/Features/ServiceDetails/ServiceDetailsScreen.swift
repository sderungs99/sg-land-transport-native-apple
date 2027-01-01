import SwiftUI

/// The service and the rest of its route, seen from one stop.
struct ServiceDetailsScreen: View {
    let service: String
    let trip: Trip?
    let now: () -> Date
    let openStop: (BusStop) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let trip {
                    List {
                        ServiceSummary(number: service, trip: trip)
                        if let frequency = trip.service?.frequency { FrequencySection(frequency: frequency, now: now) }
                        RouteSection(trip: trip) { stop in
                            dismiss()
                            openStop(stop)
                        }
                    }
                } else {
                    ContentUnavailableView("No Route Information", systemImage: "bus", description: Text("LTA has not published a route for this service."))
                }
            }
            .navigationTitle("Bus \(service) Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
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
