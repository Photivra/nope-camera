import XCTest

/// UI tests for the options of an interval series (issue #213, docs/design/release-1.1.md,
/// section 44): Start Delay, the During the Series and In This Sheet sections, the estimate above
/// Start, and the start delay counting down on the camera before the first photo. Each state is
/// audited at the default size, the largest text size, right to left and in night mode. They run
/// on iPhone and iPad.
extension NopeAppUITests {
    /// The element with that accessibility identifier in Interval Shooting, scrolled to. At the
    /// largest text size on iPhone the last row is more than six swipes down.
    @MainActor
    private func intervalRow(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let row = app.descendants(matching: .any)[identifier].firstMatch
        for _ in 0..<12 where !row.exists || !row.isHittable {
            app.collectionViews.firstMatch.swipeUp()
        }
        return row
    }

    /// The header of the last options section.
    static let inThisSheet = "In This Sheet"

    /// Checks the "In This Sheet" header, which the iPhone audit reports as "Text clipped" at
    /// the default size while a screenshot at the same moment shows it whole, one line above
    /// Show Estimate. Its "Text clipped" finding is skipped and the header measured instead: at
    /// least one line high, inside the window and above the Show Estimate row.
    @MainActor
    private func checkInThisSheetHeader(_ app: XCUIApplication) throws {
        let header = app.staticTexts[Self.inThisSheet].firstMatch
        let shows = app.descendants(matching: .any)["IntervalShowsEstimate"].firstMatch
        guard header.exists, shows.exists else { return }
        let frame = header.frame
        XCTAssertGreaterThanOrEqual(frame.height, 20, "the header is at least one line high")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(frame), "the header is in the window")
        XCTAssertLessThanOrEqual(frame.maxY, shows.frame.minY + 1, "the header is above Show Estimate")
    }

    /// Closes Interval Shooting with its Done row, scrolling to it.
    @MainActor
    private func closeIntervalOptions(_ app: XCUIApplication) {
        let done = app.buttons["Done"]
        for _ in 0..<8 where !done.exists || !done.isHittable {
            app.collectionViews.firstMatch.swipeUp()
        }
        done.tap()
    }

    /// The rows of the options, in their sections, and the estimate, which Show Estimate hides.
    @MainActor
    func testIntervalOptionsRowsAndEstimate() throws {
        let app = launch("manual")
        chooseDrive(app, "Interval Shooting")
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 10))
        let delay = intervalRow(app, "IntervalStartDelay")
        XCTAssertTrue(delay.exists)
        XCTAssertTrue(delay.label.hasPrefix("Start Delay"), delay.label)
        XCTAssertEqual(delay.value as? String, "Off", "no start delay by default")
        let estimate = intervalRow(app, "IntervalEstimate")
        XCTAssertTrue(estimate.exists, "the estimate is shown by default")
        XCTAssertTrue(estimate.label.contains("Runs for at least"), estimate.label)
        XCTAssertTrue(estimate.label.contains("Needs up to"), estimate.label)
        // As for the other form screens at the default size, the iOS 27.2 Simulator reports form
        // text as "partially unsupported" Dynamic Type; the form is audited at the largest size
        // in testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft.
        try audit(app, checksDynamicType: false)

        XCTAssertTrue(intervalRow(app, "IntervalStopsOnLowBattery").exists)
        XCTAssertTrue(intervalRow(app, "IntervalChecksStorage").exists)
        XCTAssertTrue(intervalRow(app, "IntervalRetakes").exists)
        let shows = intervalRow(app, "IntervalShowsEstimate")
        XCTAssertTrue(shows.exists)
        XCTAssertTrue(element(app, containing: "During the Series").exists)
        XCTAssertTrue(element(app, containing: "In This Sheet").exists)
        let done = app.buttons["Done"]
        for _ in 0..<4 where !done.isHittable {
            app.collectionViews.firstMatch.swipeUp()
        }
        try checkInThisSheetHeader(app)
        try audit(app, afterScrolling: true, checksDynamicType: false, measuredTexts: [Self.inThisSheet])

        flipSwitch(shows)
        XCTAssertTrue(app.descendants(matching: .any)["IntervalEstimate"].waitForNonExistence(timeout: 5))
        flipSwitch(intervalRow(app, "IntervalShowsEstimate"))
        XCTAssertTrue(app.descendants(matching: .any)["IntervalEstimate"].waitForExistence(timeout: 5))
    }

    /// With a start delay of 10 seconds, the shutter counts down on the Interval card ("Photo in"
    /// and Stop), then the series takes its first photo.
    @MainActor
    func testIntervalStartDelayCountsDownBeforeTheFirstPhoto() throws {
        let app = launch("noRAW")
        chooseDrive(app, "Interval Shooting")
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 10))
        intervalRow(app, "IntervalStartDelay").tap()
        let ten = app.buttons["10 seconds"].firstMatch
        XCTAssertTrue(ten.waitForExistence(timeout: 5))
        ten.tap()
        let delay = intervalRow(app, "IntervalStartDelay")
        XCTAssertTrue(delay.waitForExistence(timeout: 5))
        XCTAssertEqual(delay.value as? String, "10 seconds", "the delay is chosen")
        closeIntervalOptions(app)

        app.buttons["Take Photo"].tap()
        // The series dims the screen; its cover hides the card until it is brightened.
        let brighten = app.buttons["Brighten Screen"]
        if brighten.waitForExistence(timeout: 3) { brighten.tap() }
        XCTAssertTrue(element(app, containing: "Photo in").waitForExistence(timeout: 5), "the start delay counts down")
        let stop = app.buttons["Stop"]
        XCTAssertTrue(stop.exists)
        XCTAssertFalse(element(app, containing: "photos taken").exists, "no photo before the count ends")
        // The dimmed screen's cover may come back while waiting; it is brightened each time.
        let taken = element(app, containing: "photos taken")
        XCTAssertTrue(
            waitUntil(timeout: .seconds(30)) {
                if brighten.exists { brighten.tap() }
                return taken.exists
            }, "the first photo after the count")
        if brighten.exists { brighten.tap() }
        try audit(app)
        if brighten.exists { brighten.tap() }
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 5), "Stop ends the series")
    }

    /// The sheet with its options at the largest text size, in night mode and right to left. The
    /// audits skip the Dynamic Type check, as Astro's sheet does: in a form the audit enlarges
    /// the text in place and reports the rows it pushes out of the window. At the largest size
    /// the rows' text is checked to be enlarged instead.
    ///
    /// At the largest size the audit reports the Astro switch's name and explanation, the
    /// sheet's first row, as "Text clipped" while the recording shows both whole (as on the Dim
    /// After row, issue #141). Those two findings are skipped and the texts measured: the name
    /// one whole line of the largest size, the explanation at least two lines.
    @MainActor
    func testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft() throws {
        let astroTexts = ["Astro", "Long exposures for the night sky, taken back to back."]
        for arguments in [Self.largestTextSize, Self.nightModeOn, Self.rightToLeft] {
            let app = launch("manual", extraArguments: arguments)
            chooseDrive(app, "Interval Shooting")
            XCTAssertTrue(app.navigationBars["Interval Shooting"].waitForExistence(timeout: 10))
            settle()
            let largest = arguments == Self.largestTextSize
            if largest {
                XCTAssertGreaterThan(app.staticTexts[astroTexts[0]].firstMatch.frame.height, 60, "the name is one whole line")
                XCTAssertGreaterThan(app.staticTexts[astroTexts[1]].firstMatch.frame.height, 90, "the explanation wraps")
            }
            try audit(app, checksDynamicType: false, measuredTexts: largest ? astroTexts : [])
            let shows = intervalRow(app, "IntervalShowsEstimate")
            XCTAssertTrue(shows.exists)
            if largest {
                XCTAssertGreaterThan(shows.frame.height, 60, "the row's text is enlarged")
            }
            try checkInThisSheetHeader(app)
            try audit(
                app, afterScrolling: true, checksDynamicType: false,
                measuredTexts: (largest ? astroTexts : []) + [Self.inThisSheet])
            app.terminate()
        }
    }
}
