import XCTest

/// A device with one rear lens shows no lens group (issue #302;
/// docs/design/one-rear-lens.md), and Switch Camera on the front camera while photos
/// are taken (issue #303, with #295's selected look).
///
/// The `noRAW` scenario has one rear lens, a wide lens without Bayer RAW, and a front camera, as
/// on an iPad without RAW: there is nothing to choose, so the lens group's place shows neither a
/// label nor a button, on the rear camera and on the front one, and Switch Camera is the way
/// between them. These need the running app: they check what the laid-out screen holds and where
/// its controls are; the rule itself is unit-tested (`LensGroupContentTests`).
extension NopeAppUITests {
    /// Launches a scenario and waits until the camera is ready to take a photo.
    @MainActor
    private func launchLensLabelCamera(_ scenario: String, _ extraArguments: [String] = []) -> XCUIApplication {
        let app = launch(scenario, extraArguments: extraArguments)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 30))
        XCTAssertTrue(waitUntil(timeout: .seconds(30)) { shutter.isEnabled }, "the camera didn't start")
        return app
    }

    /// Waits until the viewfinder names the lens.
    @MainActor
    private func waitForLensInUse(_ app: XCUIApplication, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(
            waitUntil(timeout: .seconds(10)) { (viewfinder.value as? String)?.hasPrefix("Lens: \(name).") == true },
            "the lens isn't \(name)", file: file, line: line)
    }

    /// Checks that the lens group shows nothing: no lens button, no lens label and no "1×", with
    /// Manual Controls and Switch Camera on screen.
    @MainActor
    private func assertNoLensGroup(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(app.buttons["Wide"].exists, "\(context): the lens is a button", file: file, line: line)
        XCTAssertFalse(app.descendants(matching: .any)["lensLabel"].exists, "\(context): the lens label is shown", file: file, line: line)
        XCTAssertFalse(app.staticTexts["1×"].exists, "\(context): 1× is shown", file: file, line: line)
        for name in ["ManualControlsButton", "Switch Camera"] {
            XCTAssertTrue(app.buttons[name].isHittable, "\(context): \(name) can't be tapped", file: file, line: line)
        }
    }

    /// One rear lens: no lens group on the rear camera or on the front one, upright and on the
    /// iPhone sideways, each with the audit. Switch Camera goes to the front camera and back, and
    /// Manual Controls and Switch Camera keep their places between the two.
    @MainActor
    func testOneRearLensShowsNoLensGroup() throws {
        let app = launchLensLabelCamera("noRAW")
        waitForLensInUse(app, "Wide")
        assertNoLensGroup(app, "rear")
        assertSwitchCamera(app, selected: false, "rear")
        let flip = app.buttons["Switch Camera"]
        let manualFrame = app.buttons["ManualControlsButton"].frame
        let flipFrame = flip.frame
        try audit(app)
        flip.tap()
        waitForLensInUse(app, "Front")
        settle()
        assertNoLensGroup(app, "front")
        assertSwitchCamera(app, selected: true, "front")
        XCTAssertEqual(app.buttons["ManualControlsButton"].frame, manualFrame, "Manual Controls moved on the front camera")
        XCTAssertEqual(flip.frame, flipFrame, "Switch Camera moved on the front camera")
        try audit(app)
        flip.tap()
        waitForLensInUse(app, "Wide")
        assertNoLensGroup(app, "back on the rear lens")
        assertSwitchCamera(app, selected: false, "rear again")
        if !isPad {
            try turnSideways(app)
            assertNoLensGroup(app, "sideways")
            try audit(app)
        }
    }

    /// One rear lens in Night Mode and right to left, each with the audit.
    @MainActor
    func testOneRearLensInNightModeAndRightToLeft() throws {
        for arguments in [Self.nightModeOn, Self.rightToLeft] {
            let app = launchLensLabelCamera("noRAW", arguments)
            waitForLensInUse(app, "Wide")
            assertNoLensGroup(app, arguments.joined(separator: " "))
            try audit(app)
            app.terminate()
        }
    }

    /// On the front camera during an interval series (issue #303): Switch Camera keeps its
    /// selected look, reports itself disabled, and a tap doesn't switch the camera; the rear lens
    /// buttons are disabled with none selected. With the audit.
    @MainActor
    func testSwitchCameraKeepsItsLookOnTheFrontCameraDuringASeries() throws {
        let app = launchLensLabelCamera("slowSaving")
        waitForLensInUse(app, "Wide")
        let flip = app.buttons["Switch Camera"]
        flip.tap()
        waitForLensInUse(app, "Front")
        chooseDrive(app, "Interval")
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        let brighten = app.buttons["Brighten Screen"]
        if brighten.appears(timeout: 10) {
            brighten.tap()
            _ = brighten.waitForNonExistence(timeout: 3)
        }
        settle()
        XCTAssertFalse(flip.isEnabled, "Switch Camera can be used during the series")
        assertSwitchCamera(app, selected: true, "front, during the series")
        for name in ["Ultra Wide", "Wide", "Telephoto"] {
            let lens = app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
            XCTAssertTrue(lens.exists, "\(name) isn't shown")
            XCTAssertFalse(lens.isEnabled, "\(name) can be used during the series")
            XCTAssertFalse(lens.isSelected, "\(name) is selected on the front camera")
        }
        flip.tap()
        settle()
        waitForLensInUse(app, "Front")
        try audit(app)
        app.buttons["Stop"].tap()
    }
}
