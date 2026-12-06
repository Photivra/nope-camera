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
        XCTAssertTrue(app.buttons["Take Photo"].waitForExistence(timeout: 20))
        XCTAssertFalse(element(app, containing: Self.steadyHint).waitForExistence(timeout: 5))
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
            XCTAssertTrue(hint.waitForExistence(timeout: 20), "on by default")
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
            XCTAssertFalse(hint.waitForExistence(timeout: 2), "off: no hint")
            openSettingsScreen(app)
            flipSwitch(settingsElement(app, "settings.showSteadyHint"))
            closeSettingsToCamera(app)
            XCTAssertTrue(hint.waitForExistence(timeout: 5), "on again: the hint")
        }
    }

    /// Search finds the switch by each of its keywords.
    @MainActor
    func testSettingsSearchFindsShowSteadyHint() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        for word in ["tripod", "steady", "shake", "blur", "hint"] {
            searchSettings(app, for: word)
            XCTAssertTrue(app.buttons["settings.search.settings.showSteadyHint"].waitForExistence(timeout: 5), word)
            app.searchFields.firstMatch.buttons.firstMatch.tap()
        }
    }

    /// Astro gives its own tripod advice, so the hint goes while it is on, and doesn't come back
    /// from the reading taken before it once it is off.
    @MainActor
    func testSteadyHintGivesWayToAstroAndDoesNotLinger() throws {
        let app = launch("dimLight")
        let hint = element(app, containing: "Hold it steady or use a tripod.")
        XCTAssertTrue(hint.waitForExistence(timeout: 20))
        try audit(app)
        driveStripWord(app, "Astro").tap()
        let astro = app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Astro")).firstMatch
        XCTAssertTrue(astro.waitForExistence(timeout: 5))
        XCTAssertTrue(element(app, containing: "Astro frames").waitForExistence(timeout: 10))
        XCTAssertFalse(hint.exists)
        try audit(app)
        driveStripWord(app, "Single").tap()
        XCTAssertFalse(element(app, containing: "Astro frames").waitForExistence(timeout: 5))
        XCTAssertFalse(astro.exists)
        XCTAssertFalse(app.buttons["More Manual Controls"].exists, "manual controls go back off")
        XCTAssertFalse(hint.waitForExistence(timeout: 2))
        try audit(app)
    }
}
