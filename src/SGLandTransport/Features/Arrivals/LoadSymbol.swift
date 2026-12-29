import SwiftUI

/// Each load has its own symbol, so that colour is never the only difference.
struct LoadSymbol: View {
    let load: ServiceArrivals.Load

    var body: some View {
        Image(systemName: load.symbol)
            .foregroundStyle(load.color)
            .accessibilityHidden(true)
    }
}

struct LoadLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach([ServiceArrivals.Load.seats, .standing, .limitedStanding], id: \.self) { load in
                Label {
                    Text(load.name).foregroundStyle(.detail)
                } icon: {
                    LoadSymbol(load: load)
                }
            }
        }
    }
}

extension ServiceArrivals.Load {
    var name: LocalizedStringKey {
        switch self {
        case .seats: "Seats available"
        case .standing: "Standing available"
        case .limitedStanding: "Limited standing"
        }
    }

    var symbol: String {
        switch self {
        case .seats: "person"
        case .standing: "person.2"
        case .limitedStanding: "person.3.fill"
        }
    }

    var color: Color {
        switch self {
        case .seats: .green
        case .standing: .orange
        case .limitedStanding: .red
        }
    }
}
