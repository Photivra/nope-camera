import XCTest

/// UI tests for the drive modes' cards on the picture's lower edge (docs/design/BUILD-SPEC.md,
/// 3.5; docs/design/release-1.1-final.md, sections 7 and 8): Timer idle and counting down, Burst
/// running, Interval idle and running, Astro ready, counting down and running, with an
/// accessibility audit in each state, at the largest text size, right to left and in night mode.
/// They run on iPhone (stacked layout) and iPad (column layout). The cards' measured anatomy is
/// in `ModeCardLayoutUITests.swift`, the Self-Timer and Burst sheets in `ModeOptionsUITests.swift`.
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
    /// height in points: that share of the 402-point screen's 4:3 picture, 536 points high. Where
    /// a narrower iPhone's readouts take two rows, their design when even the narrowest forms don't
    /// fit in one (`ReadoutRowLayout`), the second row is added to that height: on the iPhone 13
    /// mini Simulator (iOS 27.2) the rows are 52 points apart and the card is as high as on the
    /// 402-point iPhone, 85.7 points (issue #290).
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
            XCTAssertLessThanOrEqual(
                covered, share * referenceHeight + secondReadoutRow(app) + 1, "covered points on a narrower iPhone",
                file: file, line: line)
        }
    }

    /// How much higher two rows of readouts are than one, in points: from the first row's top to
    /// the second's, whose last tile is Manual Tools. Zero with one row, or with no readouts.
    ///
    /// - Parameter app: The app.
    @MainActor
    private func secondReadoutRow(_ app: XCUIApplication) -> CGFloat {
        let first = app.buttons["ISO"].firstMatch, last = app.buttons["manualRowManualTools"]
        guard first.exists, last.exists else { return 0 }
        return max(last.frame.minY - first.frame.minY, 0)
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
        // Done is in the top bar, after the "?" (decision 128 (a)): no row at the foot.
        let done = app.navigationBars.buttons["Done"]
        XCTAssertTrue(done.isHittable, "Done is in the bar without scrolling")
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
        // The other words are disabled while the series runs; over the picture (iPad) the switch
        // is set aside instead (decision 107 (a)).
        if isPad {
            XCTAssertFalse(app.descendants(matching: .any)["driveStrip"].exists, "the switch is set aside")
        } else {
            XCTAssertFalse(driveCardsWord(app, "Single").isEnabled)
        }
        try audit(app)
        let stop = app.buttons["Stop"]
        XCTAssertTrue(stop.exists)
        stop.tap()
        XCTAssertTrue(element(app, containing: "photos taken").waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
    }

    /// Timer: the idle card says what the shutter will do and is the button Timer Settings
    /// (issue #225); counting down, "Photo in" and Cancel, named Cancel Timer; cancelled, the idle
    /// card is back.
    @MainActor
    func testTimerCardCountsDown() throws {
        let app = launch("noRAW")
        let timerWord = driveCardsWord(app, "Timer")
        XCTAssertTrue(timerWord.appears(timeout: 20))
        timerWord.tap()
        let card = app.buttons["Timer Settings"]
        XCTAssertTrue(card.appears(timeout: 5), "Timer has an idle card")
        XCTAssertTrue(waitForCardValue(card, "Photo after 3 seconds, Press the shutter to start."))
        try audit(app)
        card.tap()
        let ten = app.buttons["10 seconds"]
        XCTAssertTrue(ten.appears(timeout: 5))
        ten.tap()
        app.navigationBars.buttons["Done"].tap()
        XCTAssertTrue(waitForCardValue(card, "Photo after 10 seconds, Press the shutter to start."))
        app.buttons["Take Photo"].tap()
        let cancel = app.buttons["Cancel Timer"]
        XCTAssertTrue(cancel.appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Photo in").exists)
        XCTAssertFalse(card.exists, "the countdown takes the idle card's place")
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 3))
        XCTAssertTrue(card.appears(timeout: 5))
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

    /// The most of the picture Astro's ready card and the readouts may cover. BUILD-SPEC.md, 3.5
    /// set a quarter for the card of 1.0.0, with 8 points of padding above and below its text;
    /// the card of docs/design/release-1.1-final.md, section 7 has 16 on every side, 16 points
    /// more in all, about 3% of the 536-point picture of the 402-point iPhone. Measured on the
    /// iPhone 18 Pro Simulator: 0.279.
    private static let astroReadyCoverage: CGFloat = 0.3

    /// The most of the picture Astro's running card may cover: a sixth with 1.0.0's card
    /// (BUILD-SPEC.md, 3.5), plus the 16 points of the new anatomy's padding and its 12-point
    /// gap above the bar (design 7), about 5% of the 536-point picture.
    private static let astroRunningCoverage: CGFloat = 0.22

    /// Astro: the ready card is the button Astro Settings and, with the readouts, covers no
    /// more than ``astroReadyCoverage`` of the picture; the start delay counts down on the card;
    /// the running card covers no more than ``astroRunningCoverage``; nothing is white in night
    /// mode.
    @MainActor
    func testAstroCardsCoverage() throws {
        let app = launch("astro", extraArguments: Self.nightModeOn)
        turnOnAstro(app)
        let card = app.buttons["Astro Settings"]
        XCTAssertTrue(card.appears(timeout: 5))
        XCTAssertTrue((card.value as? String)?.hasPrefix("Astro frames: 20") == true, "\(card.value ?? "")")
        assertCovers(app, from: card.frame.minY, atMost: Self.astroReadyCoverage)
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
        app.navigationBars.buttons["Done"].tap()
        XCTAssertTrue(card.appears(timeout: 5))

        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "First frame in").appears(timeout: 5))
        XCTAssertTrue(app.buttons["Stop Frames"].exists)
        let running = element(app, containing: "Frame ")
        XCTAssertTrue(running.appears(timeout: 25))
        brightenIfDimmed(app)
        assertCovers(app, from: modeCard(app).frame.minY, atMost: Self.astroRunningCoverage)
        XCTAssertFalse(app.buttons["manualRowManualTools"].exists, "the readouts step back during the run")
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
        app.buttons["Stop Frames"].tap()
        XCTAssertTrue(card.appears(timeout: 10))
    }

    /// The mode's card is whole between the top of the screen and the shutter, without the test
    /// scrolling (issue #423). A UI test, because only the running app scrolls; when it does is
    /// unit-tested (`VideoPillTests/aChosenModesCardComesIntoView`).
    ///
    /// - Parameters:
    ///   - app: The app, right after a mode was chosen.
    ///   - card: The mode's card.
    @MainActor
    private func assertCardCameIntoView(_ app: XCUIApplication, _ card: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(card.appears(timeout: 5), file: file, line: line)
        settle()
        let frame = card.frame, shutter = app.buttons["Take Photo"].frame
        XCTAssertGreaterThanOrEqual(frame.minY, 0, "the card is above the screen: \(frame)", file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxY, shutter.minY, "the card is behind the shutter row: \(frame)", file: file, line: line)
    }

    /// At the largest text size the camera scrolls; the cards are full width under the picture.
    @MainActor
    func testDriveCardsAtTheLargestTextSize() throws {
        let app = launch("noRAW", extraArguments: Self.largestTextSize)
        let interval = app.buttons["Interval"]
        XCTAssertTrue(interval.appears(timeout: 20))
        interval.tap()
        assertCardCameIntoView(app, app.buttons["Interval Settings"])
        try auditScrollingScreen(app)
        // Ten seconds, so the countdown is still running after the audit; chosen in the
        // Self-Timer sheet the selected word opens.
        app.buttons["Timer"].tap()
        assertCardCameIntoView(app, app.buttons["Timer Settings"])
        try auditScrollingScreen(app)
        app.buttons["Timer"].tap()
        let ten = app.buttons["10 seconds"]
        XCTAssertTrue(ten.appears(timeout: 5))
        ten.tap()
        app.navigationBars.buttons["Done"].tap()
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(app.buttons["Cancel Timer"].appears(timeout: 5))
        try auditScrollingScreen(app)
        let cancel = app.buttons["Cancel Timer"]
        tapIfStillThere(cancel)
    }

    /// The message on the dimmed screen doesn't cover the running card (issue #415), at the default
    /// text size and at the largest before the accessibility sizes, where both are taller. Where it
    /// goes is unit-tested (`BrightenScreenButtonTests`); this checks that it knows the card.
    @MainActor
    func testTheDimmedMessageIsClearOfTheRunningCard() throws {
        for arguments in [[], ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]] {
            let app = launch("noRAW", extraArguments: arguments)
            let intervalWord = driveCardsWord(app, "Interval")
            XCTAssertTrue(intervalWord.appears(timeout: 20))
            intervalWord.tap()
            XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
            app.buttons["Take Photo"].tap()
            let message = app.buttons["Brighten Screen"]
            XCTAssertTrue(message.appears(timeout: 20), "the screen didn't dim")
            settle()
            let card = modeCard(app).frame
            // The element has 16 points of padding around the message.
            let drawn = message.frame.insetBy(dx: 16, dy: 16)
            NSLog("Dimmed message %@, card %@", String(describing: drawn), String(describing: card))
            XCTAssertFalse(card.isEmpty)
            XCTAssertFalse(drawn.intersects(card), "the message \(drawn) covers the card \(card)")
            app.terminate()
        }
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
