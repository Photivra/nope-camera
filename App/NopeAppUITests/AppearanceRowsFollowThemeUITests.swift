import XCTest

/// UI tests for the Appearance sheet's own rows when a theme is chosen in it: the Custom Colors
/// rows and their separator are drawn again in the new theme's row color at once, so their names,
/// in the new theme's text color, stay readable.
///
/// The owner's iPhone showed White chosen over Green with the two rows still in Green's dark
/// olive row color (`#313C1F`) under White's dark gray names, about 1.3:1.
extension NopeAppUITests {
    /// Green's row color: `#46552C` stepped 30% toward black (`NopeThemePalette`).
    static let greenRow = (red: 0x31, green: 0x3C, blue: 0x1F)

    /// Green's separator: its row mixed 12% toward its white text.
    static let greenSeparator = (red: 0x4A, green: 0x53, blue: 0x3A)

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
            // Both rows, their margins and the separator between them.
            let section = rows[0].frame.union(rows[1].frame).insetBy(dx: -12, dy: -8)
            XCTAssertEqual(share(app, of: Self.greenRow, in: section), 0, "\(name): no Green row left", file: file, line: line)
            XCTAssertEqual(
                share(app, of: Self.greenSeparator, in: section), 0, "\(name): no Green separator left", file: file, line: line)
        }
        for row in rows {
            // The row's margin before the name: the element is the picker's name and well,
            // inset in its row.
            let frame = row.frame
            let strip = CGRect(x: frame.minX - 12, y: frame.midY - 6, width: 8, height: 12)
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
        // night row, then Green's row again (the rows' redraw runs for a theme change alone).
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
