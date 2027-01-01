import Observation
import SwiftUI

/// The result of a request that is repeated while a screen is visible. A failed refresh keeps the last good value.
@Observable
final class LiveData<Value> {
    private(set) var value: Value?
    /// When `value` was loaded.
    private(set) var loadedAt: Date?
    /// Why the latest refresh failed, or `nil` if it worked.
    private(set) var failure: String?
    /// The time of the latest refresh, successful or not. Countdowns are measured from here.
    private(set) var checkedAt = Date.distantPast

    /// Refreshes can overlap, and their answers can arrive in any order. Each one gets a number when it starts.
    @ObservationIgnored private var started = 0
    /// The refresh that loaded `value`.
    @ObservationIgnored private var shown = 0

    func refresh(now: () -> Date, _ load: () async throws -> Value) async {
        started += 1
        let number = started
        do {
            let new = try await load()
            // A newer refresh has loaded meanwhile. Its value stays.
            guard number > shown else { return }
            shown = number
            value = new
            loadedAt = now()
            failure = nil
        } catch {
            // Leaving the screen cancels the request. That is not a failure to report, and neither is one older than `value`.
            guard !Task.isCancelled, number > shown else { return }
            failure = error.localizedDescription
        }
        checkedAt = now()
    }
}

/// How often arrivals are fetched while they are on screen.
nonisolated let arrivalRefreshInterval = Duration.seconds(20)

/// Runs the action at once and then after every interval, until the task is cancelled.
func poll(every interval: Duration = arrivalRefreshInterval, clock: some Clock<Duration> = ContinuousClock(), _ action: () async -> Void) async {
    while !Task.isCancelled {
        await action()
        do { try await clock.sleep(for: interval) } catch { return }
    }
}

extension EnvironmentValues {
    /// SwiftUI starts the tasks of a hidden tab again when its split view collapses or expands, so they need to know.
    @Entry var isTabSelected = true
}

extension View {
    /// Runs the action while the view is visible, the app is in the foreground and `isPaused` is false.
    func whileVisible(isPaused: Bool = false, _ action: @escaping () async -> Void) -> some View {
        modifier(WhileVisible(isPaused: isPaused, action: action))
    }
}

private struct WhileVisible: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isTabSelected) private var isTabSelected
    let isPaused: Bool
    let action: () async -> Void

    func body(content: Content) -> some View {
        let isRunning = scenePhase != .background && isTabSelected && !isPaused
        content.task(id: isRunning) {
            if isRunning { await action() }
        }
    }
}
