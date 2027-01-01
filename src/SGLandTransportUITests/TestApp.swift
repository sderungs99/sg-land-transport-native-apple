import Foundation
import XCUIAutomation

/// The app running on recorded DataMall responses, with a fixed clock and position. The app side is in UITestScenario.swift.
@MainActor
struct TestApp {
    struct Scenario: Encodable {
        /// 13:51:07 on 29 December 2026 in Singapore, when the responses were recorded.
        var now = Date(timeIntervalSince1970: 1_798_523_467)
        var arrivals = TestApp.recorded
        var failures = 0
        var isStuck = false
        /// Bras Basah Complex. `nil` uses Core Location.
        var position: [Double]? = [1.29685, 103.853]
        var isLocationOff = false
        var isLocationNotFound = false
        /// `nil` keeps what the last run stored.
        var stored: [String: [String]]? = [:]
    }

    let ui = XCUIApplication()

    init(_ scenario: Scenario = Scenario(), arguments: [String] = []) throws {
        ui.launchEnvironment["UITEST_SCENARIO"] = String(decoding: try JSONEncoder().encode(scenario), as: UTF8.self)
        ui.launchArguments = arguments
        ui.launch()
    }

    nonisolated static let recorded: [String: String] = {
        let bundle = Bundle(for: Token.self)
        return Dictionary(uniqueKeysWithValues: ["01012", "14381"].map { stop in
            let url = bundle.url(forResource: stop, withExtension: "json") ?? bundle.url(forResource: stop, withExtension: "json", subdirectory: "Fixtures")!
            return (stop, try! String(contentsOf: url, encoding: .utf8))
        })
    }()

    private final class Token {}

    /// Whether a list and what was opened from it are next to each other. In landscape, a large iPhone also has room, but is not covered here.
    var isWide: Bool { min(ui.frame.width, ui.frame.height) > 600 }

    /// The first element of any type whose label contains the text.
    func element(_ text: String) -> XCUIElement {
        ui.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func shows(_ text: String) -> Bool { element(text).waitForExistence(timeout: 5) }

    func tapButton(_ text: String) {
        let button = ui.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        _ = button.waitForExistence(timeout: 5)
        button.tap()
    }

    func openHotelGrandPacific() { tapButton("Hotel Grand Pacific") }
}
