import XCTest

/// UI tests for picture styles (issue #362): Settings › Picture Styles with no style imported, and
/// the hint a sideways swipe on the picture shows while no style is turned on, or when it chooses
/// one while only the RAW is saved.
///
/// Only the wiring and the accessibility audits are here. Importing, naming, ordering, the backup,
/// what a swipe chooses and the format status are logic, unit tested in the package
/// (`PictureStyleLibraryTests`, `PictureStyleStoreTests`, `PictureStyleBackupTests`) and the app
/// (`PictureStyleImportTests`, `PictureStyleSwipeTests`). A style only comes in through the system
/// Files picker, which belongs to iOS, so each launch with the simulated camera starts with an
/// empty library, or with the styles `-NopeSimulatedPictureStyles` names. A camera with styles is
/// checked on a device.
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

    /// The buttons under a swiped style: Rename opens its alert, Delete deletes one of two styles,
    /// and deleting the last one shows the empty note. A UI test, because the system draws these
    /// buttons only on a row swiped open.
    @MainActor
    func testRenamingAndDeletingASwipedStyle() throws {
        let app = launchOnSettingsPage(
            "denied", page: "settings.pictureStyles", title: "Picture Styles",
            extraArguments: ["-NopeSimulatedPictureStyles", "Dawn,Dusk"])
        let empty = settingsElement(app, "settings.pictureStyles.empty")

        swipeStyleOpen(app, "Dawn")
        app.buttons["Rename"].firstMatch.tap()
        let alert = app.alerts["Rename Style"]
        XCTAssertTrue(alert.appears(timeout: 5), "Rename opens its alert")
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))

        for (name, isLast) in [("Dawn", false), ("Dusk", true)] {
            swipeStyleOpen(app, name)
            app.buttons["Delete"].firstMatch.tap()
            XCTAssertTrue(element(app, containing: name).waitForNonExistence(timeout: 5), "\(name) is deleted")
            XCTAssertEqual(empty.appears(timeout: isLast ? 5 : 1), isLast, "the empty note after \(name)")
        }
    }

    /// Swipes a style's row open, from the middle of the row, left of its switch.
    ///
    /// - Parameters:
    ///   - app: The app, on Picture Styles.
    ///   - name: The style's name.
    @MainActor
    private func swipeStyleOpen(_ app: XCUIApplication, _ name: String) {
        let row = element(app, containing: name)
        XCTAssertTrue(row.appears(timeout: 5), name)
        settle()
        let list = app.collectionViews.firstMatch.frame
        // Slow, and held at its end, so it uncovers the buttons and is never a full swipe.
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: list.midX, dy: row.frame.midY))
        start.press(
            forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -150, dy: 0)), withVelocity: .slow,
            thenHoldForDuration: 0.3)
        XCTAssertTrue(app.buttons["Delete"].firstMatch.appears(timeout: 5), "the swipe uncovers Delete under \(name)")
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

    /// A swipe that chooses a style while only the RAW is saved says that the style isn't used, as
    /// Picture Styles does. A lens without RAW saves a processed file, so the note goes there and a
    /// swipe shows none. Formats opens the list of formats, and with HEIF on a swipe shows no note.
    @MainActor
    func testSwipedStyleWithOnlyRAWShowsTheNote() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedPictureStyles", "Dawn"])
        continuePastFirstRun(app)
        let note = app.descendants(matching: .any).matching(identifier: "PictureStyleHint").firstMatch
        let words = "Only RAW is saved, so the style isn't used."
        swipePictureSideways(app, dx: -160)
        XCTAssertTrue(note.appears(timeout: 5), "the swipe to Dawn shows the note")
        XCTAssertTrue(element(app, containing: words).exists)
        try audit(app)

        app.buttons["Telephoto"].tap()
        XCTAssertTrue(note.waitForNonExistence(timeout: 5), "a lens without RAW saves no RAW")
        // To None, and back to Dawn.
        for _ in 1...2 {
            swipePictureSideways(app, dx: -160)
            XCTAssertFalse(note.appears(timeout: 2), "no note on a lens without RAW")
        }

        app.buttons["Wide"].tap()
        swipePictureSideways(app, dx: -160)
        XCTAssertFalse(note.appears(timeout: 2), "None needs no note")
        swipePictureSideways(app, dx: -160)
        XCTAssertTrue(note.appears(timeout: 5), "Dawn with only the RAW again")

        openSettingsScreen(app)
        settingsElement(app, "settings.pictureStyles").tap()
        XCTAssertTrue(app.navigationBars["Picture Styles"].appears(timeout: 10))
        XCTAssertTrue(settingsElement(app, "settings.pictureStyles.rawOnly").label.contains(words), "the note on the page")
        closeSettingsToCamera(app)

        app.buttons["pictureStyleHint.open"].tap()
        let heif = app.buttons["HEIF"]
        XCTAssertTrue(heif.appears(timeout: 5), "Formats opens the list of formats")
        heif.tap()
        app.buttons["Done"].tap()
        for _ in 1...2 {
            swipePictureSideways(app, dx: -160)
            XCTAssertFalse(note.appears(timeout: 2), "a HEIF copy gets the style")
        }
    }
}
