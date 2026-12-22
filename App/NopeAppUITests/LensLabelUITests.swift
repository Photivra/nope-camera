import XCTest

/// The one-rear-lens label (issue #302; docs/design/release-1.2.md, section 3.3) and Switch
/// Camera on the front camera while photos are taken (issue #303, with #295's selected look).
///
/// The `noRAW` scenario has one rear lens, a wide lens without Bayer RAW, and a front camera, as
/// on an iPad without RAW: while the wide lens is in use its place shows the lens label, "1×"
/// over "No RAW" as text, read as one static text and not a button. While the front camera is in
/// use that one rear lens is a button again, not selected, so a tap returns to it.
extension NopeAppUITests {
    /// The lens label's element.
    @MainActor
    private func lensLabel(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["lensLabel"]
    }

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

    /// Checks the label of the one rear lens: shown, static text with the lens's name, "1×" and
    /// "No RAW", and no lens button in its place.
    @MainActor
    private func assertLensLabel(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        let label = lensLabel(app)
        XCTAssertTrue(label.appears(timeout: 5), "\(context): no lens label", file: file, line: line)
        XCTAssertEqual(label.elementType, .staticText, "\(context): the label isn't static text", file: file, line: line)
        XCTAssertEqual(label.label, "Wide", "\(context): the label's name", file: file, line: line)
        XCTAssertEqual(label.value as? String, "1×, No RAW", "\(context): the label's value", file: file, line: line)
        XCTAssertFalse(app.buttons["Wide"].exists, "\(context): the lens is still a button", file: file, line: line)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(label.frame), "\(context): the label is on screen", file: file, line: line)
    }

    /// One rear lens in use: the label, upright and on the iPhone sideways, with the audit. On
    /// the front camera the rear lens is a button, not selected, with Switch Camera selected; a
    /// tap on it returns to it and to the label. The label's frame is where the lens group was.
    @MainActor
    func testOneRearLensShowsTheLensLabel() throws {
        let app = launchLensLabelCamera("noRAW")
        waitForLensInUse(app, "Wide")
        assertLensLabel(app, "upright")
        let labelFrame = lensLabel(app).frame
        try audit(app)
        app.buttons["Switch Camera"].tap()
        waitForLensInUse(app, "Front")
        settle()
        let wide = app.buttons["Wide"]
        XCTAssertTrue(wide.appears(timeout: 5), "the rear lens isn't a button on the front camera")
        XCTAssertFalse(wide.isSelected, "the rear lens is selected on the front camera")
        XCTAssertFalse(lensLabel(app).exists, "the label stays on the front camera")
        XCTAssertEqual(wide.frame.midX, labelFrame.midX, accuracy: 1.5, "the button isn't in the label's place")
        XCTAssertEqual(wide.frame.midY, labelFrame.midY, accuracy: 1.5, "the button isn't in the label's place")
        assertSwitchCamera(app, selected: true, "front")
        try audit(app)
        wide.tap()
        waitForLensInUse(app, "Wide")
        assertLensLabel(app, "back on the rear lens")
        assertSwitchCamera(app, selected: false, "rear again")
        if !isPad {
            try turnSideways(app)
            assertLensLabel(app, "sideways")
            try audit(app)
        }
    }

    /// The label in Night Mode and right to left, each with the audit.
    @MainActor
    func testTheLensLabelInNightModeAndRightToLeft() throws {
        for arguments in [Self.nightModeOn, Self.rightToLeft] {
            let app = launchLensLabelCamera("noRAW", arguments)
            waitForLensInUse(app, "Wide")
            assertLensLabel(app, arguments.joined(separator: " "))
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
