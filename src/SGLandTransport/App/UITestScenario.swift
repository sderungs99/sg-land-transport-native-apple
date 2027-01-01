#if DEBUG
import Foundation

/// Lets UI tests run on recorded responses with a fixed clock and position. Not part of release builds.
struct UITestScenario: Codable {
    var now: Date
    /// Recorded v3/BusArrival responses by stop code. Other stops return no services.
    var arrivals: [String: String] = [:]
    /// The number of requests that fail before DataMall can be reached.
    var failures = 0
    /// Requests and the position never arrive.
    var isStuck = false
    /// `nil` uses Core Location.
    var position: [Double]?
    var isLocationOff = false
    var isLocationNotFound = false
    /// Values stored before launch, as the Flutter app would have left them. `nil` keeps what the last run stored.
    var stored: [String: [String]]?

    static let key = "UITEST_SCENARIO"

    static var current: UITestScenario? {
        ProcessInfo.processInfo.environment[key].flatMap { try? JSONDecoder().decode(Self.self, from: Data($0.utf8)) }
    }

    func makeApp() -> AppModel {
        let suite = "UITest"
        let defaults = UserDefaults(suiteName: suite)!
        if let stored {
            defaults.removePersistentDomain(forName: suite)
            stored.forEach { defaults.set($1, forKey: $0) }
        }
        let failures = FailureCount(failures)
        let client = DataMallClient(apiKey: "test") { [arrivals, isStuck] request in
            // Even the fastest answer takes a moment, in which the request can be cancelled.
            try await Task.sleep(for: isStuck ? .seconds(3600) : .milliseconds(100))
            if await failures.next() { throw URLError(.notConnectedToInternet) }
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems ?? []
            let stop = query.first { $0.name == "BusStopCode" }?.value ?? ""
            let body = arrivals[stop] ?? #"{"Services":[]}"#
            return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let location = isStuck ? UserLocation { .init { _ in } }
            : isLocationOff ? UserLocation { .init { $0.yield(.unavailable) } }
            : isLocationNotFound ? UserLocation { .init { $0.yield(.notFound) } }
            : position.map { position in
                UserLocation { .init { $0.yield(.at(Coordinate(latitude: position[0], longitude: position[1]))) } }
            } ?? UserLocation()
        let files = NetworkFiles(downloaded: .temporaryDirectory.appending(path: "none.sqlite"))
        return AppModel(client: client, files: files, defaults: defaults, location: location, now: { [now] in now })
    }
}

private actor FailureCount {
    private var remaining: Int
    init(_ count: Int) { remaining = count }
    func next() -> Bool {
        guard remaining > 0 else { return false }
        remaining -= 1
        return true
    }
}
#endif
