import XCTest

/// UI tests for picture styles (issue #362): Settings › Picture Styles with no style imported, and
/// the hint a sideways swipe on the picture shows while no style is turned on.
///
/// Only the wiring and the accessibility audits are here. Importing, naming, ordering, the backup,
/// what a swipe chooses and the format status are logic, unit tested in the package
/// (`PictureStyleLibraryTests`, `PictureStyleStoreTests`, `PictureStyleBackupTests`) and the app
/// (`PictureStyleImportTests`, `PictureStyleSwipeTests`). A style only comes in through the system
/// Files picker, which belongs to iOS, so each launch with the simulated camera starts with an
/// empty library, or with the styles `-NopeSimulatedPictureStyles` names. A camera with styles is
/// checked on a device.
extension NopeAppUITests {
    /// Checks the empty library's page from its top to its foot, and audits both: the note that
    /// only the RAW is saved (launch with ``rawOnly``) at the top, the empty note,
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
        XCTAssertEqual(
            settingsElement(app, "settings.pictureStyles.rawOnly").label,
            "Only RAW is saved, so picture styles aren't used. Add HEIF or JPEG in Formats.", file: file, line: line)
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

    /// Turns HEIF on or off on the Photo Format sheet: styles change only the HEIF and JPEG copies,
    /// so with only the RAW saved the camera has none.
    ///
    /// - Parameters:
    ///   - app: The app, on the camera.
    ///   - isOn: Whether a HEIF copy is saved from now on.
    @MainActor
    private func setHEIF(_ app: XCUIApplication, _ isOn: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let status = app.buttons["Photo Format"]
        XCTAssertTrue(status.appears(timeout: 15), file: file, line: line)
        status.tap()
        let heif = app.buttons["HEIF"]
        XCTAssertTrue(heif.appears(timeout: 5), "the sheet lists the formats", file: file, line: line)
        if heif.isSelected != isOn { heif.tap() }
        XCTAssertEqual(heif.isSelected, isOn, file: file, line: line)
        app.buttons["Done"].tap()
        XCTAssertTrue(heif.waitForNonExistence(timeout: 5), file: file, line: line)
    }

    /// The row in Settings shows Add and opens the page, which is audited with no style in it, in
    /// light and dark.
    @MainActor
    func testPictureStylesPageWithNoStyles() throws {
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            useAppearance(appearance)
            let app = launch("denied", extraArguments: Self.rawOnly)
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
                "denied", page: "settings.pictureStyles", title: "Picture Styles", extraArguments: arguments + Self.rawOnly)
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

