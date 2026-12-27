import XCTest

/// UI tests for the Camera Control page (docs/design/camera-control.md): the row in Settings ›
/// Camera with its value, the page with a switch for each setting, all off at first, and search.
/// The Simulator has no Camera Control; its camera says the button can show settings, so the row
/// and the page are shown. What the button itself does is checked on a device (docs/TESTING.md,
/// "Camera Control on a device"); its rules are unit-tested (`CaptureControlsTests`). Each screen
/// is audited in light and dark, at the largest text size and right to left.
extension NopeAppUITests {
    /// Opens Settings › Camera Control from its row, checking the row's value first.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - value: The value the row shows: "Off", or "1 of 5".
    @MainActor
    func openCameraControl(
        _ app: XCUIApplication, value: String = "Off", file: StaticString = #filePath, line: UInt = #line
    ) {
        // At the largest text sizes Settings is the last row of Q's list, which this scrolls to.
        openSettings(app, file: file, line: line)
        let row = settingsElement(app, "settings.cameraControl")
        XCTAssertTrue(row.exists, "Camera Control is in Settings", file: file, line: line)
        XCTAssertTrue(self.row(row, shows: "Camera Control"), row.debugDescription, file: file, line: line)
        XCTAssertTrue(self.row(row, shows: value), row.debugDescription, file: file, line: line)
        XCTAssertTrue(
            self.row(row, shows: "Choose what a light press on the Camera Control changes."), row.debugDescription,
            file: file, line: line)
        // At the largest text size the row can be taller than the list: tap its part in view.
        let visible = row.frame.intersection(visibleSettingsFrame(settingsListFrame(app), in: app))
        if visible.isNull || visible.isEmpty {
            row.tap()
        } else {
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: visible.midX, dy: visible.minY + min(24, visible.height / 2))).tap()
        }
        XCTAssertTrue(
            app.navigationBars["Camera Control"].appears(timeout: 5), "the page opens: \(row.frame)", file: file,
            line: line)
    }

    /// The switch of a setting on the Camera Control page, scrolled into view.
    @MainActor
    func cameraControlSwitch(_ app: XCUIApplication, _ item: String) -> XCUIElement {
        let element = app.switches.matching(identifier: "settings.cameraControl.\(item)").firstMatch
        return scrollSettings(app, to: element)
    }

    /// The page lists its settings in order, each with a switch that is off; turning ISO on makes
    /// the row's value read "1 of" the settings listed. Aperture and Lens are listed only where
    /// the scenario's lenses can use them (`CameraControlOffer`, unit-tested).
    @MainActor
    func testCameraControlListsItsSettingsOffAndCountsThoseOn() throws {
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            useAppearance(appearance)
            let app = launch("manual")
            openCameraControl(app)
            // Before any scroll, which turns the contrast check off.
            try audit(app, checksDynamicType: false)
            var previous = -CGFloat.infinity
            for item in ["exposureCompensation", "iso", "shutter", "aperture", "lens"] {
                let toggle = cameraControlSwitch(app, item)
                if ["aperture", "lens"].contains(item), !toggle.exists { continue }
                XCTAssertTrue(toggle.exists, item)
                XCTAssertEqual(switchValue(toggle), "0", "\(item) is off by default")
                XCTAssertGreaterThan(toggle.frame.minY, previous, "\(item) is in order")
                previous = toggle.frame.minY
            }
            XCTAssertTrue(element(app, containing: "A full press still takes the photo").exists)

            flipSwitch(cameraControlSwitch(app, "iso"))
            XCTAssertEqual(switchValue(cameraControlSwitch(app, "iso")), "1")
            app.navigationBars.buttons["BackButton"].firstMatch.tap()
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
            XCTAssertTrue(row(settingsElement(app, "settings.cameraControl"), shows: "1 of "))
        }
    }

    /// The page at the largest text size and right to left: every description wraps, nothing is
    /// cut off, and the audit passes.
    @MainActor
    func testCameraControlAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("manual", extraArguments: arguments)
            openCameraControl(app)
            // The Dynamic Type check at the largest size only, as for the other Settings rows.
            try audit(app, checksDynamicType: arguments == Self.largestTextSize)
            XCTAssertTrue(cameraControlSwitch(app, "shutter").exists)
            if arguments == Self.largestTextSize { try audit(app, afterScrolling: true) }
        }
    }
}
