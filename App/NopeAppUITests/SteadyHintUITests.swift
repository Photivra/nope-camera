import XCTest

/// UI tests for "Hold it steady or use a tripod." across mode changes, against the simulated
/// backend. The `dimLight` scenario reports one reading, too dark for a handheld shutter, when
/// the camera starts; it reports no new reading after a mode change, so the hint shows again
/// only from a reading taken in the new mode, which this scenario never sends. Also the Show
/// Steady Hint switch in Settings › Screen (issue #178; docs/design/release-1.1.md, section 29).
extension NopeAppUITests {
    /// The hint the camera shows.
    static let steadyHint = "Hold it steady or use a tripod."

    /// Off: the hint doesn't appear where it used to, and the rest of the camera is unchanged.
    @MainActor
    func testSteadyHintOffNeverShowsTheHint() throws {
        let app = launch("dimLight", extraArguments: ["-NopeSettings.showsSteadyHint", "NO"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        XCTAssertFalse(element(app, containing: Self.steadyHint).appears(timeout: 5))
        try audit(app)
    }

    /// The switch is on by default, after Show Processed Marker's place in Settings › Screen, with
    /// its explanation; turning it off hides the hint on the camera at once, and on shows it again.
    @MainActor
    func testShowSteadyHintSwitch() throws {
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            useAppearance(appearance)
            let app = launch("dimLight")
            let hint = element(app, containing: Self.steadyHint)
            XCTAssertTrue(hint.appears(timeout: 20), "on by default")
            openSettingsScreen(app)
            let row = settingsElement(app, "settings.showSteadyHint")
            XCTAssertTrue(row.exists && row.isHittable)
            XCTAssertTrue(self.row(row, shows: "Show Steady Hint"), row.debugDescription)
            XCTAssertTrue(self.row(row, shows: "when the shutter is slow for hand-holding"), row.debugDescription)
            XCTAssertEqual(switchValue(row), "1")
            let overlays = settingsElement(app, "settings.overlays")
            let steady = settingsElement(app, "settings.showSteadyHint")
            XCTAssertLessThan(overlays.frame.minY, steady.frame.minY, "after Viewfinder Overlays")
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
            // Found again: the audit scrolls the list, and can leave the row under a bar.
            flipSwitch(settingsElement(app, "settings.showSteadyHint"))
            XCTAssertEqual(switchValue(settingsElement(app, "settings.showSteadyHint")), "0")
            closeSettingsToCamera(app)
            XCTAssertFalse(hint.appears(timeout: 2), "off: no hint")
            openSettingsScreen(app)
            flipSwitch(settingsElement(app, "settings.showSteadyHint"))
            closeSettingsToCamera(app)
            XCTAssertTrue(hint.appears(timeout: 5), "on again: the hint")
        }
    }

    /// The hint's close button, "Close Hint" (issue #258; docs/design/release-1.2.md, section 4):
    /// it has a 44-point target, closes the hint at once and doesn't turn Show Steady Hint off.
    /// The `dimLight` scenario sends no faster reading, so the hint stays closed. A UI test,
    /// because the button's wiring to the camera screen's state needs the running app; when it
    /// returns is unit-tested (`SteadyHintTests`).
    @MainActor
    func testClosingTheSteadyHint() throws {
        let app = launch("dimLight")
        let hint = element(app, containing: Self.steadyHint)
        XCTAssertTrue(hint.appears(timeout: 20))
        let close = app.buttons["Close Hint"]
        XCTAssertTrue(close.exists)
        XCTAssertGreaterThanOrEqual(close.frame.width, 44)
        XCTAssertGreaterThanOrEqual(close.frame.height, 44)
        try audit(app)
        close.tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 2), "closed at once, without the minimum time shown")
        XCTAssertFalse(hint.appears(timeout: 3), "stays closed while the shutter is still slow")
        openSettingsScreen(app)
        XCTAssertEqual(switchValue(settingsElement(app, "settings.showSteadyHint")), "1", "the setting is unchanged")
    }

    /// Astro gives its own tripod advice, so the hint goes while it is on, and doesn't come back
    /// from the reading taken before it once it is off.
    @MainActor
    func testSteadyHintGivesWayToAstroAndDoesNotLinger() throws {
        let app = launch("dimLight")
        let hint = element(app, containing: "Hold it steady or use a tripod.")
        XCTAssertTrue(hint.appears(timeout: 20))
        try audit(app)
        turnOnAstro(app)
        let astro = element(app, containing: "Astro frames")
        XCTAssertFalse(hint.exists)
        try audit(app)
        driveStripWord(app, "Single").tap()
        XCTAssertFalse(element(app, containing: "Astro frames").appears(timeout: 5))
        XCTAssertFalse(astro.exists)
        XCTAssertFalse(app.buttons["manualRowManualTools"].exists, "manual controls go back off")
        XCTAssertFalse(hint.appears(timeout: 2))
        try audit(app)
    }
}
