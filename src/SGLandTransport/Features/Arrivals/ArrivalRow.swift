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
        .foregroundStyle(Color.primary)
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
    /// What is on screen. It follows `buses` and `now`, so that times and ids change together in one animation.
    @State private var queue: BusQueue
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(buses: [ServiceArrivals.Bus?], now: Date) {
        self.buses = buses
        self.now = now
        queue = BusQueue(buses, now: now)
    }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout {
            // With Reduce Motion, each place keeps its view. The times then fade where they are and none slides forward.
            ForEach(queue.slots.enumerated(), id: reduceMotion ? \.offset : \.element.id) { index, slot in
                if index > 0 { Divider() }
                BusTime(bus: slot.bus, now: queue.now)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .geometryGroup() // Keeps rolling digits beside their "min" while the time slides.
                    // A bus that has left is gone before the next one slides into its place.
                    .transition(.asymmetric(insertion: .opacity, removal: .opacity.animation(.easeOut(duration: 0.1))))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: buses) { updateQueue() }
        .onChange(of: now) { updateQueue() }
    }

    private func updateQueue() {
        withAnimation { queue.update(to: buses, now: now) }
    }
}

private struct BusTime: View {
    let bus: ServiceArrivals.Bus?
    let now: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let bus {
            let countdown = Countdown(to: bus.arrival, from: now)
            VStack(alignment: .leading, spacing: 6) {
                countdown.written
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .opacity : .numericText(countsDown: true))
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
    var written: Text {
        switch self {
        case .arriving: Text("Arr")
        case .minutes(let minutes): Text("\(minutes) min")
        }
    }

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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How often this button has added the favorite. A removal, or a change on another screen, gives no bounce and no haptic.
    @State private var additions = 0

    var body: some View {
        let isFavorite = favorites.services.contains(favorite)
        Button {
            withAnimation { favorites.toggle(favorite) }
            if !isFavorite { additions += 1 }
        } label: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .contentTransition(.symbolEffect(.replace))
                .symbolEffectsRemoved(reduceMotion)
                .symbolEffect(.bounce, value: additions)
                .imageScale(.large)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .sensoryFeedback(.impact(weight: .light), trigger: additions)
        .accessibilityLabel(isFavorite ? "Remove bus \(favorite.service) from favorites" : "Add bus \(favorite.service) to favorites")
    }
}
