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
    @Binding var selection: ServiceSelection?
    let openStop: (BusStop) -> Void

    func body(content: Content) -> some View {
        content.sheet(item: $selection) { selected in
            NavigationStack {
                ServiceDetailsScreen(selection: selected) { stop in
                    selection = nil
                    openStop(stop)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { selection = nil }
                    }
                }
            }
        }
    }
}
