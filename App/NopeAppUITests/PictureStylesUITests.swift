import XCTest

/// UI tests for picture styles (issue #362): Settings › Picture Styles with no style imported, and
/// the hint a sideways swipe on the picture shows while no style is turned on.
///
/// Only the wiring and the accessibility audits are here. Importing, naming, ordering, the backup,
/// what a swipe chooses and the format status are logic, unit tested in the package
/// (`PictureStyleLibraryTests`, `PictureStyleStoreTests`, `PictureStyleBackupTests`) and the app
/// (`PictureStyleImportTests`, `PictureStyleSwipeTests`). A style only comes in through the system
/// Files picker, which belongs to iOS, so no test here has one: each launch with the simulated
/// camera starts with an empty library. A page and a camera with styles are checked on a device.
extension NopeAppUITests {
    /// Checks the empty library's page from its top to its foot, and audits both: the empty note,
    /// Import available, Export Backup unavailable, and the three switches at the foot.
    ///
    /// - Parameters:
    ///   - app: The app, with Settings › Picture Styles open.
    ///   - checksDynamicType: Whether the audits check Dynamic Type: at the largest size only, as
    ///     for the other Settings pages.
    @MainActor
    func checkEmptyPictureStyles(
        _ app: XCUIApplication, checksDynamicType: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        XCTAssertTrue(app.navigationBars["Picture Styles"].appears(timeout: 10), "the page opens", file: file, line: line)
        XCTAssertFalse(app.navigationBars["Picture Styles"].buttons["Edit"].exists, "nothing to edit", file: file, line: line)
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: !isPad, file: file, line: line)
        XCTAssertTrue(settingsElement(app, "settings.pictureStyles.empty").exists, "the empty note", file: file, line: line)
        XCTAssertFalse(
            settingsElement(app, "settings.pictureStyles.inUse").exists, "no Active Style without styles", file: file, line: line)
        let importing = settingsElement(app, "settings.pictureStyles.import")
        XCTAssertTrue(importing.exists, file: file, line: line)
        XCTAssertTrue(importing.isEnabled, "Import is available", file: file, line: line)
        let export = settingsElement(app, "settings.pictureStyles.export")
        XCTAssertTrue(export.exists, file: file, line: line)
        XCTAssertFalse(export.isEnabled, "there is nothing to back up", file: file, line: line)
        for row in ["showStyleName", "showSwipeHint", "toneCurve", "alsoSaveUnmodified"] {
            XCTAssertTrue(settingsElement(app, "settings.pictureStyles.\(row)").exists, row, file: file, line: line)
        }
        try audit(
            app, afterScrolling: true, checksDynamicType: checksDynamicType, checksContrast: !isPad, file: file, line: line)
    }

    /// Swipes sideways on the picture, across its middle.
    ///
    /// - Parameters:
    ///   - app: The app, on the camera.
    ///   - dx: How far the finger moves to the right (negative: to the left), in points.
    @MainActor
    func swipePictureSideways(_ app: XCUIApplication, dx: CGFloat) {
        let picture = pictureFrame(app)
        swipe(app, from: CGPoint(x: picture.midX - dx / 2, y: picture.midY), dy: 0, dx: dx)
    }

    /// The row in Settings shows Add and opens the page, which is audited with no style in it, in
    /// light and dark.
    @MainActor
    func testPictureStylesPageWithNoStyles() throws {
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            useAppearance(appearance)
            let app = launch("denied")
            openSettingsScreen(app)
            let row = settingsElement(app, "settings.pictureStyles")
            XCTAssertTrue(row.exists, "Picture Styles is in Settings")
            XCTAssertTrue(self.row(row, shows: "Picture Styles"), row.debugDescription)
            XCTAssertTrue(self.row(row, shows: "Add"), row.debugDescription)
            row.tap()
            try checkEmptyPictureStyles(app)
        }
    }

    /// The page with no style at the largest text size and right to left.
    @MainActor
    func testPictureStylesPageAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launchOnSettingsPage(
                "denied", page: "settings.pictureStyles", title: "Picture Styles", extraArguments: arguments)
            try checkEmptyPictureStyles(app, checksDynamicType: arguments == Self.largestTextSize)
        }
    }

    /// With no style turned on, a swipe either way on the picture shows the hint and leaves the
    /// controls shown; Close removes it, and Picture Styles opens the page, where Show Swipe Hint
    /// turns it off. The scrolling layout of the largest text sizes has no swipe, so the hint is
    /// audited at the default size.
    @MainActor
    func testSidewaysSwipeWithNoStylesShowsTheHint() throws {
        let app = launch("manual")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let hint = app.descendants(matching: .any).matching(identifier: "PictureStyleHint").firstMatch
        XCTAssertFalse(hint.exists, "no hint before a swipe")

        swipePictureSideways(app, dx: -160)
        XCTAssertTrue(hint.appears(timeout: 5), "a swipe to the left shows the hint")
        XCTAssertTrue(element(app, containing: "No picture style is turned on.").exists)
        XCTAssertTrue(cleanViewStays(app, false), "a sideways swipe hid the controls")
        try audit(app)
        app.buttons["pictureStyleHint.close"].tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 5), "Close removes the hint")

        swipePictureSideways(app, dx: 160)
        XCTAssertTrue(hint.appears(timeout: 5), "a swipe to the right shows the hint")
        app.buttons["pictureStyleHint.open"].tap()
        XCTAssertTrue(app.navigationBars["Picture Styles"].appears(timeout: 10), "the hint opens the page")

        // Show Swipe Hint, turned off there: the camera's next swipe shows none.
        let toggle = settingsElement(app, "settings.pictureStyles.showSwipeHint")
        XCTAssertEqual(switchValue(toggle), "1", "Show Swipe Hint is on by default")
        flipSwitch(toggle)
        XCTAssertEqual(switchValue(toggle), "0")
        closeSettingsToCamera(app)
        swipePictureSideways(app, dx: -160)
        XCTAssertFalse(hint.appears(timeout: 2), "the hint is turned off")
    }
}
