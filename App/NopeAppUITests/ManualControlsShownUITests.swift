import XCTest

/// UI tests for the controls the person chose to see (issue #441): the page in Settings, opened from
/// its row and from Manual Tools, and the camera's row and list with fewer controls. The rules are
/// unit-tested (`ManualControlVisibilityTests`, `ManualControlsSettingsTests`).
extension NopeAppUITests {
    /// Manual controls on, with only ISO, the shutter and white balance shown.
    private static let threeControls = [
        "-NopeSettings.showsManualControls", "YES",
        "-NopeSettings.hiddenManualControls", "(aperture, exposureCompensation, focus)",
    ]

    /// The switch of a control on the page, scrolled into view.
    @MainActor
    private func controlSwitch(_ app: XCUIApplication, _ control: String) -> XCUIElement {
        scrollSettings(app, to: app.switches.matching(identifier: "settings.manualControls.\(control)").firstMatch)
    }

    /// Hiding a control set by hand takes it out of the camera's row and puts it on Auto: shown again,
    /// it reads Auto. The page opens from Manual Tools.
    @MainActor
    func testHidingAManualControlTakesItOutOfTheRow() throws {
        let app = launch("manual", extraArguments: ["-NopeSettings.showsManualControls", "YES"])
        let iso = app.buttons["ISO"].firstMatch
        XCTAssertTrue(iso.appears(timeout: 20))
        iso.tap()
        app.buttons["Increase"].firstMatch.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { (iso.value as? String)?.hasPrefix("Manual") == true })
        iso.tap()

        openManualTools(app)
        let link = app.buttons["manualTools.controlsShown"]
        if !link.isHittable { scrollUntilHittable(app, link) }
        XCTAssertTrue(link.label.contains("All") || (link.value as? String)?.contains("All") == true, link.debugDescription)
        link.tap()
        XCTAssertTrue(app.navigationBars["Manual Controls"].appears(timeout: 10), "the page opens")
        flipSwitch(controlSwitch(app, "iso"))
        XCTAssertEqual(switchValue(controlSwitch(app, "iso")), "0")
        try audit(app, checksContrast: !isPad)
        closeSettingsToCamera(app)
        XCTAssertTrue(app.buttons["Shutter"].firstMatch.appears(timeout: 10))
        XCTAssertFalse(app.buttons["ISO"].exists, "ISO left the row")

        openSettingsScreen(app)
        let row = settingsListElement(app, "settings.manualControls")
        XCTAssertTrue(self.row(row, shows: "5 of 6"), row.debugDescription)
        row.tap()
        flipSwitch(controlSwitch(app, "iso"))
        closeSettingsToCamera(app)
        XCTAssertTrue(iso.appears(timeout: 10))
        XCTAssertTrue((iso.value as? String)?.hasPrefix("Auto") == true, "it starts on Auto: \(iso.debugDescription)")
    }

    /// Three controls share the row, all in sight, in their order, with Manual Tools at its end.
    @MainActor
    func testTheRowWithThreeManualControls() throws {
        let app = launch("manual", extraArguments: Self.threeControls)
        let tools = manualToolsButton(app)
        XCTAssertTrue(tools.appears(timeout: 20))
        let frames = ["ISO", "Shutter", "White Balance"].map { app.buttons[$0].firstMatch.frame }
        for (first, second) in zip(frames, frames.dropFirst() + [tools.frame]) {
            XCTAssertLessThan(first.maxX, second.minX, "the row's order, with nothing out of sight")
        }
        for hidden in ["Aperture", "Exposure Compensation", "Focus"] {
            XCTAssertFalse(app.buttons[hidden].exists, hidden)
        }
        try audit(app)
    }

    /// The list of the largest text sizes shows the same controls.
    @MainActor
    func testTheListWithThreeManualControls() throws {
        let app = launch("manual", extraArguments: Self.threeControls + Self.largestTextSize)
        let tools = manualToolsButton(app)
        XCTAssertTrue(tools.appears(timeout: 20))
        XCTAssertTrue(app.staticTexts["ISO"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["Aperture"].exists)
        XCTAssertFalse(app.staticTexts["Focus"].exists)
    }

    /// The page with one control left: its switch is disabled and the page says why; at the largest
    /// text size, right to left.
    @MainActor
    func testTheLastManualControlStaysOn() throws {
        let one = ["-NopeSettings.hiddenManualControls", "(aperture, exposureCompensation, focus, iso, whiteBalance)"]
        for arguments in [[], Self.largestTextSize + Self.rightToLeft] {
            let app = launchOnSettingsPage(
                "manual", page: "settings.manualControls", title: "Manual Controls", extraArguments: one + arguments)
            XCTAssertTrue(controlSwitch(app, "iso").isEnabled)
            let last = controlSwitch(app, "shutter")
            XCTAssertEqual(switchValue(last), "1")
            XCTAssertFalse(last.isEnabled)
            XCTAssertTrue(element(app, containing: "At least one control stays on").exists)
            try audit(app, checksContrast: !isPad)
        }
    }
}
