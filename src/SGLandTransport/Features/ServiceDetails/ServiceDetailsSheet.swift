import SwiftUI

/// The service whose details are open.
struct ServiceSelection: Hashable, Identifiable {
    let service: String
    let stop: BusStop
    let heading: ServiceArrivals.Heading

    var id: Self { self }
}

extension View {
    /// Shows the details of the selected service. Choosing a stop on its route closes them.
    func serviceDetails(_ selection: Binding<ServiceSelection?>, openStop: @escaping (BusStop) -> Void) -> some View {
        modifier(ServiceDetailsSheet(selection: selection, openStop: openStop))
    }
}

private struct ServiceDetailsSheet: ViewModifier {
    @Environment(AppModel.self) private var app
    @Binding var selection: ServiceSelection?
    let openStop: (BusStop) -> Void

    func body(content: Content) -> some View {
        content.sheet(item: $selection) { selected in
            ServiceDetailsScreen(
                service: selected.service,
                trip: app.network.trip(of: selected.service, from: selected.stop.code, heading: selected.heading),
                now: app.now,
                openStop: openStop
            )
        }
    }
}
