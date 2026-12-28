import XCTest

/// UI tests for settings presets (issue #72): saving, applying, Factory Defaults, undo, renaming
/// and deleting, from Settings and from Q, the quick menu, with accessibility audits at the
/// default and largest text sizes, right to left and in night mode; and their notices, note lines
/// with a severity mark (issue #221).
///
/// Settings are changed through the interface here, not with launch arguments: a launch argument
/// overrides the stored value, so Factory Defaults couldn't be seen to reset it.
extension NopeAppUITests {
    /// Opens Settings and its Presets screen.
    @MainActor
    func openPresetsInSettings(_ app: XCUIApplication) {
        openSettings(app)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Presets")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
    }

    /// Scrolls the list until a button is on screen, then taps it. A row above the visible part
    /// of the list is scrolled back to with a swipe down; the list is then not at its top, so the
    /// swipe scrolls it and can't pull the sheet down and close it, as a swipe down at the top does.
    @MainActor
    func tapListButton(_ app: XCUIApplication, _ label: String) {
        let button = app.buttons[label]
        var swipes = 0
        while !(button.exists && button.isHittable) && swipes < 8 {
            let listTop = app.navigationBars.firstMatch.frame.maxY
            if button.exists && button.frame.minY < listTop {
                app.swipeDown()
            } else {
                app.swipeUp()
            }
            swipes += 1
        }
        button.tap()
    }

