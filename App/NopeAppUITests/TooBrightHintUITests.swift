import XCTest

/// UI tests for the hint that a video is too bright for the shutter set by hand, on the simulated
/// camera's `tooBright` scenario, which reads 1.5 EV over at its lowest ISO. A UI test, because the
/// hint's place on the camera screen and its Dismiss button need the running app; when the hint is
/// wanted, that its switch turns it off and when it returns are unit-tested (`TooBrightTests`,
/// `TooBrightHintTests`, `VideoSettingsRowsTests`).
extension NopeAppUITests {
    /// The hint's sentence.
    static let tooBrightHint = "Too bright for this shutter. Use an ND filter or a faster shutter."

    /// The hint shows once the shutter is set by hand, not while it is on Auto, passes the audit, and
    /// Dismiss closes it while the picture is still too bright.
    @MainActor
    func testClosingTheTooBrightHint() throws {
        let app = launch("tooBright", extraArguments: ["-NopeSimulatedVideo", "-NopeSettings.showsManualControls", "YES"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        mode.tap()
        let shutter = app.buttons["Shutter"].firstMatch
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        let matching = app.buttons["matchingShutter"].firstMatch
        XCTAssertTrue(matching.appears(timeout: 5))
        let hint = element(app, containing: Self.tooBrightHint)
        XCTAssertFalse(hint.exists, "none while the shutter is on Auto")
        matching.tap()
        // Closes the dial, so that the hint has its place.
        shutter.tap()
        XCTAssertTrue(hint.appears(timeout: 10))
        // Learn More is a link for VoiceOver, not a button (`LearnMoreLink`).
        XCTAssertTrue(app.links["help.learnMore.settings.video.tooBrightHint"].exists)
        try audit(app)

        let dismiss = app.buttons["Dismiss"]
        XCTAssertTrue(dismiss.exists)
        // A frame is the difference of two screen positions, so 44 points can read 43.99999999999994.
        XCTAssertGreaterThanOrEqual(dismiss.frame.width, 44 - 0.01)
        XCTAssertGreaterThanOrEqual(dismiss.frame.height, 44 - 0.01)
        dismiss.tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 2))
        XCTAssertFalse(hint.appears(timeout: 3), "stays closed while the picture is still too bright")
    }
}
