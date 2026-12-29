import Foundation

/// The next buses of one service at one stop, in one direction.
nonisolated struct ServiceArrivals: Hashable, Identifiable, Sendable {
    let service: String
    let status: Status

    enum Status: Hashable, Sendable {
        /// Always three entries. A missing bus is `nil`.
        case operating(Heading, buses: [Bus?])
        case notInOperation
    }

    /// Where the next bus is going. A service can have two headings at the same stop.
    struct Heading: Hashable, Sendable {
        let stopCode: String
        let stopName: String?
        /// 2 when this is the second time the bus calls at the stop on the same trip.
        let visit: Int
    }

    struct Bus: Hashable, Sendable {
        let arrival: Date
        let load: Load?
    }

    enum Load: String, Sendable {
        case seats = "SEA"
        case standing = "SDA"
        case limitedStanding = "LSD"
    }

    struct ID: Hashable, Sendable {
        let service: String
        let heading: Heading?
    }

    var id: ID { ID(service: service, heading: heading) }

    var heading: Heading? {
        if case .operating(let heading, _) = status { heading } else { nil }
    }

    /// DataMall only returns services with a bus on the road. The scheduled ones that are missing are not in operation.
    static func board(rows: [ArrivalResponseRow], scheduled: Set<String>, stopName: (String) -> String?) -> [ServiceArrivals] {
        let idle = scheduled.subtracting(rows.map(\.ServiceNo))
        let all = rows.map { $0.arrivals(stopName: stopName) } + idle.map { ServiceArrivals(service: $0, status: .notInOperation) }
        return all.sorted { a, b in
            a.service == b.service
                ? (a.heading?.stopCode ?? "", a.heading?.visit ?? 0) < (b.heading?.stopCode ?? "", b.heading?.visit ?? 0)
                : inServiceOrder(a.service, b.service)
        }
    }

    /// Services by number, so 7, 7A, 14, 106, NR7.
    static func inServiceOrder(_ a: String, _ b: String) -> Bool {
        func digits(_ service: String) -> Int { Int(service.filter(\.isNumber)) ?? .max }
        let (first, second) = (digits(a), digits(b))
        return first == second ? a.compare(b, options: .numeric) == .orderedAscending : first < second
    }
}

nonisolated enum Countdown: Hashable, Sendable {
    case arriving
    case minutes(Int)

    /// Rounds down to whole minutes, as the DataMall guide asks. Anything under a minute, or late, is arriving.
    init(to arrival: Date, from now: Date) {
        let seconds = Int(arrival.timeIntervalSince1970.rounded(.down) - now.timeIntervalSince1970.rounded(.down))
        self = seconds < 60 ? .arriving : .minutes(seconds / 60)
    }
}
