import XCTest

/// Start Burst from the watch (issue #181; docs/design/release-1.1.md, 26.5 and 26.7): Start
/// Burst and Stop, the delayed burst with Cancel Timer, the burst's summary and why it ended, the
/// link lost during a burst, the labels and VoiceOver names. The phone is simulated.
extension NopeWatchUITests {
    /// The summary the simulated phone reports for its burst.
    static let simulatedSummary = "12 photos saved · 4.9 seconds · 2.2 a second"

    /// Launches a burst scenario and starts the burst.
    ///
    /// - Parameters:
    ///   - scenario: The simulated phone's scenario.
    ///   - extraArguments: More launch arguments.
    /// - Returns: The running app, with the burst running.
    @MainActor
    func startBurst(in scenario: String, extraArguments: [String] = []) -> XCUIApplication {
        let app = launch(scenario, extraArguments: extraArguments)
        XCTAssertTrue(waitForLabel(status(in: app), "Burst ready"), status(in: app).label)
        XCTAssertEqual(shutter(in: app).label, "Start Burst")
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        shutter(in: app).tap()
        return app
    }

    /// The Stop button while a burst runs.
    @MainActor
    func stopButton(in app: XCUIApplication) -> XCUIElement {
        app.buttons["WatchStopBurst"]
    }

