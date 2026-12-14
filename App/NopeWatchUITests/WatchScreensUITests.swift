import XCTest

/// UI tests for the states of the watch screen (docs/design/watch.html, BUILD-SPEC.md 3.13, and
/// for 1.1.0 docs/design/release-1.1.md, 26): every status and result, the unsigned result when
/// signing is off by choice, the largest text size, right to left and double-length text. Each
/// state is audited. Run them on the 40 mm, 46 mm and 49 mm Simulators; the phone is simulated
/// (`-NopeSimulatedPhone`).
extension NopeWatchUITests {
    /// The launch arguments for right-to-left layout.
    static let rightToLeft = ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"]

    /// The launch arguments for Apple's double-length pseudo-language: every localized string is
    /// shown twice, which stands in for a long language while the app ships in English only.
    /// Xcode's App Language option "Double-Length Pseudolanguage" sets the same.
    static let doubleLength = ["-NSDoubleLocalizedStrings", "YES"]

    /// The shortest height of the main button, in points (docs/design/watch.html).
    static let buttonMinHeight: CGFloat = 56

    /// Takes a photo in a scenario and returns the app once the result shows.
    ///
    /// - Parameters:
    ///   - scenario: The simulated phone's scenario.
    ///   - extraArguments: More launch arguments.
    /// - Returns: The running app.
    @MainActor
    func takePhoto(in scenario: String, extraArguments: [String] = []) -> XCUIApplication {
        let app = launch(scenario, extraArguments: extraArguments)
        let shutter = app.buttons["WatchShutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 10))
        XCTAssertTrue(waitUntilEnabled(shutter))
        shutter.tap()
        return app
    }

    /// Waits until an element is enabled.
    ///
    /// - Parameter element: The element.
    /// - Returns: Whether it became enabled within 10 seconds.
    @MainActor
    func waitUntilEnabled(_ element: XCUIElement) -> Bool {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: element)
        return XCTWaiter().wait(for: [enabled], timeout: 10) == .completed
    }

    /// Checks the last result's words and audits the screen, with a screenshot for review.
    ///
    /// - Parameters:
    ///   - expected: The words of the result.
    ///   - app: The running app.
    ///   - name: The screenshot's name: the figure in docs/design/screens.
    @MainActor
    func expectResult(_ expected: String, in app: XCUIApplication, figure name: String) throws {
        expectLastPhoto(expected, in: app)
        // The chip's words are whole, not cut short (the owner's decision of 2026-11-30).
        XCTAssertEqual(lastResult(in: app).value as? String, "whole", "the chip's words are cut short")
        attachScreenshot(of: app, named: name)
        try audit(app)
    }

    /// Keeps a screenshot of the screen in the test results, to compare with the design.
    ///
    /// - Parameters:
    ///   - app: The running app.
    ///   - name: The figure's name.
    @MainActor
    func attachScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Scrolls until an element is reached: it exists and its frame lies inside the app's
    /// window (issue #198; docs/design/release-1.1.md, 26.8). `isHittable` alone isn't trusted:
    /// in the CI run of pull request 89 it was true for controls the screen didn't show, so the
    /// helper never swiped. It drags the screen up to ten times (``drag(toward:in:window:)``) and
    /// fails when the element is still not reached.
    ///
    /// - Parameters:
    ///   - element: The element.
    ///   - app: The running app.
    /// - Returns: How many times it dragged.
    @MainActor
    @discardableResult
    func scroll(to element: XCUIElement, in app: XCUIApplication) -> Int {
        let window = app.windows.firstMatch.frame
        // The element may appear only after the phone answers: wait before counting scrolls.
        _ = element.waitForExistence(timeout: 10)
        var swipes = 0
        while !isReached(element, in: window) && swipes < Self.mostSwipes {
            drag(toward: element, in: app, window: window)
            swipes += 1
        }
        XCTAssertTrue(
            isReached(element, in: window),
            "\(element) is reached by scrolling: frame \(element.frame) in the window \(window) after \(swipes) swipes")
        return swipes
    }

