import XCTest

/// UI tests for the astro helper (issue #60) and the focus magnifier in night mode, against the
/// simulated backend. The `manual` scenario's wide lens has Bayer RAW, manual exposure and
/// manual focus, so the helper is offered there.
extension NopeAppUITests {
    /// Opens a pushed-list picker in a form and chooses a value.
    @MainActor
    private func choose(_ app: XCUIApplication, _ value: String, in picker: String) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", picker)).firstMatch
        XCTAssertTrue(row.appears(timeout: 10), picker)
        row.tap()
        let option = app.buttons[value].firstMatch
        XCTAssertTrue(option.appears(timeout: 10), value)
        option.tap()
        XCTAssertTrue(row.appears(timeout: 10), "back from the \(picker) list")
    }

    /// Astro is a switch at the head of Interval Shooting (issue #214): turning it on puts
    /// Astro's settings in place of the interval rows, with no Start; turning it off brings the
    /// rows back with their values. The camera shows Interval selected and Astro's card.
    @MainActor
    func testTheAstroSwitchReplacesTheIntervalRows() throws {
        let app = launch("manual")
        chooseDrive(app, "Interval Shooting")
        let row = astroSwitch(app)
        XCTAssertFalse(isOn(row))
        XCTAssertTrue(app.buttons["Start"].appears(timeout: 10))
        XCTAssertTrue(app.navigationBars["Interval Shooting"].exists)

        flipSwitch(row)
        XCTAssertTrue(app.descendants(matching: .any)["AstroStartsFromShutter"].appears(timeout: 10))
        XCTAssertTrue(isOn(astroSwitch(app)))
        XCTAssertFalse(app.buttons["Start"].exists, "Astro starts from the shutter")
        XCTAssertTrue(app.navigationBars["Interval Shooting"].exists, "the title stays")
        // As for the other form screens at the default size, the iOS 27.2 Simulator reports form
        // text as "partially unsupported" Dynamic Type; the form is audited at the largest size
        // in testAstroAtTheLargestTextSizeAndRightToLeft.
        try auditAstroSheet(app)
        // Under the sheet's large title (issue #285) the estimate starts below the window, and the
        // form makes a row only as it scrolls into view. Then back to the top, for the switch.
        let total = element(app, containing: "Exposure Time in All")
        var scrolls = 0
        for _ in 0..<4 where !total.exists || !total.isHittable {
            app.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(total.exists)
        for _ in 0..<scrolls { app.swipeDown() }

        flipSwitch(astroSwitch(app))
        XCTAssertTrue(app.buttons["Start"].appears(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["AstroStartsFromShutter"].exists)
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Interval")).firstMatch
                .appears(timeout: 5))
        XCTAssertFalse(element(app, containing: "Astro frames").exists)
        XCTAssertTrue(app.buttons["Interval Settings"].exists)

        // On: Interval stays selected, the card is Astro's, and its settings open the same sheet.
        turnOnAstro(app)
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Interval")).firstMatch.exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == %@", "Astro")).firstMatch.exists, "no Astro word")
        app.buttons["Astro Settings"].tap()
        XCTAssertTrue(isOn(astroSwitch(app)))
        XCTAssertTrue(app.navigationBars["Interval Shooting"].exists)
    }

    /// While the frames run, the switch is disabled, with its reason under it. On iPad the drive
    /// strip is drawn over the picture and is set aside while the frames run, with the running
    /// card in its place (decision 107 (a)), so no word opens the sheet there.
    @MainActor
    func testTheAstroSwitchIsDisabledWhileTheFramesRun() throws {
        let app = launch("astro")
        turnOnAstro(app, closesSheet: false)
        choose(app, "300", in: "Frames")
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
        app.buttons["Take Photo"].tap()
        let stop = app.buttons["Stop Frames"]
        XCTAssertTrue(stop.appears(timeout: 20))
        let brighten = app.buttons["Brighten Screen"]
        if brighten.appears(timeout: 2) { brighten.tap() }
        if isPad {
            // The running card has taken the strip's place (decision 107 (a)). The sheet, open
            // before the frames start, could still show the disabled switch if the Space bar
            // started them, but on the iPad Simulator Space doesn't reach the Camera menu's
            // command (testSpaceTakesAPhoto, issue #145).
            XCTAssertTrue(
                app.descendants(matching: .any)["driveStrip"].waitForNonExistence(timeout: 5), "the switch is set aside")
            XCTAssertTrue(stop.isHittable)
            try audit(app)
        } else {
            // The card is the running one; the selected Interval word still opens the sheet.
            driveStripWord(app, "Interval").tap()
            let row = astroSwitch(app)
            XCTAssertFalse(row.isEnabled)
            assertTapsLeaveADisabledSwitch(app, row)
            XCTAssertTrue(element(app, containing: "Astro can be turned off when the frames end.").exists)
            try auditAstroSheet(app)
            // Closed with Done, and waited for: after a swipe that left the sheet up, the taps
            // on Brighten Screen and Stop below had no point to hit and the frames went on.
            let sheet = app.navigationBars["Interval Shooting"]
            sheet.buttons["Done"].tap()
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 5), "Interval Shooting is still open")
        }
        // The screen dims when the frames begin, and a tap on a dimmed screen only brightens it.
        // The frames begin when the 10-second start delay ends, which can be after the checks
        // above: on the iOS 26.5 Simulator, and on iOS 27.2 at times, Stop was tapped on the
        // dimmed screen and the frames went on. So the test waits for the first frame, then
        // brightens the screen if it dimmed, before Stop.
        XCTAssertTrue(element(app, containing: "Frame ").appears(timeout: 20), "the frames didn't begin")
        if brighten.appears(timeout: 5) { brighten.tap() }
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 10))
    }

    @MainActor
    func testAstroHelperIsRedOnBlackAndSetsUpTheFrames() throws {
        let app = launch("manual", extraArguments: Self.signingOn + ["-NopeSimulatedViewfinder", "white"])
        // Astro turns on in Interval Shooting and selects no Timer, so no self-timer or burst
        // runs with its own start delay and frame count.
        turnOnAstro(app)
        XCTAssertFalse(
            app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Timer")).firstMatch.exists)
        // Night mode comes on with the helper; the viewfinder keeps its natural colors.
        XCTAssertTrue(element(app, containing: "Astro frames: 20").appears(timeout: 10))
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0, "white, blue or other colors remain")
        // Manual controls come on, with the helper's focus, shutter and ISO.
        XCTAssertTrue(app.buttons["manualRowManualTools"].appears(timeout: 10))
        try audit(app)

        let viewfinderFrame = app.otherElements["Viewfinder"].frame
        app.buttons["Astro Settings"].tap()
        XCTAssertTrue(element(app, containing: "never stacks or merges them").appears(timeout: 10))
        // Below the Astro switch the estimate may start below the window (issue #214), more so
        // under the sheet's large title (issue #285); the form makes a row only as it scrolls into
        // view.
        let storage = element(app, containing: "Storage, at Most")
        var scrolls = 0
        for _ in 0..<4 where !storage.exists || !storage.isHittable {
            app.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(storage.exists)
        XCTAssertTrue(element(app, containing: "Exposure Time in All").exists)
        // Back to the top, so no row is under the navigation bar's scroll edge for the audits.
        for _ in 0..<scrolls { app.swipeDown() }
        settle()
        // The natural-color viewfinder (white here) shows at the sheet's rounded top corners.
        XCTAssertEqual(nonRedPixels(app, outside: viewfinderFrame), 0, "the settings are red on black too")
        try auditAstroSheet(app)
        choose(app, "5", in: "Frames")
        // The start delay stays at its default 10 seconds: with 3 the countdown could end before
        // "First frame in" and Stop Frames were read.
        try auditAstroSheet(app)
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
        XCTAssertTrue(element(app, containing: "Astro frames: 5").appears(timeout: 10))

        // The shutter counts the start delay down on the Astro card, then takes the frames, each
        // saved as its own photo.
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "First frame in").appears(timeout: 5))
        XCTAssertTrue(app.buttons["Stop Frames"].exists)
        let thumbnail = app.descendants(matching: .any)["Last Photo"]
        XCTAssertTrue(
            XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS %@", "5 photos saved"), object: thumbnail)],
                timeout: 45) == .completed)
        try audit(app)

        // Single on the drive strip turns the helper off; night
        // mode, which the helper turned on, goes back off with the manual controls
        // (AstroNightModeUITests covers the other cases).
        driveStripWord(app, "Single").tap()
        XCTAssertTrue(element(app, containing: "Astro frames").waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["manualRowManualTools"].exists, "manual controls go back off")
        XCTAssertGreaterThan(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0, "night mode goes back off")
    }

    @MainActor
    func testAstroFramesShowProgressAndStop() throws {
        let app = launch("astro", extraArguments: Self.nightModeOn)
        turnOnAstro(app)
        app.buttons["Astro Settings"].tap()
        choose(app, "300", in: "Frames")
        choose(app, "3 seconds", in: "Start Delay")
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
        app.buttons["Take Photo"].tap()
        // The screen stays awake and dims while the frames run (issue #48's screen keeper).
        let brighten = app.buttons["Brighten Screen"]
        XCTAssertTrue(brighten.appears(timeout: 15))
        try audit(app)
        brighten.tap()
        let stop = app.buttons["Stop Frames"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "of 300").exists)
        try audit(app)
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 10))
        XCTAssertTrue(element(app, containing: "Astro frames: 300").appears(timeout: 10))
    }

    /// The frame number "Frame n of 300" shows, or `nil`.
    @MainActor
    private func frameNumber(_ app: XCUIApplication) -> Int? {
        // One snapshot: `nil` while the card is between texts, without failing the test.
        guard let label = (try? element(app, containing: "of 300").snapshot())?.label else { return nil }
        return label.split(separator: " ").compactMap { Int($0) }.first
    }

    /// Leaving the app pauses the frames; coming back counts the start delay down again and the
    /// run continues from where it was (issue #64, owner decision).
    @MainActor
    func testAstroFramesPauseWhenLeavingAndContinueOnReturn() throws {
        let app = launch("astro")
        turnOnAstro(app)
        app.buttons["Astro Settings"].tap()
        choose(app, "300", in: "Frames")
        choose(app, "3 seconds", in: "Start Delay")
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
        app.buttons["Take Photo"].tap()
        let brighten = app.buttons["Brighten Screen"]
        XCTAssertTrue(brighten.appears(timeout: 15))
        brighten.tap()
        let stop = app.buttons["Stop Frames"]
        XCTAssertTrue(stop.appears(timeout: 5))
        // Polled with waitUntil: a predicate that queries the app inside an XCTWaiter can stall
        // the test runner (``waitUntil(timeout:poll:_:)``).
        XCTAssertTrue(waitUntil(timeout: .seconds(20)) { (frameNumber(app) ?? 0) >= 3 }, "the frames didn't start")

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackgroundSuspended, timeout: 10) || app.state == .runningBackground)
        // Fixed wait: the run is checked after time away from the app.
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "Away from the app")], timeout: 3)
        app.activate()
        XCTAssertTrue(stop.appears(timeout: 10), "the run is still there")
        let pausedAt = try XCTUnwrap(frameNumber(app))
        // The start delay counts down again before the next frame, then the run continues.
        XCTAssertTrue(waitUntil(timeout: .seconds(30)) { (frameNumber(app) ?? 0) > pausedAt + 1 }, "the run didn't continue")
        if brighten.exists { brighten.tap() }
        try audit(app)
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 10))
        XCTAssertTrue(element(app, containing: "Astro frames: 300").appears(timeout: 10))
    }

    /// Turns Astro on in Interval Shooting and sets a short run: `frames` frames after the
    /// 3-second start delay, then closes the sheet.
    @MainActor
    private func setUpShortAstroRun(_ app: XCUIApplication, frames: String) {
        turnOnAstro(app, closesSheet: false)
        choose(app, frames, in: "Frames")
        choose(app, "3 seconds", in: "Start Delay")
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
    }

    /// The Astro card's text, read as VoiceOver reads its value: the frames, then the second line.
    @MainActor
    private func astroCardValue(_ app: XCUIApplication) -> String {
        (try? app.buttons["Astro Settings"].snapshot().value as? String) ?? ""
    }

    /// Astro's card shows how a run ended, as the interval card does (owner decision,
    /// 2026-12-06): a run that took all its frames says so with the frames saved, in place of the
    /// summary, until the next action, here a new frame count. The sentence is the one VoiceOver
    /// hears.
    @MainActor
    func testTheAstroCardSaysWhenTheFramesFinished() throws {
        let app = launch("astro")
        setUpShortAstroRun(app, frames: "5")
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(
            waitUntil(timeout: .seconds(60)) { self.astroCardValue(app).contains("Astro finished. Frames saved: 5") },
            "the card says the run finished: \(astroCardValue(app))")
        let brighten = app.buttons["Brighten Screen"]
        if brighten.exists { brighten.tap() }
        XCTAssertTrue(element(app, containing: "Astro finished. Frames saved: 5").exists, "the line is on the card")
        try audit(app)

        app.buttons["Astro Settings"].tap()
        choose(app, "10", in: "Frames")
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
        XCTAssertTrue(
            waitUntil(timeout: .seconds(10)) { self.astroCardValue(app).hasPrefix("Astro frames: 10") },
            "\(astroCardValue(app))")
        XCTAssertFalse(astroCardValue(app).contains("Astro finished"), "a change clears the end")
    }

    /// A run that stopped by itself says why on Astro's card: here the battery, at 2% and not
    /// charging, stops the run before its first frame.
    @MainActor
    func testTheAstroCardSaysWhyTheFramesStopped() throws {
        let app = launch("astro", extraArguments: ["-NopeSimulatedDeviceStatus", "lowBattery"])
        setUpShortAstroRun(app, frames: "5")
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(
            waitUntil(timeout: .seconds(30)) { self.astroCardValue(app).contains("Astro stopped: the battery is low. Frames saved: 0") },
            "the card says why the run stopped: \(astroCardValue(app))")
        let brighten = app.buttons["Brighten Screen"]
        if brighten.exists { brighten.tap() }
        try audit(app)
        // Turning Astro off is a next action too: the interval card has no Astro line.
        app.buttons["Astro Settings"].tap()
        let row = astroSwitch(app)
        flipSwitch(row)
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { !self.isOn(row) })
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        done.tap()
        XCTAssertTrue(app.buttons["Interval Settings"].waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, containing: "Astro stopped").exists)
    }

    @MainActor
    func testAstroAtTheLargestTextSizeAndRightToLeft() throws {
        let large = launch("manual", extraArguments: Self.largestTextSize)
        turnOnAstro(large)
        XCTAssertTrue(element(large, containing: "Astro frames").appears(timeout: 10))
        try auditScrollingScreen(large)
        // The sheet's rows grow with the text (its audit skips Dynamic Type, as Manual Tools' does:
        // the audit reports Form rows it pushes out of the window while enlarging the text).
        let settingsButton = large.buttons["Astro Settings"]
        var scrolls = 0
        while !settingsButton.isHittable && scrolls < 6 {
            large.swipeUp()
            scrolls += 1
        }
        settingsButton.tap()
        let total = large.staticTexts["Exposure Time in All"]
        scrolls = 0
        while !(total.exists && large.windows.firstMatch.frame.contains(total.frame)) && scrolls < 8 {
            large.swipeUp()
            scrolls += 1
        }
        XCTAssertGreaterThan(total.frame.height, 40, "the row's text is enlarged")
        large.terminate()

        let rightToLeft = launch("manual", extraArguments: Self.rightToLeft)
        turnOnAstro(rightToLeft)
        XCTAssertTrue(element(rightToLeft, containing: "Astro frames").appears(timeout: 10))
        try audit(rightToLeft)
        rightToLeft.buttons["Astro Settings"].tap()
        XCTAssertTrue(rightToLeft.descendants(matching: .any)["AstroStartsFromShutter"].appears(timeout: 10))
        try auditAstroSheet(rightToLeft)
        // The estimate starts below the window under the sheet's large title (issue #285).
        let mirroredTotal = element(rightToLeft, containing: "Exposure Time in All")
        scrollUntilHittable(rightToLeft, mirroredTotal)
        XCTAssertTrue(mirroredTotal.exists)
    }

    // MARK: - Magnifier in night mode

    /// The color class a quarter of the way across the viewfinder, at its middle height: black
    /// (`other`) on the target viewfinder, and the target's white (or Red Viewfinder's dimmed red)
    /// once the 3× magnifier enlarges the middle third.
    @MainActor
    private func quarterColor(_ app: XCUIApplication) -> PixelColor {
        settle()
        let frame = app.otherElements["Viewfinder"].frame
        return centerColor(app, of: CGRect(x: frame.minX + frame.width / 4, y: frame.midY, width: 0, height: 0))
    }

    @MainActor
    func testMagnifierEnlargesTheNaturalAndTheRedNightViewfinder() throws {
        for (arguments, color) in [(Self.nightModeOn, PixelColor.white), (Self.redViewfinder, .dimRed)] {
            let app = launch("aids", extraArguments: arguments + ["-NopeSimulatedViewfinder", "target"])
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            XCTAssertEqual(quarterColor(app), .other, "the target is black a quarter of the way across")
            quickControl(app, "Magnify")
            closeTray(app)
            XCTAssertEqual(quarterColor(app), color, "the magnifier enlarges the viewfinder")
            try audit(app)
            app.terminate()
        }
    }
}

extension NopeAppUITests {
    /// Audits the Interval Shooting sheet at its top while Astro is on, with one finding set
    /// aside: "Potentially inaccessible text" that names no element (docs/TESTING.md, "Unplaced
    /// text on a sheet"). Every other finding fails. The sheet's texts are checked by name instead.
    @MainActor
    func auditAstroSheet(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) throws {
        assertTextsAreElements(
            app,
            [
                "Long exposures for the night sky", "never stacks or merges them", "Frames", "Start Delay",
                "Astro starts from the shutter button.", "Each Frame", "Set when Astro is turned on",
            ], file: file, line: line)
        try auditVisibleElements(app, skipDynamicType: true, alsoIgnoring: Self.isTextFindingWithoutAnElement)
    }
}
