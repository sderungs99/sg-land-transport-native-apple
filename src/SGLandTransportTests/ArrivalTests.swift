import Foundation
import Testing
@testable import SGLandTransport

struct ArrivalTests {
    private let now = Date(timeIntervalSince1970: 1_798_523_467)

    @Test(arguments: [
        (-90, Countdown.arriving), (0, .arriving), (59, .arriving), (60, .minutes(1)), (119, .minutes(1)), (120, .minutes(2)),
    ])
    func countdownRoundsDown(seconds: Int, expected: Countdown) {
        #expect(Countdown(to: now.addingTimeInterval(TimeInterval(seconds)), from: now) == expected)
    }

    @Test func missingFieldsDoNotFailTheStop() throws {
        let bus = #"{"DestinationCode":"84009","EstimatedArrival":null,"VisitNumber":"0"}"#
        let row = try JSONDecoder().decode(ArrivalResponseRow.self, from: Data(#"{"ServiceNo":"7","NextBus":\#(bus),"NextBus2":{},"NextBus3":{}}"#.utf8))
        let arrivals = row.arrivals { _ in nil }
        #expect(arrivals.status == .operating(.init(stopCode: "84009", stopName: nil, visit: 1), buses: [nil, nil, nil]))
    }

    @Test func readsEveryLoadThatTheGuideLists() throws {
        for (code, load) in [("SEA", ServiceArrivals.Load.seats), ("SDA", .standing), ("LSD", .limitedStanding)] {
            let row = try decode(service("7", load: code))
            let arrivals = row.arrivals { _ in nil }
            guard case .operating(_, let buses) = arrivals.status else { Issue.record("Not operating"); return }
            #expect(buses.map { $0?.load } == [load, nil, nil])
        }
    }

    @Test func missingBusesStayMissing() throws {
        let arrivals = try decode(service("7")).arrivals { $0 == "17009" ? "Clementi Int" : nil }
        guard case .operating(let heading, let buses) = arrivals.status else { Issue.record("Not operating"); return }
        #expect(heading.stopName == "Clementi Int")
        #expect(buses.map { $0 != nil } == [true, false, false])
    }

    @Test func scheduledServicesWithoutBusesAreNotInOperation() throws {
        // 99 is not scheduled here, so the response is as long as the schedule. The Flutter app then misses 14.
        let rows = try [service("99"), service("7A")].map(decode)
        let board = ServiceArrivals.board(rows: rows, scheduled: ["7A", "14"]) { _ in nil }
        #expect(board.map(\.service) == ["7A", "14", "99"])
        #expect(board[1].status == .notInOperation)
    }

    @Test func aServiceWithTwoHeadingsAppearsTwice() throws {
        let rows = try [service("123", to: "14539"), service("123", to: "10009")].map(decode)
        let board = ServiceArrivals.board(rows: rows, scheduled: ["123"]) { _ in nil }
        #expect(board.map(\.heading?.stopCode) == ["10009", "14539"])
        #expect(Set(board.map(\.id)).count == 2)
    }

    @Test func servicesSortByNumber() {
        #expect(["NR7", "106", "7A", "14", "CT", "7"].sorted(by: ServiceArrivals.inServiceOrder) == ["7", "7A", "NR7", "14", "106", "CT"])
    }

    private func decode(_ json: String) throws -> ArrivalResponseRow {
        try JSONDecoder().decode(ArrivalResponseRow.self, from: Data(json.utf8))
    }

    /// A response with one bus, and empty strings for the other two, as DataMall sends it.
    private func service(_ number: String, to destination: String = "17009", load: String = "SEA") -> String {
        func bus(_ destination: String, _ arrival: String, _ load: String, _ visit: String) -> String {
            #"{"DestinationCode":"\#(destination)","EstimatedArrival":"\#(arrival)","Load":"\#(load)","VisitNumber":"\#(visit)"}"#
        }
        let none = bus("", "", "", "")
        return #"{"ServiceNo":"\#(number)","NextBus":\#(bus(destination, "2026-12-29T13:56:18+08:00", load, "1")),"NextBus2":\#(none),"NextBus3":\#(none)}"#
    }
}
