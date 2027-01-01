import Foundation
import Testing
@testable import SGLandTransport

struct BusQueueTests {
    private let start = Date(timeIntervalSince1970: 1_798_523_467)

    @Test func aTickKeepsEveryBus() {
        var queue = queue(3, 15, 41)
        queue.update(to: buses(3, 15, 41), now: minute(1))
        #expect(queue.slots.map(\.id) == [0, 1, 2])
        #expect(queue.slots.map(\.bus) == buses(3, 15, 41))
        #expect(queue.now == minute(1))
    }

    @Test func aDepartureMovesTheOthersForward() {
        var queue = queue(3, 15, 41)
        queue.update(to: buses(15, 41, 60), now: minute(3))
        #expect(queue.slots.map(\.id) == [1, 2, 3])
        #expect(queue.slots.map(\.bus) == buses(15, 41, 60))
    }

    @Test func theOthersMayBeReestimatedWhenABusLeaves() {
        var queue = queue(0, 5, 12)
        queue.update(to: buses(7, 13, 22), now: start)
        #expect(queue.slots.map(\.id) == [1, 2, 3])
    }

    @Test func repeatingAnUpdateChangesNothing() {
        var queue = queue(3, 15, 41)
        queue.update(to: buses(15, 41, 60), now: minute(15))
        let updated = queue
        queue.update(to: buses(15, 41, 60), now: minute(15))
        #expect(queue == updated)
    }

    @Test func aBusThatWasNotDueHasNotLeft() {
        // It is now closer to the second bus than to its own old time.
        var queue = queue(3, 15, nil)
        queue.update(to: buses(14, nil, nil), now: minute(1))
        #expect(queue.slots.map(\.id) == [0, 1, 2])
    }

    @Test func aDelayIsNotADeparture() {
        // The first bus was due, and is now closer to the second one than to its own old time.
        var queue = queue(0, 5, 12)
        queue.update(to: buses(3, 5, 12), now: start)
        #expect(queue.slots.map(\.id) == [0, 1, 2])
    }

    @Test func twoBusesLeaveDuringALongGap() {
        var queue = queue(3, 15, 41)
        queue.update(to: buses(40, 60, 75), now: minute(20))
        #expect(queue.slots.map(\.id) == [2, 3, 4])
    }

    @Test func missingBusesMoveForwardToo() {
        var queue = queue(3, 15, nil)
        queue.update(to: buses(15, nil, nil), now: minute(3))
        #expect(queue.slots.map(\.id) == [1, 2, 3])
        #expect(queue.slots.map(\.bus) == buses(15, nil, nil))

        var unknownFirst = self.queue(nil, 15, 41)
        unknownFirst.update(to: buses(15, 41, 60), now: minute(3))
        #expect(unknownFirst.slots.map(\.id) == [1, 2, 3])
    }

    @Test func aMissingBusGetsItsTimeInPlace() {
        var queue = queue(3, 15, nil)
        queue.update(to: buses(3, 15, 41), now: minute(1))
        #expect(queue.slots.map(\.id) == [0, 1, 2])

        var unknown = self.queue(nil, nil, nil)
        unknown.update(to: buses(3, 15, 41), now: minute(1))
        #expect(unknown.slots.map(\.id) == [0, 1, 2])
    }

    @Test func nothingMovesWhenEveryBusIsMissing() {
        var queue = queue(3, 15, 41)
        queue.update(to: buses(nil, nil, nil), now: minute(20))
        #expect(queue.slots.map(\.id) == [0, 1, 2])
        #expect(queue.slots.map(\.bus) == buses(nil, nil, nil))
    }

    private func minute(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

    private func bus(_ minutes: Double) -> ServiceArrivals.Bus? { .init(arrival: minute(minutes), load: .seats) }

    /// Buses by the minute they arrive in, counted from the start.
    private func buses(_ minutes: Double?...) -> [ServiceArrivals.Bus?] { minutes.map { $0.flatMap(bus) } }

    private func queue(_ minutes: Double?...) -> BusQueue { BusQueue(minutes.map { $0.flatMap(bus) }, now: start) }
}