    /// Scrolls once toward an element with the Digital Crown, by about what is left of it
    /// outside the window and at most half the window's height, or by half the window when its
    /// frame isn't known yet. The crown, not a swipe, so the column doesn't fling past a row
    /// taller than half the screen.
    ///
    /// - Parameters:
    ///   - element: The element.
    ///   - app: The running app.
    ///   - window: The app window's frame.
    @MainActor
    func drag(toward element: XCUIElement, in app: XCUIApplication, window: CGRect) {
        let most = window.height / 2
        let frame = element.exists ? element.frame : .zero
        // Points to move the content up (positive) or down (negative).
        let points: CGFloat =
            if frame.isEmpty { most }
            else if frame.minY < window.minY { -min(window.minY - frame.minY + 4, most) }
            else { min(frame.maxY - window.maxY + 4, most) }
        let before = frame
        XCUIDevice.shared.rotateDigitalCrown(delta: points / window.height * Self.crownTurnsPerScreen)
        // A view the crown doesn't scroll (the crown's focus is elsewhere): a slow swipe instead.
        guard element.exists, element.frame == before else { return }
        if points < 0 { app.swipeDown(velocity: .slow) } else { app.swipeUp(velocity: .slow) }
    }

    /// The window height of the smallest watch the tests run on, the 40 mm (197 points), where
    /// the last control at the largest text size must need a scroll (design, 26.8).
    static let smallestWatchHeight: CGFloat = 197

    /// Asserts that reaching the last control took at least one scroll, on the 40 mm watch,
    /// where 26.8 requires it; on a larger watch it may fit.
    ///
    /// - Parameters:
    ///   - scrolls: The scrolls ``scroll(to:in:)`` made.
    ///   - app: The running app.
    ///   - what: What the last control is.
    @MainActor
    func expectAScroll(_ scrolls: Int, in app: XCUIApplication, to what: String) {
        guard app.windows.firstMatch.frame.height <= Self.smallestWatchHeight else { return }
        XCTAssertGreaterThanOrEqual(scrolls, 1, "\(what) is below the first screen on 40 mm")
    }

    /// The Digital Crown's turn, in `rotateDigitalCrown(delta:)` units, that scrolls a column
    /// by about one window height.
    static let crownTurnsPerScreen: CGFloat = 1

    /// The most swipes ``scroll(to:in:)`` makes before it fails.
    static let mostSwipes = 10

    /// How far, in points, a frame may pass the window's edge and still count as inside it: the
    /// accessibility frames are rounded to half a point, and the system's bottom bar items reach
    /// the screen's edge.
    static let edgeTolerance: CGFloat = 1

    /// Whether an element exists and its frame lies inside the window's frame, within
    /// ``edgeTolerance``.
    ///
    /// - Parameters:
    ///   - element: The element.
    ///   - window: The app window's frame.
    /// - Returns: Whether it is reached.
    @MainActor
    func isReached(_ element: XCUIElement, in window: CGRect) -> Bool {
        element.exists && !element.frame.isEmpty && isInside(element.frame, window)
    }

    /// Whether a frame lies inside the window's frame, within ``edgeTolerance``.
    ///
    /// - Parameters:
    ///   - frame: The frame.
    ///   - window: The app window's frame.
    /// - Returns: Whether it is inside.
    func isInside(_ frame: CGRect, _ window: CGRect) -> Bool {
        window.insetBy(dx: -Self.edgeTolerance, dy: -Self.edgeTolerance).contains(frame)
    }

    // MARK: Results

    @MainActor
    func testSavedNotSignedWithSigningOffIsPlainStatus() throws {
        let app = takePhoto(in: "notSignedByChoice")
        try expectResult("Saved, not signed", in: app, figure: "watch-saved")
        XCTAssertTrue(shutter(in: app).isEnabled)
    }

    @MainActor
    func testSavedNotSignedWithoutAReasonKeepsTheWarning() throws {
        let app = takePhoto(in: "notSignedNoReason")
        try expectResult("Saved, not signed", in: app, figure: "watch-saved-no-reason")
    }

    @MainActor
    func testSeveralPhotosSavedAndSigned() throws {
        let app = takePhoto(in: "severalSigned")
        try expectResult("Photos saved and signed", in: app, figure: "watch-several-signed")
    }

    @MainActor
    func testSeveralPhotosSavedNotAllSigned() throws {
        let app = takePhoto(in: "severalNotSigned")
        try expectResult("Photos saved, not all signed", in: app, figure: "watch-several-unsigned")
        app.terminate()
        let byChoice = takePhoto(in: "severalNotSignedByChoice")
        try expectResult("Photos saved, not all signed", in: byChoice, figure: "watch-several-unsigned-by-choice")
    }

    @MainActor
    func testAPhotoNotSavedPointsToThePhone() throws {
        let app = takePhoto(in: "notSaved")
        try expectResult("Not saved. Your phone shows why.", in: app, figure: "watch-failed")
    }

