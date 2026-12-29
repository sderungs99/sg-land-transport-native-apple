import Foundation

/// Decides when to ask for a review: 7 days or more after the first launch, on the 10th launch or later. Asking starts the count again.
struct ReviewPrompt {
    let defaults: UserDefaults

    static let firstLaunchKey = "firstLaunch"
    static let launchCountKey = "launchCount"

    /// Call once per launch.
    func shouldAsk(now: Date) -> Bool {
        let first = defaults.object(forKey: Self.firstLaunchKey) as? Date ?? now
        let count = defaults.integer(forKey: Self.launchCountKey) + 1
        let isDue = now > first.addingTimeInterval(7 * 24 * 60 * 60) && count >= 10
        defaults.set(isDue ? now : first, forKey: Self.firstLaunchKey)
        defaults.set(isDue ? 0 : count, forKey: Self.launchCountKey)
        return isDue
    }
}
