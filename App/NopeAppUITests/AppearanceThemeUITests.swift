import XCTest

/// UI tests for the themes drawn across the app (issue #138; docs/design/release-1.1.md, 13.5
/// to 13.9): the camera, Q, Settings and the viewer pass the accessibility audit in the lightest
/// and the most saturated theme; Night Mode stays red on black in a light theme; and the Lock
/// Screen camera takes the theme of its settings copy.
///
/// A theme is set with a launch argument here, as the stored value the Lock Screen camera's copy
/// or a relaunch would read.
extension NopeAppUITests {
    /// The launch arguments that choose a theme.
    static func theme(_ id: String) -> [String] {
        ["-NopeSettings.appearance", id]
    }

    /// The launch arguments for Custom with two colors.
    static func customTheme(background: String, foreground: String) -> [String] {
        theme("custom") + [
            "-NopeSettings.customColors.background", background, "-NopeSettings.customColors.foreground", foreground,
        ]
    }

    /// The share of sampled pixels in a frame close to a color (each component within 12), from
    /// 0 to 1. Samples every fourth point.
    @MainActor
    func share(_ app: XCUIApplication, of color: (red: Int, green: Int, blue: Int), in frame: CGRect) -> Double {
        settle()
        let image = XCUIScreen.main.screenshot().image
        guard let cgImage = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return -1 }
        let width = cgImage.width, height = cgImage.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return -1 }
        var close = 0, total = 0
        for y in stride(from: frame.minY, to: frame.maxY, by: 4) {
            for x in stride(from: frame.minX, to: frame.maxX, by: 4) {
                let column = min(max(Int(x * image.scale), 0), width - 1)
                let row = min(max(Int(y * image.scale), 0), height - 1)
                let index = (row * width + column) * 4
                let isClose = abs(Int(bytes[index]) - color.red) <= 12 && abs(Int(bytes[index + 1]) - color.green) <= 12
                    && abs(Int(bytes[index + 2]) - color.blue) <= 12
                if isClose { close += 1 }
                total += 1
            }
        }
        return total > 0 ? Double(close) / Double(total) : -1
    }

    /// Audits the camera, Q, Settings, What's in This Photo and the viewer in the theme the app
    /// was launched with.
    @MainActor
    func auditThemedScreens(_ app: XCUIApplication, _ name: String) throws {
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        attachQuickScreenshot("Camera, \(name)")
        try audit(app)
        openQuickMenu(app)
        attachQuickScreenshot("Q, \(name)")
        try audit(app)
        quickMenuButton(app).tap()
        openSettings(app)
        attachQuickScreenshot("Settings, \(name)")
        try audit(app, checksDynamicType: false)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        // What's in This Photo, then the viewer under it.
        openPhotoDetails(app)
        attachQuickScreenshot("What's in This Photo, \(name)")
        try audit(app, checksDynamicType: false)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Close"].appears(timeout: 5))
        settle()
        attachQuickScreenshot("Viewer, \(name)")
        try audit(app)
    }

    @MainActor
    func testWhiteThemePassesTheAudits() throws {
        let app = launch("aids", extraArguments: Self.theme("white"))
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        // The camera's rows are white, not black.
        let shutter = app.buttons["Take Photo"].frame
        let window = app.windows.firstMatch.frame
        let band = isPad
            ? CGRect(x: shutter.minX - 8, y: window.minY + 80, width: shutter.width + 16, height: 80)
            : CGRect(x: window.minX, y: shutter.maxY + 4, width: window.width, height: max(0, window.maxY - shutter.maxY - 40))
        // An iPhone with the shutter at the bottom has no strip under it to measure; the audits follow anyway.
        if band.height > 0 {
            XCTAssertGreaterThan(share(app, of: (255, 255, 255), in: band), 0.5, "the camera's background is White's")
        }
        try auditThemedScreens(app, "White")
    }

    @MainActor
    func testHotPinkThemePassesTheAudits() throws {
        let app = launch("aids", extraArguments: Self.theme("hotPink"))
        try auditThemedScreens(app, "Hot Pink")
    }

    /// Dark Orange, the dark theme with the least room (1.2.0, issue #257): its secondary text
    /// keeps 4.51:1 at the least by calculation (`NopeThemeTests`).
    @MainActor
    func testDarkOrangeThemePassesTheAudits() throws {
        let app = launch("aids", extraArguments: Self.theme("darkOrange"))
        try auditThemedScreens(app, "Dark Orange")
    }

    @MainActor
    func testCustomThemeDrawsTheChosenColorsExactly() throws {
        // Black on dark green, 1.7:1. Custom colors are drawn exactly as chosen (the maintainer's
        // decision of 2026-12-23), so no word turns white, and the contrast audit isn't run.
        let app = launch("aids", extraArguments: Self.customTheme(background: "#2B3A17", foreground: "#000000"))
        openAppearance(app)
        attachQuickScreenshot("Appearance, black on dark green")
        assertNamesAreBlack(app, in: app.staticTexts["Themes"].frame, "Themes")
        // Each provided theme's button, measured from the screen, has at least 4.5:1 between its letters
        // and what is behind them, so another theme can be found; Custom's own is as chosen.
        let whole = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
        let scale = CGFloat(whole.width) / app.frame.width
        for id in Self.themeTileOrder where id != "custom" {
            let tile = themeTile(app, id)
            scrollUntilHittable(app, tile)
            let frame = tile.frame.insetBy(dx: 4, dy: 4)
            let cut = CGRect(x: frame.minX * scale, y: frame.minY * scale, width: frame.width * scale, height: frame.height * scale)
            let image = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage?.cropping(to: cut.integral))
            let measured = try XCTUnwrap(MeasuredContrast.ratio(of: image), id)
            NSLog("Theme tile %@ with black on dark green: %.2f:1", id, measured)
            XCTAssertGreaterThanOrEqual(measured, 4.5, id)
        }
        // Then Custom and its colors, at the end of the list.
        scrollUntilHittable(app, themeTile(app, "custom"))
        XCTAssertTrue(themeTile(app, "custom").isSelected)
        for row in customColorRows(app) {
            scrollUntilHittable(app, row)
            // The name's half of the row, without the color's well.
            let name = CGRect(x: row.frame.minX, y: row.frame.minY, width: row.frame.width / 2, height: row.frame.height)
            assertNamesAreBlack(app, in: name, row.label)
        }
    }

    /// Asserts that a part of the screen has black letters and no white ones.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - frame: The part, in points.
    ///   - name: What it is, for the message.
    @MainActor
    private func assertNamesAreBlack(_ app: XCUIApplication, in frame: CGRect, _ name: String) {
        XCTAssertGreaterThan(share(app, of: (0, 0, 0), in: frame), 0.005, "\(name) is in the chosen black")
        XCTAssertEqual(share(app, of: (255, 255, 255), in: frame), 0, "\(name) has no white")
    }

    @MainActor
    func testNightModeStaysRedInTheWhiteTheme() throws {
        let app = launch(
            "aids", extraArguments: Self.theme("white") + Self.quickNightModeOn + ["-NopeSimulatedViewfinder", "white"])
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 20))
        XCTAssertEqual(nonRedPixels(app, outside: viewfinder.frame), 0, "the camera is red on black")
        openQuickMenu(app)
        XCTAssertEqual(nonRedPixels(app, outside: viewfinder.frame), 0, "Q is red on black")
        try audit(app)
    }

    @MainActor
    func testLockScreenCameraTakesTheTheme() throws {
        let app = launch("aids", extraArguments: Self.theme("white") + ["-NopeSimulatedLockScreenCamera"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let viewfinder = app.otherElements["Viewfinder"].frame
        let window = app.windows.firstMatch.frame
        // No black band: below the picture (iPhone) or beside it (iPad) the rows are White's.
        let band = isPad
            ? CGRect(x: viewfinder.maxX + 4, y: window.minY + 80, width: max(0, window.maxX - viewfinder.maxX - 8), height: 80)
            : CGRect(x: window.minX, y: viewfinder.maxY + 4, width: window.width, height: 24)
        XCTAssertGreaterThan(share(app, of: (255, 255, 255), in: band), 0.5, "the Lock Screen camera is White")
        XCTAssertLessThan(share(app, of: (0, 0, 0), in: band), 0.05, "no black band")
        try audit(app)
        // Q's Appearance and Presets tiles are left out in the capture extension, which has no
        // presets; this simulated launch keeps the app's. QuickPanelTests has that rule.
    }
}