    /// A bracket that saved some of its photos and then failed says how many of how many were
    /// saved, never "not saved", with the warning mark and no signing line; VoiceOver reads both
    /// lines as one result (docs/plans/1.1.0-final.md, 3.31, item 1; design 29, strings 515 and
    /// 516). The simulated phone answers 3 of 5.
    @MainActor
    func testAPartSavedBracketSaysHowManyWereSaved() throws {
        let app = takePhoto(in: "savedSome")
        try expectResult("3 of 5 photos saved. Your iPhone shows why the others weren't.", in: app, figure: "watch-saved-some")
        XCTAssertGreaterThan(amberPixels(in: lastResult(in: app), of: app), 0, "a warning, not the seal")
        try checkSheet(
            in: app, title: "Last Photo", result: "3 of 5 photos saved.", lines: ["Your iPhone shows why the others weren't."],
            figure: "watch-sheet-saved-some")
    }

    /// Issue #149: the phone stopped waiting before the photo was saved (string 194).
    @MainActor
    func testAPhotoNotConfirmedPointsToThePhone() throws {
        let app = takePhoto(in: "notConfirmed")
        try expectResult("Can't confirm the photo. Check your phone.", in: app, figure: "watch-not-confirmed")
        XCTAssertGreaterThan(amberPixels(in: lastResult(in: app), of: app), 0, "a warning")
        try checkSheet(in: app, title: "Last Photo", result: "Can't confirm the photo. Check your phone.", lines: [], figure: "watch-sheet-not-confirmed")
    }