    /// Saves the current settings as a preset from the Presets screen.
    @MainActor
    func savePreset(_ app: XCUIApplication, named name: String) {
        tapListButton(app, "Save Current Settings")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5))
        // Focused first: typing needs the keyboard, which a field shown with focus may not have
        // yet on a slow runner.
        field.tap()
        field.typeText(name)
        app.navigationBars["Save Preset"].buttons["Save"].tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        XCTAssertTrue(app.buttons[name].appears(timeout: 5))
    }

    /// The Mirror Front Camera switch in Settings, scrolled into view. It is on All Photo Settings,
    /// opened first from the Settings list unless it is open already; ``openPresetsRow(_:)``
    /// goes back to the list.
    @MainActor
    func mirrorSwitch(_ app: XCUIApplication) -> XCUIElement {
        let allPhotoSettings = app.navigationBars[Self.allPhotoSettingsTitle]
        if !allPhotoSettings.exists {
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
            open(app, row: Self.allPhotoSettingsTitle)
            XCTAssertTrue(allPhotoSettings.appears(timeout: 10), "All Photo Settings didn't open")
        }
        let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Mirror Front Camera")).firstMatch
        var swipes = 0
        while !(toggle.exists && toggle.isHittable) && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        return toggle
    }

    /// The Factory Defaults row, whose label also holds its explanation.
    @MainActor
    func factoryDefaults(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Factory Defaults")).firstMatch
    }

    /// Scrolls Settings back to its first row, Presets, and opens it.
    ///
    /// In short drags inside the iPad's popover, not swipes across the app: a swipe flung the
    /// list, which was still moving when the row was tapped, and Presets didn't open (iPad Air
    /// 11-inch (M4) Simulator, iOS 27.2).
    @MainActor
    func openPresetsRow(_ app: XCUIApplication) {
        // From All Photo Settings, where ``mirrorSwitch(_:)`` leaves Settings: back to the list.
        let allPhotoSettings = app.navigationBars[Self.allPhotoSettingsTitle]
        if allPhotoSettings.exists {
            allPhotoSettings.buttons["BackButton"].tap()
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        }
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Presets")).firstMatch
        let popover = app.popovers.firstMatch
        let page: XCUIElement = popover.exists ? popover : app
        var drags = 0
        while !(row.exists && row.isHittable) && drags < 40 {
            page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
                .press(forDuration: 0.05, thenDragTo: page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65)))
            drags += 1
        }
        settle()
        row.tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
    }

    /// Goes back one screen, with the back button: the system's, or in Night Mode the night one,
    /// which has the system's identifier.
    @MainActor
    func backOneScreen(_ app: XCUIApplication) {
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
    }

    @MainActor
    func testPresetsSaveApplyUndoRenameAndDelete() throws {
        let app = launch("allow")
        continuePastFirstRun(app)
        openPresetsInSettings(app)
        try audit(app, checksDynamicType: false)

        // Save the settings with Mirror Front Camera on.
        backOneScreen(app)
        let mirror = mirrorSwitch(app)
        mirror.switches.firstMatch.tap()
        XCTAssertEqual(mirror.value as? String, "1")
        openPresetsRow(app)
        tapListButton(app, "Save Current Settings")
        XCTAssertTrue(app.textFields.firstMatch.appears(timeout: 5))
        try audit(app, checksDynamicType: false)
        backOneScreen(app)
        savePreset(app, named: "Selfie")

        // Factory Defaults turns it off; the saved preset is kept.
        factoryDefaults(app).tap()
        XCTAssertTrue(element(app, containing: "Factory Defaults applied.").appears(timeout: 5))
        XCTAssertTrue(app.buttons["Selfie"].exists)
        XCTAssertTrue(app.buttons["Undo"].exists)
        try audit(app, checksDynamicType: false)
        backOneScreen(app)
        XCTAssertEqual(mirrorSwitch(app).value as? String, "0")

        // The preset turns it on again, and Undo turns it back off.
        openPresetsRow(app)
        app.buttons["Selfie"].tap()
        XCTAssertTrue(element(app, containing: "“Selfie” applied.").appears(timeout: 5))
        backOneScreen(app)
        XCTAssertEqual(mirrorSwitch(app).value as? String, "1")
        openPresetsRow(app)
        app.buttons["Undo"].tap()
        XCTAssertFalse(app.buttons["Undo"].appears(timeout: 2))
        backOneScreen(app)
        XCTAssertEqual(mirrorSwitch(app).value as? String, "0")

        // Rename, then delete, from the preset's More menu (which replaced the Rename or Delete
        // page).
        openPresetsRow(app)
        tapListButton(app, "More for Selfie")
        let rename = app.buttons["Rename"]
        XCTAssertTrue(rename.appears(timeout: 5))
        rename.tap()
        XCTAssertTrue(app.navigationBars["Rename Preset"].appears(timeout: 5))
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5))
        try audit(app, checksDynamicType: false)
        // Tap the field's trailing end, so the cursor is after the name, and add an "s".
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText("s")
        app.navigationBars["Rename Preset"].buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Selfies"].appears(timeout: 5))
        try audit(app, checksDynamicType: false)
        tapListButton(app, "More for Selfies")
        let delete = app.buttons["Delete"]
        XCTAssertTrue(delete.appears(timeout: 5))
        delete.tap()
        let confirm = app.buttons["Delete Preset"]
        XCTAssertTrue(confirm.appears(timeout: 5))
        confirm.tap()
        XCTAssertTrue(element(app, containing: "No saved presets yet").appears(timeout: 5))
        XCTAssertFalse(app.buttons["More for Selfies"].exists)
    }

    @MainActor
    func testPresetsFromTheTrayInNightMode() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedViewfinder", "white"])
        continuePastFirstRun(app)
        let viewfinder = app.otherElements["Viewfinder"].frame
        quickControl(app, "Night Mode")
        XCTAssertTrue(app.buttons["Night Mode"].isSelected)
        // Presets is further along Q, which stays open after a switch.
        let presets = app.buttons["Presets"]
        XCTAssertTrue(presets.appears(timeout: 5))
        presets.tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        settle()
        // The white viewfinder keeps its natural colors behind the sheet; it shows at the sheet's
        // rounded top corners, so its frame is left out of the check.
        XCTAssertEqual(nonRedPixels(app, outside: viewfinder), 0, "the presets sheet is red on black")
        // Dynamic Type is audited at the largest size (testPresetsAtTheLargestTextSize): at the
        // default size the Simulator reports list rows as "partially unsupported", as for the
        // Settings screens (testSettingsScreensPassAccessibilityAudits).
        try audit(app, checksDynamicType: false)

        // Save Current Settings raises the keyboard, and the camera behind the sheet keeps its
        // place: the band along the top, where the white viewfinder would show above the sheet,
        // is as it was. The camera used to be laid out again above the keyboard, and on iPhone
        // the picture filled that band. The band is the upper half of the space above the list's
        // bar, so a sheet that settles a little differently on another iPad size stays out of
        // it; the sheet may move, but not into the band.
        let listTop = app.navigationBars["Presets"].frame.minY
        let band = listTop / 2
        let bandBefore = lightPixelsInTheTopBandNow(height: band)
        tapListButton(app, "Save Current Settings")
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.appears(timeout: 5))
        settle()
        XCTAssertLessThan(
            keyboard.frame.minY, app.windows.firstMatch.frame.maxY,
            "the software keyboard isn't on screen, and this check needs it (a Simulator that has seen a hardware keyboard minimizes it)")
        XCTAssertGreaterThan(app.navigationBars["Save Preset"].frame.minY, band, "the sheet moved into the band when the keyboard rose")
        XCTAssertEqual(lightPixelsInTheTopBandNow(height: band), bandBefore, "the camera behind the sheet moved when the keyboard rose")
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))

        // Applying from Q works as in Settings: Factory Defaults turns night mode off.
        factoryDefaults(app).tap()
        XCTAssertTrue(element(app, containing: "Factory Defaults applied.").appears(timeout: 5))
        app.buttons["Done"].tap()
        let quick = quickMenuButton(app)
        XCTAssertTrue(quick.appears(timeout: 5))
        if !quick.isSelected { quick.tap() }
        XCTAssertTrue(app.buttons["Night Mode"].appears(timeout: 5))
        XCTAssertFalse(app.buttons["Night Mode"].isSelected)
    }

    @MainActor
    func testPresetsAtTheLargestTextSize() throws {
        let app = launch("allow", extraArguments: Self.largestTextSize)
        continuePastFirstRun(app)
        quickControl(app, "Presets")
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        try audit(app, checksContrast: !isPad)
        savePreset(app, named: "Bugs at night")
        tapListButton(app, "Bugs at night")
        XCTAssertTrue(element(app, containing: "“Bugs at night” applied.").appears(timeout: 5))
        try audit(app, checksContrast: !isPad)
    }

    @MainActor
    func testPresetsInRightToLeftLayout() throws {
        let app = launch("allow", extraArguments: Self.rightToLeft)
        continuePastFirstRun(app)
        openPresetsInSettings(app)
        savePreset(app, named: "Astro")
        app.buttons["Astro"].tap()
        XCTAssertTrue(element(app, containing: "“Astro” applied.").appears(timeout: 5))
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    /// An apply's notice and a name's problem are note lines with the warning mark (issue #221;
    /// docs/design/NOTICES.md, need F): VoiceOver reads "Warning" before the words.
    @MainActor
    func testPresetNoticesAreNoteLines() throws {
        // With camera access off the camera isn't on, so Factory Defaults applies the settings
        // but not the lens and camera values.
        let app = launch("denied")
        openSettingsScreen(app)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Presets")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        factoryDefaults(app).tap()
        XCTAssertTrue(element(app, containing: "Factory Defaults applied.").appears(timeout: 5))
        XCTAssertTrue(
            element(app, containing: "Warning. The camera isn't on, so the lens and camera values didn't change.").appears(timeout: 5),
            "the notice is a note line with the warning mark")
        try audit(app, checksDynamicType: false, checksContrast: !isPad)

        // A name already in use: the problem under the field.
        savePreset(app, named: "Astro")
        tapListButton(app, "Save Current Settings")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5))
        field.tap()
        field.typeText("Astro")
        let problem = noteLine(app, "settings.presets.nameProblem")
        XCTAssertTrue(problem.appears(timeout: 5))
        XCTAssertEqual(problem.label, "Warning. Another preset has this name.")
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    /// Drags a preset's row toward the leading edge, slowly and held at the end, so it stops where
    /// the drag does. A drag between two points: in the iPad's popover `swipeLeft()` finds the row's
    /// visible frame empty while the row is on screen (Xcode 27.3, iOS 27.2).
    ///
    /// - Parameters:
    ///   - row: The row's name, on screen.
    ///   - fully: Whether the drag crosses the whole row, which uses Delete at once. Otherwise it
    ///     is 150 points long and uncovers Rename and Delete.
    @MainActor
    private func swipeOpen(_ row: XCUIElement, fully: Bool = false) {
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5))
        let distance = fully ? row.frame.width * 0.96 : 150
        start.press(
            forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -distance, dy: 0)), withVelocity: .slow,
            thenHoldForDuration: 0.3)
    }

    /// Delete under a swiped preset asks first, by a tap on it and by a full swipe: the preset
    /// stays in the list and the question stays open until it is answered, a tap outside it keeps
    /// the preset, and Delete Preset deletes it. A UI test, because the system takes a row away
    /// and closes the question only in a list in the running app.
    @MainActor
    func testDeletingASwipedPresetAsksFirst() throws {
        let app = launch("allow")
        continuePastFirstRun(app)
        openPresetsInSettings(app)
        let row = app.buttons["Astro"]
        let confirm = app.buttons["Delete Preset"]
        for fully in [false, true] {
            let way = fully ? "a full swipe" : "a tap on Delete"
            savePreset(app, named: "Astro")
            for deletes in [false, true] {
                settle()
                swipeOpen(row, fully: fully)
                if !fully {
                    let delete = app.buttons["Delete"].firstMatch
                    XCTAssertTrue(delete.appears(timeout: 5), "the drag uncovers Delete")
                    delete.tap()
                }
                XCTAssertTrue(confirm.appears(timeout: 5), "\(way) asks")
                // Fixed wait: that nothing happens; the question used to close by itself after
                // about half a second.
                Thread.sleep(forTimeInterval: 2)
                XCTAssertTrue(confirm.exists, "after \(way) the question stays until it is answered")
                XCTAssertTrue(row.exists, "after \(way) the preset stays in the list")
                if deletes {
                    confirm.tap()
                    XCTAssertTrue(element(app, containing: "No saved presets yet").appears(timeout: 5), "\(way), then Delete Preset")
                    XCTAssertFalse(row.exists, "\(way), then Delete Preset")
                } else {
                    // The question has Cancel, or closes with a tap outside it, below the rows.
                    let cancel = app.buttons["Cancel"].firstMatch
                    if cancel.exists {
                        cancel.tap()
                    } else {
                        app.collectionViews.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
                    }
                    XCTAssertTrue(confirm.waitForNonExistence(timeout: 5), "\(way), then not deleting")
                    XCTAssertTrue(row.exists, "\(way), then not deleting")
                }
            }
        }
    }

    /// The icons of Rename and Delete under a swiped preset stand out from their buttons: each
    /// button holds more than its fill, and outside Night Mode neither the icon nor the fill is
    /// black. A UI test, because the system draws these buttons only on a row swiped open.
    @MainActor
    func testASwipedPresetShowsItsButtonsIcons() throws {
        useAppearance(.light)
        for look in [[], ["-NopeSettings.isNightModeOn", "YES"], Self.theme("white"), Self.theme("darkGreen")] {
            let app = launch("allow", extraArguments: look)
            continuePastFirstRun(app)
            openPresetsInSettings(app)
            savePreset(app, named: "Astro")
            swipeOpen(app.buttons["Astro"])
            for name in ["Rename", "Delete"] {
                let button = app.buttons[name].firstMatch
                XCTAssertTrue(button.appears(timeout: 5), "\(look), \(name)")
                settle()
                // The icon alone: the button measured 60 points wide, and 87 with its word beside it.
                XCTAssertLessThan(button.frame.width, 75, "\(look), \(name)")
                let shades = try XCTUnwrap(middleShades(app, of: button), "\(look), \(name)")
                // The least measured with the system's own colors was 55, white on its light gray.
                XCTAssertGreaterThan(shades.brightest - shades.darkest, 40, "no icon: \(look), \(name), \(shades)")
                if !look.contains("-NopeSettings.isNightModeOn") {
                    XCTAssertGreaterThan(shades.darkest, 20, "a black icon or button: \(look), \(name), \(shades)")
                }
                // The gray stays dark enough for white text (4.5:1, 118 or darker); the system's is 200.
                if name == "Rename" {
                    XCTAssertLessThanOrEqual(shades.darkest, 118, "too light for its white icon: \(look), \(shades)")
                }
            }
        }
    }

    /// The darkest and the brightest pixel in the middle half of an element, each as the mean of
    /// its red, green and blue, from 0 to 255; the outer quarters, where the button's round
    /// corners show the page, are left out. In Night Mode only red is lit, so the red
    /// channel alone is read there.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - element: The element, on screen.
    /// - Returns: The two shades, or `nil` when the screen couldn't be read.
    @MainActor
    private func middleShades(_ app: XCUIApplication, of element: XCUIElement) -> (darkest: Int, brightest: Int)? {
        let frame = element.frame.insetBy(dx: element.frame.width / 4, dy: element.frame.height / 4)
        let shades = (pixels(app, in: frame) ?? []).map { pixel -> Int in
            pixel.green + pixel.blue == 0 ? pixel.red : (pixel.red + pixel.green + pixel.blue) / 3
        }
        guard let darkest = shades.min(), let brightest = shades.max() else { return nil }
        return (darkest, brightest)
    }

    /// The pixels of a part of the screen, in sRGB, row by row from its top left corner, each
    /// color from 0 to 255.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - frame: The part, in the window's points.
    /// - Returns: The pixels, or `nil` when the screen couldn't be read.
    @MainActor
    func pixels(_ app: XCUIApplication, in frame: CGRect) -> [(red: Int, green: Int, blue: Int)]? {
        guard let whole = app.screenshot().image.cgImage, app.frame.width > 0 else { return nil }
        let scale = CGFloat(whole.width) / app.frame.width
        let cut = CGRect(
            x: frame.minX * scale, y: frame.minY * scale, width: frame.width * scale, height: frame.height * scale
        ).integral
        guard let image = whole.cropping(to: cut), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        guard drawn else { return nil }
        return stride(from: 0, to: bytes.count, by: 4).map { (Int(bytes[$0]), Int(bytes[$0 + 1]), Int(bytes[$0 + 2])) }
    }
}
