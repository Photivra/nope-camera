import XCTest

/// UI tests for Lock Controls (issue #22): that touches on the camera's controls do nothing while they
/// are locked, that the shutter still works, and that holding the pill unlocks. UI tests, because what
/// takes a touch is decided by the running app's views; the state, the tile, the pill and the shape of
/// the shield are unit-tested (`ControlsLockTests`, `ControlsLockViewTests`).
extension NopeAppUITests {
    /// The launch arguments that turn the setting on.
    static let offersControlsLock = ["-NopeSettings.offersControlsLock", "YES"]

    /// The Controls Locked pill.
    @MainActor
    func controlsLockPill(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["statePill.controlsLock"]
    }

    /// Locks the controls from Q.
    @MainActor
    func lockControls(_ app: XCUIApplication) {
        openQuickMenu(app)
        let tile = quickTile(app, "lockControls")
        if !tile.isHittable { scrollUntilHittable(app, tile) }
        tile.tap()
        XCTAssertTrue(controlsLockPill(app).appears(timeout: 5), "the pill")
        XCTAssertFalse(app.descendants(matching: .any)["quickMenu"].exists, "Q closed")
    }

    /// In Video: a recording started while locked goes on through touches on the controls and the
    /// picture, a tap on the pill doesn't unlock, holding it does, and the record button stops.
    @MainActor
    func testLockedControlsDoNothingUntilThePillIsHeld() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + Self.offersControlsLock)
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        mode.tap()
        let record = app.buttons["Start Recording"]
        XCTAssertTrue(record.appears(timeout: 10))
        lockControls(app)
        let pill = controlsLockPill(app)
        XCTAssertEqual(pill.label, "Unlock Controls")
        XCTAssertTrue(pill.isEnabled)
        XCTAssertGreaterThanOrEqual(pill.frame.height, 44)

        // Coordinates, because XCTest taps no disabled element.
        let quick = quickMenuButton(app)
        XCTAssertFalse(quick.isEnabled)
        quick.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertFalse(app.descendants(matching: .any)["quickMenu"].appears(timeout: 2), "Q opened")
        mode.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(record.exists, "still in Video")
        // A swipe down on the picture would hide the controls.
        let picture = app.otherElements["Viewfinder"].firstMatch
        picture.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: picture.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)))
        XCTAssertTrue(quick.exists, "the swipe hid the controls")
        try audit(app)

        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5), "the record button works while locked")
        XCTAssertTrue(pill.exists)
        try audit(app)
        pill.tap()
        XCTAssertFalse(pill.waitForNonExistence(timeout: 1.5), "a tap unlocked")
        pill.press(forDuration: 1.5)
        XCTAssertTrue(pill.waitForNonExistence(timeout: 5), "the hold didn't unlock")
        XCTAssertTrue(stop.exists, "the recording goes on")
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { quick.isEnabled })
    }

    /// In Photo at the largest text size, where the controls scroll: the pill is reached and unlocks.
    @MainActor
    func testTheControlsLockAtTheLargestTextSize() throws {
        let app = launch("manual", extraArguments: Self.offersControlsLock + Self.largestTextSize)
        waitForTheShutter(app)
        lockControls(app)
        XCTAssertTrue(app.buttons["Take Photo"].isEnabled)
        try audit(app)
        let pill = controlsLockPill(app)
        if !pill.isHittable { scrollUntilHittable(app, pill) }
        pill.press(forDuration: 1.5)
        XCTAssertTrue(pill.waitForNonExistence(timeout: 5), "the hold didn't unlock")
    }
}
