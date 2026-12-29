import SwiftUI

/// The service and the rest of its route, seen from one stop.
struct ServiceDetailsScreen: View {
    let service: String
    let trip: Trip?
    let openStop: (BusStop) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let trip {
                    List {
                        if let service = trip.service { ServiceFacts(service: service) }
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

private struct ServiceFacts: View {
    let service: BusService

    var body: some View {
        Section {
            LabeledContent("Operator") { Text(service.operatorCode).foregroundStyle(.detail) }
            LabeledContent("Category") { Text(service.category).foregroundStyle(.detail) }
        }
        Section {
            LabeledContent("From 06:30 to 08:30") { frequency(service.frequency.morningPeak) }
            LabeledContent("From 08:31 to 16:59") { frequency(service.frequency.daytime) }
            LabeledContent("From 17:00 to 19:00") { frequency(service.frequency.eveningPeak) }
            LabeledContent("After 19:00") { frequency(service.frequency.night) }
        } header: {
            Text("Frequency").foregroundStyle(.detail)
        }
    }

    /// DataMall sends "-" when the service does not run in that period.
    private func frequency(_ minutes: String) -> some View {
        (minutes.contains(where: \.isNumber) ? Text("\(minutes) mins") : Text("n/a")).foregroundStyle(.detail)
    }
}

private struct RouteSection: View {
    let trip: Trip
    let open: (BusStop) -> Void

    var body: some View {
        Section {
            if trip.previousStops > 0 {
                Text("^[\(trip.previousStops) previous stop](inflect: true)").foregroundStyle(.detail)
            }
            // A loop service can call at the same stop twice, so the position is the identity.
            ForEach(Array(trip.stops.enumerated()), id: \.offset) { _, stop in
                Button { open(stop) } label: {
                    BusStopRow(stop: stop)
                }
                .tint(.primary)
            }
        } header: {
            Text("Route").foregroundStyle(.detail)
        }
    }
}
