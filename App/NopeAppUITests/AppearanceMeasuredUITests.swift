import XCTest

/// UI tests that measure the themes from the screen (issue #138; docs/plans/1.1.0.md, 3.16 and
/// the #138 row of section 6): text on the camera, Q, Settings and the viewer in every provided
/// theme, the picture's pixels, Night Mode over a theme, and the filled warning and Stop marks.
///
/// The palette's ratios are held by calculation in the unit tests (`NopeThemeTests`); these hold
/// what is drawn. A theme is set with a launch argument, as a stored value is read at launch.
extension NopeAppUITests {
    /// The provided themes of 1.1.0 other than Standard, by identifier.
    static let themesOtherThanStandard = ["hotPink", "green", "red", "blue", "orange", "purpleAndYellow", "white", "gray"]

    /// The seven dark themes of 1.2.0 (issue #257), by identifier.
    static let darkThemes = [
        "darkHotPink", "darkGreen", "darkRed", "darkBlue", "darkOrange", "darkPurpleAndYellow", "darkGray",
    ]

    /// A screenshot's pixels cut to a frame, as 8-bit sRGB (red, green, blue, alpha), with the
    /// cut's width in pixels.
    @MainActor
    func themePixels(_ app: XCUIApplication, in frame: CGRect) -> (bytes: [UInt8], width: Int, height: Int)? {
        // As held: the app's own frame stays upright on an iPhone Duo open like a book.
        let appFrame = app.asHeld.frame
        // `XCUIScreen.main` is an iPhone Duo's outer display, which is dark while it is open.
        let screens = XCUIScreen.screens
        let isOpen = screens.count > 1 && Self.isOpenDuo(displays: screens.count, window: app.windows.firstMatch.frame.size) == true
        let screen = isOpen ? screens.last ?? .main : .main
        let screenshot = screen.screenshot().image
        guard !frame.isEmpty, appFrame.width > 0, let whole = screenshot.cgImage else { return nil }
        // The device's orientation stays portrait on an open iPhone Duo; its screenshot says which way it is turned.
        let orientation: UIDeviceOrientation = isOpen
            ? (screenshot.imageOrientation == .right ? .landscapeRight : .landscapeLeft) : XCUIDevice.shared.orientation
        let cut = Self.screenshotCut(
            of: frame, in: appFrame, screenshotWidth: CGFloat(whole.width), screenshotHeight: CGFloat(whole.height),
            orientation: orientation)
        guard let image = whole.cropping(to: cut), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? (bytes, width, height) : nil
    }

    /// Where a frame in the app's coordinates is in the screen's screenshot, in its pixels.
    ///
    /// The screenshot stays in the device's upright (portrait) pixels when the iPad is turned on
    /// its side, while the app's frames turn with it: on iPad turned to `landscapeLeft`, the
    /// frame beside the Appearance sheet was cut from the portrait image at the landscape scale
    /// and fell on a theme tile (1.2.0, seventeen tiles). The landscape frame is turned to the
    /// portrait pixels: for `landscapeLeft`, the app's top is the image's right edge and its
    /// leading side the image's top, as the screenshot of that test shows; `landscapeRight` is
    /// taken as the opposite turn, not yet measured. The pixels' order within the cut stays the
    /// image's.
    ///
    /// - Parameters:
    ///   - frame: The frame, in the app's points.
    ///   - appFrame: The app's frame, in points, as the app is turned.
    ///   - screenshotWidth: The screenshot's width in pixels.
    ///   - screenshotHeight: The screenshot's height in pixels.
    ///   - orientation: How the device is turned.
    /// - Returns: The cut, in the screenshot's pixels.
    static func screenshotCut(
        of frame: CGRect, in appFrame: CGRect, screenshotWidth: CGFloat, screenshotHeight: CGFloat,
        orientation: UIDeviceOrientation
    ) -> CGRect {
        let appIsWide = appFrame.width > appFrame.height, imageIsWide = screenshotWidth > screenshotHeight
        guard appIsWide != imageIsWide else {
            let scale = screenshotWidth / appFrame.width
            return CGRect(
                x: frame.minX * scale, y: frame.minY * scale, width: frame.width * scale, height: frame.height * scale
            ).integral
        }
        let scale = screenshotHeight / appFrame.width
        let x = orientation == .landscapeRight ? frame.minY : appFrame.height - frame.maxY
        let y = orientation == .landscapeRight ? appFrame.width - frame.maxX : frame.minX
        return CGRect(x: x * scale, y: y * scale, width: frame.height * scale, height: frame.width * scale).integral
    }

