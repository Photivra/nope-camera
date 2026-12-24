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
        // This page's text size is checked at the largest size instead
        // (`testVideoSettingsAtTheLargestTextSize`; docs/TESTING.md, "The Video page's text size").
        try app.performCompleteAccessibilityAudit(for: Self.auditTypes(contrast: true, dynamicType: false)) { _ in false }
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

    /// A saved recording is in Last Photo: its viewer shows the first frame, says where to play the
    /// video and offers no Share, and Video Details opens What's in This Video, down to Every Tag. Each
    /// state passes the accessibility audit. The words and rows are unit tested (`VideoFactsTests`,
    /// `VideoDetailsTests`); this checks that recording, Last Photo and the sheet are wired together.
    @MainActor
    func testVideoInLastPhotoAndItsDetails() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        mode.tap()
        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 10))
        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        stop.tap()

        let lastPhoto = app.buttons["Last Photo"]
        XCTAssertTrue(lastPhoto.appears(timeout: 15))
        XCTAssertTrue(record.appears(timeout: 10))
        try app.performCompleteAccessibilityAudit { _ in false }
        settle()
        lastPhoto.tap()

        let frame = app.descendants(matching: .any)["ViewerPhoto"]
        XCTAssertTrue(frame.appears(timeout: 10), "the viewer didn't open")
        settle()
        XCTAssertEqual(frame.label, "Video")
        let value = frame.value as? String ?? ""
        XCTAssertTrue(value.contains("Play it in Photos."), value)
        XCTAssertFalse(app.buttons["Share"].exists, "a video is never shared from the app")
        try app.performCompleteAccessibilityAudit { _ in false }

        app.buttons["Video Details"].tap()
        XCTAssertTrue(app.navigationBars["What's in This Video"].appears(timeout: 10))
        try app.performCompleteAccessibilityAudit { _ in false }
        let everyTag = app.descendants(matching: .any)["VideoDetails.everyTag"].firstMatch
        scrollSheet(app, to: everyTag)
        XCTAssertTrue(everyTag.isHittable)
        try app.performCompleteAccessibilityAudit { _ in false }
        everyTag.tap()
        XCTAssertTrue(app.navigationBars["Every Tag"].appears(timeout: 5))
        try app.performCompleteAccessibilityAudit { _ in false }
    }

    /// The arrow keys page from a photo to a video and back (issue #145). The viewer shows a video's
    /// first frame and has no player, so no player's keys compete with them.
    @MainActor
    func testViewerArrowKeysPageFromAndToAVideo() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        let lastPhoto = app.buttons["Last Photo"]
        XCTAssertTrue(lastPhoto.appears(timeout: 15))
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { mode.isEnabled })
        mode.tap()
        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 10))
        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 15))
        settle()
        lastPhoto.tap()

        let frame = app.descendants(matching: .any)["ViewerPhoto"]
        XCTAssertTrue(frame.appears(timeout: 10), "the viewer didn't open")
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { frame.label == "Video 2 of 2" }, frame.label)
        settle()
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { frame.label == "Photo 1 of 2" }, "from the video: \(frame.label)")
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { frame.label == "Video 2 of 2" }, "to the video: \(frame.label)")
    }

    /// The one-time tip about the format line shows the first time in Video and is gone for good once
    /// closed. When it shows is unit tested (`VideoLineTipTests`); this checks that the camera shows it,
    /// that Close works, and the tip's accessibility audit.
    @MainActor
    func testVideoLineTipIsClosedForGood() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedVideoTip"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        let close = app.buttons["videoLineTip.close"]
        XCTAssertFalse(close.exists, "the tip waits for Video")
        mode.tap()
        XCTAssertTrue(close.appears(timeout: 10))
        try app.performCompleteAccessibilityAudit { _ in false }
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        mode.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        mode.tap()
        XCTAssertTrue(app.buttons["Record"].appears(timeout: 10))
        XCTAssertFalse(close.exists)
    }

    /// Quick Start has its page about video where the camera offers Video; its link opens Settings ›
    /// Video. The pages and their order are unit tested (`GuideTests`).
    @MainActor
    func testQuickStartHasAPageAboutVideo() throws {
        let app = launchWithGuideCard(["-NopeSimulatedVideo"])
        openGuideFromCard(app)
        let title = app.staticTexts.matching(identifier: "guide.title").matching(NSPredicate(format: "label == 'Record a video'")).firstMatch
        for _ in 0..<7 {
            let next = app.buttons["guide.next"]
            scrollUntilHittable(app, next)
            next.tap()
        }
        XCTAssertTrue(title.appears(timeout: 5))
        XCTAssertEqual(app.staticTexts["guide.pageNumber"].value as? String, "8 of 10")
        settle()
        try audit(app)
        app.buttons["guide.link"].tap()
        XCTAssertTrue(app.navigationBars["Video"].appears(timeout: 10))
    }

    /// The texts of the Video page that the audit reported at the default text size as "Dynamic Type
    /// font sizes are partially unsupported", with the row that holds each, from the top down.
    static let measuredVideoTexts: [(name: String, row: String, predicate: String)] = [
        ("Resolution", "settings.video.resolution", "label == 'Resolution'"),
        ("4K", "settings.video.resolution", "label == '4K'"),
        ("Frame Rate", "settings.video.frameRate", "label == 'Frame Rate'"),
        ("30 fps", "settings.video.frameRate", "label == '30 fps'"),
        ("Timecode", "settings.video.timecode", "label == 'Timecode'"),
        ("Time of Day", "settings.video.timecode", "label == 'Time of Day'"),
        ("the Timecode explanation", "settings.video.timecode", "label BEGINSWITH 'Time of Day writes the time'"),
        ("Sound", "settings.video.sound", "label == 'Sound'"),
        ("the Sound explanation", "settings.video.sound", "label BEGINSWITH 'Records sound with no effects'"),
    ]

    /// Each of ``measuredVideoTexts`` is larger at every one of the nine text sizes than at the size
    /// before, and stays inside its row.
    @MainActor
    func testVideoSettingsTextsGrowAtEveryTextSize() throws {
        // Every text and size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        var areas: [String: [CGFloat]] = [:]
        for category in Self.textSizeCategories {
            let app = launch(
                "manual",
                extraArguments: ["-NopeSimulatedVideo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + category]
                    + Self.settingsPageArguments("settings.video"))
            XCTAssertTrue(app.navigationBars["Video"].appears(timeout: 20), category)
            for (name, identifier, predicate) in Self.measuredVideoTexts {
                let row = settingsElement(app, identifier)
                let text = row.descendants(matching: .staticText).matching(NSPredicate(format: predicate)).firstMatch
                // The list makes a row only as it scrolls near.
                for _ in 0..<12 where !text.exists { app.swipeUp() }
                XCTAssertTrue(text.exists, "\(name) at \(category)")
                guard text.exists else { continue }
                let frame = text.frame
                NSLog("Video text %@: %@ %.1f x %.1f", category, name, frame.width, frame.height)
                XCTAssertTrue(row.frame.insetBy(dx: -1, dy: -1).contains(frame), "\(name) runs out of its row at \(category)")
                areas[name, default: []].append(frame.width * frame.height)
            }
            app.terminate()
        }
        for (name, _, _) in Self.measuredVideoTexts {
            let grown = areas[name] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, name)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(name) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }

    /// The Video page at the largest text size, audited in full where it opens and again
    /// with each row of ``measuredVideoTexts`` in view. The page's text size is checked
    /// here and not at the default size (the maintainer's decision of 2026-12-23; docs/TESTING.md,
    /// "The Video page's text size").
    @MainActor
    func testVideoSettingsAtTheLargestTextSize() throws {
        var rows: [String?] = [nil]
        for text in Self.measuredVideoTexts where !rows.contains(text.row) { rows.append(text.row) }
        for row in rows {
            let app = launch(
                "manual",
                extraArguments: ["-NopeSimulatedVideo"] + Self.largestTextSize + Self.settingsPageArguments("settings.video", row: row))
            XCTAssertTrue(app.navigationBars["Video"].appears(timeout: 20))
            if let row {
                let shown = settingsElement(app, row)
                XCTAssertTrue(shown.exists && shown.isHittable, "\(row) is in view")
            }
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Video at \(row ?? "the top")"
            shot.lifetime = .keepAlways
            add(shot)
            try audit(app)
            app.terminate()
        }
    }
}
