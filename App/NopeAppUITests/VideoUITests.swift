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
        // Video's own page is above the Settings list, which has Done.
        app.navigationBars.buttons.firstMatch.tap()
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

    /// Record To asks for drives only from its button, then lists the drive; with it chosen, the
    /// format line names it, before and while recording (issue #251). The rules are unit tested
    /// (`ExternalDriveTests`, `ExternalDriveTextTests`); this checks that the page, the camera and the
    /// recording are wired together.
    @MainActor
    func testVideoRecordsToADrive() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedDrive"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        mode.tap()
        let line = app.buttons["videoFormatLine"]
        XCTAssertTrue(line.appears(timeout: 10))
        XCTAssertFalse(line.label.contains("Drive"))
        line.tap()
        XCTAssertTrue(app.descendants(matching: .any)["settings.video.format.appleLogHEVC"].appears(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()

        let recordTo = app.descendants(matching: .any)["settings.video.recordTo"].firstMatch
        XCTAssertTrue(app.descendants(matching: .any)["settings.video.formatLine"].appears(timeout: 5))
        for _ in 0..<5 where !recordTo.isHittable { app.swipeUp() }
        recordTo.tap()
        let find = app.buttons["settings.video.recordTo.findDrives"]
        XCTAssertTrue(find.appears(timeout: 5))
        find.tap()
        let drive = app.buttons["T7 Drive"]
        XCTAssertTrue(drive.appears(timeout: 5))
        drive.tap()
        XCTAssertTrue(find.waitForNonExistence(timeout: 5))
        try app.performCompleteAccessibilityAudit { _ in false }
        // Back to Video, then to the Settings list, which has Done.
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(recordTo.appears(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Done"].tap()

        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 5))
        XCTAssertEqual(line.label, "Drive · Apple Log · HEVC · 4K · 30 fps")
        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        let recordingLine = app.descendants(matching: .any)["videoFormatLine"].firstMatch
        XCTAssertTrue(recordingLine.label.hasPrefix("Recording to T7 Drive · "))
        try app.performCompleteAccessibilityAudit { _ in false }
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
    }

    /// The Timecode row on the Video page: at the default text size the audit reported its value, and
    /// in another run its explanation, as "Dynamic Type font sizes are partially unsupported". Each
    /// of its three texts is larger at every one of the nine text sizes than at the size before.
    @MainActor
    func testTimecodeRowGrowsAtEveryTextSize() throws {
        // Every text and size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        let texts = [
            ("title", "label == 'Timecode'"), ("value", "label == 'Time of Day'"),
            ("explanation", "label BEGINSWITH 'Time of Day writes the time'"),
        ]
        var areas: [String: [CGFloat]] = [:]
        for category in Self.textSizeCategories {
            let app = launch(
                "manual",
                extraArguments: ["-NopeSimulatedVideo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + category]
                    + Self.settingsPageArguments("settings.video", row: "settings.video.timecode"))
            XCTAssertTrue(app.navigationBars["Video"].appears(timeout: 20), category)
            // The list makes a row only as it scrolls near.
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Timecode, '")).firstMatch
            for _ in 0..<12 where !(row.exists && row.isHittable) { app.swipeUp() }
            XCTAssertTrue(row.exists, category)
            for (name, predicate) in texts {
                let text = app.staticTexts.matching(NSPredicate(format: predicate)).firstMatch
                XCTAssertTrue(text.exists, "\(name) at \(category)")
                let frame = text.frame
                NSLog("Timecode row %@: %@ %@", category, name, NSCoder.string(for: frame))
                XCTAssertTrue(row.frame.insetBy(dx: -1, dy: -1).contains(frame), "\(name) runs out of the row at \(category)")
                areas[name, default: []].append(frame.width * frame.height)
            }
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Timecode row at \(category)"
            shot.lifetime = .keepAlways
            add(shot)
            app.terminate()
        }
        for (name, _) in texts {
            let grown = areas[name] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, name)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("The \(name) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }
}
