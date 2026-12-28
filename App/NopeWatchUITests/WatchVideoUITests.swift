import XCTest

/// The watch while the phone is in Video (issue #22; docs/design/release-1.3-ux.md, section 9): the
/// ready line, Start Recording, the red recording screen, the saved video in the sheet, a
/// recording that stopped, Always On and the largest text size. The phone is simulated.
extension NopeWatchUITests {
    /// Launches a video scenario and starts recording.
    ///
    /// - Parameters:
    ///   - scenario: The simulated phone's scenario.
    ///   - extraArguments: More launch arguments.
    /// - Returns: The running app, showing the recording screen.
    @MainActor
    func startRecording(in scenario: String, extraArguments: [String] = []) -> XCUIApplication {
        let app = launch(scenario, extraArguments: extraArguments)
        XCTAssertTrue(shutter(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        shutter(in: app).tap()
        XCTAssertTrue(recordingClock(in: app).waitForExistence(timeout: 10))
        return app
    }

    /// The recording screen's "REC", time and "Drive", read as one element.
    @MainActor
    func recordingClock(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["WatchRecording"]
    }

    /// The recording screen's Stop button.
    @MainActor
    func stopRecordingButton(in app: XCUIApplication) -> XCUIElement {
        app.buttons["WatchStopRecording"]
    }

    /// The three ready lines of Video fit above the bottom bar.
    @MainActor
    func testVideoReadyStates() throws {
        let states = [
            WatchState(scenario: "video", status: "Camera ready · Video", button: "WatchShutter", label: "Start Recording", isEnabled: true, figure: "watch-video-ready"),
            WatchState(scenario: "videoNoSound", status: "Camera ready · Video, no sound", button: "WatchShutter", label: "Start Recording", isEnabled: true, figure: "watch-video-no-sound"),
            WatchState(scenario: "timeLapse", status: "Camera ready · Time-lapse", button: "WatchShutter", label: "Start Time-lapse", isEnabled: true, figure: "watch-time-lapse-ready"),
        ]
        for state in states {
            let app = launch(state.scenario)
            XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
            try check(state, in: app)
            app.terminate()
        }
    }

    @MainActor
    func testStartRecordingAndStop() throws {
        let app = startRecording(in: "video")
        XCTAssertTrue(waitForLabel(recordingClock(in: app), "Recording, 12 minutes*", format: "label LIKE %@"), recordingClock(in: app).label)
        XCTAssertEqual(stopRecordingButton(in: app).label, "Stop Recording")
        XCTAssertFalse(status(in: app).exists, "the recording screen takes the status line's place")
        attachScreenshot(of: app, named: "watch-recording")
        try audit(app)
        stopRecordingButton(in: app).tap()
        XCTAssertTrue(lastResult(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(lastResult(in: app), "Video, Just now, Saved and signed"), lastResult(in: app).label)
        try checkSheet(
            in: app, title: "Last Photo", result: "Saved and signed", lines: ["Video · 12 minutes, 4 seconds"],
            figure: "watch-video-sheet")
    }

    @MainActor
    func testADelayedRecordingCountsDownAndCanBeCancelled() throws {
        let app = launch("video")
        XCTAssertTrue(waitForLabel(status(in: app), "Camera ready · Video"), status(in: app).label)
        app.buttons["WatchDelay"].tap()
        XCTAssertTrue(app.buttons["10 seconds"].waitForExistence(timeout: 10))
        app.buttons["10 seconds"].tap()
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        shutter(in: app).tap()
        XCTAssertTrue(waitForLabel(status(in: app), "Recording in 10 seconds"), status(in: app).label)
        app.buttons["WatchCancelTimer"].tap()
        XCTAssertTrue(lastResult(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(
            waitForLabel(lastResult(in: app), "Video, Just now, Timer canceled. Nothing recorded."), lastResult(in: app).label)
    }

    /// A drive that was removed: "Drive" in the red screen, then the warning until the sheet opened.
    @MainActor
    func testARecordingThatStoppedWarnsUntilItIsSeen() throws {
        let app = startRecording(in: "videoDrive")
        XCTAssertTrue(waitForLabel(recordingClock(in: app), "Recording to a drive, *", format: "label LIKE %@"), recordingClock(in: app).label)
        attachScreenshot(of: app, named: "watch-recording-drive")
        stopRecordingButton(in: app).tap()
        let warning = "Recording stopped. Check your iPhone."
        XCTAssertTrue(waitForLabel(status(in: app), warning), status(in: app).label)
        attachScreenshot(of: app, named: "watch-recording-stopped")
        try audit(app)
        try checkSheet(in: app, title: "Last Photo", result: warning, lines: [], figure: "watch-recording-stopped-sheet")
    }

    @MainActor
    func testAVideoNotSignedSaysWhy() throws {
        let app = startRecording(in: "videoNotSigned")
        stopRecordingButton(in: app).tap()
        try checkSheet(
            in: app, title: "Last Photo", result: "Saved, not signed",
            lines: ["Video · 12 minutes, 4 seconds", "Signing failed, so the video was saved without a signature."],
            figure: "watch-video-not-signed-sheet")
    }

    @MainActor
    func testMissingFramesAreSaid() throws {
        let app = startRecording(in: "videoFramesMissing")
        stopRecordingButton(in: app).tap()
        try checkSheet(
            in: app, title: "Last Photo", result: "Video saved, frames missing", lines: ["Video · 12 minutes, 4 seconds"],
            figure: "watch-video-frames-missing-sheet")
    }

    @MainActor
    func testSavingAVideoKeepsStartRecordingUnavailable() throws {
        let app = startRecording(in: "videoSaving")
        stopRecordingButton(in: app).tap()
        XCTAssertTrue(waitForLabel(status(in: app), "Saving video…"), status(in: app).label)
        XCTAssertEqual(shutter(in: app).label, "Start Recording")
        XCTAssertFalse(shutter(in: app).isEnabled)
        attachScreenshot(of: app, named: "watch-video-saving")
        try audit(app)
    }

    /// Red on black in the phone's Night Mode; and at the largest text size every part is reached.
    @MainActor
    func testTheRecordingScreenInNightModeAndAtTheLargestTextSize() throws {
        let night = startRecording(in: "videoNight")
        attachScreenshot(of: night, named: "watch-recording-night")
        try audit(night)
        night.terminate()
        // Start Recording lies under the status line, below the screen's edge at this size.
        let app = launch("video", extraArguments: Self.largestTextSize)
        XCTAssertTrue(shutter(in: app).waitForExistence(timeout: 10))
        for _ in 0..<5 where !shutter(in: app).isHittable { app.swipeUp() }
        shutter(in: app).tap()
        XCTAssertTrue(recordingClock(in: app).waitForExistence(timeout: 10))
        attachScreenshot(of: app, named: "watch-recording-largest")
        try audit(app)
        for _ in 0..<5 where !stopRecordingButton(in: app).isHittable { app.swipeUp() }
        XCTAssertTrue(stopRecordingButton(in: app).isHittable)
    }

    /// A recording paused on the phone says so, and Stop stays.
    @MainActor
    func testAPausedRecordingSaysSo() throws {
        let app = startRecording(in: "videoPaused")
        XCTAssertTrue(waitForLabel(recordingClock(in: app), "Recording paused, 12 minutes*", format: "label LIKE %@"), recordingClock(in: app).label)
        XCTAssertTrue(stopRecordingButton(in: app).exists)
        attachScreenshot(of: app, named: "watch-recording-paused")
        try audit(app)
    }

    /// With the wrist down: "REC" and the time, no Stop.
    @MainActor
    func testAlwaysOnWhileRecordingHasNoStop() throws {
        let app = startRecording(in: "video", extraArguments: ["-NopeSimulatedLuminanceReduced"])
        XCTAssertFalse(stopRecordingButton(in: app).exists)
        attachScreenshot(of: app, named: "watch-recording-always-on")
    }
}
