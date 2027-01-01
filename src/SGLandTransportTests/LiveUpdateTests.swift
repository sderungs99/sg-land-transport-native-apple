import Foundation
import Synchronization
import Testing
@testable import SGLandTransport

@MainActor
struct LiveUpdateTests {
    @Test func pollsEveryTwentySeconds() async {
        let clock = RecordingClock()
        var count = 0
        let task = Task { @MainActor in
            await poll(clock: clock) {
                count += 1
                if count == 3 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        await task.value
        #expect(count == 3)
        #expect(clock.sleeps.withLock { $0 } == [.seconds(20), .seconds(20), .seconds(20)])
    }

    @Test func aFailedRefreshKeepsTheLastArrivals() async {
        let data = LiveData<Int>()
        await data.refresh(now: { Date(timeIntervalSince1970: 1) }) { throw DataMallError.connection(.notConnectedToInternet) }
        #expect(data.value == nil)
        #expect(data.failure == "No Internet connectivity")

        await data.refresh(now: { Date(timeIntervalSince1970: 2) }) { 7 }
        #expect(data.failure == nil)

        await data.refresh(now: { Date(timeIntervalSince1970: 3) }) { throw DataMallError.status(500) }
        #expect(data.value == 7)
        #expect(data.failure == "Internal server error")
        #expect(data.loadedAt == Date(timeIntervalSince1970: 2))
        #expect(data.checkedAt == Date(timeIntervalSince1970: 3))
    }

    @Test func leavingTheScreenIsNotAnError() async {
        let data = LiveData<Int>()
        await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            await data.refresh(now: { .now }) { throw URLError(.cancelled) }
        }.value
        #expect(data.failure == nil)
    }

    @Test(arguments: [Result<Int, DataMallError>.success(1), .failure(.status(500))])
    func anOlderRefreshNeverOverridesANewerOne(older: Result<Int, DataMallError>) async {
        let data = LiveData<Int>()
        await data.refresh(now: { Date(timeIntervalSince1970: 3) }) {
            // The newer refresh starts and loads while this one waits for its answer.
            await data.refresh(now: { Date(timeIntervalSince1970: 2) }) { 2 }
            return try older.get()
        }
        #expect(data.value == 2)
        #expect(data.failure == nil)
        #expect(data.loadedAt == Date(timeIntervalSince1970: 2))
    }

    @Test func positionFollowsMovesOfFiveMetres() async {
        let start = Coordinate(latitude: 1.3, longitude: 103.8)
        let metre = 1 / 111_195.0
        let location = UserLocation { .init { stream in
            stream.yield(.at(start))
            stream.yield(.at(Coordinate(latitude: 1.3 + 4 * metre, longitude: 103.8)))
            stream.finish()
        } }
        await location.follow()
        #expect(location.position == start)

        let further = Coordinate(latitude: 1.3 + 6 * metre, longitude: 103.8)
        let moved = UserLocation { .init { stream in
            stream.yield(.at(start))
            stream.yield(.at(further))
            stream.finish()
        } }
        await moved.follow()
        #expect(moved.position == further)
    }

    @Test func aLostSignalKeepsTheLastPosition() async {
        let here = Coordinate(latitude: 1.3, longitude: 103.8)
        func state(after updates: [UserLocation.State]) async -> UserLocation.State {
            let location = UserLocation { .init { stream in
                updates.forEach { stream.yield($0) }
                stream.finish()
            } }
            await location.follow()
            return location.state
        }
        #expect(await state(after: [.notFound]) == .notFound)
        #expect(await state(after: [.notFound, .at(here)]) == .at(here))
        #expect(await state(after: [.at(here), .notFound]) == .at(here))
    }

    @Test func locationStopsWithTheScreen() async {
        await confirmation { stopped in
            let started = AsyncStream<Void>.makeStream()
            let location = UserLocation { .init { stream in
                stream.onTermination = { _ in stopped() }
                started.continuation.finish()
            } }
            let task = Task { await location.follow() }
            for await _ in started.stream {}
            task.cancel()
            await task.value
        }
    }
}

/// Records how long it was asked to sleep and returns at once.
private final class RecordingClock: Clock, Sendable {
    let sleeps = Mutex<[Duration]>([])
    let now = ContinuousClock.now
    var minimumResolution: Duration { .zero }

    func sleep(until deadline: ContinuousClock.Instant, tolerance: Duration?) async throws {
        sleeps.withLock { $0.append(now.duration(to: deadline)) }
    }
}
