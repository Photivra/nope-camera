import XCTest

/// UI tests for the hint that lights may flicker in the video, on the simulated camera's `flicker`
/// scenario, which reports flickering light at 1/250 s. A UI test, because the hint's place on the
/// camera screen, its Dismiss button and the switch in Settings need the running app; when the hint is
/// wanted and when it returns is unit-tested (`LightFlickerTests`, `FlickerHintTests`).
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
        XCTAssertTrue(element(app, containing: "Try a shutter of 1/50 or 1/60.").exists)
        // Learn More is a link for VoiceOver, not a button (`LearnMoreLink`).
        XCTAssertTrue(app.links["help.learnMore.settings.video.flickerHint"].exists)
        try audit(app)

        let dismiss = app.buttons["Dismiss"]
        XCTAssertTrue(dismiss.exists)
        XCTAssertGreaterThanOrEqual(dismiss.frame.width, 44)
        XCTAssertGreaterThanOrEqual(dismiss.frame.height, 44)
        dismiss.tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 2))
        XCTAssertFalse(hint.appears(timeout: 3), "stays closed while the light still flickers")
    }

    /// Off in Settings, the hint leaves the camera; on again, it comes back.
    @MainActor
    func testFlickerHintSwitch() throws {
        let app = launch("flicker", extraArguments: ["-NopeSimulatedVideo"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        mode.tap()
        let hint = element(app, containing: Self.flickerHint)
        XCTAssertTrue(hint.appears(timeout: 10), "on by default")
        for isOn in [false, true] {
            openSettingsScreen(app)
            settingsElement(app, "settings.video").tap()
            let row = settingsElement(app, "settings.video.flickerHint")
            XCTAssertEqual(switchValue(row), isOn ? "0" : "1")
            flipSwitch(row)
            XCTAssertEqual(switchValue(settingsElement(app, "settings.video.flickerHint")), isOn ? "1" : "0")
            closeSettingsToCamera(app)
            XCTAssertEqual(hint.appears(timeout: isOn ? 5 : 2), isOn)
        }
    }
}
