import XCTest

/// Runs Apple's audit on every screen, at the default and the largest text size, in light and dark mode.
@MainActor
final class AccessibilityTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = true }

    func testLight() throws { try auditScreens() }

    /// The device has to be in dark mode already: xcrun simctl ui <device> appearance dark
    func testDark() throws {
        try XCTSkipUnless(XCUIDevice.shared.appearance == .dark, "The device is in light mode")
        try auditScreens(isDark: true)
    }

    func testLargestText() throws {
        try auditScreens(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
    }

    func testSearch() throws {
        let app = try TestApp()
        app.tapButton("Search")
        let field = app.ui.searchFields["Search for bus stops"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("grand pac\n")
        XCTAssertTrue(app.shows("Hotel Grand Pacific"))
        try audit(app, "Search")
    }

    private func auditScreens(arguments: [String] = [], isDark: Bool = false) throws {
        var scenario = TestApp.Scenario()
        scenario.stored = ["flutter.favouriteServiceNoKey": ["01012~7", "14381~123"]]
        let app = try TestApp(scenario, arguments: arguments)

        XCTAssertTrue(app.shows("Hotel Grand Pacific"))
        // A simulator can report dark mode while its apps stay light.
        XCTAssertEqual(UIImage.averageBrightness(of: app.ui.screenshot().image) < 0.4, isDark, "Dark mode")
        try audit(app, "Nearby")
        app.openHotelGrandPacific()
        XCTAssertTrue(app.shows("Bus 2, to"))
        try audit(app, "Arrivals")
        app.tapButton("Bus 2, to")
        XCTAssertTrue(app.shows("Bus 2 Details"))
        try audit(app, "Details")
        app.tapButton("Close")
        app.tapButton("Favorite Buses")
        XCTAssertTrue(app.shows("Bus 7, to"))
        try audit(app, "Favorites")
        app.tapButton("More")
        app.tapButton("About SG Land Transport")
        XCTAssertTrue(app.shows("Official Links"))
        try audit(app, "About")
    }

    private func audit(_ app: TestApp, _ screen: String) throws {
        let picture = XCTAttachment(screenshot: app.ui.screenshot())
        picture.name = screen
        picture.lifetime = .keepAlways
        add(picture)
        let types: [(String, XCUIAccessibilityAuditType)] = [
            ("contrast", .contrast), ("description", .sufficientElementDescription), ("detection", .elementDetection),
            ("hit region", .hitRegion), ("trait", .trait), ("clipped", .textClipped), ("text size", .dynamicType),
        ]
        for (name, type) in types { try audit(app, type, "\(screen) \(name)") }
        // Rows that were behind the translucent tab bar or the edge of the sheet are in the clear now.
        app.ui.swipeUp()
        try audit(app, .contrast, "\(screen) contrast after scrolling")
        app.ui.swipeDown()
        app.ui.swipeDown()
    }

    private func audit(_ app: TestApp, _ type: XCUIAccessibilityAuditType, _ name: String) throws {
        // The content fades out from a little above the tab bar, and a sheet cuts off its last row.
        let sheet = app.ui.navigationBars.count > 1 || app.ui.buttons["Close"].exists
        let tabBar = app.ui.tabBars.firstMatch
        let bottom = !sheet && tabBar.exists && tabBar.frame.minY > app.ui.frame.midY ? tabBar.frame.minY - 60 : app.ui.collectionViews.element(boundBy: app.ui.collectionViews.count - 1).frame.maxY - 40
        try app.ui.performAccessibilityAudit(for: type) { issue in
            let text = "AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "no element") \(issue.element?.frame ?? .zero)"
            guard let element = issue.element else {
                // System bars, and the dimmed screen behind a sheet. There is nothing in the app to point at, so this is only logged.
                print("LOGGED", text)
                return true
            }
            let field = app.ui.searchFields.firstMatch
            if field.exists, field.frame.insetBy(dx: -1, dy: -1).contains(element.frame) {
                print("LOGGED", text, "in the system search field")
                return true
            }
            if type == .contrast {
                let ratio = self.contrast(in: element)
                let isAtEdge = element.frame.maxY > bottom || element.frame.minY < (app.ui.navigationBars.allElementsBoundByIndex.map(\.frame.maxY).max() ?? 0) + 40
                    || !element.isHittable // Scrolled below the visible part of a sheet.
                if ratio >= 4.5 || isAtEdge {
                    print("LOGGED", text, isAtEdge ? "at the edge" : "in the clear", "measured \(ratio)")
                    return true
                }
            }
            // The audit cannot follow text that its own enlarging pushes off the screen. testTextGrows checks these.
            if type == .dynamicType, Self.growing.contains(where: { element.label.hasPrefix($0) }) {
                print("LOGGED", text)
                return true
            }
            XCTFail(text)
            return true
        }
    }

    /// The WCAG contrast between the darkest and the lightest pixel that the element shows.
    private func contrast(in element: XCUIElement) -> Double {
        guard let image = element.screenshot().image.cgImage else { return 0 }
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(
            data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
        context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let linear = (0...255).map { value in
            let part = Double(value) / 255
            return part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
        }
        let light = stride(from: 0, to: pixels.count, by: 4).map {
            0.2126 * linear[Int(pixels[$0])] + 0.7152 * linear[Int(pixels[$0 + 1])] + 0.0722 * linear[Int(pixels[$0 + 2])]
        }
        return ((light.max() ?? 0) + 0.05) / ((light.min() ?? 0) + 0.05)
    }

    private static let growing = [
        "7 previous stops", "11–12, Evening", "13–16, Night", "Minutes Between Buses", "Route", "14381 | Bt Purmei Ave", "Blk 109", "3967 m",
        "Seats available", "Standing available", "Limited standing",
    ]

    func testTextGrows() throws {
        let normal = try heights([])
        let largest = try heights(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        for text in Self.growing {
            print("HEIGHT", text, normal[text] ?? 0, largest[text] ?? 0)
            XCTAssertGreaterThan(largest[text] ?? 0, 1.5 * (normal[text] ?? .infinity), text)
        }
    }

    private func heights(_ arguments: [String]) throws -> [String: CGFloat] {
        var scenario = TestApp.Scenario()
        scenario.stored = ["flutter.favouriteServiceNoKey": ["14381~123"]]
        let app = try TestApp(scenario, arguments: arguments)
        var heights: [String: CGFloat] = [:]
        func measure(_ texts: ArraySlice<String>) {
            for text in texts {
                let label = app.ui.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
                for _ in 0..<25 where !label.exists { app.ui.swipeUp(velocity: .slow) }
                heights[text] = label.exists ? label.frame.height : 0
            }
        }
        app.openHotelGrandPacific()
        app.tapButton("Bus 2, to")
        XCTAssertTrue(app.shows("Bus 2 Details"))
        measure(["Minutes Between Buses", "11–12, Evening", "13–16, Night", "Route", "7 previous stops"])
        app.tapButton("Close")
        measure(Self.growing[8...])
        app.tapButton("Favorite Buses")
        measure(["Blk 109", "14381 | Bt Purmei Ave", "3967 m"])
        return heights
    }
}

private extension UIImage {
    /// From 0 for black to 1 for white.
    static func averageBrightness(of image: UIImage) -> Double {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
        if let picture = image.cgImage { context?.draw(picture, in: CGRect(x: 0, y: 0, width: 1, height: 1)) }
        return Double(Int(pixel[0]) + Int(pixel[1]) + Int(pixel[2])) / 765
    }
}
