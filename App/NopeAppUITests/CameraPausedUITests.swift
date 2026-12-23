import XCTest

/// UI tests for the idle pause (issue #179; docs/design/release-1.1.md, 37.2 and 37.3): the
/// message in the picture's place after the idle period, with audits at the default and the
/// largest text size, in Night Mode and right to left; a touch resumes and takes no photo; a
/// Siri request resumes and is carried out; no pause during a burst or its saves, while Compare
/// or the Light Meter page is open, or while an assistive technology is simulated. Also the
/// message of a camera that stays stopped after runtime errors (issue #402), in the same place.
///
/// The period is shortened with the Debug-only `-NopeSimulatedIdlePauseSeconds`
/// (`CameraIdlePause`); the rule itself is the unit tests' (`IdleRulesTests`), on a fake clock.
extension NopeAppUITests {
    /// The idle period for these tests: 4 seconds.
    static let shortIdlePause = ["-NopeSimulatedIdlePauseSeconds", "4"]

    /// The paused message.
    static let cameraPausedText = "Camera paused to save battery. Tap to resume."

    /// The paused message's button.
    @MainActor
    func cameraPausedMessage(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["cameraPausedMessage"]
    }

    @MainActor
    func testTheCameraPausesAndATouchResumesWithoutAPhoto() throws {
        let app = launch("slowSaving", extraArguments: Self.shortIdlePause)
        let message = cameraPausedMessage(app)
        XCTAssertTrue(message.appears(timeout: 30), "the camera didn't pause")
        XCTAssertEqual(message.label, Self.cameraPausedText)
        try audit(app)
        // A touch anywhere, here on the shutter's place, resumes and presses nothing.
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(message.waitForNonExistence(timeout: 10), "the touch didn't resume the camera")
        XCTAssertFalse(lastPhoto(app, says: "Saved", timeout: 2), "the touch took a photo")
        // It pauses again after the same time without a touch.
        XCTAssertTrue(message.appears(timeout: 30), "the camera didn't pause again")
    }

    /// A camera that stops after every start stays stopped once its restarts are used up, and a
    /// tap on the message starts it again and takes no photo. When the restarts end is the unit
    /// tests' (`SessionRestartTests`).
    @MainActor
    func testTheCameraThatKeepsStoppingIsStartedAgainFromItsMessage() throws {
        let app = launch("keepsStopping")
        let message = app.buttons["cameraFailedMessage"]
        XCTAssertTrue(message.appears(timeout: 30), "the camera didn't stay stopped")
        XCTAssertEqual(message.label, "The camera couldn't start. Tap to try again, or choose another lens.")
        try audit(app)
        message.tap()
        XCTAssertTrue(message.waitForNonExistence(timeout: 10), "the tap didn't start the camera")
        waitForTheShutter(app)
        XCTAssertFalse(message.exists, "the camera stopped again")
        XCTAssertFalse(lastPhoto(app, says: "Saved", timeout: 2), "the tap took a photo")
    }

