import XCTest

/// UI tests for the Appearance sheet's own rows when a theme is chosen in it: the Custom Colors
/// rows are drawn in the new theme's row color at once, so their names, in the new theme's text
/// color, stay readable.
///
/// The owner's iPhone showed White chosen over Green, in a sheet opened under Standard, with the
/// two rows still in Green's dark olive row color (`#313C1F`) under White's dark gray names, about
/// 1.3:1: a row given a background after having none kept a frozen copy of it
/// (`NightModeRowBackground`).
extension NopeAppUITests {
    /// Green's row color: `#46552C` stepped 30% toward black (`NopeThemePalette`).
    static let greenRow = (red: 0x31, green: 0x3C, blue: 0x1F)

    /// White's row color: white stepped 11% toward its `#1C1C1E` text.
    static let whiteRow = (red: 0xE6, green: 0xE6, blue: 0xE6)

    /// Standard's rows in a sheet: the system's grouped row, white in the light appearance and
    /// `#2C2C2E` in the dark one.
    static let standardSheetRows = [(red: 0xFF, green: 0xFF, blue: 0xFF), (red: 0x2C, green: 0x2C, blue: 0x2E)]

    /// The Custom Colors rows of the open sheet, scrolled into view: Background and Text and
    /// Buttons.
    @MainActor
    func customColorRows(_ app: XCUIApplication) -> [XCUIElement] {
        let rows = ["background", "foreground"].map { app.descendants(matching: .any)["appearance.\($0)"] }
        scrollUntilHittable(app, rows[1])
        settle()
        return rows
    }

    /// The contrast of a color row's name on the row, measured from the screen: the row's
    /// leading part, without the color well at its trailing end.
    @MainActor
    func measuredRowNameContrast(_ app: XCUIApplication, _ row: XCUIElement) throws -> Double {
        let whole = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
        let scale = CGFloat(whole.width) / app.frame.width
        let frame = row.frame
        let leading = CGRect(x: frame.minX, y: frame.minY + 2, width: frame.width * 0.6, height: frame.height - 4)
        let cut = CGRect(x: leading.minX * scale, y: leading.minY * scale, width: leading.width * scale, height: leading.height * scale)
        let image = try XCTUnwrap(whole.cropping(to: cut.integral))
        return try XCTUnwrap(MeasuredContrast.ratio(of: image), row.identifier)
    }

    /// Checks the two color rows are drawn in one of the row colors given, and not in Green's when
    /// another theme is drawn, with names at least 4.5:1 on them.
    @MainActor
    func assertCustomColorRows(
        _ app: XCUIApplication, rowColors: [(red: Int, green: Int, blue: Int)], noGreen: Bool = true, _ name: String,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let rows = customColorRows(app)
        if noGreen {
            // Both rows and the separator between them, without the color wells
            // at the trailing end, whose rainbow rings hold greens.
            let rowsFrame = rows[0].frame.union(rows[1].frame)
            let section = CGRect(
                x: rowsFrame.minX, y: rowsFrame.minY - 8, width: rowsFrame.width * 0.6, height: rowsFrame.height + 16)
            XCTAssertEqual(share(app, of: Self.greenRow, in: section), 0, "\(name): no Green row left", file: file, line: line)
        }
        for row in rows {
            // The row's margin before the name. The element is the whole row, a button that opens
            // the color picker (issue #298), so the margin is inside its frame.
            let frame = row.frame
            let strip = CGRect(x: frame.minX + 4, y: frame.midY - 6, width: 8, height: 12)
            XCTAssertGreaterThan(
                rowColors.map { share(app, of: $0, in: strip) }.max() ?? 0, 0.9, "\(name): \(row.identifier) is in the row color (\(frame))",
                file: file, line: line)
            let measured = try measuredRowNameContrast(app, row)
            NSLog("Appearance color row %@ under %@: %.2f:1", row.identifier, name, measured)
            XCTAssertGreaterThanOrEqual(measured, 4.5, "\(name): \(row.identifier)'s name", file: file, line: line)
        }
    }

    @MainActor
    func testAppearanceColorRowsFollowAThemeChosenInTheSheet() throws {
        let app = launch("aids")
        openAppearance(app)
        // Green first, so the sheet's rows are drawn in Green's colors.
        chooseTheme(app, "green")
        try assertCustomColorRows(app, rowColors: [Self.greenRow], noGreen: false, "Green")
        // White, with the sheet still open: its rows and names, not Green's rows.
        chooseTheme(app, "white")
        attachQuickScreenshot("Appearance, White after Green")
        try assertCustomColorRows(app, rowColors: [Self.whiteRow], "White after Green")
        try audit(app, checksDynamicType: false)
        // Green again, then back to Standard: the system's rows, with no theme row left.
        chooseTheme(app, "green")
        chooseTheme(app, "standard")
        attachQuickScreenshot("Appearance, Standard after Green")
        try assertCustomColorRows(app, rowColors: Self.standardSheetRows, "Standard after Green")
        try audit(app, checksDynamicType: false)
        // Green again, then Settings with Night Mode turned on and off on the open page: the
        // night row, then Green's row again.
        chooseTheme(app, "green")
        closeAppearance(app)
        openSettings(app)
        let nightMode = settingsElement(app, "settings.nightMode")
        assertSettingsRow(app, nightMode, is: Self.greenRow, "Settings under Green")
        flipSwitch(nightMode)
        assertSettingsRow(app, settingsElement(app, "settings.nightMode"), is: Self.nightRow, "Settings, Night Mode on")
        flipSwitch(settingsElement(app, "settings.nightMode"))
        assertSettingsRow(app, settingsElement(app, "settings.nightMode"), is: Self.greenRow, "Settings, Night Mode off")
    }

