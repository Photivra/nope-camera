import AppIntentsTesting
import XCTest

/// Open Light Meter runs the way Siri and Shortcuts run it (issue #390), as
/// ``OpenHelpIntentsUITests`` runs Open Help. A UI test, because only the running app can show that
/// the page opens, and that what is open over the camera closes first. Not gated, so it runs with
/// Assistant Access off. Skipped in an unsigned build, which the runner refuses.
@available(iOS 27.0, *)
final class OpenLightMeterIntentUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Runs the action and checks that the Light Meter is over the camera, with its own Done, and
    /// that Done returns to the camera.
    ///
    /// - Parameters:
    ///   - app: The running app.
    ///   - context: What was open, for the failure message.
    @MainActor
    private func openLightMeter(in app: XCUIApplication, from context: String) async throws {
        try await OpenHelpIntentsUITests.run("OpenLightMeterIntent")
        XCTAssertTrue(app.navigationBars["Light Meter"].waitForExistence(timeout: 10), "\(context): no Light Meter")
        let done = app.buttons["lightMeter.done"]
        XCTAssertTrue(done.exists, "\(context): not the sheet over the camera")
        done.tap()
        XCTAssertTrue(app.navigationBars["Light Meter"].waitForNonExistence(timeout: 5), context)
        XCTAssertTrue(app.buttons["Take Photo"].waitForExistence(timeout: 5), context)
    }

    /// From the camera, then a second time.
    @MainActor
    func testOpenLightMeterOpensThePageEachTime() async throws {
        let app = OpenHelpIntentsUITests.openCamera()
        try await openLightMeter(in: app, from: "camera")
        try await openLightMeter(in: app, from: "camera, again")
    }

    /// From Settings, opened at Help's home page by Open Help: Settings closes, and the page opens
    /// over the camera.
    @MainActor
    func testOpenLightMeterClosesSettingsFirst() async throws {
        let app = OpenHelpIntentsUITests.openCamera()
        try await OpenHelpIntentsUITests.run("OpenHelpIntent")
        XCTAssertTrue(app.navigationBars["Help"].waitForExistence(timeout: 10), "Open Help didn't open Help")
        try await openLightMeter(in: app, from: "Settings")
        XCTAssertFalse(app.navigationBars["Help"].exists, "Settings came back")
    }
}
