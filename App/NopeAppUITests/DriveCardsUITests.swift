import XCTest

/// UI tests for the drive modes' cards on the picture's lower edge (docs/design/BUILD-SPEC.md,
/// 3.5; docs/design/drive.html): Timer and Burst running, Interval idle and running, Astro ready,
/// counting down and running, with an accessibility audit in each state, at the largest text
/// size, right to left and in night mode. They run on iPhone (stacked layout) and iPad (column
/// layout).
extension NopeAppUITests {
    /// The drive strip's word of that name: the lowest button with the label.
    @MainActor
    private func driveCardsWord(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", name))
        let lowest = matches.allElementsBoundByIndex.enumerated().max { $0.element.frame.minY < $1.element.frame.minY }
        // Scrolled wholly into the strip's sideways row, which scrolls on a 402-point iPhone
        // (issue #169).
        return scrolledIntoTheStrip(app, matches.element(boundBy: lowest?.offset ?? 0))
    }

    /// The mode card on screen.
    @MainActor
    private func modeCard(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "ModeCard").firstMatch
    }

    /// Waits until an element's value is the given text.
    @MainActor
    private func waitForCardValue(_ element: XCUIElement, _ value: String, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "value == %@", value)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
            == .completed
    }

    /// The width of the screen the design's coverage limits were set on (BUILD-SPEC.md, 3.5): a
    /// 402 × 874 point iPhone.
    private static let coverageReferenceWidth: CGFloat = 402

    /// Checks how much of the picture a card covers, from its top (or the element above it) to
    /// the picture's lower edge, everything the bottom stack covers,
    /// as the layout's rule has it: the card and the readout row keep their heights in points,
    /// so the share (a quarter, a sixth) holds on a screen at least as wide as the design's
    /// 402-point iPhone, and a narrower iPhone, whose picture is smaller, is held to the same
    /// height in points: that share of the 402-point screen's 4:3 picture, 536 points high.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - top: The card's top edge, in points.
    ///   - share: The most of the picture the design allows.
    @MainActor
    private func assertCovers(
        _ app: XCUIApplication, from top: CGFloat, atMost share: CGFloat, file: StaticString = #filePath, line: UInt = #line
    ) {
        let picture = app.otherElements["Viewfinder"].frame
        let covered = max(picture.maxY - top, 0)
        if app.windows.firstMatch.frame.width >= Self.coverageReferenceWidth {
            XCTAssertLessThanOrEqual(covered / picture.height, share, "covered share", file: file, line: line)
        } else {
            let referenceHeight = Self.coverageReferenceWidth * 4 / 3
            XCTAssertLessThanOrEqual(covered, share * referenceHeight + 1, "covered points on a narrower iPhone", file: file, line: line)
        }
    }

    /// Brightens the screen if a series dimmed it, so the card can be used.
    @MainActor
    private func brightenIfDimmed(_ app: XCUIApplication) {
        let brighten = app.buttons["Brighten Screen"]
        if brighten.appears(timeout: 3) {
            brighten.tap()
            _ = brighten.waitForNonExistence(timeout: 3)
        }
    }

    /// Interval: the idle card names the series and is the button Interval Settings.
    @MainActor
    func testIntervalCardOpensSettings() throws {
        let app = launch("noRAW")
        let interval = driveCardsWord(app, "Interval")
        XCTAssertTrue(interval.appears(timeout: 20))
        interval.tap()
        let card = app.buttons["Interval Settings"]
        XCTAssertTrue(card.appears(timeout: 5))
        XCTAssertTrue(waitForCardValue(card, "Every 10 seconds, 10 photos"))
        try audit(app)
        card.tap()
        XCTAssertTrue(app.navigationBars.firstMatch.appears(timeout: 5))
        XCTAssertTrue(app.buttons["Start"].exists)
        // Done is the form's last row, below the options (issue #213).
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
        XCTAssertTrue(card.appears(timeout: 5))
        // Clean view hides the idle card.
        app.otherElements["Viewfinder"].swipeUp()
        if app.buttons["Show Controls"].appears(timeout: 3) {
            XCTAssertFalse(card.exists)
            app.buttons["Show Controls"].tap()
            XCTAssertTrue(card.appears(timeout: 5))
        }
    }

    /// Interval running: the count, the next photo's time, a progress bar and Stop; the screen
    /// dims and brightens; Stop returns to the idle card.
    @MainActor
    func testIntervalCardRunsAndStops() throws {
        let app = launch("noRAW")
        // The camera can still be starting: the word is waited for, not tapped at once.
        let intervalWord = driveCardsWord(app, "Interval")
        XCTAssertTrue(intervalWord.appears(timeout: 20))
        intervalWord.tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        let brighten = app.buttons["Brighten Screen"]
        XCTAssertTrue(brighten.appears(timeout: 10))
        try audit(app)
        brighten.tap()
        XCTAssertTrue(brighten.waitForNonExistence(timeout: 5))
        XCTAssertTrue(element(app, containing: "Next photo in").appears(timeout: 15))
        XCTAssertTrue(element(app, containing: "of 10 photos taken").exists)
        // The other words are disabled while the series runs.
        XCTAssertFalse(driveCardsWord(app, "Single").isEnabled)
        try audit(app)
        let stop = app.buttons["Stop"]
        XCTAssertTrue(stop.exists)
        stop.tap()
        XCTAssertTrue(element(app, containing: "photos taken").waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
    }

    /// Timer: no card while idle (the shutter shows the delay); counting down, "Photo in" and
    /// Cancel Timer.
    @MainActor
    func testTimerCardCountsDown() throws {
        let app = launch("noRAW")
        let timerWord = driveCardsWord(app, "Timer")
        XCTAssertTrue(timerWord.appears(timeout: 20))
        timerWord.tap()
        let timer = driveCardsWord(app, "Timer")
        XCTAssertTrue(timer.appears(timeout: 5))
        XCTAssertFalse(modeCard(app).exists, "Timer has no idle card")
        timer.tap()
        let ten = app.buttons["10 seconds"]
        XCTAssertTrue(ten.appears(timeout: 5))
        ten.tap()
        app.buttons["Take Photo"].tap()
        let cancel = app.buttons["Cancel Timer"]
        XCTAssertTrue(cancel.appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Photo in").exists)
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 3))
        XCTAssertFalse(modeCard(app).exists)
        // The audit runs in a second countdown that nothing after it depends on, which then
        // ends with its photo: an audit can outlast ten seconds.
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(cancel.appears(timeout: 5))
        try audit(app)
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 20), "the second countdown didn't end")
    }

    /// Burst: the idle card offers Start Burst; the count rises and Stop Burst stops it
    /// (docs/design/BURST.md).
    @MainActor
    func testBurstCardShowsCountAndStops() throws {
        // Photos taken at 0.4 seconds each, so the burst runs long enough to see: with saves
        // behind the camera, a burst no longer waits for each save.
        let app = launch("burst")
        let burstWord = driveCardsWord(app, "Burst")
        XCTAssertTrue(burstWord.appears(timeout: 20))
        burstWord.tap()
        XCTAssertTrue(modeCard(app).appears(timeout: 5), "Burst has an idle card")
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.exists)
        start.tap()
        let stop = app.buttons["Stop Burst"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Photos taken").exists)
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 10))
        // The running card is audited in a second burst, which may end on its own at 50 photos
        // while the audit runs.
        XCTAssertTrue(start.appears(timeout: 15))
        start.tap()
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(stop.waitForNonExistence(timeout: 60), "the burst didn't end at 50 photos")
    }

    /// Astro: the ready card is the button Astro Settings and, with the readouts, covers no
    /// more than a quarter of the picture; the start delay counts down on the card; the running
    /// card covers no more than a sixth; nothing is white in night mode.
    @MainActor
    func testAstroCardsCoverage() throws {
        let app = launch("astro", extraArguments: Self.nightModeOn)
        turnOnAstro(app)
        let card = app.buttons["Astro Settings"]
        XCTAssertTrue(card.appears(timeout: 5))
        XCTAssertTrue((card.value as? String)?.hasPrefix("Astro frames: 20") == true, "\(card.value ?? "")")
        assertCovers(app, from: card.frame.minY, atMost: 0.25)
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0, "white, blue or other colors remain")
        try audit(app)

        // Many frames, so the run outlasts the test. The start delay stays at 10 seconds, the
        // longest: with 3 the countdown could end before "First frame in" and Stop Frames were
        // read.
        card.tap()
        for (picker, value) in [("Frames", "300")] {
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", picker)).firstMatch
            XCTAssertTrue(row.appears(timeout: 5), picker)
            row.tap()
            let option = app.buttons[value].firstMatch
            XCTAssertTrue(option.appears(timeout: 5), value)
            option.tap()
            XCTAssertTrue(row.appears(timeout: 5))
        }
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
        XCTAssertTrue(card.appears(timeout: 5))

        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "First frame in").appears(timeout: 5))
        XCTAssertTrue(app.buttons["Stop Frames"].exists)
        let running = element(app, containing: "Frame ")
        XCTAssertTrue(running.appears(timeout: 25))
        brightenIfDimmed(app)
        assertCovers(app, from: modeCard(app).frame.minY, atMost: 1.0 / 6.0)
        XCTAssertFalse(app.buttons["manualRowManualTools"].exists, "the readouts step back during the run")
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
        app.buttons["Stop Frames"].tap()
        XCTAssertTrue(card.appears(timeout: 10))
    }

    /// At the largest text size the camera scrolls; the cards are full width under the picture.
    @MainActor
    func testDriveCardsAtTheLargestTextSize() throws {
        let app = launch("noRAW", extraArguments: Self.largestTextSize)
        let interval = app.buttons["Interval"]
        XCTAssertTrue(interval.appears(timeout: 20))
        interval.tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
        try auditScrollingScreen(app)
        // Ten seconds, so the countdown is still running after the audit.
        app.buttons["Timer"].tap()
        app.buttons["Timer"].tap()
        let ten = app.buttons["10 seconds"]
        XCTAssertTrue(ten.appears(timeout: 5))
        ten.tap()
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(app.buttons["Cancel Timer"].appears(timeout: 5))
        try auditScrollingScreen(app)
        let cancel = app.buttons["Cancel Timer"]
        tapIfStillThere(cancel)
    }

    /// Right to left: the card's text leads from the right and Stop trails on the left.
    @MainActor
    func testDriveCardsRightToLeft() throws {
        let app = launch("noRAW", extraArguments: Self.rightToLeft)
        let intervalWord = driveCardsWord(app, "Interval")
        XCTAssertTrue(intervalWord.appears(timeout: 20))
        intervalWord.tap()
        let card = app.buttons["Interval Settings"]
        XCTAssertTrue(card.appears(timeout: 5))
        try audit(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        brightenIfDimmed(app)
        let stop = app.buttons["Stop"]
        XCTAssertTrue(stop.appears(timeout: 5))
        let text = element(app, containing: "photos taken")
        XCTAssertLessThan(stop.frame.midX, text.frame.midX, "Stop trails on the left")
        try audit(app)
        stop.tap()
    }

    /// Night mode: the interval cards are red on black, outlined, and pass the audit.
    @MainActor
    func testDriveCardsNightMode() throws {
        let app = launch("noRAW", extraArguments: Self.nightModeOn)
        let intervalWord = driveCardsWord(app, "Interval")
        XCTAssertTrue(intervalWord.appears(timeout: 20))
        intervalWord.tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        brightenIfDimmed(app)
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
        // No Stop at the end: the screen can dim again during the audit, and the cover would
        // take the tap. Closing the app ends the series.
    }

    /// Sideways on an iPhone, the card turns upright with the rest of the bottom stack.
    @MainActor
    func testDriveCardsSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real; the column layout covers it.") }
        let app = launch("noRAW")
        let intervalWord = driveCardsWord(app, "Interval")
        XCTAssertTrue(intervalWord.appears(timeout: 20))
        intervalWord.tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
        try turnSideways(app, mode: "Interval")
        defer { XCUIDevice.shared.orientation = .portrait }
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(window.height, window.width, "the iPhone camera layout turned")
        let card = app.buttons["Interval Settings"]
        XCTAssertTrue(card.exists)
        XCTAssertTrue(card.isHittable)
        // Text drawn a quarter turn is measured unturned by the audit (isTurnedTextFinding in
        // NopeAppUITests.swift); those findings are skipped, as in testCameraShellSideways.
        try app.performCompleteAccessibilityAudit { issue in
            guard issue.element != nil else { return issue.auditType == .textClipped || issue.auditType == .contrast }
            guard let element = issue.currentElement else { return false }
            return issue.auditType == .contrast && element.frame.height > element.frame.width
        }
    }
}