    /// The measured contrast of an element's text against what is behind it, from the screen.
    @MainActor
    func themeContrast(_ app: XCUIApplication, _ element: XCUIElement) -> Double? {
        guard element.exists, let pixels = themePixels(app, in: element.frame) else { return nil }
        return MeasuredContrast.ratio(ofRGBA: pixels.bytes)
    }

    /// Asserts an element's measured contrast, and logs it.
    @MainActor
    func assertThemeContrast(
        _ app: XCUIApplication, _ element: XCUIElement, atLeast minimum: Double, _ name: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        guard element.appears(timeout: 5) else { return XCTFail("\(name) isn't on screen", file: file, line: line) }
        // A sheet that is still sliding in is drawn over the dimmed camera: measure it once still
        // (iPad, What's in This Photo's Shutter at 1.28:1 one frame after its title appeared).
        settle()
        guard let measured = themeContrast(app, element) else {
            return XCTFail("\(name) couldn't be measured", file: file, line: line)
        }
        NSLog("Measured %@: %.2f:1 (at least %.1f)", name, measured, minimum)
        XCTAssertGreaterThanOrEqual(measured, minimum, name, file: file, line: line)
    }

    /// The color of the picture at a point two fifths of the way into the viewfinder, clear of
    /// the grid's lines, the level and the readouts.
    @MainActor
    func pictureColor(_ app: XCUIApplication) throws -> [UInt8] {
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 20))
        settle()
        let frame = viewfinder.frame
        let spot = CGRect(x: frame.minX + frame.width * 0.4, y: frame.minY + frame.height * 0.4, width: 2, height: 2)
        return Array(try XCTUnwrap(themePixels(app, in: spot)).bytes.prefix(3))
    }

    /// Measures the camera, Q, Settings, What's in This Photo and the viewer in each theme given,
    /// by the rule of docs/design/release-1.1.md, 13.4: text at least 7:1 on the background and
    /// on rows, and a selected control's label on its fill; at least 4.5:1 on a button's fill
    /// and for secondary text. The picture's color is the same as with Standard.
    @MainActor
    func measureThemes(_ themes: [String]) throws {
        let standard = launch("noRAW")
        let picture = try pictureColor(standard)
        standard.terminate()
        for theme in themes {
            let app = launch("noRAW", extraArguments: Self.theme(theme))
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            XCTAssertEqual(try pictureColor(app), picture, "the picture's color in \(theme)")
            // The camera: the selected drive word on its fill, an idle one, and the Q button.
            assertThemeContrast(app, driveStripWord(app, "Single"), atLeast: 7, "\(theme): Single, selected")
            assertThemeContrast(app, driveStripWord(app, "Timer"), atLeast: 4.5, "\(theme): Timer, idle")
            assertThemeContrast(app, quickMenuButton(app), atLeast: 4.5, "\(theme): the Q button")
            // Q: a tile's name and value, on the tile's fill.
            openQuickMenu(app)
            assertThemeContrast(app, quickTile(app, "presets"), atLeast: 4.5, "\(theme): the Presets tile")
            assertThemeContrast(app, quickTile(app, "appearance"), atLeast: 4.5, "\(theme): the Appearance tile")
            quickMenuButton(app).tap()
            // Settings: the title on the page, a row's name on the row, and its value.
            openSettings(app)
            assertThemeContrast(app, app.navigationBars["Settings"].staticTexts["Settings"], atLeast: 7, "\(theme): Settings' title")
            assertThemeContrast(app, app.staticTexts["Format"].firstMatch, atLeast: 7, "\(theme): the Format row")
            assertThemeContrast(app, app.staticTexts["None Saved"], atLeast: 4.5, "\(theme): the Presets row's value")
            app.buttons["Done"].tap()
            XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
            // What's in This Photo: a row's name and a secondary line.
            openPhotoDetails(app)
            assertThemeContrast(app, app.staticTexts["Shutter"], atLeast: 7, "\(theme): Photo Details' Shutter")
            assertThemeContrast(
                app, app.staticTexts["Not in the files"].firstMatch, atLeast: 4.5, "\(theme): Photo Details' secondary line")
            app.buttons["Done"].tap()
            // The viewer: its buttons on their fills.
            XCTAssertTrue(app.buttons["Close"].appears(timeout: 5))
            settle()
            assertThemeContrast(app, app.buttons["Photo Details"], atLeast: 4.5, "\(theme): the viewer's Photo Details")
            assertThemeContrast(app, app.buttons["Close"], atLeast: 4.5, "\(theme): the viewer's Close")
            attachQuickScreenshot("Viewer, \(theme)")
            app.terminate()
        }
    }

    @MainActor
    func testThemesAreMeasuredOnEveryScreenFirstFour() throws {
        try measureThemes(Array(Self.themesOtherThanStandard.prefix(4)))
    }

    @MainActor
    func testThemesAreMeasuredOnEveryScreenLastFour() throws {
        try measureThemes(Array(Self.themesOtherThanStandard.suffix(4)))
    }

    /// The dark themes (issue #257) by the same rule, in two tests so that each takes about as
    /// long as one of the four above.
    @MainActor
    func testDarkThemesAreMeasuredOnEveryScreenFirstFour() throws {
        try measureThemes(Array(Self.darkThemes.prefix(4)))
    }

    @MainActor
    func testDarkThemesAreMeasuredOnEveryScreenLastThree() throws {
        try measureThemes(Array(Self.darkThemes.suffix(3)))
    }

    /// The fixed colors of the filled marks (docs/design/release-1.1.md, 13.11).
    static let warningFill = (red: 0xFF, green: 0x9F, blue: 0x0A)

    /// The Stop fill.
    static let stopFill = (red: 0xFF, green: 0x71, blue: 0x69)

    /// A warning chip and Stop in every theme. The chip: with Standard as 1.0.0 draws it (no
    /// fill in the mark's color); in every other theme a filled mark whose black words measure at
    /// least 7:1 on the fill. Stop, the running card's one button (issue #224; design 7): the
    /// stop fill with the dark mark ink in every theme, Standard included, its word measured at
    /// least 7:1 on the fill (calculated at about 8:1). Night Mode is measured in
    /// ``testTheFilledStopIsMeasuredInNightMode()``.
    @MainActor
    func testWarningsAndStopAreFilledMarksOutsideStandard() throws {
        for theme in ["standard"] + Self.themesOtherThanStandard {
            let isStandard = theme == "standard"
            let app = launch("noRAW", extraArguments: Self.theme(theme) + ["-NopeSimulatedDeviceStatus", "lowBattery"])
            let chip = app.buttons["Warning. Battery Low"]
            XCTAssertTrue(chip.appears(timeout: 20), theme)
            settle()
            // The chip's capsule is NopeSize.pill high inside its 44 pt target.
            let pill = chip.frame.insetBy(dx: 12, dy: (chip.frame.height - 20) / 2)
            let amber = share(app, of: Self.warningFill, in: pill)
            NSLog("Warning chip in %@: %.2f amber", theme, amber)
            if isStandard {
                XCTAssertLessThan(amber, 0.25, "Standard draws the chip as 1.0.0: an amber outline, no fill")
            } else {
                XCTAssertGreaterThan(amber, 0.5, "the chip is filled in \(theme)")
                assertThemeContrast(app, chip, atLeast: 7, "\(theme): the warning chip")
            }
            // An interval series shows Stop on its card.
            driveStripWord(app, "Interval").tap()
            XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5), theme)
            app.buttons["Take Photo"].tap()
            // VoiceOver's name is the mode's own; the word on it is "Stop" (string 440).
            let stop = app.buttons["Stop Interval"]
            XCTAssertTrue(stop.appears(timeout: 20), theme)
            let brighten = app.buttons["Brighten Screen"]
            if brighten.appears(timeout: 10) {
                brighten.tap()
                XCTAssertTrue(brighten.waitForNonExistence(timeout: 5))
            }
            settle()
            let capsule = stop.frame.insetBy(dx: 10, dy: (stop.frame.height - 20) / 2)
            let red = share(app, of: Self.stopFill, in: capsule)
            NSLog("Stop in %@: %.2f red", theme, red)
            XCTAssertGreaterThan(red, 0.5, "Stop is filled in \(theme)")
            assertThemeContrast(app, stop, atLeast: 7, "\(theme): Stop")
            attachQuickScreenshot("Warning and Stop, \(theme)")
            stop.tap()
            app.terminate()
        }
    }

    /// The running card's Stop in Night Mode (issue #224; design 7): the filled red control with
    /// the stop square and the black word, which measures at least 4.5:1 on the red; the shape,
    /// not the color, marks it.
    @MainActor
    func testTheFilledStopIsMeasuredInNightMode() throws {
        let app = launch("noRAW", extraArguments: Self.nightModeOn)
        driveStripWord(app, "Interval").tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 20))
        app.buttons["Take Photo"].tap()
        let stop = app.buttons["Stop Interval"]
        XCTAssertTrue(stop.appears(timeout: 20))
        let brighten = app.buttons["Brighten Screen"]
        if brighten.appears(timeout: 10) {
            brighten.tap()
            XCTAssertTrue(brighten.waitForNonExistence(timeout: 5))
        }
        assertThemeContrast(app, stop, atLeast: 4.5, "Night Mode: Stop")
        attachQuickScreenshot("Stop, Night Mode")
        stop.tap()
    }

    /// The notice marks and the banner's outline (issue #221; docs/design/release-1.1-final.md,
    /// 3.5 and 3.6): in the gallery's failure banner and in its Increase Contrast sample, the
    /// failure mark (the octagon) and the outline each measure at least 3:1 against the banner's
    /// solid backing, with Standard, in each provided theme and in Night Mode. With Standard the
    /// outline is the failure's red, `#FF7169`, and the text color with Increase Contrast; in a
    /// theme the mark is the black octagon on its filled square (outlined in the text color with
    /// Increase Contrast) and the outline the theme's text color.
    @MainActor
    func testNoticeFailureMarkAndBannerOutlineAreMeasured() throws {
        let launches = [("Standard", [String]())]
            + Self.themesOtherThanStandard.map { ($0, ["-NopeNoticeGallery.theme", $0]) }
            + [("Night Mode", ["-NopeNoticeGallery.night", "YES"])]
        for (name, arguments) in launches {
            let app = launchNoticeGallery(arguments)
            try measureNoticeBanner(
                app, words: noticeGalleryFailureText(app), banner: "noticeGallery.failureBanner", name: name,
                outlineIsRed: name == "Standard")
            let increasedWords = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@ AND value BEGINSWITH %@", "Not done. Photo Not Saved", "Shown as"))
                .firstMatch
            try measureNoticeBanner(
                app, words: increasedWords, banner: "noticeGallery.increasedContrastBanner",
                name: "\(name), Increase Contrast", outlineIsRed: false)
            app.terminate()
        }
    }

    /// Scrolls a notice banner of the gallery into view and measures its failure mark and its
    /// outline against its backing: each at least 3:1.
    ///
    /// - Parameters:
    ///   - app: The gallery.
    ///   - words: The banner's words element.
    ///   - banner: The banner's identifier.
    ///   - name: The launch's name, for the messages.
    ///   - outlineIsRed: Whether the outline is the failure's red (Standard without Increase
    ///     Contrast); otherwise it is checked not to be.
    @MainActor
    private func measureNoticeBanner(
        _ app: XCUIApplication, words: XCUIElement, banner: String, name: String, outlineIsRed: Bool
    ) throws {
        var swipes = 0
        while !(words.exists && words.isHittable) && swipes < 12 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(words.exists, name)
        settle()
        // The mark sits 8 points before the words, on the title's first line: 16 points of
        // padding, then the symbol, then the words. Measured in the space between the banner's
        // padding and the words.
        let text = words.frame
        let markWidth: CGFloat = 26
        let mark = CGRect(x: text.minX - 4 - markWidth, y: text.minY - 2, width: markWidth, height: 24)
        let markPixels = try XCTUnwrap(themePixels(app, in: mark), name)
        let markRatio = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: markPixels.bytes), name)
        NSLog("Notice failure mark, %@: %.2f:1", name, markRatio)
        XCTAssertGreaterThanOrEqual(markRatio, 3, "\(name): the failure mark")
        // The outline: a band across the middle of the banner's top edge, clear of the rounded
        // corners, where only the outline and the solid backing are drawn.
        let element = app.descendants(matching: .any)[banner].firstMatch
        XCTAssertTrue(element.exists, name)
        let outline = CGRect(x: element.frame.midX - 20, y: element.frame.minY, width: 40, height: 6)
        let outlinePixels = try XCTUnwrap(themePixels(app, in: outline), name)
        let outlineRatio = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: outlinePixels.bytes), name)
        NSLog("Notice banner outline, %@: %.2f:1", name, outlineRatio)
        XCTAssertGreaterThanOrEqual(outlineRatio, 3, "\(name): the banner's outline")
        let red = share(app, of: Self.stopFill, in: outline)
        if outlineIsRed {
            XCTAssertGreaterThan(red, 0.05, "\(name): the outline is the failure's red")
        } else {
            XCTAssertLessThan(red, 0.05, "\(name): the outline isn't the failure's red")
        }
        attachQuickScreenshot("Notice banner, \(name)")
    }

    /// The screen's pixels below the status bar and above the home indicator, as bytes.
    @MainActor
    func screenBelowTheStatusBar(_ app: XCUIApplication) throws -> [UInt8] {
        settle()
        let window = app.windows.firstMatch.frame
        let area = CGRect(x: window.minX, y: window.minY + 60, width: window.width, height: window.height - 100)
        return try XCTUnwrap(themePixels(app, in: area)).bytes
    }

    /// Night Mode over a theme is pixel for pixel Night Mode over Standard, on the camera and in
    /// Q (docs/design/release-1.1.md, 13.3: Night Mode draws with Standard's colors).
    @MainActor
    func testNightModeOverAThemeEqualsNightModeOverStandard() throws {
        var screens: [String: [[UInt8]]] = [:]
        for theme in ["standard", "white", "hotPink"] {
            let app = launch(
                "noRAW", extraArguments: Self.theme(theme) + Self.quickNightModeOn + ["-NopeSimulatedViewfinder", "white"])
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            let camera = try screenBelowTheStatusBar(app)
            openQuickMenu(app)
            // The Appearance tile names the chosen theme to VoiceOver only: it draws no value.
            screens[theme] = [camera, try screenBelowTheStatusBar(app)]
            app.terminate()
        }
        let standard = try XCTUnwrap(screens["standard"])
        for theme in ["white", "hotPink"] {
            let themed = try XCTUnwrap(screens[theme])
            for (index, name) in ["the camera", "Q"].enumerated() {
                XCTAssertEqual(themed[index].count, standard[index].count, "\(name) in \(theme)")
                let different = zip(themed[index], standard[index]).reduce(0) { $0 + ($1.0 == $1.1 ? 0 : 1) }
                XCTAssertEqual(different, 0, "\(name) in Night Mode over \(theme) differs from Night Mode over Standard")
            }
        }
    }

    /// A theme chosen while Night Mode is on shows when Night Mode goes off; a choice keeps the
    /// sheet open and in place; on iPad the sheet is centered and the camera around it changes.
    @MainActor
    func testAThemeChosenInNightModeShowsWhenNightModeGoesOff() throws {
        let app = launch("aids", extraArguments: ["-NopeSimulatedViewfinder", "white"])
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 20))
        // A choice leaves the sheet where it was: nothing scrolls and the tiles stay put.
        openAppearance(app)
        let before = themeTile(app, "standard").frame
        chooseTheme(app, "green")
        XCTAssertTrue(app.navigationBars["Appearance"].exists)
        XCTAssertEqual(themeTile(app, "standard").frame, before, "the sheet scrolled")
        XCTAssertTrue(themeTile(app, "green").isHittable)
        if isPad {
            // Turned on its side the sheet is narrower than the screen: centered, with the camera
            // around it in the new colors. Upright it is as wide as the screen.
            XCUIDevice.shared.orientation = .landscapeLeft
            settle()
            let window = app.windows.firstMatch.frame
            let bar = app.navigationBars["Appearance"].frame
            XCTAssertEqual(bar.midX, window.midX, accuracy: 2, "the sheet isn't centered")
            XCTAssertGreaterThan(bar.minX, window.minX + 40)
            let beside = CGRect(x: window.minX + 4, y: window.maxY - 60, width: bar.minX - window.minX - 8, height: 40)
            settle()
            let green = try XCTUnwrap(themePixels(app, in: beside)).bytes
            chooseTheme(app, "white")
            settle()
            let white = try XCTUnwrap(themePixels(app, in: beside)).bytes
            let changed = zip(green, white).reduce(0) { $0 + ($1.0 == $1.1 ? 0 : 1) }
            XCTAssertGreaterThan(changed, green.count / 2, "the camera beside the sheet didn't change with the theme")
            attachQuickScreenshot("Appearance on iPad, White behind the sheet")
            XCUIDevice.shared.orientation = .portrait
            settle()
        }
        chooseTheme(app, "standard")
        closeAppearance(app)
        // Night Mode on, from Q: everything is red, and a theme chosen now changes nothing seen.
        quickControl(app, "Night Mode")
        quickMenuButton(app).tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { self.nonRedPixels(app, outside: viewfinder.frame) == 0 })
        openAppearance(app)
        chooseTheme(app, "white")
        XCTAssertEqual(nonRedPixels(app, outside: viewfinder.frame), 0, "the sheet stays red on black")
        closeAppearance(app)
        XCTAssertEqual(nonRedPixels(app, outside: viewfinder.frame), 0, "the camera stays red on black")
        // Night Mode off: the camera's rows are White's.
        quickControl(app, "Night Mode")
        quickMenuButton(app).tap()
        let shutter = app.buttons["Take Photo"].frame
        let window = app.windows.firstMatch.frame
        // The shutter row's own background: under the shutter above the home indicator, or,
        // where the shutter sits within 48 points of the window's foot (the 375-point-wide
        // iPhones: SE and 13 mini), level with the shutter in the row's leading margin.
        let below = window.maxY - shutter.maxY - 40
        let band = isPad
            ? CGRect(x: shutter.minX - 8, y: window.minY + 80, width: shutter.width + 16, height: 80)
            : below >= 8
                ? CGRect(x: window.minX, y: shutter.maxY + 4, width: window.width, height: below)
                : CGRect(x: window.minX + 2, y: shutter.midY - 10, width: 12, height: 20)
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { self.share(app, of: (255, 255, 255), in: band) > 0.5 },
            "White shows once Night Mode is off")
    }

    /// Q's rule holds with the new tile (AGENTS.md; docs/plans/1.1.0.md, 3.16): Q opens only from
    /// its button, and no tile, Appearance included, moves, is removed or shows a menu or an
    /// edit action when it is held, dragged or swiped.
    @MainActor
    func testQuickTilesStayFixedWhenHeldDraggedOrSwiped() throws {
        let app = launch("aids")
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 20))
        let panel = app.descendants(matching: .any)["quickMenu"]
        // A hold on the picture doesn't open Q.
        viewfinder.press(forDuration: 1.2)
        XCTAssertFalse(panel.exists, "Q opened without its button")
        openQuickMenu(app)
        let order = shownQuickTiles(app)
        XCTAssertEqual(order.last, "appearance")
        let frames = order.map { quickTile(app, $0).frame }
        settle()
        let names: () -> [String] = {
            app.buttons.allElementsBoundByIndex.map { $0.identifier.isEmpty ? $0.label : $0.identifier }.sorted()
        }
        let buttons = names()
        // A switch tile and the two button tiles of the last row (a menu tile opens its menu
        // when it is held, as any menu does).
        let level = quickTile(app, "level").value as? String
        for id in ["level", "presets", "appearance"] {
            let tile = quickTile(app, id)
            // The tile farthest away: a touch let go just outside the tile it began on is still a tap.
            let from = tile.frame
            let farthest = zip(order, frames).max { abs($0.1.midX - from.midX) + abs($0.1.midY - from.midY) < abs($1.1.midX - from.midX) + abs($1.1.midY - from.midY) }
            let target = quickTile(app, try XCTUnwrap(farthest).0)
            // Held, then dragged onto that tile and let go there: no action, nothing moved.
            tile.press(forDuration: 1.2, thenDragTo: target)
            XCTAssertTrue(panel.exists, "a drag of \(id) closed Q")
            XCTAssertFalse(app.navigationBars.firstMatch.exists, "a drag of \(id) opened a sheet")
            // Swiped sideways across the panel, well past the tile (a touch that ends on the
            // tile it began on is a tap).
            let frame = tile.frame, bounds = panel.frame
            let farX = frame.midX - bounds.minX > bounds.maxX - frame.midX ? bounds.minX + 12 : bounds.maxX - 12
            let origin = app.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(CGVector(dx: frame.midX, dy: frame.midY))
                .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: farX, dy: frame.midY)))
            XCTAssertTrue(panel.exists, "a swipe on \(id) closed Q")
            XCTAssertFalse(app.navigationBars.firstMatch.exists, "a swipe on \(id) opened a sheet")
            XCTAssertEqual(shownQuickTiles(app), order, "after \(id) was dragged and swiped")
            XCTAssertEqual(order.map { quickTile(app, $0).frame }, frames, "after \(id) was dragged and swiped")
            XCTAssertEqual(names(), buttons, "the buttons changed after \(id) was held, dragged or swiped")
            XCTAssertEqual(app.menuItems.count, 0)
            XCTAssertEqual(quickTile(app, "level").value as? String, level, "Level changed after \(id) was dragged and swiped")
        }
    }
}