    @MainActor
    func testABusyPhoneTakesNothing() throws {
        let app = takePhoto(in: "busy")
        try expectResult("The camera was busy. No photo taken.", in: app, figure: "watch-busy")
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)), "the shutter is back")
    }

    /// Different versions are the status, not a result (issue #171): the photo isn't taken.
    @MainActor
    func testDifferentVersionsAskForAnUpdate() throws {
        let app = takePhoto(in: "otherVersion")
        XCTAssertTrue(waitForLabel(status(in: app), "Update the app on your phone and watch"), status(in: app).label)
        XCTAssertFalse(shutter(in: app).isEnabled)
        XCTAssertFalse(lastResult(in: app).exists)
        attachScreenshot(of: app, named: "watch-update")
        try audit(app)
    }

    @MainActor
    func testNoPhotoTakenWhenTheCameraStops() throws {
        let app = takePhoto(in: "becomesUnavailable")
        // The same screen is audited in testAWarningAfterAPhotoKeepsTheResultAsTheChip
        // (docs/TESTING.md, "Audit coverage").
        expectLastPhoto("No photo taken.", in: app)
        XCTAssertEqual(lastResult(in: app).value as? String, "whole", "the chip's words are cut short")
        attachScreenshot(of: app, named: "watch-not-taken")
        XCTAssertEqual(status(in: app).label, "Camera not available")
        XCTAssertFalse(shutter(in: app).isEnabled)
    }

    // MARK: Statuses

    @MainActor
    func testTakingThePhotoDisablesTheShutter() throws {
        let app = takePhoto(in: "taking")
        XCTAssertTrue(waitForLabel(status(in: app), "Taking photo…"), status(in: app).label)
        XCTAssertFalse(shutter(in: app).isEnabled)
        attachScreenshot(of: app, named: "watch-taking")
    }

    @MainActor
    func testConnectingDisablesTheShutter() throws {
        let app = launch("connecting")
        XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(status(in: app).label, "Connecting…")
        XCTAssertFalse(shutter(in: app).isEnabled)
        attachScreenshot(of: app, named: "watch-connecting")
    }

    @MainActor
    func testEveryCameraUnavailableMessage() throws {
        let messages = [
            ("needsPermission", "Camera access needed", "watch-no-access"),
            ("noCamera", "No camera to use", "watch-no-camera"),
        ]
        for (scenario, message, figure) in messages {
            let app = launch(scenario)
            XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
            XCTAssertTrue(waitForLabel(status(in: app), message), status(in: app).label)
            XCTAssertFalse(shutter(in: app).isEnabled)
            attachScreenshot(of: app, named: figure)
            app.terminate()
        }
    }

    @MainActor
    func testTheButtonsKeepTheirMinimumHeight() throws {
        let app = launch("countdown")
        let cancel = app.buttons["WatchCancelTimer"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(cancel.frame.height, Self.buttonMinHeight)
        attachScreenshot(of: app, named: "watch-countdown")
        app.terminate()
        let ready = launch("ready")
        XCTAssertTrue(shutter(in: ready).waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(shutter(in: ready).frame.height, Self.buttonMinHeight)
        attachScreenshot(of: ready, named: "watch-ready")
    }

    // MARK: Largest text size, right to left, double-length text

    /// Issue #198: the size is proven first, and the last control of the column, Delay, needs at
    /// least one swipe to reach (design, 26.8). A layout that stops scrolling, or a size that
    /// stops being applied, fails.
    @MainActor
    func testTheLargestTextSizeScrollsToEveryControl() throws {
        let app = launchAtTheLargestTextSize("unreachable", status: "Can't reach your phone")
        attachScreenshot(of: app, named: "watch-largest-warning")
        expectAScroll(scroll(to: app.buttons["WatchDelay"], in: app), in: app, to: "Delay")
        attachScreenshot(of: app, named: "watch-largest-warning-scrolled")
        try audit(app)
        app.terminate()

        let countdown = launchAtTheLargestTextSize("countdown", status: "Photo in 10 seconds")
        attachScreenshot(of: countdown, named: "watch-largest-countdown")
        scroll(to: countdown.buttons["WatchCancelTimer"], in: countdown)
        expectAScroll(scroll(to: countdown.buttons["WatchDelay"], in: countdown), in: countdown, to: "Delay")
        try audit(countdown)
    }

    /// Issue #198: the size is proven first, and the last option of the Delay list needs at least
    /// one swipe to reach (design, 26.8).
    @MainActor
    func testTheDelayListAtTheLargestTextSize() throws {
        let app = launchAtTheLargestTextSize("ready", status: "Camera ready")
        let delay = app.buttons["WatchDelay"]
        XCTAssertTrue(delay.waitForExistence(timeout: 10))
        scroll(to: delay, in: app)
        delay.tap()
        let tenSeconds = app.buttons["10 seconds"]
        XCTAssertTrue(tenSeconds.waitForExistence(timeout: 10))
        attachScreenshot(of: app, named: "watch-largest-delay")
        try audit(app)
        expectAScroll(scroll(to: tenSeconds, in: app), in: app, to: "The last option")
        try audit(app)
    }

    @MainActor
    func testRightToLeft() throws {
        let app = takePhoto(in: "notSignedByChoice", extraArguments: Self.rightToLeft)
        try expectResult("Saved, not signed", in: app, figure: "watch-rtl")
        let delay = app.buttons["WatchDelay"]
        // The layout mirrors: Delay leads on the right, the chip trails on the left (26.7).
        XCTAssertGreaterThan(delay.frame.midX, lastResult(in: app).frame.midX)
        scroll(to: delay, in: app)
        delay.tap()
        XCTAssertTrue(app.buttons["3 seconds"].waitForExistence(timeout: 10))
        attachScreenshot(of: app, named: "watch-rtl-delay")
        try audit(app)
    }

    @MainActor
    func testDoubleLengthText() throws {
        let app = launch("unreachable", extraArguments: Self.doubleLength)
        XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
        let warning = "Can't reach your phone"
        XCTAssertTrue(waitForLabel(status(in: app), "\(warning) \(warning)"), status(in: app).label)
        attachScreenshot(of: app, named: "watch-long-text-warning")
        try audit(app)
        app.terminate()

        let ready = launch("ready", extraArguments: Self.doubleLength)
        XCTAssertTrue(shutter(in: ready).waitForExistence(timeout: 10))
        XCTAssertEqual(shutter(in: ready).label, "Take Photo Take Photo")
        XCTAssertGreaterThanOrEqual(shutter(in: ready).frame.height, Self.buttonMinHeight)
        attachScreenshot(of: ready, named: "watch-long-text")
        try audit(ready)
        let delay = ready.buttons["WatchDelay"]
        scroll(to: delay, in: ready)
        delay.tap()
        XCTAssertTrue(ready.buttons["3 seconds"].waitForExistence(timeout: 10))
        attachScreenshot(of: ready, named: "watch-long-text-delay")
        try audit(ready)

        // Double-length text in a right-to-left layout.
        ready.terminate()
        let mirrored = launch("ready", extraArguments: Self.doubleLength + Self.rightToLeft)
        XCTAssertTrue(shutter(in: mirrored).waitForExistence(timeout: 10))
        attachScreenshot(of: mirrored, named: "watch-long-text-rtl")
        try audit(mirrored)
    }
}
