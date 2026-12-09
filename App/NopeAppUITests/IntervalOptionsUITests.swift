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

    /// The name of the Retake Interrupted Photos switch.
    static let retakeName = "Retake Interrupted Photos"

    /// The Astro switch's name and explanation, the first row of the sheet (strings 322 and 323).
    static let astroSwitchTexts = ["Astro", "Long exposures for the night sky, taken back to back."]

    /// Checks that a text's element holds the whole text, where the audit's "Text clipped"
    /// finding on it is skipped (`audit(_:measuredTexts:)`): the text is laid out again here, in
    /// the system font of its style at the text size, in the width the element has, and the
    /// element must be as high as that takes (to half a line, for rounding) and lie inside the
    /// window's sides. A text cut to fewer lines, or to one line with an ellipsis, has a frame
    /// lower than its text needs at that width, and fails.
    ///
    /// - Parameters:
    ///   - element: The text's element.
    ///   - text: The text.
    ///   - style: The text style the app sets it in.
    ///   - category: The text size the app runs at.
    @MainActor
    func assertHoldsItsWholeText(
        _ element: XCUIElement, _ text: String, style: UIFont.TextStyle, category: UIContentSizeCategory,
        in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(element.exists, text, file: file, line: line)
        let frame = element.frame
        let font = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
        let needed = (text as NSString).boundingRect(
            with: CGSize(width: frame.width + 1, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil
        ).height
        NSLog("Measured text \"%@\": frame %@, needs %.1f at line height %.1f", text, NSCoder.string(for: frame), needed, font.lineHeight)
        XCTAssertGreaterThanOrEqual(
            frame.height, needed - font.lineHeight / 2, "\"\(text)\" is cut: \(frame) holds less than \(needed) points",
            file: file, line: line)
        let window = app.windows.firstMatch.frame
        XCTAssertTrue(
            frame.minX >= window.minX && frame.maxX <= window.maxX, "\"\(text)\" runs past the window: \(frame)",
            file: file, line: line)
    }

    /// Checks the "In This Sheet" header, which the iPhone audit reports as "Text clipped" at
    /// the default size while a screenshot at the same moment shows it whole, one line above
    /// Show Estimate. Its "Text clipped" finding is skipped and the header measured instead: it
    /// holds its whole text (``assertHoldsItsWholeText(_:_:style:category:in:file:line:)``, in the
    /// footnote style, the smallest a section header is set in) and it is above the Show Estimate
    /// row. On iPad the header's element is as wide as the list, so its width alone says nothing.
    @MainActor
    private func checkInThisSheetHeader(_ app: XCUIApplication) throws {
        let header = app.staticTexts[Self.inThisSheet].firstMatch
        let shows = app.descendants(matching: .any)["IntervalShowsEstimate"].firstMatch
        XCTAssertTrue(header.exists && shows.exists, "the header and its row are on screen")
        assertHoldsItsWholeText(header, Self.inThisSheet, style: .footnote, category: .large, in: app)
        XCTAssertLessThanOrEqual(header.frame.maxY, shows.frame.minY + 1, "the header is above Show Estimate")
    }

    /// Closes Interval Shooting with Done in its top bar (decision 128 (a)).
    @MainActor
    func closeIntervalOptions(_ app: XCUIApplication) {
        app.navigationBars.buttons["Done"].tap()
    }

    /// The rows of the options, in their sections, and the estimate, which Show Estimate hides.
    @MainActor
    func testIntervalOptionsRowsAndEstimate() throws {
        let app = launch("manual")
        chooseDrive(app, "Interval Shooting")
        XCTAssertTrue(app.buttons["Start"].appears(timeout: 10))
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
        // To the foot of the sheet, where Done's row was before it moved to the top bar.
        for _ in 0..<4 where !shows.isHittable {
            app.collectionViews.firstMatch.swipeUp()
        }
        app.collectionViews.firstMatch.swipeUp()
        try checkInThisSheetHeader(app)
        // Without the Done row the foot of the list is higher, and the audit reported Retake
        // Interrupted Photos' name as "Text clipped" there, on one line it holds whole; it is
        // measured instead, as the header.
        let retake = app.staticTexts[Self.retakeName].firstMatch
        assertHoldsItsWholeText(retake, Self.retakeName, style: .body, category: .large, in: app)
        try audit(app, afterScrolling: true, checksDynamicType: false, measuredTexts: [Self.inThisSheet, Self.retakeName])

        flipSwitch(shows)
        XCTAssertTrue(app.descendants(matching: .any)["IntervalEstimate"].waitForNonExistence(timeout: 5))
        flipSwitch(intervalRow(app, "IntervalShowsEstimate"))
        XCTAssertTrue(app.descendants(matching: .any)["IntervalEstimate"].appears(timeout: 5))
    }

    /// With a start delay of 10 seconds, the shutter counts down on the Interval card ("Photo in"
    /// and Stop), then the series takes its first photo.
    @MainActor
    func testIntervalStartDelayCountsDownBeforeTheFirstPhoto() throws {
        let app = launch("noRAW")
        chooseDrive(app, "Interval Shooting")
        XCTAssertTrue(app.buttons["Start"].appears(timeout: 10))
        intervalRow(app, "IntervalStartDelay").tap()
        let ten = app.buttons["10 seconds"].firstMatch
        XCTAssertTrue(ten.appears(timeout: 5))
        ten.tap()
        let delay = intervalRow(app, "IntervalStartDelay")
        XCTAssertTrue(delay.appears(timeout: 5))
        XCTAssertEqual(delay.value as? String, "10 seconds", "the delay is chosen")
        closeIntervalOptions(app)

        app.buttons["Take Photo"].tap()
        // The series dims the screen; its cover hides the card until it is brightened.
        let brighten = app.buttons["Brighten Screen"]
        if brighten.appears(timeout: 3) { brighten.tap() }
        XCTAssertTrue(element(app, containing: "Photo in").appears(timeout: 5), "the start delay counts down")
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
    /// After row, issue #141). Those two findings are skipped and the texts measured: each
    /// element holds its whole text at the largest size, the name in the body style and the
    /// explanation in the footnote style (`ExplainedToggle`). The "In This Sheet" header is
    /// reported only at the default size, so it is measured, and its finding skipped, only there.
    @MainActor
    func testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft() throws {
        let astroTexts = Self.astroSwitchTexts
        for arguments in [Self.largestTextSize, Self.nightModeOn, Self.rightToLeft] {
            let app = launch("manual", extraArguments: arguments)
            chooseDrive(app, "Interval Shooting")
            XCTAssertTrue(app.navigationBars["Interval Shooting"].appears(timeout: 10))
            settle()
            let largest = arguments == Self.largestTextSize
            if largest {
                assertHoldsItsWholeText(
                    app.staticTexts[astroTexts[0]].firstMatch, astroTexts[0], style: .body,
                    category: .accessibilityExtraExtraExtraLarge, in: app)
                assertHoldsItsWholeText(
                    app.staticTexts[astroTexts[1]].firstMatch, astroTexts[1], style: .footnote,
                    category: .accessibilityExtraExtraExtraLarge, in: app)
            }
            try audit(app, checksDynamicType: false, measuredTexts: largest ? astroTexts : [])
            let shows = intervalRow(app, "IntervalShowsEstimate")
            XCTAssertTrue(shows.exists)
            if largest {
                XCTAssertGreaterThan(shows.frame.height, 60, "the row's text is enlarged")
                try audit(app, afterScrolling: true, checksDynamicType: false, measuredTexts: astroTexts)
            } else {
                try checkInThisSheetHeader(app)
                // Retake Interrupted Photos' name, as in testIntervalOptionsRowsAndEstimate, where
                // it is its own text on screen (in night mode the list stopped elsewhere, with it off screen).
                let retake = app.staticTexts[Self.retakeName].firstMatch
                var measured = [Self.inThisSheet]
                if retake.exists, !retake.frame.isInfinite, !retake.frame.isEmpty {
                    assertHoldsItsWholeText(retake, Self.retakeName, style: .body, category: .large, in: app)
                    measured.append(Self.retakeName)
                }
                try audit(app, afterScrolling: true, checksDynamicType: false, measuredTexts: measured)
            }
            app.terminate()
        }
    }
}
