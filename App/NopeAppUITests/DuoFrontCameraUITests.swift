import XCTest

/// The iPhone Duo's front cameras (docs/plans/notes-1.1/FL.md): the front camera is the one beside
/// the display the camera is shown on. The Simulator has no camera and these Simulators have one
/// display, so the `duo` scenario gives the outer and inner front cameras, and
/// `-NopeSimulatedDisplay` stands in for the hinge. The outer camera has Bayer RAW in the
/// scenario and the inner one doesn't, so the viewfinder's format tells them apart. On a Duo itself
/// this is not yet checked (docs/TESTING.md, "iPhone Duo (foldable) on a device").
extension NopeAppUITests {
    /// What the viewfinder says on the outer front camera.
    static let duoOuterFront = "Lens: Front. Format: single-frame RAW."

    /// What the viewfinder says on the inner front camera.
    static let duoInnerFront = "Lens: Front. Format: HEIF with some device processing."

    /// Launches the `duo` scenario with the displays given and waits for the camera. Only the RAW
    /// is saved: new installs save a HEIF copy too, and the viewfinder's format then names it.
    @MainActor
    private func launchDuo(displays: String) -> XCUIApplication {
        let app = launch("duo", extraArguments: ["-NopeSimulatedDisplay", displays] + Self.rawOnly)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 30))
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: shutter)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 30), .completed, "the camera didn't start")
        return app
    }

    /// Waits until the viewfinder says this.
    @MainActor
    private func waitForViewfinder(
        _ app: XCUIApplication, _ value: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line
    ) {
        let says = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: app.otherElements["Viewfinder"])
        XCTAssertEqual(
            XCTWaiter().wait(for: [says], timeout: timeout), .completed,
            "the viewfinder says \(String(describing: app.otherElements["Viewfinder"].value)), not \(value)", file: file, line: line)
    }

    /// Switch Camera takes the front camera beside the display: the outer one on the outer
    /// display, the inner one on the inner display.
    @MainActor
    func testSwitchCameraTakesTheFrontCameraBesideTheDisplay() throws {
        for (display, front) in [("outer", Self.duoOuterFront), ("inner", Self.duoInnerFront)] {
            let app = launchDuo(displays: display)
            waitForViewfinder(app, "Lens: Wide. Format: single-frame RAW.")
            app.buttons["Switch Camera"].tap()
            waitForViewfinder(app, front)
            // No choice of front lens: the two have no names. The lens buttons show the rear
            // lens, not selected, and Switch Camera is selected (issue #295).
            XCTAssertFalse(app.buttons["Front Ultra Wide"].exists)
            XCTAssertTrue(app.buttons["Wide"].exists, "\(display): Wide isn't shown on the front camera")
            XCTAssertFalse(app.buttons["Wide"].isSelected, "\(display): Wide is selected on the front camera")
            XCTAssertTrue(app.buttons["Switch Camera"].isSelected, "\(display): Switch Camera isn't selected")
            app.buttons["Switch Camera"].tap()
            waitForViewfinder(app, "Lens: Wide. Format: single-frame RAW.")
            app.terminate()
        }
    }

    /// On Xcode's iPhone Duo Simulator, the hinge itself chooses: launched closed, as the
    /// Simulator starts, Switch Camera takes the outer front camera. Without a display it would
    /// take the inner one, the scenario's first front camera. It runs only when the run
    /// says it is on that Simulator (`TEST_RUNNER_NOPE_DUO_SIMULATOR=1`; docs/TESTING.md, "iPhone
    /// Duo (foldable) on a device"), since the other Simulators have no hinge.
    @MainActor
    func testOnTheDuoSimulatorTheClosedHingeTakesTheOuterFrontCamera() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOPE_DUO_SIMULATOR"] == "1", "not the iPhone Duo Simulator")
        let app = launch("duo", extraArguments: Self.rawOnly)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 30))
        waitForViewfinder(app, "Lens: Wide. Format: single-frame RAW.")
        app.buttons["Switch Camera"].tap()
        waitForViewfinder(app, Self.duoOuterFront)
    }

    /// Moving to the other display while a front camera is in use changes to the front camera
    /// beside it, as opening the device would.
    @MainActor
    func testTheFrontCameraFollowsTheDisplay() throws {
        let app = launchDuo(displays: "outer,inner")
        app.buttons["Switch Camera"].tap()
        waitForViewfinder(app, Self.duoOuterFront)
        // The display changes 3 seconds after the front camera is in use
        // (`SimulatedDisplay.holdSeconds`).
        waitForViewfinder(app, Self.duoInnerFront, timeout: 20)
        try audit(app)
    }
}