    @MainActor
    func testTheCameraPausedMessageAtTheLargestTextSizeInNightModeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.nightModeOn, Self.rightToLeft] {
            let app = launch("slowSaving", extraArguments: Self.shortIdlePause + arguments)
            let message = cameraPausedMessage(app)
            XCTAssertTrue(message.appears(timeout: 30), "the camera didn't pause with \(arguments)")
            XCTAssertTrue(message.isHittable)
            if arguments == Self.nightModeOn {
                // The card, inside the button's 16-point padding (which shows the viewfinder) and
                // clear of its rounded corners.
                let card = message.frame.insetBy(dx: 28, dy: 28)
                XCTAssertEqual(nonRedPixels(app, inside: card), 0, "the message isn't red on black")
                XCTAssertGreaterThan(redPixels(app, inside: card), 0, "the message's words aren't red")
            }
            try audit(app, checksDynamicType: arguments == Self.largestTextSize)
            app.terminate()
        }
    }

    @MainActor
    func testASiriRequestResumesThePausedCameraAndTakesThePhoto() throws {
        let app = launch(
            "slowSaving",
            extraArguments: Self.shortIdlePause + [
                "-NopeSimulatedShortcut", "0", "-NopeSimulatedShortcutAfter", "15",
                "-NopeSettings.assistantAccess", "YES", "-NopeSettings.assistantAsk", "never",
            ])
        let message = cameraPausedMessage(app)
        XCTAssertTrue(message.appears(timeout: 14), "the camera didn't pause before the request")
        let answer = app.staticTexts["SimulatedShortcutResult"]
        XCTAssertTrue(answer.appears(timeout: 40))
        XCTAssertTrue(answer.label.hasPrefix("Photo saved."), answer.label)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 5))
    }

    @MainActor
    func testNoPauseWhileAnAssistiveTechnologyRuns() throws {
        let app = launch("slowSaving", extraArguments: Self.shortIdlePause + Self.assistiveTechnologyOn)
        waitForTheShutter(app)
        XCTAssertFalse(cameraPausedMessage(app).appears(timeout: 12), "the camera paused with VoiceOver on")
    }

    /// A burst, then its saves, run for longer than the period: the camera doesn't pause during
    /// either (a pause would end the burst before its 50 photos), and the idle time counts from
    /// the end of the last save.
    @MainActor
    func testNoPauseDuringABurstOrItsSaves() throws {
        let app = launch("burst", extraArguments: ["-NopeSimulatedIdlePauseSeconds", "15"])
        chooseDrive(app, "Burst")
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.appears(timeout: 10))
        start.tap()
        // 50 photos, each saved in half a second, one at a time: about 25 seconds.
        XCTAssertTrue(
            element(app, containing: "Burst stopped at 50 photos").appears(timeout: 90),
            "the burst didn't run to its 50 photos")
        let message = cameraPausedMessage(app)
        XCTAssertFalse(message.appears(timeout: 5), "the camera paused at once after the saves")
        XCTAssertTrue(message.appears(timeout: 30), "the camera didn't pause after the period")
    }

    /// Compare stays open for longer than the period: the camera isn't paused under it, and the
    /// idle time counts from its close.
    @MainActor
    func testNoPauseWhileCompareIsOpen() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedIdlePauseSeconds", "15"])
        let allow = app.buttons["Continue"]
        if allow.appears(timeout: 10) { allow.tap() }
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20))
        quickControl(app, "Compare")
        closeTray(app)
        shutter.tap()
        let comparison = app.descendants(matching: .any)["Comparison"]
        XCTAssertTrue(app.descendants(matching: .any)["ComparisonPicture"].appears(timeout: 20))
        // Fixed wait: the test checks that Compare isn't paused after the idle period, so the period has to
        // pass.
        // Longer than the period, in Compare.
        Thread.sleep(forTimeInterval: 20)
        XCTAssertTrue(comparison.exists)
        app.navigationBars.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(comparison.waitForNonExistence(timeout: 10))
        let message = cameraPausedMessage(app)
        XCTAssertFalse(message.appears(timeout: 5), "the camera paused under Compare")
        XCTAssertTrue(message.appears(timeout: 30), "the camera didn't pause after the period")
    }

    @MainActor
    func testNoPauseWhileTheLightMeterIsOpen() throws {
        // A longer period, so the way to the Light Meter page takes less than it.
        let app = launch(
            "lightMeter",
            extraArguments: ["-NopeSimulatedIdlePauseSeconds", "15", "-NopeSettings.showsManualControls", "YES"])
        openManualTools(app)
        let row = app.buttons["manualTools.lightMeter"]
        XCTAssertTrue(row.appears(timeout: 10))
        row.tap()
        let bar = app.navigationBars["Light Meter"]
        XCTAssertTrue(bar.appears(timeout: 10))
        // Fixed wait: the test checks that the page isn't paused after the idle period, so the period has to
        // pass.
        // Longer than the period, on the page.
        Thread.sleep(forTimeInterval: 20)
        XCTAssertTrue(bar.exists)
        // Back to Manual Tools, then Done in its top bar closes it.
        app.navigationBars.buttons.firstMatch.tap()
        closeManualTools(app)
        XCTAssertTrue(bar.waitForNonExistence(timeout: 10))
        // The idle time counts from the page's close.
        XCTAssertFalse(cameraPausedMessage(app).appears(timeout: 5), "the camera paused at once")
        XCTAssertTrue(cameraPausedMessage(app).appears(timeout: 30), "the camera didn't pause after the period")
    }
}
