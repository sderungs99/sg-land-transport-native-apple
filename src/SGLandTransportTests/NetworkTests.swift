import Foundation
import Synchronization
import Testing
@testable import SGLandTransport

struct NetworkTests {
    private let network = NetworkFiles().newest()

    @Test func nearbyStopsAreWithinTheRadiusAndSorted() {
        let nearby = network.stops(of: Coordinate(latitude: 1.29685, longitude: 103.853))
        #expect(!nearby.isEmpty)
        #expect(nearby.allSatisfy { $0.metres <= 500 })
        #expect(nearby.map(\.metres) == nearby.map(\.metres).sorted())
    }

    @Test func searchTreatsWildcardsAsText() {
        #expect(network.stops(matching: "%").isEmpty)
        #expect(network.stops(matching: "_").isEmpty)
        #expect(network.stops(matching: "bras basah").contains { $0.road.contains("Bras Basah") })
    }

    @Test func detailsForUnknownDestination() throws {
        // The service table lists the end of the full route. This 502 stops short of it, which makes the Flutter app show a RangeError.
        let trip = try #require(network.trip(of: "502", from: "22451", heading: .init(stopCode: "22199", stopName: nil, visit: 1)))
        #expect(trip.previousStops.count == 4)
        #expect(trip.stops.first?.code == "22451")
        #expect(trip.stops.last?.code == "22199")
        #expect(trip.service?.number == "502")

        // This stop is not in the reference data at all, so the trip runs to the end of the route.
        let unlisted = try #require(network.trip(of: "77", from: "02089", heading: .init(stopCode: "02099", stopName: nil, visit: 1)))
        #expect(unlisted.stops.first?.code == "02089")
    }

    @Test func aLoopServiceStartsAtTheRightVisit() throws {
        // 123M calls at 14389 twice on the way to 14009.
        let trips = try [1, 2].map { visit in
            try #require(network.trip(of: "123M", from: "14389", heading: .init(stopCode: "14009", stopName: nil, visit: visit)))
        }
        #expect(trips.map(\.previousStops.count) == [6, 19])
        #expect(trips.allSatisfy { $0.stops.first?.code == "14389" && $0.stops.last?.code == "14009" })
    }

    @Test func previousStopsRunFromTheStartOfTheRoute() throws {
        // 7 starts at Clementi Int and calls at Aft Bras Basah Stn Exit A just before Hotel Grand Pacific.
        let trip = try #require(network.trip(of: "7", from: "01012", heading: .init(stopCode: "84009", stopName: nil, visit: 1)))
        #expect(trip.previousStops.first?.code == "17009")
        #expect(trip.previousStops.last?.code == "04179")

        let first = try #require(network.trip(of: "7", from: "17009", heading: .init(stopCode: "84009", stopName: nil, visit: 1)))
        #expect(first.previousStops.isEmpty)
    }

    @Test func aLoopServiceDoesNotEndWhenItPassesItsTerminal() throws {
        // 293 starts at 75009, passes it as its 19th stop and ends there as its 41st.
        let trip = try #require(network.trip(of: "293", from: "75009", heading: .init(stopCode: "75009", stopName: nil, visit: 1)))
        #expect(trip.stops.count == 41)
    }

    @Test(arguments: [
        ("06:29", nil), ("06:30", .morningPeak), ("08:30", .morningPeak), ("08:31", .daytime), ("16:59", .daytime),
        ("17:00", .eveningPeak), ("19:00", .eveningPeak), ("19:01", .night), ("23:59", .night), ("00:00", nil),
    ] as [(String, BusService.Period?)])
    func periodInSingapore(time: String, period: BusService.Period?) throws {
        #expect(BusService.Period(at: try Date("2026-12-29T\(time):00+08:00", strategy: .iso8601)) == period)
    }

    @Test func readsPublishedFrequencies() {
        let frequency = BusService.Frequency(morningPeak: "09-12", daytime: "6-08", eveningPeak: "15", night: "-")
        #expect(BusService.Period.allCases.map(frequency.minutes) == [9...12, 6...8, 15...15, nil])
    }

