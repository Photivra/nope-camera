import XCTest

/// UI tests for the appearance (the maintainer's decision of 2026-12-29): every screen is dark,
/// whatever the device's light or dark setting. Night mode, red on black, is covered in
/// LightAndNightModeUITests and PresetsUITests, and the themes in AppearanceThemeUITests.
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

    /// In the device's light setting, first run, the camera, Settings, a pushed Settings page,
    /// Presets, Camera Access Is Off and Help are dark, and Settings stays dark when the setting changes while it is
    /// open. A UI test, because the window's and the sheets' appearance is only drawn by the running
    /// app; the rule itself is unit-tested (`ScreenAppearanceTests`).
    @MainActor
    func testEveryScreenIsDarkInTheLightSetting() throws {
        useAppearance(.light)
        let app = launch("allow")
        XCTAssertTrue(app.buttons["Continue"].appears(timeout: 10))
        assertAppearance(app, isLight: false, "first run")
        continuePastFirstRun(app)
        assertAppearance(app, isLight: false, "the camera")

        openSettings(app)
        assertAppearance(app, isLight: false, in: presentedSample(app, navigationBar: "Settings"), "Settings")
        settingsElement(app, "settings.formats").tap()
        XCTAssertTrue(app.navigationBars["Format"].appears(timeout: 5))
        assertAppearance(app, isLight: false, in: presentedSample(app, navigationBar: "Format"), "Format")
        // The setting changes while Settings is open: nothing changes, and nothing turns light
        // when it changes back.
        useAppearance(.dark)
        assertAppearance(app, isLight: false, in: presentedSample(app, navigationBar: "Format"), "Format in the dark setting")
        useAppearance(.light)
        assertAppearance(app, isLight: false, in: presentedSample(app, navigationBar: "Format"), "Format back in the light setting")
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        assertAppearance(app, isLight: false, "the camera after Settings")

        quickControl(app, "Presets")
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        assertAppearance(app, isLight: false, in: presentedSample(app, navigationBar: "Presets"), "Presets")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Presets"].waitForNonExistence(timeout: 5))
        app.terminate()

        let denied = launch("denied")
        XCTAssertTrue(denied.staticTexts["Camera Access Is Off"].appears(timeout: 10))
        assertAppearance(denied, isLight: false, "Camera Access Is Off")
        denied.terminate()

        // Help is in Settings' sheet or popover, as the pages above.
        let help = launchHelp()
        assertAppearance(help, isLight: false, "Help")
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
}
