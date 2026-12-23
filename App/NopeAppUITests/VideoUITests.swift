import XCTest

/// UI tests for Video (issue #22; docs/design/release-1.3.md, sections 1 to 3) on the simulated
/// camera (`-NopeSimulatedVideo`): the flow from Photo to a saved recording and back is wired end
/// to end, and each state passes the accessibility audit. The rules behind it are unit tested
/// (`VideoModelTests`, `VideoControlsTests`).
extension NopeAppUITests {
    /// The Photo and Video button changes the camera to Video, where the format line replaces the
    /// drive strip and the shutter records; while recording the button and the other lenses are
    /// disabled and the clock shows; after the stop they are free again.
    @MainActor
    func testVideoRecordsAndReturnsToPhoto() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        XCTAssertEqual(mode.label, "Switch to Video")
        mode.tap()

        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 10))
        XCTAssertEqual(mode.label, "Switch to Photo")
        let line = app.buttons["videoFormatLine"]
        XCTAssertTrue(line.appears(timeout: 5))
        XCTAssertEqual(line.label, "Apple Log · HEVC · 4K · 30 fps")
        XCTAssertEqual(app.buttons["videoFormatStatus"].value as? String, "Apple Log")
        try app.performCompleteAccessibilityAudit { _ in false }

        // The line opens the formats in Settings; Back shows the Video page.
        line.tap()
        let format = app.descendants(matching: .any)["settings.video.format.appleLogHEVC"]
        XCTAssertTrue(format.appears(timeout: 5))
        try app.performCompleteAccessibilityAudit { _ in false }
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["settings.video.formatLine"].appears(timeout: 5))
        try app.performCompleteAccessibilityAudit { _ in false }
        app.buttons["Done"].tap()
        XCTAssertTrue(record.appears(timeout: 5))

        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["recordingClock"].appears(timeout: 5))
        XCTAssertFalse(mode.isEnabled, "the mode can't change while recording")
        XCTAssertFalse(app.buttons["Switch Camera"].isEnabled, "nor the lens")
        try app.performCompleteAccessibilityAudit { _ in false }

        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["recordingClock"].waitForNonExistence(timeout: 5))
        mode.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        XCTAssertFalse(line.exists)
    }
}
