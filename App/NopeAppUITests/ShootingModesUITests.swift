import XCTest

/// UI tests for Shooting Modes (issue #172; docs/design/release-1.1.md, section 27): the row in
/// Settings › Camera with its value, the page with a switch for each mode and "Always Shown" for
/// Single, a hidden mode leaving the camera's row, the switch to Single when the mode in use is
/// hidden, and search. The `manual` scenario offers all five modes. Each screen is audited in light
/// and dark, at the largest text size and right to left.
extension NopeAppUITests {
    /// Opens Settings › Shooting Modes from its row, checking the row's value first.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - value: The value the row shows: "All", or "5 of 6".
    @MainActor
    func openShootingModes(
        _ app: XCUIApplication, value: String = "All", file: StaticString = #filePath, line: UInt = #line
    ) {
        openSettingsScreen(app, file: file, line: line)
        let row = settingsElement(app, "settings.shootingModes")
        XCTAssertTrue(row.exists, "Shooting Modes is in Settings", file: file, line: line)
        XCTAssertTrue(self.row(row, shows: "Shooting Modes"), row.debugDescription, file: file, line: line)
        XCTAssertTrue(self.row(row, shows: value), row.debugDescription, file: file, line: line)
        XCTAssertTrue(self.row(row, shows: "Choose the modes in the camera's row."), row.debugDescription, file: file, line: line)
        // At the largest text size the row can be taller than the list: tap its part in view.
        let visible = row.frame.intersection(visibleSettingsFrame(settingsListFrame(app), in: app))
        if visible.isNull || visible.isEmpty {
            row.tap()
        } else {
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: visible.midX, dy: visible.minY + min(24, visible.height / 2))).tap()
        }
        XCTAssertTrue(
            app.navigationBars["Shooting Modes"].waitForExistence(timeout: 5), "the page opens: \(row.frame)", file: file,
            line: line)
    }

    /// The switch of a mode on the Shooting Modes page, scrolled into view.
    @MainActor
    func shootingModeSwitch(_ app: XCUIApplication, _ mode: String) -> XCUIElement {
        let element = app.switches.matching(identifier: "settings.shootingModes.\(mode)").firstMatch
        return scrollSettings(app, to: element)
    }

    /// Closes Settings, back to the camera.
    @MainActor
    func closeSettingsToCamera(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        while app.navigationBars.buttons.count > 0, !app.navigationBars["Settings"].exists {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5), file: file, line: line)
    }

    /// The page lists the five modes in the row's order; Single reads "Always Shown" and has no
    /// switch; every other mode has a switch, on, with its description as the VoiceOver hint;
    /// Astro is no mode of its own, and Interval's description says it includes Astro (issue
    /// #214). Hiding Burst takes it out of the camera's row and the row's value reads "4 of 5".
    @MainActor
    func testShootingModesHidesAModeFromTheRow() throws {
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            useAppearance(appearance)
            let app = launch("manual")
            XCTAssertTrue(driveStripWord(app, "Burst").exists)
            openShootingModes(app)
            let single = app.descendants(matching: .any).matching(identifier: "settings.shootingModes.single").firstMatch
            XCTAssertTrue(single.waitForExistence(timeout: 5))
            XCTAssertEqual(single.label, "Single")
            XCTAssertEqual(single.value as? String, "Always Shown")
            XCTAssertFalse(app.switches["settings.shootingModes.single"].exists, "Single has no switch")
            var previous = single.frame.minY
            XCTAssertFalse(app.switches["settings.shootingModes.astro"].exists, "Astro is in Interval")
            XCTAssertTrue(element(app, containing: "Includes Astro.").exists)
            for mode in ["timer", "burst", "bracket", "interval"] {
                let toggle = shootingModeSwitch(app, mode)
                XCTAssertTrue(toggle.exists, mode)
                XCTAssertEqual(switchValue(toggle), "1", "\(mode) is shown by default")
                XCTAssertGreaterThan(toggle.frame.minY, previous, "\(mode) is in the row's order")
                previous = toggle.frame.minY
            }
            XCTAssertTrue(element(app, containing: "Single is always shown, so the camera always has a mode.").exists)
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

            let burst = shootingModeSwitch(app, "burst")
            flipSwitch(burst)
            XCTAssertEqual(switchValue(shootingModeSwitch(app, "burst")), "0")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
            XCTAssertTrue(row(settingsElement(app, "settings.shootingModes"), shows: "4 of 5"))
            closeSettingsToCamera(app)
            XCTAssertTrue(driveStripWord(app, "Single").exists)
            XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == %@", "Burst")).firstMatch.exists, "Burst left the row")
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == %@", "Interval")).firstMatch.exists)
            try audit(app)
        }
    }

    /// A stored choice applies at launch, and Single can't be hidden even when stored; a stored
    /// "astro", from before Astro moved into Interval Shooting, is ignored.
    @MainActor
    func testShootingModesStoredChoiceAppliesAtLaunch() throws {
        let app = launch("manual", extraArguments: ["-NopeSettings.hiddenDriveModes", "(single, timer, astro)"])
        XCTAssertTrue(driveStripWord(app, "Single").exists, "Single is always shown")
        XCTAssertTrue(driveStripWord(app, "Burst").exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == %@", "Timer")).firstMatch.exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == %@", "Astro")).firstMatch.exists)
        openShootingModes(app, value: "4 of 5")
        XCTAssertEqual(switchValue(shootingModeSwitch(app, "timer")), "0")
        XCTAssertEqual(switchValue(shootingModeSwitch(app, "burst")), "1")
    }

    /// With every mode but Single hidden the camera's row stays, with its one word, so the layout
    /// doesn't change; with three shown it has those three, in the row's order. (All five are
    /// checked in `testShootingModesHidesAModeFromTheRow`.)
    @MainActor
    func testShootingModesRowWithOneAndThreeModes() throws {
        let one = launch("manual", extraArguments: ["-NopeSettings.hiddenDriveModes", "(timer, burst, bracket, interval)"])
        let single = driveStripWord(one, "Single")
        XCTAssertTrue(single.exists && single.isHittable, "the row stays, with Single")
        XCTAssertTrue(single.isSelected)
        for hidden in ["Timer", "Burst", "Bracket", "Interval", "Astro"] {
            XCTAssertFalse(one.buttons.matching(NSPredicate(format: "label == %@", hidden)).firstMatch.exists, hidden)
        }
        try audit(one)
        openShootingModes(one, value: "1 of 5")

        let three = launch("manual", extraArguments: ["-NopeSettings.hiddenDriveModes", "(burst, bracket)"])
        let shown = ["Single", "Timer", "Interval"].map { driveStripWord(three, $0) }
        for word in shown {
            XCTAssertTrue(word.exists, word.label)
        }
        XCTAssertLessThan(shown[0].frame.minX, shown[1].frame.minX, "the row's order")
        XCTAssertLessThan(shown[1].frame.minX, shown[2].frame.minX, "the row's order")
        for hidden in ["Burst", "Bracket", "Astro"] {
            XCTAssertFalse(three.buttons.matching(NSPredicate(format: "label == %@", hidden)).firstMatch.exists, hidden)
        }
        try audit(three)
        openShootingModes(three, value: "3 of 5")
    }

    /// In Night Mode the page is red on black: the switches, "Always Shown" and the footers.
    @MainActor
    func testShootingModesInNightModeIsAllRed() throws {
        let app = launch("denied", extraArguments: Self.nightModeOn + ["-NopeSettings.hiddenDriveModes", "(timer)"])
        openShootingModes(app, value: "3 of 4")
        settle()
        // The back button is the system's glass, outside Night Mode's reach on every pushed
        // Settings page; the iPad window corner is left out by the count.
        let pixels = nonRedPixelsBesideBack(app)
        if pixels != 0 {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Shooting Modes page, night mode"
            shot.lifetime = .keepAlways
            add(shot)
        }
        XCTAssertEqual(pixels, 0, "white, blue or other colors remain on the Shooting Modes page")
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    /// Hiding the mode in use switches the camera to Single, silently.
    @MainActor
    func testHidingTheModeInUseSwitchesToSingle() throws {
        let app = launch("manual")
        driveStripWord(app, "Interval").tap()
        let interval = app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Interval")).firstMatch
        XCTAssertTrue(interval.waitForExistence(timeout: 5))
        openShootingModes(app)
        flipSwitch(shootingModeSwitch(app, "interval"))
        closeSettingsToCamera(app)
        let single = app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Single")).firstMatch
        XCTAssertTrue(single.waitForExistence(timeout: 5), "the camera is in Single")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == %@", "Interval")).firstMatch.exists)
    }

    /// Search finds the row by its keywords and a mode's name.
    @MainActor
    func testSettingsSearchFindsShootingModes() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        for word in ["hide", "Astro"] {
            searchSettings(app, for: word)
            let result = app.buttons["settings.search.settings.shootingModes"]
            XCTAssertTrue(result.waitForExistence(timeout: 5), word)
            XCTAssertTrue(result.label.contains("Shooting Modes"), result.label)
            app.searchFields.firstMatch.buttons.firstMatch.tap()
        }
    }

    /// The page at the largest text size and right to left: every description wraps, nothing is
    /// cut off, and the audit passes. Before a lens is known it lists the modes every device has.
    @MainActor
    func testShootingModesAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            // "denied": the Settings button is above the camera in every layout, also at the
            // largest text size; with no lens known, the page lists the four basic modes.
            let app = launch("denied", extraArguments: arguments)
            openShootingModes(app)
            XCTAssertTrue(shootingModeSwitch(app, "interval").exists)
            XCTAssertFalse(app.switches["settings.shootingModes.astro"].exists, "Astro only where a lens offers it")
            // The Dynamic Type check at the largest size only, as for the other Settings rows.
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
        }
    }
}
