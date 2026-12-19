import XCTest

/// UI tests for the first shutter tap (issue #279): one tap as soon as the shutter is enabled
/// takes one photo, right after Continue on the first-run screen, right after a cold launch, and
/// right after the app returns from the background.
///
/// While capturing the 1.1.0 store screenshots a first tap sometimes took no photo. The cause was
/// the taps, not the app: taps sent by coordinate landed during the app-open animation or before
/// the camera screen replaced the first-run screen. The shutter is disabled until the camera can
/// capture (`CameraModel+Drive.swift`, `canPressShutter`), so each test waits for it to be
/// enabled, taps once and expects one saved photo. A single tap can't save two, so "one photo"
/// is a Last Photo that says Saved and names no count ("photos saved").
extension NopeAppUITests {
    /// Waits for Take Photo to be enabled, taps it once and checks that it saved one photo.
    @MainActor
    private func tapOnceAndExpectOnePhoto(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20), "\(context): no shutter", file: file, line: line)
        waitForTheShutter(app, file: file, line: line)
        XCTAssertFalse(
            app.descendants(matching: .any)["Last Photo"].exists, "\(context): a photo before the tap", file: file, line: line)
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 15), "\(context): the first tap took no photo", file: file, line: line)
        let value = app.descendants(matching: .any)["Last Photo"].value as? String ?? ""
        XCTAssertFalse(value.contains("photos saved"), "\(context): more than one photo: \(value)", file: file, line: line)
    }

    /// The first tap after Continue on the first-run screen takes one photo.
    @MainActor
    func testTheFirstTapAfterTheFirstRunScreenTakesOnePhoto() throws {
        let app = launch("allow")
        continuePastFirstRun(app)
        tapOnceAndExpectOnePhoto(app, "after Continue")
    }

    /// The first tap after a cold launch takes one photo, and so does the first tap after the
    /// app returns from the background, in a second launch with no photo yet (Last Photo stays
    /// over the background, so a photo before it would hide whether the tap took one).
    @MainActor
    func testTheFirstTapAfterALaunchAndAfterTheBackgroundTakesOnePhoto() throws {
        let app = launch("manual")
        tapOnceAndExpectOnePhoto(app, "after a cold launch")
        app.terminate()

        let again = launch("manual")
        waitForTheShutter(again)
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(again.wait(for: .runningBackgroundSuspended, timeout: 10) || again.state == .runningBackground)
        again.activate()
        tapOnceAndExpectOnePhoto(again, "after the background")
    }
}
