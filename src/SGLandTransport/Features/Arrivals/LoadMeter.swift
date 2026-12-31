import SwiftUI

/// Each load fills its own number of bars, so that colour is never the only difference.
struct LoadMeter: View {
    let load: ServiceArrivals.Load
    @ScaledMetric private var barWidth: CGFloat = 16
    @ScaledMetric private var barHeight: CGFloat = 5

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { bar in
                Capsule()
                    .fill(bar <= load.filledBars ? load.color : Color.primary.opacity(0.15))
                    .frame(maxWidth: barWidth)
                    .frame(height: barHeight)
            }
        }
        .accessibilityHidden(true)
    }
}

struct LoadLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach([ServiceArrivals.Load.seats, .standing, .limitedStanding], id: \.self) { load in
                HStack(spacing: 10) {
                    LoadMeter(load: load).layoutPriority(1)
                    Text(load.name).foregroundStyle(.detail)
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

    var filledBars: Int {
        switch self {
        case .seats: 1
        case .standing: 2
        case .limitedStanding: 3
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