    /// Custom's row color for the background `#204060`: stepped 30% toward black.
    static let customRow = (red: 0x16, green: 0x2D, blue: 0x43)

    /// Custom's row color for the background `#604020`, the first custom color here.
    static let firstCustomRow = (red: 0x43, green: 0x2D, blue: 0x16)

    /// A custom color stored in the open sheet (the picker's path, simulated: XCTest can't drive
    /// the system's picker) after Custom with other colors and after Green: the rows take the new
    /// Custom row color, with names at 4.5:1 or more. A drag in the picker was measured frame by
    /// frame with a screen recording, outside XCTest.
    @MainActor
    func testAppearanceColorRowsFollowACustomColorPickedInTheSheet() throws {
        let app = launch(
            "aids",
            extraArguments: Self.customTheme(background: "#604020", foreground: "#FFFFFF")
                + ["-NopeSimulatedColorPick", "background:#204060"])
        openAppearance(app)
        try assertCustomColorRows(app, rowColors: [Self.firstCustomRow], "Custom")
        // Custom after Custom.
        let pick = app.buttons["appearance.simulatedPick"]
        scrollUntilHittable(app, pick)
        pick.tap()
        try assertCustomColorRows(app, rowColors: [Self.customRow], "Custom after Custom")
        XCTAssertEqual(share(app, of: Self.firstCustomRow, in: customColorRows(app)[0].frame), 0)
        // Custom after Green.
        chooseTheme(app, "green")
        try assertCustomColorRows(app, rowColors: [Self.greenRow], noGreen: false, "Green")
        scrollUntilHittable(app, pick)
        pick.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { self.themeTile(app, "custom").isSelected })
        attachQuickScreenshot("Appearance, Custom after Green")
        try assertCustomColorRows(app, rowColors: [Self.customRow], "Custom after Green")
        try audit(app, checksDynamicType: false)
        chooseTheme(app, "standard")
        closeAppearance(app)
    }

    /// Blue's row color: `#0B3C8C` stepped 30% toward black.
    static let blueRow = (red: 0x08, green: 0x2A, blue: 0x62)

    /// The other order of the owner's case: the sheet opened under Green, then Standard, then
    /// White, then Blue. The rows pass from Green's color through Standard's and White's to
    /// Blue's, all taken. White is the first color given after Standard, which the old rows drew
    /// correctly; Blue, the next one, is the color they dropped.
    @MainActor
    func testAppearanceColorRowsFollowWhiteAfterStandardInASheetOpenedUnderGreen() throws {
        let app = launch("aids", extraArguments: Self.theme("green"))
        openAppearance(app)
        try assertCustomColorRows(app, rowColors: [Self.greenRow], noGreen: false, "Green")
        chooseTheme(app, "standard")
        try assertCustomColorRows(app, rowColors: Self.standardSheetRows, "Standard after Green")
        chooseTheme(app, "white")
        attachQuickScreenshot("Appearance, White after Standard after Green")
        try assertCustomColorRows(app, rowColors: [Self.whiteRow], "White after Standard after Green")
        try audit(app, checksDynamicType: false)
        chooseTheme(app, "blue")
        try assertCustomColorRows(app, rowColors: [Self.blueRow], "Blue after White after Standard after Green")
        chooseTheme(app, "standard")
        closeAppearance(app)
    }

    /// Night Mode's rows as seen: ``NopeColor/nightRowUnderMultiply`` under the red multiply.
    static let nightRow = (red: 0x1C, green: 0x00, blue: 0x00)

    /// Checks a Settings row is drawn in a color: a thin strip inside the row, above its text.
    @MainActor
    func assertSettingsRow(
        _ app: XCUIApplication, _ row: XCUIElement, is color: (red: Int, green: Int, blue: Int), _ name: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let frame = row.frame
        let strip = CGRect(x: frame.minX + frame.width * 0.45, y: frame.minY + 2, width: frame.width * 0.1, height: 4)
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { self.share(app, of: color, in: strip) > 0.9 }, "\(name): the row's color (\(frame))",
            file: file, line: line)
    }
}
