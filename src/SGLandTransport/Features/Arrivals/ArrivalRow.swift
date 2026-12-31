import SwiftUI

struct ArrivalRow: View {
    let stop: BusStop
    let arrivals: ServiceArrivals
    let now: Date
    let showDetails: (ServiceSelection) -> Void

    var body: some View {
        HStack(alignment: .top) {
            if let heading = arrivals.heading {
                Button {
                    showDetails(ServiceSelection(service: arrivals.service, stop: stop, heading: heading))
                } label: {
                    ArrivalSummary(arrivals: arrivals, now: now).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows the route")
            } else {
                ArrivalSummary(arrivals: arrivals, now: now)
            }
            FavoriteButton(favorite: FavoriteService(stopCode: stop.code, service: arrivals.service))
        }
    }
}

private struct ArrivalSummary: View {
    let arrivals: ServiceArrivals
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { title }
                VStack(alignment: .leading) { title }
            }
            switch arrivals.status {
            case .operating(_, let buses): BusTimes(buses: buses, now: now)
            case .notInOperation: Text("Not In Operation").foregroundStyle(.detail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var title: some View {
        Text(arrivals.service).font(.title3.bold()).accessibilityLabel("Bus \(arrivals.service)")
        if let name = arrivals.heading?.stopName {
            Text("to \(name)").foregroundStyle(.detail)
        }
    }
}

private struct BusTimes: View {
    let buses: [ServiceArrivals.Bus?]
    let now: Date
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout {
            ForEach(buses.indices, id: \.self) { index in
                if index > 0 { Divider() }
                BusTime(bus: buses[index], now: now)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct BusTime: View {
    let bus: ServiceArrivals.Bus?
    let now: Date

    var body: some View {
        if let bus {
            let countdown = Countdown(to: bus.arrival, from: now)
            VStack(alignment: .leading, spacing: 6) {
                switch countdown {
                case .arriving: Text("Arr")
                case .minutes(let minutes): Text("\(minutes) min").monospacedDigit()
                }
                if let load = bus.load { LoadMeter(load: load) }
            }
            .accessibilityElement()
            .accessibilityLabel(bus.load.map { Text("\(countdown.spoken), \(Text($0.name))") } ?? countdown.spoken)
        } else {
            Text("n/a").foregroundStyle(.detail).accessibilityLabel("No estimate")
        }
    }
}

private extension Countdown {
    var spoken: Text {
        switch self {
        case .arriving: Text("Arriving")
        case .minutes(let minutes): Text("^[\(minutes) minute](inflect: true)")
        }
    }
}

struct FavoriteButton: View {
    let favorite: FavoriteService
    @Environment(Favorites.self) private var favorites

    var body: some View {
        let isFavorite = favorites.services.contains(favorite)
        Button {
            favorites.toggle(favorite)
        } label: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .imageScale(.large)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(isFavorite ? "Remove bus \(favorite.service) from favorites" : "Add bus \(favorite.service) to favorites")
    }
}
