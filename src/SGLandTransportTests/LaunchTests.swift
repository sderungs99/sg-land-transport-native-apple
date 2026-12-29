import SwiftUI
import Testing
@testable import SGLandTransport

@MainActor
final class LaunchTests {
    private let suite = "LaunchTests.\(UUID())"
    private let defaults: UserDefaults
    private let start = Date(timeIntervalSince1970: 1_798_523_467)

    init() { defaults = UserDefaults(suiteName: suite)! }
    deinit { UserDefaults.standard.removePersistentDomain(forName: suite) }

    private func launch(day: Double) -> Bool {
        ReviewPrompt(defaults: defaults).shouldAsk(now: start + day * 86_400)
    }

    @Test func reviewPromptNeedsTenLaunchesAndSevenDays() {
        #expect((1...12).map { _ in launch(day: 0) } == Array(repeating: false, count: 12))
        #expect(!launch(day: 7))
        #expect(launch(day: 7.01))
        #expect((1...9).map { _ in launch(day: 20) } == Array(repeating: false, count: 9))
        #expect(launch(day: 20))
    }

    @Test func reviewPromptWaitsForTheTenthLaunch() {
        #expect((0..<9).map { launch(day: Double($0) * 2) } == Array(repeating: false, count: 9))
        #expect(launch(day: 18))
    }

    @Test func importsRememberedTabAndLaunchCountOnce() {
        defaults.set(1, forKey: "flutter.bottomBarIndex")
        defaults.set(1_798_524_112_081, forKey: "flutter.firstLaunchKey")
        defaults.set(9, forKey: "flutter.launchCountKey")

        FlutterImport.settings(in: defaults)
        #expect(defaults.string(forKey: RootView.Section.key) == "favorites")
        #expect(defaults.integer(forKey: ReviewPrompt.launchCountKey) == 9)
        #expect(defaults.object(forKey: ReviewPrompt.firstLaunchKey) as? Date == Date(timeIntervalSince1970: 1_798_524_112.081))

        defaults.set("nearby", forKey: RootView.Section.key)
        FlutterImport.settings(in: defaults)
        #expect(defaults.string(forKey: RootView.Section.key) == "nearby")
        #expect(defaults.integer(forKey: "flutter.bottomBarIndex") == 1)
    }

    @Test func highlightMarksEveryMatch() {
        let text = "Orchard Stn/Orchard Rd".highlighting("orch")
        let marked = text.runs.filter { $0.foregroundColor != nil }.map { String(text[$0.range].characters) }
        #expect(marked == ["Orch", "Orch"])
        #expect("Opp".highlighting("").runs.allSatisfy { $0.foregroundColor == nil })
    }
}
