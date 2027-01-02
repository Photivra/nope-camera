import XCTest

/// UI tests for the hint that lights may flicker in the video, on the simulated camera's `flicker`
/// scenario, which reports flickering light at 1/250 s. A UI test, because the hint's place on the
/// camera screen and its Dismiss button need the running app; when the hint is wanted, that its switch
/// turns it off and when it returns are unit-tested (`LightFlickerTests`, `FlickerHintTests`,
/// `VideoSettingsRowsTests`).
extension NopeAppUITests {
    /// What the hint starts with.
    static let flickerHint = "Lights may flicker in the video."

    /// The hint shows in Video, not in Photo, passes the audit, and Dismiss closes it while the light
    /// still flickers, without changing the setting.
    @MainActor
    func testClosingTheFlickerHint() throws {
        let app = launch("flicker", extraArguments: ["-NopeSimulatedVideo"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        let hint = element(app, containing: Self.flickerHint)
        XCTAssertFalse(hint.exists, "none in Photo")
        mode.tap()
        XCTAssertTrue(hint.appears(timeout: 10))
        XCTAssertTrue(element(app, containing: "Try a shutter of 1/50 s or 1/60 s.").exists)
        // Learn More is a link for VoiceOver, not a button (`LearnMoreLink`).
        XCTAssertTrue(app.links["help.learnMore.settings.video.flickerHint"].exists)
        try audit(app)

        let dismiss = app.buttons["Dismiss"]
        XCTAssertTrue(dismiss.exists)
        // A frame is the difference of two screen positions, so 44 points can read 43.99999999999994.
        XCTAssertGreaterThanOrEqual(dismiss.frame.width, 44 - 0.01)
        XCTAssertGreaterThanOrEqual(dismiss.frame.height, 44 - 0.01)
        dismiss.tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 2))
        XCTAssertFalse(hint.appears(timeout: 3), "stays closed while the light still flickers")
    }
}
