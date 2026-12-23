import XCTest

/// UI tests for the Appearance tile and sheet (issue #138; docs/design/release-1.1.md, 13.5 and
/// 13.10): the tile last in Q, the rows of theme swatches (1.2.0, issues #257 and #298), the custom color rows, Night Mode, presets,
/// and accessibility audits at the default and largest text sizes, right to left and in Night
/// Mode.
///
/// The theme is chosen through the interface here, not with a launch argument: a launch
/// argument overrides the stored value, so a choice couldn't be seen to change it.
extension NopeAppUITests {
    /// The themes' identifiers in the sheet's order.
    static let themeTileOrder = [
        "standard", "white", "hotPink", "darkHotPink", "green", "darkGreen", "red", "darkRed", "blue", "darkBlue",
        "orange", "darkOrange", "purpleAndYellow", "darkPurpleAndYellow", "gray", "darkGray", "custom",
    ]

    /// The names of the themes' buttons, by identifier.
    static let themeNames = [
        "standard": "Standard", "white": "White", "hotPink": "Pink", "darkHotPink": "Dark Pink", "green": "Green",
        "darkGreen": "Dark Green", "red": "Red", "darkRed": "Dark Red", "blue": "Blue", "darkBlue": "Dark Blue",
        "orange": "Orange", "darkOrange": "Dark Orange", "purpleAndYellow": "Purple", "darkPurpleAndYellow": "Dark Purple",
        "gray": "Gray", "darkGray": "Dark Gray", "custom": "Custom",
    ]

    /// A theme's button in the sheet: its swatch, or the whole row of a theme that has a row of
    /// its own (Standard, White and Custom).
    @MainActor
    func themeTile(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.buttons["appearance.theme.\(id)"]
    }

    /// Opens the Appearance sheet from its tile in Q and waits for it.
    @MainActor
    func openAppearance(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        quickControl(app, "Appearance")
        XCTAssertTrue(app.navigationBars["Appearance"].appears(timeout: 5), file: file, line: line)
        settle()
    }

