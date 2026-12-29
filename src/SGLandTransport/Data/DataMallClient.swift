import Foundation

/// The LTA DataMall endpoints that the app uses.
nonisolated struct DataMallClient: Sendable {
    static let pageSize = 500

    let load: @Sendable (URLRequest) async throws -> (Data, URLResponse)
    let apiKey: String

    init(
        apiKey: String = bundledKey,
        load: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse) = { try await URLSession.shared.data(for: $0) }
    ) {
        self.apiKey = apiKey
        self.load = load
    }

    /// The build phase in bundle-key.sh writes this file. It is empty when the Mac has no key.
    private static var bundledKey: String {
        Bundle.main.url(forResource: "DataMallKey", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }

    func stops(skip: Int) async throws -> [BusStop] {
        try await page(of: StopRow.self, at: "BusStops", skip: skip).map(\.stop)
    }

    func services(skip: Int) async throws -> [BusService] {
        try await page(of: ServiceRow.self, at: "BusServices", skip: skip).map(\.service)
    }

    func routeCalls(skip: Int) async throws -> [RouteCall] {
        try await page(of: RouteRow.self, at: "BusRoutes", skip: skip).map(\.call)
    }

    /// Only services with buses on the road are in the response.
    func arrivals(atStop code: String, service: String? = nil) async throws -> [ArrivalResponseRow] {
        var query = [URLQueryItem(name: "BusStopCode", value: code)]
        if let service { query.append(URLQueryItem(name: "ServiceNo", value: service)) }
        return try await get("v3/BusArrival", query: query, as: ArrivalsResponse.self).Services
    }

    private func page<Row: Decodable>(of _: Row.Type, at path: String, skip: Int) async throws -> [Row] {
        try await get(path, query: [URLQueryItem(name: "$skip", value: String(skip))], as: Page<Row>.self).value
    }

    private func get<Response: Decodable>(_ path: String, query: [URLQueryItem], as _: Response.Type) async throws -> Response {
        guard !apiKey.isEmpty else { throw DataMallError.missingKey }
        let base = URL(string: "https://datamall2.mytransport.sg/ltaodataservice")!
        var request = URLRequest(url: base.appending(path: path).appending(queryItems: query), timeoutInterval: 20)
        request.setValue(apiKey, forHTTPHeaderField: "AccountKey")
        do {
            let (data, response) = try await load(request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else { throw DataMallError.status(status) }
            return try JSONDecoder().decode(Response.self, from: data)
        } catch let error as URLError where error.code != .cancelled {
            throw DataMallError.connection(error.code)
        }
    }
}

nonisolated enum DataMallError: LocalizedError, Equatable {
    case missingKey
    case status(Int)
    case connection(URLError.Code)

    /// DataMall answers 500 when requests come too fast.
    var isTemporary: Bool {
        switch self {
        case .status(let code): code == 429 || code >= 500
        case .connection(let code): code == .timedOut || code == .networkConnectionLost
        case .missingKey: false
        }
    }

    var errorDescription: String? {
        switch self {
        case .missingKey: "This build has no LTA DataMall key"
        case .status(400): "Bad request"
        case .status(404): "The requested resource was not found"
        case .status(500): "Internal server error"
        case .status: "Oops something went wrong"
        case .connection(.timedOut): "Connection timeout with API server"
        case .connection(.serverCertificateUntrusted), .connection(.serverCertificateHasBadDate), .connection(.secureConnectionFailed):
            "Invalid certificate provided"
        case .connection: "No Internet connectivity"
        }
    }
}

// MARK: - Wire format

private nonisolated struct Page<Row: Decodable>: Decodable {
    let value: [Row]
}

private nonisolated struct StopRow: Decodable {
    let BusStopCode, RoadName, Description: String
    let Latitude, Longitude: Double

    var stop: BusStop {
        BusStop(code: BusStopCode, road: RoadName, name: Description, latitude: Latitude, longitude: Longitude)
    }
}

private nonisolated struct ServiceRow: Decodable {
    let ServiceNo, Operator, Category, OriginCode, DestinationCode: String
    let Direction: Int
    let AM_Peak_Freq, AM_Offpeak_Freq, PM_Peak_Freq, PM_Offpeak_Freq: String

    var service: BusService {
        BusService(
            number: ServiceNo, direction: Direction, operatorCode: Operator, category: Category,
            originCode: OriginCode, destinationCode: DestinationCode,
            frequency: .init(morningPeak: AM_Peak_Freq, daytime: AM_Offpeak_Freq, eveningPeak: PM_Peak_Freq, night: PM_Offpeak_Freq)
        )
    }
}

private nonisolated struct RouteRow: Decodable {
    let ServiceNo, BusStopCode: String
    let Direction, StopSequence: Int

    var call: RouteCall {
        RouteCall(service: ServiceNo, direction: Direction, sequence: StopSequence, stopCode: BusStopCode)
    }
}

private nonisolated struct ArrivalsResponse: Decodable {
    let Services: [ArrivalResponseRow]
}

nonisolated struct ArrivalResponseRow: Decodable, Sendable {
    let ServiceNo: String
    let NextBus, NextBus2, NextBus3: BusRow

    /// DataMall sends empty strings for a bus it does not know about. A missing value counts as empty, so that it cannot fail the whole stop.
    struct BusRow: Decodable, Sendable {
        var DestinationCode = "", EstimatedArrival = "", Load = "", VisitNumber = ""

        init(from decoder: any Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            DestinationCode = try values.decodeIfPresent(String.self, forKey: .DestinationCode) ?? ""
            EstimatedArrival = try values.decodeIfPresent(String.self, forKey: .EstimatedArrival) ?? ""
            Load = try values.decodeIfPresent(String.self, forKey: .Load) ?? ""
            VisitNumber = try values.decodeIfPresent(String.self, forKey: .VisitNumber) ?? ""
        }

        private enum CodingKeys: CodingKey { case DestinationCode, EstimatedArrival, Load, VisitNumber }

        var bus: ServiceArrivals.Bus? {
            guard let arrival = try? Date(EstimatedArrival, strategy: .iso8601) else { return nil }
            return ServiceArrivals.Bus(arrival: arrival, load: ServiceArrivals.Load(rawValue: Load))
        }
    }

    func arrivals(stopName: (String) -> String?) -> ServiceArrivals {
        let rows = [NextBus, NextBus2, NextBus3]
        guard let next = rows.first(where: { !$0.DestinationCode.isEmpty }) else {
            return ServiceArrivals(service: ServiceNo, status: .notInOperation)
        }
        let heading = ServiceArrivals.Heading(
            stopCode: next.DestinationCode, stopName: stopName(next.DestinationCode), visit: max(1, Int(next.VisitNumber) ?? 1)
        )
        return ServiceArrivals(service: ServiceNo, status: .operating(heading, buses: rows.map(\.bus)))
    }
}
