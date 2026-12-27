import XCTest

/// UI tests for the appearance (owner decision for 0.3.0, "Follow light/dark"): Settings and the
/// screens that aren't the camera follow the system's light or dark setting, as a sheet on iPhone
/// and a popover on iPad; the camera and its own sheets stay dark in both. Night mode, red on
/// black in either setting, is covered in LightAndNightModeUITests and PresetsUITests, which run
/// in the light setting.
extension NopeAppUITests {
    /// The share of sampled pixels in a frame that are light (luminance above the middle), from 0
    /// to 1, or -1 when the screenshot can't be read. The status bar and the home indicator band
    /// are left out. Samples every fourth point.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - frame: The frame to sample, or `nil` for the whole window.
    @MainActor
    func lightShare(_ app: XCUIApplication, in frame: CGRect? = nil) -> Double {
        settle()
        let image = XCUIScreen.main.screenshot().image
        guard let cgImage = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return -1 }
        let width = cgImage.width
        let height = cgImage.height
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
        let window = app.windows.firstMatch.frame
        let area = (frame ?? window).intersection(
            CGRect(x: window.minX, y: window.minY + 60, width: window.width, height: window.height - 80))
        var light = 0
        var total = 0
        for y in stride(from: area.minY, to: area.maxY, by: 4) {
            for x in stride(from: area.minX, to: area.maxX, by: 4) {
                let column = min(max(Int(x * image.scale), 0), width - 1)
                let row = min(max(Int(y * image.scale), 0), height - 1)
                let index = (row * width + column) * 4
                let luminance = (299 * Int(bytes[index]) + 587 * Int(bytes[index + 1]) + 114 * Int(bytes[index + 2])) / 1000
                if luminance > 128 { light += 1 }
                total += 1
            }
        }
        return total > 0 ? Double(light) / Double(total) : -1
    }

    /// The frame of the open sheet or popover's navigation bar and the 240 points below it: a
    /// sample of the screen that isn't the camera behind it, on iPhone and iPad alike.
    @MainActor
    func presentedSample(_ app: XCUIApplication, navigationBar title: String) -> CGRect {
        let bar = app.navigationBars[title].frame
        return CGRect(x: bar.minX, y: bar.minY, width: bar.width, height: bar.height + 240)
    }

    /// Asserts that a sampled frame is mostly light or mostly dark.
    @MainActor
    func assertAppearance(
        _ app: XCUIApplication, isLight: Bool, in frame: CGRect? = nil, _ message: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let share = lightShare(app, in: frame)
        if isLight {
            XCTAssertGreaterThan(share, 0.6, "\(message) isn't light\(StuckAppearance.note)", file: file, line: line)
        } else {
            XCTAssertGreaterThanOrEqual(share, 0, "the screenshot couldn't be read", file: file, line: line)
            XCTAssertLessThan(share, 0.4, "\(message) isn't dark\(StuckAppearance.note)", file: file, line: line)
        }
    }

    /// Runs a Settings check in the light and then in the dark system setting, with one launch on
    /// iPhone (issue #157): the iPhone's Settings sheet follows a change of the setting while it
    /// is open (`testSettingsAndPresetsFollowTheLightSetting`), so the setting changes in the same
    /// run, and the sheet is checked to be dark before the second check. The iPad popover keeps the
    /// setting it opened with until it closes, so on iPad the app is launched again in dark.
    ///
    /// The check must leave Settings open on the same screen and its settings as they were.
    ///
    /// - Parameters:
    ///   - navigationBar: The navigation title of the screen the check leaves open.
    ///   - open: Launches the app and opens Settings where the check starts.
    ///   - check: The checks and audits, run once in each setting.
    @MainActor
    func inLightAndDark(
        navigationBar title: String, _ open: () -> XCUIApplication, _ check: (XCUIApplication) throws -> Void
    ) rethrows {
        useAppearance(.light)
        var app = open()
        try check(app)
        if isPad {
            app.terminate()
            useAppearance(.dark)
            app = open()
        } else {
            useAppearance(.dark)
            settle()
            assertAppearance(app, isLight: false, in: presentedSample(app, navigationBar: title), "\(title) in dark")
        }
        try check(app)
        app.terminate()
        useAppearance(.light)
    }

    /// In the light setting, first run, Settings, a pushed Settings page and Presets are light,
    /// while the camera behind them stays dark; the Settings sheet turns dark when the setting
    /// changes while it is open, and back (the iPad popover keeps its setting while open).
    @MainActor
    func testSettingsAndPresetsFollowTheLightSetting() throws {
        useAppearance(.light)
        let app = launch("allow")
        XCTAssertTrue(app.buttons["Continue"].appears(timeout: 10))
        assertAppearance(app, isLight: true, "first run")
        continuePastFirstRun(app)
        assertAppearance(app, isLight: false, "the camera")

        openSettings(app)
        assertAppearance(app, isLight: true, in: presentedSample(app, navigationBar: "Settings"), "Settings")
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Formats")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Formats"].appears(timeout: 5))
        assertAppearance(app, isLight: true, in: presentedSample(app, navigationBar: "Formats"), "Formats")

        // The system setting changes while Settings is open: the iPhone sheet follows; the iPad
        // popover keeps the setting it opened with until it closes.
        useAppearance(.dark)
        assertAppearance(
            app, isLight: isPad, in: presentedSample(app, navigationBar: "Formats"),
            isPad ? "the open Formats popover" : "Formats in dark")
        useAppearance(.light)
        assertAppearance(app, isLight: true, in: presentedSample(app, navigationBar: "Formats"), "Formats back in light")
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        assertAppearance(app, isLight: false, "the camera after Settings")

        quickControl(app, "Presets")
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        assertAppearance(app, isLight: true, in: presentedSample(app, navigationBar: "Presets"), "Presets")
        app.buttons["Done"].tap()
    }

    /// Settings opens in the current setting when it changed while only the camera showed (the
    /// window scene then shows the camera's dark, not the system's setting).
    @MainActor
    func testSettingsOpenInTheSettingChangedUnderTheCamera() throws {
        useAppearance(.light)
        let app = launch("allow")
        continuePastFirstRun(app)
        useAppearance(.dark)
        openSettings(app)
        assertAppearance(app, isLight: false, in: presentedSample(app, navigationBar: "Settings"), "Settings in dark")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        useAppearance(.light)
        openSettings(app)
        assertAppearance(app, isLight: true, in: presentedSample(app, navigationBar: "Settings"), "Settings in light")
    }

    /// In the dark setting, first run and Settings are dark.
    @MainActor
    func testSettingsFollowTheDarkSetting() throws {
        useAppearance(.dark)
        let app = launch("allow")
        XCTAssertTrue(app.buttons["Continue"].appears(timeout: 10))
        assertAppearance(app, isLight: false, "first run")
        openSettings(app)
        assertAppearance(app, isLight: false, in: presentedSample(app, navigationBar: "Settings"), "Settings")
    }

    /// In the light setting, the camera's own sheets stay dark: What's in This Photo, the format
    /// details, the interval settings and Manual Tools.
    @MainActor
    func testCameraSheetsStayDarkInTheLightSetting() throws {
        useAppearance(.light)
        let app = launch("allow")
        continuePastFirstRun(app)

        openPhotoDetails(app)
        XCTAssertTrue(app.staticTexts["Exposure"].appears(timeout: 5))
        assertAppearance(app, isLight: false, "What's in This Photo")
        // Done returns to the Last Photo viewer, and Close to the camera.
        app.buttons["Done"].tap()
        closeTheViewer(app)
        XCTAssertTrue(app.buttons["Photo Format"].appears(timeout: 5))

        app.buttons["Photo Format"].tap()
        XCTAssertTrue(element(app, containing: "one frame from the sensor").appears(timeout: 5))
        assertAppearance(app, isLight: false, "the format details")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Photo Format"].appears(timeout: 5))

        chooseDrive(app, "Interval Shooting")
        XCTAssertTrue(app.buttons["Start"].appears(timeout: 10))
        assertAppearance(app, isLight: false, "the interval settings")
        // Done is the sheet's last row, below the options on an iPhone.
        closeIntervalOptions(app)

        let manual = launch("manual", extraArguments: ["-NopeSettings.showsManualControls", "YES"])
        openManualTools(manual)
        XCTAssertTrue(manual.staticTexts["Metering"].appears(timeout: 20))
        assertAppearance(manual, isLight: false, "Manual Tools")
    }

    /// Every Settings screen passes the accessibility audit, contrast included, in the light
    /// setting at the default text size (the Dynamic Type check is in the largest-size runs, as
    /// for the dark setting in ``testSettingsScreensPassAccessibilityAudits()``).
    @MainActor
    func testSettingsScreensPassAccessibilityAuditsInTheLightSetting() throws {
        useAppearance(.light)
        let app = launch("allow")
        continuePastFirstRun(app)
        try auditSettingsScreens(app, checksDynamicType: false, checksContrast: !isPad)
    }

    /// The camera's Camera Access Is Off screen passes the full accessibility audit at the largest
    /// text size in the light setting, and every Settings screen passes the contrast check there.
    /// The other checks of the Settings screens at the largest size run in the dark setting
    /// (`testSettingsAtTheLargestTextSize`): the setting changes colors, not layout or text
    /// (issue #331, docs/plans/notes-1.2/ui-sweeps.md, S2). On iPad, where the Settings popover
    /// isn't contrast-checked, and after a scroll, the Settings screens are opened but not audited.
    @MainActor
    func testSettingsAtTheLargestTextSizeInTheLightSetting() throws {
        useAppearance(.light)
        let app = launch("denied", extraArguments: Self.largestTextSize)
        XCTAssertTrue(app.staticTexts["Camera Access Is Off"].appears(timeout: 10))
        try audit(app)
        try auditSettingsScreens(app, checksContrast: !isPad, checksOnlyContrast: true)
    }
}
