import XCTest

// These use XCTest because in Xcode 27.3 a Swift Testing UI test has its app killed a second after launch if an earlier
// test launched it too.
@MainActor
final class FlowTests: XCTestCase {
    /// On a wide display, the nearest stop opens by itself and makes the first request.
    private static let hotelGrandPacific = [1.296848, 103.852536]

    func testNearbyToArrivals() throws {
        let app = try TestApp()
        XCTAssertTrue(app.shows("Hotel Grand Pacific, 01012 | Victoria St, 52 m"))
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
        XCTAssertTrue(app.shows("01012 | Victoria St"))
    }

    func testOnlyWideDisplayOpensNearestStop() throws {
        let app = try TestApp()
        XCTAssertTrue(app.shows("Hotel Grand Pacific, 01012"))
        XCTAssertEqual(app.ui.navigationBars["Bras Basah Cplx"].waitForExistence(timeout: 3), app.isWide)
    }

    func testListStaysNextToArrivals() throws {
        let app = try TestApp()
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
        XCTAssertEqual(app.element("Opp Natl Lib, 01029").isHittable, app.isWide)
    }

    func testEveryOpenedStopLoads() throws {
        let app = try TestApp()
        app.tapButton("Bras Basah Cplx")
        XCTAssertTrue(app.shows("Not In Operation"))
        for visit in 1...2 {
            if !app.isWide { app.ui.buttons["BackButton"].tap() }
            app.openHotelGrandPacific()
            XCTAssertTrue(app.shows("Bus 7, to Bedok Int"), "Visit \(visit)")
        }
    }

    func testChoosingAnotherStopClosesRoute() throws {
        let app = try TestApp()
        try XCTSkipUnless(app.isWide, "The list is covered")
        app.openHotelGrandPacific()
        app.tapButton("Bus 7, to Bedok Int")
        app.tapButton("Opp Bugis Stn")
        XCTAssertTrue(app.ui.navigationBars["Opp Bugis Stn Exit C"].waitForExistence(timeout: 5))
        app.tapButton("Opp Natl Lib, 01029")
        XCTAssertTrue(app.ui.navigationBars["Opp Natl Lib"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.ui.buttons["BackButton"].exists, "The stop of the route is closed")
        XCTAssertFalse(app.element("Bus 7, to Bedok Int").exists, "No times of the stop before")
    }

    func testStopStaysOpenAfterGoingBackFromRoute() throws {
        let app = try TestApp()
        app.openHotelGrandPacific()
        app.tapButton("Bus 7, to Bedok Int")
        app.tapButton("Opp Bugis Stn")
        XCTAssertTrue(app.ui.navigationBars["Opp Bugis Stn Exit C"].waitForExistence(timeout: 5))
        app.ui.buttons["BackButton"].tap()
        XCTAssertTrue(app.ui.navigationBars["Hotel Grand Pacific"].waitForExistence(timeout: 5))
        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.shows("No Favorites"))
        app.tapButton("Nearby Stops")
        XCTAssertTrue(app.ui.navigationBars["Hotel Grand Pacific"].waitForExistence(timeout: 5))
    }

    func testBoardStaysNextToDetails() throws {
        var scenario = TestApp.Scenario()
        scenario.stored = ["flutter.favouriteServiceNoKey": ["01012~7", "14381~123"]]
        let app = try TestApp(scenario)
        app.tapButton("Favorite Buses")
        app.tapButton("Bus 7, to Bedok Int")
        XCTAssertTrue(app.ui.navigationBars["Bus 7 Details"].waitForExistence(timeout: 5))
        let other = app.element("Bus 123, to Bt Merah Int")
        XCTAssertEqual(other.isHittable, app.isWide)
        XCTAssertNotEqual(app.ui.buttons["Close"].exists, app.isWide, "Only a sheet has to be closed")

        app.tapButton("Opp Bugis Stn")
        XCTAssertTrue(app.ui.navigationBars["Opp Bugis Stn Exit C"].waitForExistence(timeout: 5))
        XCTAssertEqual(other.isHittable, app.isWide)
        if !app.isWide { app.ui.buttons["BackButton"].tap() }
        app.tapButton("Bus 123, to Bt Merah Int")
        XCTAssertTrue(app.ui.navigationBars["Bus 123 Details"].waitForExistence(timeout: 5))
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
            XCTAssertTrue(app.ui.staticTexts[load].exists, "The legend explains the meter for \(load)")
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

    func testColumnsStartAtSameHeightInEveryTab() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Search has a navigation bar only on iPad")
        var next = TestApp.Scenario()
        next.stored = nil
        let tabs = ["Nearby Stops", "Favorite Buses", "Search"]
        // With the tabs at the top, every tab but the one that opens at launch was too low the first time it was shown.
        for (launch, scenario) in [("Nearby Stops", TestApp.Scenario()), ("Favorite Buses", next)] {
            let app = try TestApp(scenario)
            let bar = app.ui.navigationBars[launch]
            XCTAssertTrue(bar.waitForExistence(timeout: 5))
            let top = bar.frame.minY
            for tab in tabs.filter({ $0 != launch }) + [launch, "Favorite Buses"] {
                app.tapButton(tab)
                XCTAssertTrue(app.ui.navigationBars[tab].waitForExistence(timeout: 5))
                XCTAssertEqual(app.ui.navigationBars[tab].frame.minY, top, accuracy: 1, "\(tab) after a launch on \(launch)")
            }
        }
    }