    @Test(arguments: [
        ("Opp Bugis Stn Exit C", true), ("Eunos Stn/Int", true), ("Lot 1/Choa Chu Kang Stn", true), ("Hotel Grand Pacific", false),
        ("Raffles Instn", false), ("Bt Batok Fire Stn", false), ("Airport Police Stn", false), ("Aft Boon Lay Sub Stn", false),
        ("PUB Sub-Stn", false), ("Opp Caltex Stn", false),
    ])
    func trainStations(name: String, isAtTrainStation: Bool) {
        #expect(BusStop(code: "", road: "", name: name, latitude: 0, longitude: 0).isAtTrainStation == isAtTrainStation)
    }

    @Test func anOpenCopySurvivesItsFileBeingReplaced() async throws {
        let bundled = NetworkFiles().bundled
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let (file, newer) = (folder.appending(path: "a.sqlite"), folder.appending(path: "b.sqlite"))
        try FileManager.default.copyItem(at: bundled, to: file)
        try FileManager.default.copyItem(at: bundled, to: newer)

        let open = try NetworkDatabase(url: file)
        _ = try FileManager.default.replaceItemAt(file, withItemAt: newer)
        try await Task.sleep(for: .milliseconds(200)) // SQLite learns about the change from a file system event.
        #expect(open.counts().stops > 5_000)
    }

    @Test func anUnknownServiceHasNoTrip() {
        #expect(network.trip(of: "none", from: "01012", heading: .init(stopCode: "22199", stopName: nil, visit: 1)) == nil)
    }

    @Test func downloadsUntilAnEmptyPageAndReplacesTheOldCopy() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let files = NetworkFiles(downloaded: directory.appending(path: "Network.sqlite"))
        let server = PagedServer(rows: 2_501)

        let new = try await files.download(with: server.client, at: .distantFuture)
        #expect(new.counts() == (2_501, 2_501, 2_501))
        #expect(files.newest().counts().stops == 2_501)

        server.fail()
        await #expect(throws: DataMallError.self) { try await files.download(with: server.client, at: .distantFuture) }
        #expect(files.newest().counts().stops == 2_501, "A failed refresh must leave the last copy in place")
    }

    @Test @MainActor func refreshesAfterThirtyDays() async {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let files = NetworkFiles(downloaded: directory.appending(path: "Network.sqlite"))
        for (days, stops) in [(29.0, network.counts().stops), (31.0, 10)] {
            let app = AppModel(
                client: PagedServer(rows: 10).client, files: files, defaults: UserDefaults(suiteName: "NetworkTests")!,
                location: UserLocation { .init { $0.finish() } }, now: { [network] in network.downloadedAt + days * 86_400 }
            )
            await app.refreshNetworkIfOld()
            #expect(app.network.counts().stops == stops)
        }
    }

    @Test(arguments: [
        (DataMallError.status(400), "Bad request"), (.status(404), "The requested resource was not found"),
        (.status(500), "Internal server error"), (.status(503), "Oops something went wrong"),
        (.connection(.timedOut), "Connection timeout with API server"), (.connection(.notConnectedToInternet), "No Internet connectivity"),
    ])
    func errorMessages(error: DataMallError, message: String) {
        #expect(error.localizedDescription == message)
    }

    @Test func aBuildWithoutAKeySendsNoRequest() async {
        let client = DataMallClient(apiKey: "") { _ in
            Issue.record("Sent a request without a key")
            throw URLError(.badURL)
        }
        await #expect(throws: DataMallError.missingKey) { try await client.arrivals(atStop: "01012") }
    }
}

/// Answers like DataMall, 500 rows at a time.
private final class PagedServer: Sendable {
    let rows: Int
    private let isFailing = Mutex(false)

    init(rows: Int) { self.rows = rows }

    func fail() { isFailing.withLock { $0 = true } }

    var client: DataMallClient {
        DataMallClient(apiKey: "test") { [self] request in
            if isFailing.withLock({ $0 }) { throw URLError(.notConnectedToInternet) }
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems!
            let skip = Int(query.first { $0.name == "$skip" }!.value!)!
            let page = (skip..<max(skip, min(skip + 500, rows))).map { row in
                """
                {"BusStopCode":"\(row)","RoadName":"","Description":"","Latitude":1.3,"Longitude":103.8,
                 "ServiceNo":"\(row)","Operator":"","Category":"","OriginCode":"","DestinationCode":"","Direction":1,"StopSequence":1,
                 "AM_Peak_Freq":"","AM_Offpeak_Freq":"","PM_Peak_Freq":"","PM_Offpeak_Freq":""}
                """
            }
            let body = #"{"value":[\#(page.joined(separator: ","))]}"#
            return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
    }
}
