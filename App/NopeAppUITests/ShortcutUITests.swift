import XCTest

/// Siri and Shortcuts requests (issue #62), sent with the Debug-only `-NopeSimulatedShortcut`
/// launch argument through the same inbox the Take Photo intent uses, because XCTest can't speak
/// to Siri or run a shortcut.
final class ShortcutUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Launches the app with a simulated camera and a Take Photo request with this delay.
    @MainActor
    func launch(_ scenario: String, delaySeconds: Int) -> XCUIApplication {
        launch(scenario, request: String(delaySeconds))
    }

    /// Launches the app with a simulated camera and a request (`SimulatedShortcut`).
    @MainActor
    func launch(_ scenario: String, request: String) -> XCUIApplication {
        let app = XCUIApplication()
        // Signing on (off by default, issue #80), so Siri's answers about signed photos show.
        // Assistant Access on with no question (off by default, issue #82), so each request runs
        // as before; AssistantAccessUITests covers the check itself.
        app.launchArguments = [
            "-NopeSimulatedCamera", scenario, "-NopeSimulatedShortcut", request, "-NopeSimulatedSigning",
            "-NopeSettings.assistantAccess", "YES", "-NopeSettings.assistantAsk", "never",
        ]
        app.launchAfterThePreviousRunExits()
        return app
    }

    /// What Siri would say, once the request ends.
    @MainActor
    func result(_ app: XCUIApplication) -> XCUIElement {
        app.staticTexts["SimulatedShortcutResult"]
    }

    @MainActor
    func testARequestWithADelayCountsDownThenSaysThePhotoWasSaved() {
        // Ten seconds, so the countdown is still running when it is checked (on the CI runner a
        // three-second countdown had ended before the shutter's value was read), and no longer:
        // a longer delay is answered when the timer starts, not after the photo (issue #126,
        // `PhotoShortcut.longestDelayAnsweredAfterPhoto`).
        let app = launch("noRAW", delaySeconds: 10)
        // The self-timer runs as it does from the shutter, with its countdown on screen.
        XCTAssertTrue(app.buttons["Cancel Timer"].waitForExistence(timeout: 20))
        XCTAssertEqual(app.buttons["Take Photo"].value as? String, "Counting down. Press to cancel.")
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 30))
        XCTAssertEqual(message.label, "Photo saved and signed.")
    }

    @MainActor
    func testACancelledCountdownSaysNoPhotoWasTaken() {
        // Ten seconds, so Cancel Timer is still there when it is tapped; a longer delay would be
        // answered when the timer starts (issue #126).
        let app = launch("noRAW", delaySeconds: 10)
        let cancel = app.buttons["Cancel Timer"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 20))
        cancel.tap()
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 10))
        XCTAssertEqual(message.label, "The timer was canceled. No photo was taken.")
    }

    /// Issue #149: a photo that isn't taken and saved within the request's limit (15 seconds
    /// here; the `slowCapture` scenario's photo takes 25) ends the wait with an answer that
    /// claims nothing, the camera goes on with the photo, and the next request is answered by
    /// the camera itself, not "still doing an earlier request".
    @MainActor
    func testAPhotoNotConfirmedInTimeSaysSoAndFreesTheNextRequest() {
        let app = launch("slowCapture", request: "0,0")
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 40))
        XCTAssertEqual(message.label, "nope. is already taking a photo.", "the second request, after the first one's wait ran out")
        // The first photo is still saved, as the camera screen shows.
        XCTAssertTrue(app.buttons["Last Photo"].waitForExistence(timeout: 30))
    }

    /// Issue #149: the first answer, alone.
    @MainActor
    func testAPhotoNotConfirmedInTimeClaimsNothing() {
        let start = Date.now
        let app = launch("slowCapture", delaySeconds: 0)
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 40))
        XCTAssertEqual(
            message.label, "nope. didn't finish taking the photo in time. Open nope. to see whether it was saved.")
        XCTAssertLessThan(Date.now.timeIntervalSince(start), 35, "the wait ended at its limit, before the photo")
    }

    @MainActor
    func testARequestWithoutCameraAccessSaysWhy() {
        let app = launch("denied", delaySeconds: 0)
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 20))
        XCTAssertEqual(message.label, "Camera access is off for nope. You can turn it on in the Settings app.")
    }

    @MainActor
    func testACountTakesABurstThenSaysThePhotosWereSaved() {
        let app = launch("noRAW", request: "burst3")
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 30))
        XCTAssertEqual(message.label, "Photos saved and signed.")
        // The burst of a chosen count isn't announced as stopped at the most one burst takes.
        XCTAssertFalse(app.staticTexts["Burst stopped at 3 photos, the most one burst takes."].exists)
    }

    @MainActor
    func testSwitchingLensesSaysWhichCamera() {
        let app = launch("slowSaving", request: "lens-ultraWide")
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 20))
        XCTAssertEqual(message.label, "Now using the ultra wide camera.")
        XCTAssertTrue(app.buttons["Ultra Wide"].isSelected)
    }

    /// Switch Lens during an interval series (issue #96): Siri says the app is busy and the lens
    /// didn't change, and the lens in use stays selected.
    @MainActor
    func testSwitchingLensesDuringASeriesSaysTheLensDidNotChange() {
        let app = launch("slowSaving", request: "interval,lens-ultraWide")
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 30))
        XCTAssertEqual(message.label, "nope. is busy. The lens didn't change.")
        let brighten = app.buttons["Brighten Screen"]
        if brighten.waitForExistence(timeout: 5) { brighten.tap() }
        XCTAssertTrue(app.buttons["Wide"].isSelected)
        XCTAssertFalse(app.buttons["Ultra Wide"].isSelected)
        XCTAssertFalse(app.buttons["Ultra Wide"].isEnabled)
        let stop = app.buttons["Stop"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        stop.tap()
    }

    @MainActor
    func testABracketIsTakenOnceInFullAuto() {
        // Manual controls stay off: the bracket is taken once without turning them on.
        let app = launch("manual", request: "bracket3")
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 30))
        XCTAssertEqual(message.label, "Photos saved and signed.")
        XCTAssertFalse(app.buttons["More Manual Controls"].exists)
    }

    /// Take Bracket's Order: the frames are taken in the order asked for, as the photos' details
    /// show, and the bracket chosen on the drive strip stays off.
    @MainActor
    func testABracketIsTakenInTheOrderAsked() {
        let app = launch("manual", request: "bracket3-brightest")
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 30))
        XCTAssertEqual(message.label, "Photos saved and signed.")
        XCTAssertFalse(app.buttons["Bracket Settings"].exists, "the drive strip's bracket was turned on")
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.waitForExistence(timeout: 10))
        thumbnail.press(forDuration: 1.2)
        let details = app.buttons["Photo Details"]
        XCTAssertTrue(details.waitForExistence(timeout: 15))
        details.tap()
        let bracket = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Brightest First")).firstMatch
        XCTAssertTrue(bracket.waitForExistence(timeout: 10))
        XCTAssertTrue(bracket.label.contains("+1, 0, -1 EV") || bracket.label.contains("+1, 0, −1 EV"), bracket.label)
    }

    /// Take Bracket with the type Focus takes one focus bracket over the whole range and leaves
    /// the drive strip's bracket as it was.
    @MainActor
    func testAFocusBracketIsTakenOnce() {
        let app = launch("manual", request: "focus3-whole")
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 30))
        XCTAssertTrue(message.label.hasPrefix("Photos saved"), message.label)
        XCTAssertFalse(app.buttons["Bracket Settings"].exists, "the drive strip's bracket was turned on")
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.waitForExistence(timeout: 10))
        thumbnail.tap()
        let photo = app.descendants(matching: .any)["ViewerPhoto"]
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        XCTAssertTrue(photo.label.contains("Focus bracket, frame 3 of 3, focus 1.00."), photo.label)
    }

    @MainActor
    func testApplyPresetSaysWhatChangedAndCanBeUndone() throws {
        // Apply Preset with Factory Defaults, through the same path as the Presets list.
        let app = launch("noRAW", request: "preset-factory")
        let message = result(app)
        XCTAssertTrue(message.waitForExistence(timeout: 30))
        XCTAssertEqual(message.label, "Factory Defaults applied. You can undo it in Presets.")
        // The Presets list shows the result with Undo, as after applying it there. Settings is
        // in Q on the stacked camera (BUILD-SPEC.md, 3.1) and in the column on iPad.
        let settings = app.buttons["Settings"]
        if !settings.waitForExistence(timeout: 5) {
            app.buttons["Quick Menu"].tap()
            XCTAssertTrue(settings.waitForExistence(timeout: 5))
        }
        settings.tap()
        let presets = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Presets")).firstMatch
        XCTAssertTrue(presets.waitForExistence(timeout: 5))
        presets.tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
    }
}