    /// In the menu a press and hold on a style opens, each icon has its word's color, and Delete's
    /// is red: in Standard's dark appearance, where the icons were black, and in White, where
    /// Delete's wasn't red. A UI test, because the system colors a menu's icons.
    @MainActor
    func testTheIconsOfAStylesMenuHaveTheirWordsColors() throws {
        for (appearance, look) in [(XCUIDevice.Appearance.dark, []), (.light, Self.theme("white"))] {
            useAppearance(appearance)
            let app = launchOnSettingsPage(
                "denied", page: "settings.pictureStyles", title: "Picture Styles",
                extraArguments: ["-NopeSimulatedPictureStyles", "Dawn"] + look)
            let row = element(app, containing: "Dawn")
            XCTAssertTrue(row.appears(timeout: 5))
            // Through SpringBoard: the app isn't idle while a menu is open, and XCTest waits a minute
            // for the app it presses.
            XCUIApplication(bundleIdentifier: "com.apple.springboard").coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: row.frame.midX, dy: row.frame.midY)).press(forDuration: 1.2)
            for name in ["Rename", "Delete"] {
                let item = app.buttons[name].firstMatch
                XCTAssertTrue(item.appears(timeout: 5), "\(look), \(name)")
                settle()
                // The icon is in the item's first 58 points. The item reaches the menu's edge, where
                // the page's own black text shows, so the edges are left out.
                let parts = item.frame.insetBy(dx: 14, dy: 8).divided(atDistance: 44, from: .minXEdge)
                let icon = try XCTUnwrap(ink(app, in: parts.slice), "\(look), \(name)")
                let word = try XCTUnwrap(ink(app, in: parts.remainder), "\(look), \(name)")
                let apart = max(abs(icon.red - word.red), abs(icon.green - word.green), abs(icon.blue - word.blue))
                // They measured at most 6 apart; the black icon was 247 from its white word.
                XCTAssertLessThan(apart, 40, "\(look), \(name): icon \(icon), word \(word)")
                if name == "Delete" {
                    XCTAssertGreaterThan(icon.red - max(icon.green, icon.blue), 80, "not red: \(look), \(icon)")
                }
            }
            // Setting the next appearance would wait for the open menu too.
            app.terminate()
        }
    }

    /// The color drawn on a plain part of the screen: the pixel farthest from its first one, the
    /// background.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - frame: The part, in the window's points.
    /// - Returns: The color, or `nil` when the screen couldn't be read.
    @MainActor
    private func ink(_ app: XCUIApplication, in frame: CGRect) -> (red: Int, green: Int, blue: Int)? {
        guard let pixels = pixels(app, in: frame), let ground = pixels.first else { return nil }
        func distance(_ pixel: (red: Int, green: Int, blue: Int)) -> Int {
            abs(pixel.red - ground.red) + abs(pixel.green - ground.green) + abs(pixel.blue - ground.blue)
        }
        return pixels.max { distance($0) < distance($1) }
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

    /// With no style turned on and a HEIF copy saved, a swipe either way on the picture shows the hint and leaves the
    /// controls shown; Close removes it, and Picture Styles opens the page, where Show Swipe Hint
    /// turns it off. The scrolling layout of the largest text sizes has no swipe, so the hint is
    /// audited at the default size.
    @MainActor
    func testSidewaysSwipeWithNoStylesShowsTheHint() throws {
        let app = launch("manual")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let hint = app.descendants(matching: .any).matching(identifier: "PictureStyleHint").firstMatch
        setHEIF(app, true)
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
        XCTAssertTrue(settingsElement(app, "settings.pictureStyles.empty").exists)
        XCTAssertFalse(
            app.descendants(matching: .any)["settings.pictureStyles.rawOnly"].exists, "a HEIF copy is saved, so no RAW note")

        // Show Swipe Hint, turned off there: the camera's next swipe shows none.
        let toggle = settingsElement(app, "settings.pictureStyles.showSwipeHint")
        XCTAssertEqual(switchValue(toggle), "1", "Show Swipe Hint is on by default")
        flipSwitch(toggle)
        XCTAssertEqual(switchValue(toggle), "0")
        closeSettingsToCamera(app)
        swipePictureSideways(app, dx: -160)
        XCTAssertFalse(hint.appears(timeout: 2), "the hint is turned off")
    }

    /// With only the RAW saved the camera has no styles: the format status names none, and a swipe
    /// changes nothing and shows no hint, while Picture Styles says why. The choice made before
    /// comes back with a HEIF copy.
    @MainActor
    func testWithOnlyRAWTheCameraHasNoStyles() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedPictureStyles", "Dawn,Dusk"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let hint = app.descendants(matching: .any).matching(identifier: "PictureStyleHint").firstMatch
        let dawn = app.buttons.matching(
            NSPredicate(format: "label == %@ AND value CONTAINS %@", "Photo Format", "Dawn")).firstMatch
        setHEIF(app, true)
        swipePictureSideways(app, dx: -160)
        XCTAssertTrue(dawn.appears(timeout: 5), "the swipe chooses Dawn")

        setHEIF(app, false)
        XCTAssertTrue(dawn.waitForNonExistence(timeout: 5), "no style with only the RAW")
        swipePictureSideways(app, dx: -160)
        XCTAssertFalse(hint.appears(timeout: 2), "no hint with only the RAW")

        openSettingsScreen(app)
        settingsElement(app, "settings.pictureStyles").tap()
        XCTAssertTrue(app.navigationBars["Picture Styles"].appears(timeout: 10))
        XCTAssertTrue(
            settingsElement(app, "settings.pictureStyles.rawOnly").label.contains("Only RAW is saved"), "the note on the page")
        closeSettingsToCamera(app)

        // Still Dawn, so the swipe with only the RAW didn't step to Dusk.
        setHEIF(app, true)
        XCTAssertTrue(dawn.appears(timeout: 5), "Dawn comes back with a HEIF copy")
    }
}
