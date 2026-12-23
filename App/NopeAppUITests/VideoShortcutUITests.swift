import XCTest

/// Siri and Shortcuts requests for video (issue #22), sent as ``ShortcutUITests`` sends the others.
/// A UI test, because only the running app shows that a request reaches the camera screen and
/// changes it; what each request answers is unit tested (`VideoShortcutTests`).
extension ShortcutUITests {
    /// Set Camera Mode, then Start Recording: the camera is in Video and records.
    @MainActor
    func testSetCameraModeAndStartRecordingRecord() {
        let app = launch("manual", request: "mode-video,record", extraArguments: ["-NopeSimulatedVideo"])
        XCTAssertTrue(app.buttons["Stop Recording"].appears(timeout: 30))
        let message = result(app)
        XCTAssertTrue(message.appears(timeout: 10))
        XCTAssertEqual(message.label, "Recording started.")
    }
}
