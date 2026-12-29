import XCTest

/// Menus and explanations opened from the camera on an iPhone held sideways read upright. They are
/// drawn by the app there, because the window stays in portrait and the system opens its own in
/// portrait (`UprightMenu`). Where they go is unit tested (`TurnedPopupPlacementTests`); only the
/// running app has the turned frames, the taps through them and the system's menu to compare.
extension NopeAppUITests {
    /// Checks that rows of a menu are one under the other as the person holds the iPhone
    /// (`.landscapeLeft`: down is toward the screen's left edge) and inside the window.
    @MainActor
    private func assertUpright(_ app: XCUIApplication, _ rows: [XCUIElement], file: StaticString = #filePath, line: UInt = #line) {
        let popup = app.descendants(matching: .any)["turnedPopup"].firstMatch
        XCTAssertTrue(popup.appears(timeout: 5), "the app doesn't draw the menu", file: file, line: line)
        settle()
        XCTAssertTrue(app.windows.firstMatch.frame.contains(popup.frame), "\(popup.frame) leaves the window", file: file, line: line)
        for (row, next) in zip(rows, rows.dropFirst()) {
            XCTAssertEqual(row.frame.minY, next.frame.minY, accuracy: 1, "the rows don't start level", file: file, line: line)
            XCTAssertGreaterThanOrEqual(row.frame.minX, next.frame.maxX - 1, "the rows aren't turned", file: file, line: line)
            XCTAssertGreaterThanOrEqual(row.frame.width, 43.5, "a row is under 44 points high", file: file, line: line)
        }
    }

    /// The White Balance presets: upright beside their button, closed by a tap outside, and a choice
    /// sets the white balance.
    @MainActor
    func testWhiteBalancePresetsReadUprightSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real, and its menus with it.") }
        let app = launch("manual", extraArguments: ["-NopeSettings.showsManualControls", "YES"])
        let whiteBalance = app.buttons["White Balance"].firstMatch
        XCTAssertTrue(whiteBalance.appears(timeout: 20))
        try turnSideways(app)
        defer { XCUIDevice.shared.orientation = .portrait }
        whiteBalance.tap()
        let presets = app.buttons["Presets"].firstMatch
        XCTAssertTrue(presets.appears(timeout: 5))
        presets.tap()
        let rows = ["Shade", "Cloudy", "Daylight", "Fluorescent", "Tungsten"].map { app.buttons[$0].firstMatch }
        XCTAssertTrue(rows[0].appears(timeout: 5))
        // The menu lists the presets in the package's order.
        assertUpright(app, rows.sorted { $0.frame.minX > $1.frame.minX })
        attachQuickScreenshot("sideways-white-balance-presets")
        try audit(app)
        // On the picture, at its far end from the dial's buttons.
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.2)).tap()
        XCTAssertTrue(rows[0].waitForNonExistence(timeout: 5), "a tap outside doesn't close the menu")
        presets.tap()
        XCTAssertTrue(app.buttons["Tungsten"].appears(timeout: 5))
        app.buttons["Tungsten"].firstMatch.tap()
        XCTAssertTrue(rows[0].waitForNonExistence(timeout: 5), "a choice doesn't close the menu")
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { (whiteBalance.value as? String)?.hasPrefix("Manual") ?? false }, "the preset wasn't set")
    }

    /// A menu tile of Q: upright, with the value in use checked, and Q stays open after a choice.
    @MainActor
    func testQuickMenuTileMenuReadsUprightSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real, and its menus with it.") }
        let app = launch("aids")
        XCTAssertTrue(quickMenuButton(app).appears(timeout: 20))
        try turnSideways(app)
        defer { XCUIDevice.shared.orientation = .portrait }
        let panel = openQuickMenu(app)
        let grid = quickTile(app, "grid")
        grid.tap()
        let thirds = app.buttons["Thirds"].firstMatch
        XCTAssertTrue(thirds.appears(timeout: 5))
        assertUpright(app, [app.buttons["Off"].firstMatch, thirds])
        XCTAssertTrue(app.buttons["Off"].firstMatch.isSelected, "the value in use isn't checked")
        attachQuickScreenshot("sideways-grid-menu")
        thirds.tap()
        XCTAssertTrue(thirds.waitForNonExistence(timeout: 5))
        XCTAssertTrue(panel.exists, "the choice closed Q")
        XCTAssertEqual(grid.value as? String, "Thirds")
    }

    /// A warning's explanation: upright, and Learn More opens its topic.
    @MainActor
    func testWarningExplanationReadsUprightSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real, and its popovers with it.") }
        let app = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", "lowStorage"])
        let chip = app.buttons["Warning. Storage Low"]
        XCTAssertTrue(chip.appears(timeout: 20))
        try turnSideways(app)
        defer { XCUIDevice.shared.orientation = .portrait }
        chip.tap()
        assertUpright(app, [])
        attachQuickScreenshot("sideways-warning-explanation")
        let link = helpControl(app, "learnMore", "screen.warning")
        XCTAssertTrue(link.appears(timeout: 5))
        XCTAssertGreaterThan(link.frame.height, link.frame.width, "Learn More isn't turned")
        link.tap()
        XCTAssertTrue(app.navigationBars["What a warning means"].appears(timeout: 10))
    }
}