    /// Chooses a theme in the open sheet, scrolling to its tile, and checks it is selected.
    @MainActor
    func chooseTheme(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let tile = themeTile(app, id)
        scrollUntilHittable(app, tile)
        tile.tap()
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { tile.isSelected }, "\(id) isn't selected", file: file, line: line)
    }

    /// Scrolls the open sheet back toward its top until the element can be tapped: with
    /// seventeen themes, a swatch above the color rows can be scrolled out of the list.
    @MainActor
    private func scrollBackUntilHittable(_ app: XCUIApplication, _ element: XCUIElement) {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < 8 {
            app.swipeDown()
            swipes += 1
        }
    }

    /// Closes the open sheet with Done and waits for the camera.
    @MainActor
    func closeAppearance(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["appearance.done"].tap()
        XCTAssertTrue(app.navigationBars["Appearance"].waitForNonExistence(timeout: 5), file: file, line: line)
    }

    @MainActor
    func testAppearanceTileOpensTheSheetAndEveryThemeCanBeChosen() throws {
        let app = launch("aids")
        openQuickMenu(app)
        // The last tile, after Presets; VoiceOver reads the theme as its value.
        let tile = quickTile(app, "appearance")
        XCTAssertTrue(tile.exists)
        XCTAssertEqual(shownQuickTiles(app).last, "appearance")
        XCTAssertEqual(tile.value as? String, "Standard")
        XCTAssertEqual(tile.label, "Appearance")
        // A button tile: it closes Q and opens the sheet.
        tile.tap()
        XCTAssertTrue(app.navigationBars["Appearance"].appears(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["quickMenu"].exists)
        settle()
        attachQuickScreenshot("Appearance, Standard")
        // Every theme in the design's order, Standard chosen, the footer under the color rows.
        for id in Self.themeTileOrder {
            XCTAssertTrue(themeTile(app, id).exists, id)
            XCTAssertEqual(themeTile(app, id).label, Self.themeNames[id])
        }
        XCTAssertTrue(themeTile(app, "standard").isSelected)
        XCTAssertEqual(Self.themeTileOrder.filter { themeTile(app, $0).isSelected }, ["standard"])
        // Each dark theme sits beside its original (decision 193), in one column of its own, and
        // every swatch is a full target.
        let darkColumn = themeTile(app, "darkHotPink").frame.minX
        for (original, dark) in [("hotPink", "darkHotPink"), ("purpleAndYellow", "darkPurpleAndYellow"), ("gray", "darkGray")] {
            let first = themeTile(app, original).frame, second = themeTile(app, dark).frame
            XCTAssertEqual(first.minY, second.minY, accuracy: 1, dark)
            XCTAssertLessThanOrEqual(first.maxX, second.minX + 0.5, dark)
            XCTAssertEqual(second.minX, darkColumn, accuracy: 1, dark)
            // A frame is the difference of two screen positions, so it can read 43.99999999999997.
            for frame in [first, second] {
                XCTAssertGreaterThanOrEqual(frame.width, 44 - 0.01, dark)
                XCTAssertGreaterThanOrEqual(frame.height, 44 - 0.01, dark)
            }
        }
        // Standard's row is a button as a whole, over both columns.
        XCTAssertLessThan(themeTile(app, "standard").frame.minX, themeTile(app, "hotPink").frame.minX)
        try audit(app, checksDynamicType: false)
        // Each theme applies at once and the sheet stays open; Gray last.
        for id in Self.themeTileOrder.dropFirst() where id != "custom" && id != "gray" {
            chooseTheme(app, id)
            XCTAssertTrue(app.navigationBars["Appearance"].exists, "the sheet stays open")
            XCTAssertEqual(Self.themeTileOrder.filter { themeTile(app, $0).isSelected }, [id])
        }
        chooseTheme(app, "gray")
        // The themes can need a scroll, and the audit's contrast check reads stale frames after
        // one (`audit`'s `afterScrolling`): the sheet is opened again, at its top, so Gray is
        // audited with every check as before.
        closeAppearance(app)
        openQuickMenu(app)
        quickTile(app, "appearance").tap()
        XCTAssertTrue(app.navigationBars["Appearance"].appears(timeout: 5))
        settle()
        attachQuickScreenshot("Appearance, Gray")
        try audit(app, checksDynamicType: false)
        // A tap on the chosen theme changes nothing.
        scrollUntilHittable(app, themeTile(app, "gray"))
        themeTile(app, "gray").tap()
        XCTAssertTrue(themeTile(app, "gray").isSelected)
        // The footer, under the color rows: it can be out of the list until scrolled to.
        let footer = element(app, containing: "Themes change the app's colors only.")
        scrollUntilHittable(app, footer)
        XCTAssertTrue(footer.exists)
        closeAppearance(app)
        // The tile names the theme (a simulated launch starts from fresh settings, so keeping
        // it across launches is covered by the unit tests, `AppearanceTests`).
        openQuickMenu(app)
        XCTAssertEqual(quickTile(app, "appearance").value as? String, "Gray")
        try audit(app)
    }

    @MainActor
    func testAppearanceCustomColorsAndClosing() throws {
        let app = launch("aids", extraArguments: ["-NopeSimulatedColorPick", "background:#204060"])
        openAppearance(app)
        let background = app.descendants(matching: .any)["appearance.background"]
        let foreground = app.descendants(matching: .any)["appearance.foreground"]
        scrollUntilHittable(app, foreground)
        XCTAssertTrue(background.exists && foreground.exists)
        XCTAssertTrue(background.isEnabled && foreground.isEnabled)
        // The picker's choice (simulated: XCTest can't drive the system's picker) selects Custom.
        let pick = app.buttons["appearance.simulatedPick"]
        scrollUntilHittable(app, pick)
        pick.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { self.themeTile(app, "custom").isSelected })
        XCTAssertFalse(themeTile(app, "standard").isSelected)
        attachQuickScreenshot("Appearance, Custom")
        // After the scroll to the rows the audit reads stale frames (a row's name reported at the
        // row above it), so its contrast check waits for the sheet to open again at its top.
        try audit(app, afterScrolling: true, checksDynamicType: false)
        // A swipe down closes the sheet, keeping the choice.
        let bar = app.navigationBars["Appearance"]
        bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        XCTAssertTrue(app.navigationBars["Appearance"].waitForNonExistence(timeout: 5))
        openQuickMenu(app)
        XCTAssertEqual(quickTile(app, "appearance").value as? String, "Custom")
        quickTile(app, "appearance").tap()
        XCTAssertTrue(app.navigationBars["Appearance"].appears(timeout: 5))
        // Custom chosen, at the sheet's top, with every check.
        settle()
        try audit(app, checksDynamicType: false)
        chooseTheme(app, "standard")
        closeAppearance(app)
    }

    /// A tap anywhere on a Custom Colors row, its name included, opens the system's color picker
    /// (docs/design/release-1.2.md, 9.2; issue #298). A UI test, as only the running app presents
    /// the system's picker; what the picker passes back is unit-tested (`ColorPickerPresenterTests`)
    /// and stored as `testAppearanceCustomColorsAndClosing` checks.
    @MainActor
    func testATapOnAColorRowsNameOpensTheSystemPicker() throws {
        let app = launch("aids")
        openAppearance(app)
        let row = app.buttons["appearance.background"]
        scrollUntilHittable(app, row)
        // One element: the name is its label, the stored color its value.
        XCTAssertEqual(row.label, "Background")
        XCTAssertEqual(row.value as? String, "Red 0, green 0, blue 0")
        // A tap on the name, near the row's leading edge, away from the color's well.
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()
        let sliders = app.buttons["Sliders"]
        if !sliders.appears(timeout: 5) {
            // Not a blind retry: iOS closes its picker, without having shown it, when the picker's
            // own process isn't ready within 3 seconds of the tap. It took 2.2 s on a Mac, and with
            // that process paused for 4 s the first tap showed nothing and the second opened the
            // picker, on iPhone and iPad. On CI the picker didn't show either (run 50976978833).
            NSLog("Appearance color picker: not shown after the first tap; tapping again")
            row.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()
        }
        XCTAssertTrue(sliders.appears(timeout: 5), "the system's color picker opens")
        XCTAssertTrue(app.staticTexts["Background"].exists, "titled with the row's name")
        attachQuickScreenshot("Appearance, color picker")
        app.buttons["close"].tap()
        XCTAssertTrue(sliders.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Appearance"].exists, "the sheet stays open")
        closeAppearance(app)
    }

    /// Measures the contrast of a row's name by its pixels: the row's leading part, clear of the
    /// swatches and the color well at its trailing end.
    @MainActor
    private func assertRowNameContrast(
        _ app: XCUIApplication, _ row: XCUIElement, atLeast minimum: Double, _ name: String,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let frame = row.frame
        let label = CGRect(x: frame.minX, y: frame.minY, width: frame.width * 0.6, height: frame.height)
        let pixels = try XCTUnwrap(themePixels(app, in: label), name, file: file, line: line)
        let measured = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: pixels.bytes), name, file: file, line: line)
        NSLog("Measured %@: %.2f:1 (at least %.1f)", name, measured, minimum)
        XCTAssertGreaterThanOrEqual(measured, minimum, name, file: file, line: line)
    }

    @MainActor
    func testAppearanceInNightMode() throws {
        let app = launch(
            "aids", extraArguments: Self.quickNightModeOn + ["-NopeSimulatedViewfinder", "white"])
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 20))
        openAppearance(app)
        // The sheet at its top, every check: the contrast check reads stale frames after a
        // scroll (`audit`'s `afterScrolling`), and the color rows are below the themes.
        // Standard's and Custom's rows are one element each, their name and a black swatch on the
        // `#1C0000` row, and on iPhone the audit reported both as low contrast; the names measured
        // 5.00:1, the night red's most on that row, under the 7:1 that sets a finding aside. Only
        // that finding on those two rows is left out, and their names are measured instead.
        try audit(
            app, checksDynamicType: false,
            alsoIgnoring: { issue in
                issue.auditType == .contrast && ["Standard", "Custom"].contains(issue.currentElement?.label ?? "")
            })
        for id in ["standard", "custom"] {
            try assertRowNameContrast(app, themeTile(app, id), atLeast: 4.5, "\(id)'s name in Night Mode")
        }
        // The color rows can't be used, and the footer says why.
        let background = app.descendants(matching: .any)["appearance.background"]
        let foreground = app.descendants(matching: .any)["appearance.foreground"]
        scrollUntilHittable(app, foreground)
        XCTAssertFalse(background.isEnabled)
        XCTAssertFalse(foreground.isEnabled)
        XCTAssertTrue(element(app, containing: "Turn off Night Mode to choose custom colors.").exists)
        XCTAssertTrue(element(app, containing: "Night Mode is on.").exists)
        // The sheet is red on black, whatever the swatches' own colors would be: Night Mode draws
        // with Standard.
        XCTAssertEqual(nonRedPixels(app, outside: viewfinder.frame), 0, "the Appearance sheet is red on black")
        // Disabled rows are measured at their 3:1 floor, by their pixels, as the audit's contrast
        // check is skipped after the scroll; their label side, clear of the color well.
        try audit(app, afterScrolling: true, checksDynamicType: false)
        for (row, name) in [(background, "Background, disabled"), (foreground, "Text and Buttons, disabled")] {
            try assertRowNameContrast(app, row, atLeast: 3, name)
        }
        // A theme can still be chosen; it shows once Night Mode is off.
        scrollBackUntilHittable(app, themeTile(app, "orange"))
        chooseTheme(app, "orange")
        // The selected outline, 3 pt wide and 2 pt outside the 62 pt swatch in the middle of its
        // button, shows in the night red: in Orange's dark text color it was black.
        let tile = themeTile(app, "orange").frame
        let outline = CGRect(x: tile.midX - 31 - 4, y: tile.midY - 5, width: 1, height: 10)
        XCTAssertGreaterThanOrEqual(share(app, of: (red: 255, green: 0, blue: 0), in: outline), 0.8, "the selected outline is red")
        closeAppearance(app)
        openQuickMenu(app)
        XCTAssertEqual(quickTile(app, "appearance").value as? String, "Orange")
        XCTAssertEqual(nonRedPixels(app, outside: viewfinder.frame), 0, "Q stays red on black")
        quickTile(app, "appearance").tap()
        XCTAssertTrue(app.navigationBars["Appearance"].appears(timeout: 5))
        chooseTheme(app, "standard")
        closeAppearance(app)
    }

    @MainActor
    func testAppearanceAtTheLargestTextSize() throws {
        let app = launch("aids", extraArguments: Self.largestTextSize)
        openAppearance(app)
        // One row for each theme, its full name included.
        let first = themeTile(app, "standard").frame, second = themeTile(app, "white").frame
        XCTAssertEqual(first.minX, second.minX, accuracy: 1)
        // The rows of the list touch: the second starts where the first ends, or below it.
        XCTAssertGreaterThanOrEqual(second.minY, first.maxY - 0.5)
        attachQuickScreenshot("Appearance, largest text")
        try audit(app)
        chooseTheme(app, "purpleAndYellow")
        try audit(app, afterScrolling: true)
        scrollBackUntilHittable(app, themeTile(app, "standard"))
        chooseTheme(app, "standard")
    }

    @MainActor
    func testAppearanceInRightToLeftLayout() throws {
        let app = launch("aids", extraArguments: Self.rightToLeft)
        openAppearance(app)
        // The dark version is on the left of its original.
        let first = themeTile(app, "hotPink").frame, second = themeTile(app, "darkHotPink").frame
        XCTAssertEqual(first.minY, second.minY, accuracy: 1)
        XCTAssertGreaterThanOrEqual(first.minX, second.maxX - 0.5)
        attachQuickScreenshot("Appearance, right to left")
        try audit(app, checksDynamicType: false)
    }

    @MainActor
    func testPresetsSaveAndApplyTheLook() throws {
        let app = launch("aids")
        openAppearance(app)
        chooseTheme(app, "white")
        closeAppearance(app)
        // Saved with White.
        quickControl(app, "Presets")
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "the app's colors").exists)
        savePreset(app, named: "Bright")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Presets"].waitForNonExistence(timeout: 5))
        openAppearance(app)
        chooseTheme(app, "blue")
        closeAppearance(app)
        // The preset applies White, and Undo returns Blue.
        quickControl(app, "Presets")
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        tapListButton(app, "Bright")
        XCTAssertTrue(element(app, containing: "“Bright” applied.").appears(timeout: 5))
        // The open Presets sheet, drawn under Blue, takes White's rows at once.
        assertSettingsRow(app, app.buttons["Bright"], is: Self.whiteRow, "Presets after Bright")
        app.buttons["Done"].tap()
        openQuickMenu(app)
        XCTAssertEqual(quickTile(app, "appearance").value as? String, "White")
        quickTile(app, "presets").tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        tapListButton(app, "Undo")
        XCTAssertFalse(app.buttons["Undo"].appears(timeout: 2))
        app.buttons["Done"].tap()
        openQuickMenu(app)
        XCTAssertEqual(quickTile(app, "appearance").value as? String, "Blue")
        // Factory Defaults returns to Standard.
        quickTile(app, "presets").tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        factoryDefaults(app).tap()
        XCTAssertTrue(element(app, containing: "Factory Defaults applied.").appears(timeout: 5))
        app.buttons["Done"].tap()
        openQuickMenu(app)
        XCTAssertEqual(quickTile(app, "appearance").value as? String, "Standard")
    }
}
