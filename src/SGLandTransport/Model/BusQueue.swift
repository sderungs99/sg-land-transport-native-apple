import Foundation

/// The next buses of a service as they change over time. DataMall gives buses no id, so this works out which ones have left.
nonisolated struct BusQueue: Equatable, Sendable {
    struct Slot: Equatable, Identifiable, Sendable {
        let id: Int
        let bus: ServiceArrivals.Bus?
    }

    private var buses: [ServiceArrivals.Bus?]
    /// Countdowns are measured from here.
    private(set) var now: Date
    /// How many buses have left since the start.
    private var departed = 0

    init(_ buses: [ServiceArrivals.Bus?], now: Date) {
        self.buses = buses
        self.now = now
    }

    /// A bus keeps its id while it moves to the front.
    var slots: [Slot] {
        buses.enumerated().map { Slot(id: departed + $0.offset, bus: $0.element) }
    }

    mutating func update(to new: [ServiceArrivals.Bus?], now: Date) {
        departed += departures(before: new, now: now)
        buses = new
        self.now = now
    }

    /// Only buses that were due can have left. Of those, as many have as makes the remaining arrivals fit the new ones best.
    private func departures(before new: [ServiceArrivals.Bus?], now: Date) -> Int {
        let due = buses.prefix { $0.map { Countdown(to: $0.arrival, from: now) == .arriving } ?? true }.count
        return (0...due).min { change(to: new, after: $0) < change(to: new, after: $1) } ?? 0
    }

    /// The mean change in arrival time if this many buses have left. The first bus alone cannot tell a late bus from the one behind it.
    private func change(to new: [ServiceArrivals.Bus?], after departures: Int) -> TimeInterval {
        let changes = zip(buses.dropFirst(departures), new).compactMap { old, new in
            if let old, let new { abs(new.arrival.timeIntervalSince(old.arrival)) } else { nil }
        }
        return changes.isEmpty ? .infinity : changes.reduce(0, +) / Double(changes.count)
    }
}
