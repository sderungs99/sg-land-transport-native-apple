import XCTest

// These use XCTest because in Xcode 27.3 a Swift Testing UI test has its app killed a second after launch if an earlier
// test launched it too.
@MainActor
final class FlowTests: XCTestCase {
    func testNearbyToArrivals() throws {
        let app = try TestApp()
        XCTAssertTrue(app.shows("Hotel Grand Pacific, 01012 | Victoria St, 52 m"))
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
        XCTAssertTrue(app.shows("01012 | Victoria St"))
    }

    func testNotInOperation() throws {
        let app = try TestApp()
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("Bus 12e, Not In Operation"))
        XCTAssertTrue(!app.ui.buttons["Bus 12e, Not In Operation"].exists, "There are no details to open")
    }

    func testLoadIsNotColourOnly() throws {
        var scenario = TestApp.Scenario()
        scenario.arrivals["01012"] = scenario.arrivals["01012"]!.replacing("\"SEA\"", with: "\"LSD\"", maxReplacements: 1)
        let app = try TestApp(scenario)
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("eats available"))
        XCTAssertTrue(app.shows("imited standing"))
        app.ui.swipeUp()
        app.ui.swipeUp()
        for load in ["Seats available", "Standing available", "Limited standing"] {
            XCTAssertTrue(app.ui.staticTexts[load].exists, "The legend explains the symbol for \(load)")
        }
    }

    func testFavouriteRoundTrip() throws {
        let app = try TestApp()
        app.openHotelGrandPacific()
        app.tapButton("Add bus 7 to favorites")
        XCTAssertTrue(app.shows("Remove bus 7 from favorites"))

        var next = TestApp.Scenario()
        next.stored = nil
        let relaunched = try TestApp(next)
        relaunched.tapButton("Favorite Buses")
        XCTAssertTrue(relaunched.shows("Bus 7, to Bedok Int"))
        XCTAssertTrue(relaunched.shows("Hotel Grand Pacific"))
        relaunched.tapButton("Remove bus 7 from favorites")
        XCTAssertTrue(relaunched.shows("No Favorites"))
    }

    func testImportsFlutterFavourites() throws {
        var scenario = TestApp.Scenario()
        scenario.stored = ["flutter.favouriteServiceNoKey": ["01012~7", "14381~123"]]
        let app = try TestApp(scenario)
        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
        XCTAssertEqual(app.ui.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bus 123, to'")).count, 2, "123 runs in both directions here")
    }

    func testEmptyFavourites() throws {
        let app = try TestApp()
        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.shows("Tap the favorites icon on any bus arrival"))
    }

    func testRemembersTab() throws {
        let app = try TestApp()
        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.shows("No Favorites"))
        var next = TestApp.Scenario()
        next.stored = nil
        XCTAssertTrue(try TestApp(next).shows("No Favorites"))
    }

    func testOfflineRetry() throws {
        var scenario = TestApp.Scenario()
        scenario.failures = 1
        let app = try TestApp(scenario)
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("No Internet connectivity"))
        app.tapButton("Retry")
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
    }

    func testFavouritesOfflineRetry() throws {
        var scenario = TestApp.Scenario()
        scenario.failures = 1
        scenario.stored = ["flutter.favouriteServiceNoKey": ["01012~7"]]
        let app = try TestApp(scenario)
        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.shows("No Internet connectivity"))
        app.tapButton("Retry")
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
    }

    func testLoading() throws {
        var scenario = TestApp.Scenario()
        scenario.isStuck = true
        scenario.stored = ["flutter.favouriteServiceNoKey": ["01012~7"]]
        let app = try TestApp(scenario)
        XCTAssertTrue(app.shows("Looking for nearby bus stops..."))
        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.ui.activityIndicators.firstMatch.waitForExistence(timeout: 5))
        app.tapButton("Search")
        let field = app.ui.searchFields["Search for bus stops"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("grand pac")
        app.openHotelGrandPacific()
        XCTAssertTrue(app.ui.navigationBars["Hotel Grand Pacific"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.ui.activityIndicators.firstMatch.waitForExistence(timeout: 5))
    }

    func testPullToRefresh() throws {
        // The first request fails. Pulling succeeds well before the next automatic one after 20 s.
        var scenario = TestApp.Scenario()
        scenario.failures = 1
        let app = try TestApp(scenario)
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("No Internet connectivity"))
        let list = app.ui.collectionViews.firstMatch
        list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
            .press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)))
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
    }

    func testServiceDetailsAndRoute() throws {
        let app = try TestApp()
        app.openHotelGrandPacific()
        app.tapButton("Bus 7, to Bedok Int")
        XCTAssertTrue(app.shows("Bus 7 Details"))
        XCTAssertTrue(app.shows("Operator, SBST"))
        XCTAssertTrue(app.shows("previous stops"))
        XCTAssertTrue(app.shows("From 06:30 to 08:30"))

        app.tapButton("Opp Bugis Stn")
        XCTAssertTrue(app.ui.navigationBars["Opp Bugis Stn Exit C"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.ui.navigationBars["Bus 7 Details"].waitForNonExistence(timeout: 5))
    }

    func testSearchToArrivals() throws {
        let app = try TestApp()
        app.tapButton("Search")
        let field = app.ui.searchFields["Search for bus stops"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("grand pac")
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
    }

    func testSearchNoResults() throws {
        let app = try TestApp()
        app.tapButton("Search")
        let field = app.ui.searchFields["Search for bus stops"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("%")
        XCTAssertTrue(app.shows("No Results"))
    }

    func testLocationDenied() throws {
        var scenario = TestApp.Scenario()
        scenario.isLocationOff = true
        let app = try TestApp(scenario)
        XCTAssertTrue(app.shows("Turning on location allows us to show you nearby bus stops"))
        XCTAssertTrue(app.shows("Open Settings"))
        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.shows("No Favorites"))
    }

    func testLocationNotFound() throws {
        var scenario = TestApp.Scenario()
        scenario.isLocationNotFound = true
        XCTAssertTrue(try TestApp(scenario).shows("Can't Find Your Location"))
    }

    func testNoStopsNearby() throws {
        var scenario = TestApp.Scenario()
        scenario.position = [0, 0]
        XCTAssertTrue(try TestApp(scenario).shows("No Bus Stops Nearby"))
    }

    func testLocationPrompt() throws {
        var scenario = TestApp.Scenario()
        scenario.position = nil
        XCUIApplication().resetAuthorizationStatus(for: .location)
        let app = try TestApp(scenario)
        let prompt = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 10))
        XCTAssertTrue(app.shows("Looking for nearby bus stops..."))
        prompt.buttons["Allow While Using App"].tap()
        XCUIDevice.shared.location = XCUILocation(location: .init(latitude: 1.29685, longitude: 103.853))
        XCTAssertTrue(app.element("Hotel Grand Pacific").waitForExistence(timeout: 15))
    }

    func testLocationPromptDenied() throws {
        var scenario = TestApp.Scenario()
        scenario.position = nil
        XCUIApplication().resetAuthorizationStatus(for: .location)
        let app = try TestApp(scenario)
        let prompt = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 10))
        prompt.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Don'")).firstMatch.tap()
        XCTAssertTrue(app.element("Location Is Off").waitForExistence(timeout: 15))
    }

    func testLandscape() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = try TestApp()
        XCTAssertGreaterThan(app.ui.frame.width, app.ui.frame.height)
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
    }

    func testAboutAndShare() throws {
        let app = try TestApp()
        app.tapButton("More")
        app.tapButton("About SG Land Transport")
        for text in ["Version, 22.0", "free | ad-free | open-source", "Website", "Twitter", "Facebook", "GitHub", "Privacy Policy", "LTA Data Mall"] {
            XCTAssertTrue(app.shows(text), "\(text)")
        }
        app.tapButton("Close")
        app.tapButton("More")
        app.tapButton("Share")
        XCTAssertTrue(app.ui.otherElements["ActivityListView"].waitForExistence(timeout: 10))
        // The shared text is not on screen. After this test, `xcrun simctl pbpaste <device>` prints it.
        app.ui.cells["Copy"].tap()
    }
}
