import CoreLocation
import Observation

@Observable
final class UserLocation {
    enum State: Equatable, Sendable {
        case searching
        case at(Coordinate)
        /// The device cannot tell where it is right now. A position can still follow.
        case notFound
        /// Location is off for the app or for the whole device.
        case unavailable
    }

    private(set) var state = State.searching

    @ObservationIgnored private let updates: () -> AsyncStream<State>

    init(updates: @escaping () -> AsyncStream<State> = UserLocation.coreLocationUpdates) {
        self.updates = updates
    }

    var position: Coordinate? {
        if case .at(let position) = state { position } else { nil }
    }

    /// Follows the user until the calling task is cancelled. Moves of less than 5 m are ignored, and a lost signal keeps the last position.
    func follow() async {
        for await update in updates() {
            if let old = position, case .at(let new) = update, old.distance(to: new) < 5 { continue }
            if position != nil, update == .notFound { continue }
            state = update
        }
    }

    /// Asks for permission if needed, then reports the last known position followed by live ones.
    nonisolated static func coreLocationUpdates() -> AsyncStream<State> {
        AsyncStream { continuation in
            let task = Task {
                let session = CLServiceSession(authorization: .whenInUse)
                defer { session.invalidate() }
                if let recent = CLLocationManager().location {
                    continuation.yield(.at(Coordinate(recent.coordinate)))
                }
                do {
                    for try await update in CLLocationUpdate.liveUpdates() {
                        if let location = update.location {
                            continuation.yield(.at(Coordinate(location.coordinate)))
                        } else if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
                            continuation.yield(.unavailable)
                        } else if update.locationUnavailable {
                            continuation.yield(.notFound)
                        }
                    }
                } catch {
                    continuation.yield(.unavailable)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

nonisolated private extension Coordinate {
    init(_ coordinate: CLLocationCoordinate2D) {
        self.init(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }
}