    func testOfflineRetry() throws {
        var scenario = TestApp.Scenario()
        scenario.failures = 1
        scenario.position = Self.hotelGrandPacific
        let app = try TestApp(scenario)
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("No Internet connectivity"))
        app.tapButton("Retry")
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
    }

    func testFavouritesOfflineRetry() throws {
        var scenario = TestApp.Scenario()
        scenario.failures = 1
        scenario.position = [0, 0]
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
        scenario.position = Self.hotelGrandPacific
        let app = try TestApp(scenario)
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("No Internet connectivity"))
        let list = app.ui.collectionViews.containing(.button, identifier: "Retry").firstMatch
        list.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.25))
            .press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.85)))
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
    }

    func testServiceDetailsAndRoute() throws {
        let app = try TestApp()
        app.openHotelGrandPacific()
        app.tapButton("Bus 7, to Bedok Int")
        XCTAssertTrue(app.shows("Bus 7 Details"))
        XCTAssertTrue(app.shows("SBS Transit · Trunk"))
        XCTAssertTrue(app.shows("9–12, Morning, 06:30–08:30"))
        XCTAssertTrue(app.shows("8–12, Now, 08:31–16:59"))

        app.tapButton("Opp Bugis Stn")
        XCTAssertTrue(app.ui.navigationBars["Opp Bugis Stn Exit C"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.ui.navigationBars["Bus 7 Details"].waitForNonExistence(timeout: 5))
    }

    func testPreviousStopsExpand() throws {
        let app = try TestApp()
        app.openHotelGrandPacific()
        app.tapButton("Bus 7, to Bedok Int")
        XCTAssertTrue(app.shows("27 previous stops"))
        XCTAssertFalse(app.element("Clementi Int, 17009").exists)
        app.tapButton("27 previous stops")
        XCTAssertTrue(app.shows("Clementi Int, 17009"))
        app.tapButton("27 previous stops")
        XCTAssertTrue(app.element("Clementi Int, 17009").waitForNonExistence(timeout: 5))

        app.tapButton("27 previous stops")
        app.tapButton("Clementi Int, 17009")
        XCTAssertTrue(app.ui.navigationBars["Clementi Int"].waitForExistence(timeout: 5))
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

    func testResultsStayNextToArrivals() throws {
        let app = try TestApp()
        app.tapButton("Search")
        let field = app.ui.searchFields["Search for bus stops"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("grand")
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
        XCTAssertEqual(app.element("Grand Pk City Hall").isHittable, app.isWide)
        XCTAssertTrue(app.ui.keyboards.firstMatch.waitForNonExistence(timeout: 5), "It would cover the arrivals")
    }

    func testSearchOpensKeyboardAndReturns() throws {
        let app = try TestApp()
        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.shows("No Favorites"))
        app.tapButton("Search")
        XCTAssertTrue(app.ui.keyboards.firstMatch.waitForExistence(timeout: 5), "No tap on the field is needed")
        app.tapButton("Close")
        XCTAssertTrue(app.shows("No Favorites"), "Closing search returns to the tab before it")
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

    func testSkylineLeavesAndReturns() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        var scenario = TestApp.Scenario()
        scenario.stored = ["flutter.favouriteServiceNoKey": ["01012~7"]]
        let app = try TestApp(scenario)
        XCTAssertTrue(app.shows("Hotel Grand Pacific"))
        assertSky(in: app, isVisible: true, "At rest")
        drag(app, from: 0.8, to: 0.2)
        assertSky(in: app, isVisible: false, "Scrolled")
        drag(app, from: 0.3, to: 0.9)
        assertSky(in: app, isVisible: true, "Scrolled back")

        drag(app, from: 0.8, to: 0.2)
        XCUIDevice.shared.orientation = .landscapeLeft
        assertSky(in: app, isVisible: false, "Rotated while scrolled")
        for _ in 0..<2 { drag(app, from: 0.3, to: 0.7) }
        assertSky(in: app, isVisible: true, "Scrolled back in landscape")
        XCUIDevice.shared.orientation = .portrait
        assertSky(in: app, isVisible: true, "Rotated back")

        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.shows("Bus 7, to Bedok Int"))
        drag(app, from: 0.25, to: 0.85)
        assertSky(in: app, isVisible: true, "Pulled to refresh")
    }

    private func drag(_ app: TestApp, from start: CGFloat, to end: CGFloat) {
        let list = app.ui.collectionViews.firstMatch
        list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start))
            .press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: end)))
    }

    private func assertSky(in app: TestApp, isVisible: Bool, _ step: String) {
        // The clear sky is 28 of 255 bluer than it is red, the plain background at most 5.
        let expected = isVisible ? 25...31 : 0...8
        let deadline = Date.now + 5
        var tint = skyTint(in: app)
        while !expected.contains(tint), .now < deadline { tint = skyTint(in: app) }
        XCTAssertTrue(expected.contains(tint), "\(step): \(tint) is not in \(expected)")
    }

    /// The most that any pixel between the title and the button at the top right is bluer than it is red. Clouds and glow are less blue.
    private func skyTint(in app: TestApp) -> Int {
        let bar = app.ui.navigationBars.firstMatch.screenshot().image
        let (width, height) = (Int(bar.size.width * 0.1), 44)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let area = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { _ in
            bar.draw(at: CGPoint(x: -bar.size.width * 0.72, y: 0))
        }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )?.draw(area.cgImage!, in: CGRect(x: 0, y: 0, width: width, height: height))
        return stride(from: 0, to: pixels.count, by: 4).map { Int(pixels[$0 + 2]) - Int(pixels[$0]) }.max() ?? 0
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
