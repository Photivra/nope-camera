import XCTest

/// UI tests for the idle pause (issue #179; docs/design/release-1.1.md, 37.2 and 37.3): the
/// message in the picture's place after the idle period, with audits at the default and the
/// largest text size, in Night Mode and right to left; a touch resumes and takes no photo; a
/// Siri request resumes and is carried out; no pause while the Light Meter page is open or while
/// an assistive technology is simulated; the Voice Control name.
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
        XCTAssertTrue(message.waitForExistence(timeout: 30), "the camera didn't pause")
        XCTAssertEqual(message.label, Self.cameraPausedText)
        try audit(app)
        // A touch anywhere, here on the shutter's place, resumes and presses nothing.
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(message.waitForNonExistence(timeout: 10), "the touch didn't resume the camera")
        XCTAssertFalse(lastPhoto(app, says: "Saved", timeout: 2), "the touch took a photo")
        // It pauses again after the same time without a touch.
        XCTAssertTrue(message.waitForExistence(timeout: 30), "the camera didn't pause again")
    }

    @MainActor
    func testTheCameraPausedMessageAtTheLargestTextSizeInNightModeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.nightModeOn, Self.rightToLeft] {
            let app = launch("slowSaving", extraArguments: Self.shortIdlePause + arguments)
            let message = cameraPausedMessage(app)
            XCTAssertTrue(message.waitForExistence(timeout: 30), "the camera didn't pause with \(arguments)")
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
        XCTAssertTrue(message.waitForExistence(timeout: 14), "the camera didn't pause before the request")
        let answer = app.staticTexts["SimulatedShortcutResult"]
        XCTAssertTrue(answer.waitForExistence(timeout: 40))
        XCTAssertTrue(answer.label.hasPrefix("Photo saved."), answer.label)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 5))
    }

    @MainActor
    func testNoPauseWhileAnAssistiveTechnologyRuns() throws {
        let app = launch("slowSaving", extraArguments: Self.shortIdlePause + Self.assistiveTechnologyOn)
        waitForTheShutter(app)
        XCTAssertFalse(cameraPausedMessage(app).waitForExistence(timeout: 12), "the camera paused with VoiceOver on")
    }

    @MainActor
    func testNoPauseWhileTheLightMeterIsOpen() throws {
        // A longer period, so the way to the Light Meter page takes less than it.
        let app = launch(
            "lightMeter",
            extraArguments: ["-NopeSimulatedIdlePauseSeconds", "15", "-NopeSettings.showsManualControls", "YES"])
        manualMenu(app, "Pro Tools")
        let row = app.buttons["lightMeterRow"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let bar = app.navigationBars["Light Meter"]
        XCTAssertTrue(bar.waitForExistence(timeout: 10))
        // Longer than the period, on the page.
        Thread.sleep(forTimeInterval: 20)
        XCTAssertTrue(bar.exists)
        // Back to Pro Tools, then Done closes it.
        app.navigationBars.buttons.firstMatch.tap()
        let done = app.buttons["Done"]
        scrollUntilHittable(app, done)
        done.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 10))
        // The idle time counts from the page's close.
        XCTAssertFalse(cameraPausedMessage(app).waitForExistence(timeout: 5), "the camera paused at once")
        XCTAssertTrue(cameraPausedMessage(app).waitForExistence(timeout: 30), "the camera didn't pause after the period")
    }
}