    @MainActor
    func testStartBurstAndStop() throws {
        let app = startBurst(in: "burst")
        XCTAssertTrue(waitForLabel(status(in: app), "Burst, 12 photos"), status(in: app).label)
        XCTAssertTrue(stopButton(in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(stopButton(in: app).label, "Stop Burst")
        XCTAssertTrue(stopButton(in: app).isEnabled)
        attachScreenshot(of: app, named: "watch-burst-running")
        try audit(app)
        stopButton(in: app).tap()
        XCTAssertTrue(lastResult(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(
            waitForLabel(lastResult(in: app), "Last burst, 12 photos, just now, Photos saved and signed"), lastResult(in: app).label)
        XCTAssertTrue(waitForLabel(status(in: app), "Burst ready"), status(in: app).label)
        XCTAssertEqual(shutter(in: app).label, "Start Burst")
        attachScreenshot(of: app, named: "watch-burst-chip")
        try audit(app)
        try checkSheet(
            in: app, title: "Last Burst", result: "Photos saved and signed", lines: [Self.simulatedSummary],
            figure: "watch-burst-sheet")
    }

    @MainActor
    func testADelayedBurstCountsDownAndCanBeCancelled() throws {
        let app = launch("burst")
        XCTAssertTrue(waitForLabel(status(in: app), "Burst ready"), status(in: app).label)
        app.buttons["WatchDelay"].tap()
        XCTAssertTrue(app.buttons["10 seconds"].waitForExistence(timeout: 10))
        app.buttons["10 seconds"].tap()
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        attachScreenshot(of: app, named: "watch-burst-delay")
        try audit(app)
        shutter(in: app).tap()
        XCTAssertTrue(waitForLabel(status(in: app), "Burst in 10 seconds"), status(in: app).label)
        let cancel = app.buttons["WatchCancelTimer"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))
        attachScreenshot(of: app, named: "watch-burst-countdown")
        try audit(app)
        cancel.tap()
        expectLastPhoto("Timer canceled. No photo taken.", in: app)
        XCTAssertTrue(waitForLabel(status(in: app), "Burst ready"), status(in: app).label)
    }

    @MainActor
    func testABurstNotAllSignedSaysWhy() throws {
        let failed = startBurst(in: "burstNotAllSigned")
        XCTAssertTrue(stopButton(in: failed).waitForExistence(timeout: 10))
        stopButton(in: failed).tap()
        try checkSheet(
            in: failed, title: "Last Burst", result: "Photos saved, not all signed",
            lines: [
                Self.simulatedSummary,
                "Signing failed, so the photo was saved without a signature. Open the photo on your phone for details.",
            ], figure: "watch-burst-sheet-unsigned")
        failed.terminate()
        let byChoice = startBurst(in: "burstNotSignedByChoice")
        XCTAssertTrue(stopButton(in: byChoice).waitForExistence(timeout: 10))
        stopButton(in: byChoice).tap()
        try checkSheet(
            in: byChoice, title: "Last Burst", result: "Photos saved, not all signed",
            lines: [Self.simulatedSummary, "Sign Each Photo is off in the app's settings on your phone."],
            figure: "watch-burst-sheet-by-choice")
    }

    @MainActor
    func testAStoppedBurstSavingKeepsStartBurstUnavailable() throws {
        let app = startBurst(in: "burstSaving")
        XCTAssertTrue(stopButton(in: app).waitForExistence(timeout: 10))
        stopButton(in: app).tap()
        XCTAssertTrue(waitForLabel(status(in: app), "Saving 12 photos…"), status(in: app).label)
        XCTAssertEqual(shutter(in: app).label, "Start Burst")
        XCTAssertFalse(shutter(in: app).isEnabled)
        attachScreenshot(of: app, named: "watch-burst-saving")
        try audit(app)
    }

    /// Panel 21: the link is lost during a burst the watch started. The warning, Stop
    /// unavailable, and string 250 as its instruction.
    @MainActor
    func testALostLinkDuringABurstSaysThePhoneEndsIt() throws {
        let app = startBurst(in: "burstOutOfReach")
        XCTAssertTrue(waitForLabel(status(in: app), "Can't reach your phone"), status(in: app).label)
        XCTAssertTrue(stopButton(in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(stopButton(in: app).label, "Stop Burst")
        XCTAssertFalse(stopButton(in: app).isEnabled)
        // The compact fit on every watch (the owner, 2026-12-06), so on 41 mm and up the state fits
        // between the bars without scrolling, at the watch's own text size and at xLarge (it was
        // 162 points in 151 on 46 mm at xLarge without it). Still scrolling, accepted by the owner
        // on 2026-12-06 (docs/plans/notes-1.1/X.md): 40 mm, 137 points in 125 at the default size,
        // and 46 mm at xxxLarge, 153 in 151.
        let fitsHere = app.windows.firstMatch.frame.height > Self.smallestWatchHeight
        if fitsHere { XCTAssertTrue(columnFits(in: app), "the link lost during a burst fits") }
        attachScreenshot(of: app, named: "watch-burst-out-of-reach")
        try audit(app)
        app.terminate()
        let sized = startBurst(in: "burstOutOfReach", extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"])
        XCTAssertTrue(waitForLabel(status(in: sized), "Can't reach your phone"), status(in: sized).label)
        if fitsHere { XCTAssertTrue(columnFits(in: sized), "the link lost during a burst fits at xLarge") }
    }

    @MainActor
    func testBackInReachWithinTheGracePeriodShowsTheBurstAgain() throws {
        let app = startBurst(in: "burstBackInReach")
        XCTAssertTrue(waitForLabel(status(in: app), "Burst, 20 photos"), status(in: app).label)
        XCTAssertTrue(stopButton(in: app).isEnabled)
    }

    /// Panel 22: back in reach after the grace period. Burst ready, the chip, and the sheet
    /// ends with string 168.
    @MainActor
    func testABurstEndedByTheLostLinkSaysWhyInTheSheet() throws {
        let app = startBurst(in: "burstEndedByLostLink")
        XCTAssertTrue(lastResult(in: app).waitForExistence(timeout: 15))
        XCTAssertTrue(waitForLabel(status(in: app), "Burst ready"), status(in: app).label)
        try checkSheet(
            in: app, title: "Last Burst", result: "Photos saved and signed",
            lines: [Self.simulatedSummary, "The burst ended because the watch lost its connection."],
            figure: "watch-burst-sheet-lost-link")
    }

    /// Panel 26: with the wrist down a running burst shows no count, because the count isn't
    /// updated then, and Stop is an outline.
    @MainActor
    func testAlwaysOnDuringABurstShowsNoCount() throws {
        let app = startBurst(in: "burst", extraArguments: [Self.luminanceReduced])
        XCTAssertTrue(waitForLabel(status(in: app), "Burst"), status(in: app).label)
        XCTAssertTrue(stopButton(in: app).waitForExistence(timeout: 10))
        XCTAssertLessThanOrEqual(fillLevel(of: stopButton(in: app), in: app), Self.darkLevel, "only the outline is drawn")
        attachScreenshot(of: app, named: "watch-always-on-burst")
    }

    /// Issue #198 and 26.8: at the largest text size a running burst is scrolled to its last
    /// control and audited there.
    @MainActor
    func testARunningBurstAtTheLargestTextSize() throws {
        launchAtTheLargestTextSize("burst", status: "Burst ready").terminate()
        let app = startBurst(in: "burst", extraArguments: Self.largestTextSize)
        XCTAssertTrue(waitForLabel(status(in: app), "Burst, 12 photos"), status(in: app).label)
        try audit(app)
        expectAScroll(scroll(to: app.buttons["WatchDelay"], in: app), in: app, to: "Delay")
        try audit(app)
    }
}
