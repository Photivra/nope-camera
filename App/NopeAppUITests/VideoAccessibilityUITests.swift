import XCTest

/// Accessibility audits of Video in the states `VideoUITests` leaves out (issue #22; AGENTS.md,
/// "Accessibility", "Testing is part of full coverage"): the camera at the largest text size, in
/// Night Mode and right to left, ready and recording, and each page under Settings, Video, at the
/// default and the largest text size. The words and rules are unit tested (`VideoControlsTests`,
/// `SoundControlsTests`, `VideoSettingsRowsTests`); an audit needs the running app.
extension NopeAppUITests {
    /// The pages under Settings, Video, that `VideoUITests` doesn't audit: the page's identifier,
    /// its navigation title, and whether an iPad has it (Watch Haptics needs a device that pairs
    /// with an Apple Watch).
    static let videoSettingsPages: [(page: String, title: String, isOnIPad: Bool)] = [
        ("settings.video.microphone", "Microphone", true),
        ("settings.video.monitoring", "Headphone Monitoring", true),
        ("settings.video.timeLapse", "Time-lapse", true),
        ("settings.video.watchHaptics", "Watch Haptics", false),
    ]

    /// Changes the camera to Video and returns the record button.
    ///
    /// - Parameter app: The app, on the camera in Photo.
    /// - Returns: The record button, which exists.
    @MainActor
    private func changeToVideo(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20), file: file, line: line)
        // At the largest text sizes the button is a row of the scrolling camera.
        scrollUntilHittable(app, mode)
        mode.tap()
        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 10), file: file, line: line)
        return record
    }

    /// Audits the scrolling camera in Video as `CameraShellUITests` audits it in Photo: contrast
    /// findings on a row cut by the scroll view's lower edge, above the pinned shutter row, are
    /// skipped, as the audit samples the edge there and not the row.
    @MainActor
    private func auditScrollingVideoCamera(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) throws {
        let pinnedTop = app.buttons["Quick Menu"].frame.minY - 2 * 8
        try auditScrollingScreen(app, watching: app.buttons["cameraModeButton"], checksContrast: false, file: file, line: line)
        try app.performCompleteAccessibilityAudit(for: .contrast, file: file, line: line) { issue in
            guard let element = issue.currentElement else { return true }
            return element.frame.maxY > pinnedTop || !app.frame.contains(element.frame)
        }
    }

    /// At the largest text size the camera scrolls in Video too: the Photo and Video button and
    /// the format line are rows, and the record button stays pinned. Ready to record and
    /// recording both pass the audit.
    @MainActor
    func testVideoAtTheLargestTextSize() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + Self.largestTextSize)
        let record = changeToVideo(app)
        XCTAssertTrue(record.isHittable, "the record button stays pinned")
        if !isPad {
            // On iPad it is in the column, beside the picture.
            let line = app.buttons["videoFormatLine"]
            XCTAssertTrue(line.appears(timeout: 5))
            XCTAssertEqual(line.frame.midX, app.windows.firstMatch.frame.midX, accuracy: 1, "the format line isn't centered")
        }
        try auditScrollingVideoCamera(app)

        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(stop.isHittable, "the stop button stays pinned")
        try auditScrollingVideoCamera(app)
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
    }

    /// Pause stops the clock and becomes Resume, Resume goes on, and a paused recording can be stopped; the
    /// paused camera passes the audit at the default and the largest text size. The rules are unit tested
    /// (`RecordingPauseTests`, `VideoControlsTests`); only the running app shows that the button is wired.
    @MainActor
    func testARecordingPausesAndGoesOn() throws {
        for (name, arguments) in [("default size", []), ("largest size", Self.largestTextSize)] {
            let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + arguments)
            let record = changeToVideo(app)
            XCTAssertFalse(app.buttons["pauseRecording"].exists, "nothing to pause before a recording, \(name)")
            record.tap()
            let pause = app.buttons["pauseRecording"]
            XCTAssertTrue(pause.appears(timeout: 5), name)
            XCTAssertEqual(pause.label, "Pause Recording", name)
            pause.tap()
            XCTAssertTrue(waitUntil(timeout: .seconds(5)) { pause.label == "Resume Recording" }, name)
            let clock = app.descendants(matching: .any)["recordingClock"].firstMatch
            XCTAssertEqual(clock.label, "Recording paused", name)
            if arguments.isEmpty { try audit(app) } else { try auditScrollingVideoCamera(app) }
            pause.tap()
            XCTAssertTrue(waitUntil(timeout: .seconds(5)) { clock.label == "Recording" }, name)
            pause.tap()
            XCTAssertTrue(waitUntil(timeout: .seconds(5)) { clock.label == "Recording paused" }, name)
            app.buttons["Stop Recording"].tap()
            XCTAssertTrue(record.appears(timeout: 10), name)
            XCTAssertTrue(pause.waitForNonExistence(timeout: 5), name)
            app.terminate()
        }
    }

    /// Video in Night Mode, where the record button is red on black with "REC" on it, and right to
    /// left: ready to record and recording both pass the audit.
    @MainActor
    func testVideoInNightModeAndRightToLeft() throws {
        for (name, arguments) in [("Night Mode", Self.nightModeOn), ("right to left", Self.rightToLeft)] {
            let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + arguments)
            let record = changeToVideo(app)
            XCTAssertTrue(app.descendants(matching: .any)["videoFormatLine"].firstMatch.appears(timeout: 5), name)
            try app.performCompleteAccessibilityAudit { _ in false }

            record.tap()
            let stop = app.buttons["Stop Recording"]
            XCTAssertTrue(stop.appears(timeout: 5), name)
            XCTAssertTrue(app.descendants(matching: .any)["recordingClock"].appears(timeout: 5), name)
            try app.performCompleteAccessibilityAudit { _ in false }
            stop.tap()
            XCTAssertTrue(record.appears(timeout: 10), name)
            app.terminate()
        }
    }

    /// Each page of ``videoSettingsPages`` passes the audit at the default text size. As on the
    /// other Settings pages, Dynamic Type is checked at the largest size
    /// (`testVideoSettingsPagesAtTheLargestTextSize`), and contrast not in the iPad's popover.
    @MainActor
    func testVideoSettingsPagesPassAccessibilityAudits() throws {
        for (page, title, isOnIPad) in Self.videoSettingsPages where isOnIPad || !isPad {
            let app = launchOnSettingsPage("manual", page: page, title: title, extraArguments: ["-NopeSimulatedVideo"])
            try audit(app, checksDynamicType: false, checksContrast: !isPad)
            app.terminate()
        }
    }

    /// Each page of ``videoSettingsPages`` passes the full audit at the largest text size.
    @MainActor
    func testVideoSettingsPagesAtTheLargestTextSize() throws {
        for (page, title, isOnIPad) in Self.videoSettingsPages where isOnIPad || !isPad {
            let app = launchOnSettingsPage(
                "manual", page: page, title: title, extraArguments: ["-NopeSimulatedVideo"] + Self.largestTextSize)
            try audit(app, checksContrast: !isPad, alsoIgnoring: Self.isMeasuredVideoSwitchFinding)
            app.terminate()
        }
    }

    /// The name of each measured switch row of Settings, Video and its pages, and how its explanation
    /// starts.
    static let measuredVideoSwitches = [
        "Sound": "Records sound with no effects", "Headphone Monitoring": "Plays the sound being recorded",
        "Time-lapse": "Records single frames", "Watch Haptics": "Taps on your Apple Watch",
    ]

    /// Whether an issue is the audit's Dynamic Type or "Text clipped" finding on the name or the
    /// explanation of one of ``measuredVideoSwitches``, an exception the maintainer approved on
    /// 2026-12-24 (docs/TESTING.md, "The switch rows in Video settings"). At the largest text size the
    /// audit reports them, while `testVideoSwitchTextsGrowAtEveryTextSize` and
    /// `testVideoSettingsTextsGrowAtEveryTextSize` measure that they grow at each of the nine sizes and
    /// are as high as the whole text. Only these two types, on these texts, in the two tests of these
    /// pages at the largest size; every other finding still fails.
    ///
    /// - Parameter issue: The audit's finding.
    @MainActor
    static func isMeasuredVideoSwitchFinding(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard [.dynamicType, .textClipped].contains(issue.auditType), let label = issue.currentElement?.label else { return false }
        return measuredVideoSwitches.contains { name, explanation in label == name || label.hasPrefix(explanation) }
    }

    /// The name and the explanation of the switch on each of these pages under Settings, Video:
    /// Headphone Monitoring, Time-lapse and Watch Haptics (iPhone only). At each of the nine text
    /// sizes both are larger than at the size before, stay inside the window's width, and are as high
    /// as the whole text is in their width, so no line is cut off.
    @MainActor
    func testVideoSwitchTextsGrowAtEveryTextSize() throws {
        // Every text and size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        for (page, title, isOnIPad) in Self.videoSettingsPages where isOnIPad || !isPad {
            guard let explanation = Self.measuredVideoSwitches[title] else { continue }
            let texts: [(name: String, predicate: NSPredicate, style: UIFont.TextStyle)] = [
                ("name", NSPredicate(format: "label == %@", title), .body),
                ("explanation", NSPredicate(format: "label BEGINSWITH %@", explanation), .footnote),
            ]
            var areas: [String: [CGFloat]] = [:]
            try atEveryTextSize { size in
                launchOnSettingsPage("manual", page: page, title: title, extraArguments: ["-NopeSimulatedVideo"] + size)
            } measure: { app, category in
                let size = "UICTContentSizeCategory" + category
                settle()
                let list = app.collectionViews.firstMatch
                let window = app.windows.firstMatch.frame
                for (name, predicate, style) in texts {
                    let text = list.staticTexts.matching(predicate).firstMatch
                    XCTAssertTrue(text.exists, "\(title), \(name) at \(category)")
                    guard text.exists else { continue }
                    let frame = text.frame
                    let (whole, textLine) = Self.wholeHeight(of: text.label, style: style, size: size, width: frame.width)
                    NSLog("Video switch text: %@, %@, %@: %.1f x %.1f, whole text %.1f high", title, name, category, frame.width, frame.height, whole)
                    XCTAssertTrue(
                        frame.minX >= window.minX && frame.maxX <= window.maxX, "\(title): the \(name) runs out of the window at \(category)")
                    // The two round their lines differently, by up to 2.3 points in all; a cut line is a whole one.
                    XCTAssertGreaterThan(frame.height, whole - textLine / 2, "\(title): the \(name) is cut off at \(category)")
                    TextSizeRun.record("\(title), \(name)", at: category, frame.size)
                    areas[name, default: []].append(frame.width * frame.height)
                }
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "\(title) at \(category)"
                shot.lifetime = .keepAlways
                add(shot)
            }
            for (name, _, _) in texts {
                let grown = areas[name] ?? []
                XCTAssertEqual(grown.count, Self.textSizeCategories.count, "\(title), \(name)")
                if let index = Self.firstSizeNotLarger(grown) {
                    XCTFail("\(title): the \(name) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
                }
            }
        }
    }

    /// How high a whole text is in a width, in a text style's font at a text size.
    ///
    /// - Parameters:
    ///   - text: The text.
    ///   - style: The text style it is drawn in.
    ///   - size: The text size's category name.
    ///   - width: The width it is drawn in, in points.
    /// - Returns: The height, and one line's, in points.
    static func wholeHeight(
        of text: String, style: UIFont.TextStyle, size: String, width: CGFloat
    ) -> (height: CGFloat, line: CGFloat) {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(rawValue: size))
        let font = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
        // One point more than the frame, whose width is rounded.
        let room = CGSize(width: width + 1, height: .greatestFiniteMagnitude)
        let bounds = (text as NSString).boundingRect(
            with: room, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil)
        return (bounds.height, font.lineHeight)
    }

    /// Opens Settings, Video, from the camera in Video, as the format line does: the line opens the
    /// formats, Back shows the Settings list, and All Video Settings opens the Video page.
    ///
    /// - Parameter app: The app, on the camera in Video.
    @MainActor
    private func openVideoSettings(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let formatLine = app.buttons["videoFormatLine"]
        XCTAssertTrue(formatLine.appears(timeout: 5), file: file, line: line)
        formatLine.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.video.format.appleLogProRes"].appears(timeout: 5), file: file, line: line)
        app.navigationBars["Format"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5), file: file, line: line)
        settingsElement(app, "settings.video").tap()
        XCTAssertTrue(app.navigationBars["Video"].appears(timeout: 5), file: file, line: line)
    }

    /// The start of the note under Record Run in the video settings.
    static let measuredRecordRunText = "It holds no time of day"

    /// Whether an issue is the audit's Dynamic Type finding on one measured note, an exception the
    /// maintainer approved on 2026-12-28 for two texts (docs/TESTING.md, "Two notes about video"):
    /// ``measuredRecordRunText`` in `testRecordRunGoesOnFromTheLastVideo`, and on iPad
    /// ``measuredVideoMicrophoneText`` in `testVideoInLastPhotoAndItsDetails`. Other tests measure both
    /// at each of the nine text sizes. Every other finding on them, and every finding on another text or
    /// with no element, still fails.
    ///
    /// - Parameters:
    ///   - issue: The audit's finding.
    ///   - note: The start of the measured note.
    @MainActor
    static func isMeasuredVideoNoteFinding(_ issue: XCUIAccessibilityAuditIssue, on note: String) -> Bool {
        isMeasuredVideoNote(issue.auditType, label: issue.currentElement?.label, note: note)
    }

    /// The rule of ``isMeasuredVideoNoteFinding(_:on:)``, apart from the audit so that it can be tested.
    ///
    /// - Parameters:
    ///   - type: The finding's type.
    ///   - label: The label of the element it names, or `nil` if it names none.
    ///   - note: The start of the measured note.
    static func isMeasuredVideoNote(_ type: XCUIAccessibilityAuditType, label: String?, note: String) -> Bool {
        type == .dynamicType && label?.hasPrefix(note) == true
    }

    /// The labels of the Frame Rate row's texts, as patterns for ``isMeasuredVideoRow(_:label:rows:)``:
    /// `testVideoFrameRateTextsGrowAtEveryTextSize` measures them.
    static let measuredFrameRateRows = ["Frame Rate", "30 fps", #"This lens has no rates above 60 fps for slow motion\."#]

    /// The label of the timecode the next video starts at, as a pattern: "3 seconds, frame 0".
    static let measuredTimecodeRow = #"[0-9]+ .*, frame [0-9]+"#

    /// The labels of the rows under Record Run, as patterns for ``isMeasuredVideoRow(_:label:rows:)``, and
    /// on iPad the heading after them: `testRecordRunRowsGrowAtEveryTextSize` measures them.
    @MainActor
    static var measuredRecordRunLabels: [String] {
        ["Next video starts at", measuredTimecodeRow, "Reset Record Run"]
            + (UIDevice.current.userInterfaceIdiom == .pad ? ["Focus and exposure"] : [])
    }

    /// Whether a finding is one of those the maintainer approved on 2026-12-28 for seven measured texts of
    /// the video settings (docs/TESTING.md, "Seven texts of the video settings"): the audit's Dynamic Type
    /// finding on one of the rows, and "Text clipped" on the timecode under Record Run. Every other finding
    /// on them, and every finding on another text or with no element, still fails.
    ///
    /// - Parameters:
    ///   - type: The finding's type.
    ///   - label: The label of the element it names, or `nil` if it names none.
    ///   - rows: Patterns of the measured texts' whole labels.
    static func isMeasuredVideoRow(_ type: XCUIAccessibilityAuditType, label: String?, rows: [String]) -> Bool {
        guard let label, let row = rows.first(where: { label.range(of: "^(?:\($0))$", options: .regularExpression) != nil }) else {
            return false
        }
        return type == .dynamicType || (type == .textClipped && row == measuredTimecodeRow)
    }

    /// Record Run, wired end to end (issue #22): chosen on the Video page, it shows where the next video
    /// starts; a saved video moves that on; and Reset Record Run returns it to zero. The counting is unit
    /// tested (`RecordRunTests`); that the camera's count reaches Settings and back needs the running app.
    @MainActor
    func testRecordRunGoesOnFromTheLastVideo() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let record = changeToVideo(app)
        openVideoSettings(app)
        settingsElement(app, "settings.video.timecode").tap()
        let choice = app.buttons["Record Run"]
        XCTAssertTrue(choice.appears(timeout: 5))
        choice.tap()
        let start = settingsElement(app, "settings.video.recordRunStart")
        XCTAssertTrue(start.exists)
        let zero = start.label
        let reset = settingsElement(app, "settings.video.resetRecordRun")
        XCTAssertFalse(reset.isEnabled, "nothing to reset")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Done"].tap()

        XCTAssertTrue(record.appears(timeout: 5))
        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        // Fixed wait: the length of the recording, so that it has frames to count.
        Thread.sleep(forTimeInterval: 1)
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))

        openVideoSettings(app)
        XCTAssertNotEqual(settingsElement(app, "settings.video.recordRunStart").label, zero)
        _ = settingsElement(app, "settings.video.resetRecordRun")
        XCTAssertTrue(reset.isEnabled)
        // The Dynamic Type finding on the note under Record Run and on the rows after it, "Text clipped" on
        // the timecode, and nothing else, are set aside: `testRecordRunNoteGrowsAtEveryTextSize` and
        // `testRecordRunRowsGrowAtEveryTextSize` measure those texts instead.
        try audit(app, afterScrolling: true, alsoIgnoring: {
            Self.isMeasuredVideoNoteFinding($0, on: Self.measuredRecordRunText)
                || Self.isMeasuredVideoRow($0.auditType, label: $0.currentElement?.label, rows: Self.measuredRecordRunLabels)
        })
        reset.tap()
        waitUntil(timeout: .seconds(5)) { !reset.isEnabled }
        XCTAssertEqual(settingsElement(app, "settings.video.recordRunStart").label, zero)
    }

    /// Turns a switch of an open Settings page on or off, by its own control.
    ///
    /// - Parameters:
    ///   - app: The app, with the page open.
    ///   - identifier: The switch's identifier.
    ///   - value: The value it has afterwards: "1" for on, "0" for off.
    @MainActor
    private func flipSettingsSwitch(
        _ app: XCUIApplication, _ identifier: String, to value: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let toggle = app.switches[identifier]
        scrollSettings(app, to: toggle)
        XCTAssertTrue(toggle.exists, identifier, file: file, line: line)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, value, identifier, file: file, line: line)
    }

    /// With Sound off, the camera shows "No sound" where the meter is, ready to record and while
    /// recording, and both pass the audit: the mark has words and a symbol on a solid backing.
    @MainActor
    func testVideoWithNoSoundPassesTheAudit() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let record = changeToVideo(app)
        openVideoSettings(app)
        flipSettingsSwitch(app, "settings.video.sound", to: "0")
        // Video's own page is above the Settings list, which has Done.
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(record.appears(timeout: 5))

        let noSound = app.descendants(matching: .any)["noSound"].firstMatch
        XCTAssertTrue(noSound.appears(timeout: 5))
        XCTAssertEqual(noSound.label, "No sound")
        checkIsClearOfTheStatus(noSound, in: app)
        try app.performCompleteAccessibilityAudit { _ in false }

        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(noSound.exists, "the mark stays while recording")
        checkIsClearOfTheStatus(noSound, in: app)
        try app.performCompleteAccessibilityAudit { _ in false }
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
    }

    /// Checks that the sound meter or "No sound" doesn't lie on the format status or the recording's
    /// clock. On iPad all of them are at the picture's upper leading corner, and the format name
    /// covered the sound.
    ///
    /// - Parameters:
    ///   - sound: The meter or "No sound".
    ///   - app: The running app.
    @MainActor
    private func checkIsClearOfTheStatus(_ sound: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(sound.appears(timeout: 5))
        for identifier in ["videoFormatStatus", "recordingClock"] {
            let status = app.descendants(matching: .any)[identifier].firstMatch
            guard status.exists else { continue }
            XCTAssertFalse(sound.frame.intersects(status.frame), "\(sound.frame) lies on \(identifier) at \(status.frame)")
        }
    }

    /// While sound is recorded, the level meter is whole beside the status, ready and recording,
    /// and stays in its place when a recording starts.
    @MainActor
    func testTheSoundMeterIsClearOfTheStatus() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let record = changeToVideo(app)
        let meter = app.descendants(matching: .any)["soundMeter"].firstMatch
        checkIsClearOfTheStatus(meter, in: app)
        let ready = meter.frame
        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["recordingClock"].appears(timeout: 5))
        checkIsClearOfTheStatus(meter, in: app)
        XCTAssertEqual(meter.frame.minY, ready.minY, accuracy: 0.5, "the meter moved when the recording started")
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
    }

    /// In Video the Shutter dial has 180°, which sets half of each frame's time: 1/60 at 30 fps. It is
    /// shown as selected at that speed and not a step away, and Photo's dial doesn't have it. The speeds
    /// and rules are unit tested (`MatchingShutterTests`); the button and the audit need the running app.
    @MainActor
    func testTheMatchingShutterInVideoPassesTheAudit() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo", "-NopeSettings.showsManualControls", "YES"])
        let shutter = app.buttons["Shutter"].firstMatch
        XCTAssertTrue(shutter.appears(timeout: 20))
        shutter.tap()
        XCTAssertTrue(app.buttons["Increase"].appears(timeout: 5))
        let matching = app.buttons["matchingShutter"].firstMatch
        XCTAssertFalse(matching.exists, "a photo has no frame rate")
        shutter.tap()

        _ = changeToVideo(app)
        shutter.tap()
        XCTAssertTrue(matching.appears(timeout: 5))
        XCTAssertEqual(matching.label, "180° Shutter")
        XCTAssertFalse(matching.isSelected, "the shutter starts on Auto")
        matching.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { matching.isSelected })
        XCTAssertEqual(shutter.value as? String, "Manual, 1/60, 180°")
        try audit(app)
        app.buttons["Increase"].firstMatch.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { !matching.isSelected })
        app.buttons["Decrease"].firstMatch.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { matching.isSelected }, "a step back returns to it")
    }

    /// With Time-lapse on, the record button is named "Record time-lapse", and the camera passes the
    /// audit ready to record and while recording.
    @MainActor
    func testTimeLapseOnTheCameraPassesTheAudit() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        _ = changeToVideo(app)
        openVideoSettings(app)
        settingsElement(app, "settings.video.timeLapse").tap()
        XCTAssertTrue(app.navigationBars["Time-lapse"].appears(timeout: 5))
        flipSettingsSwitch(app, "timeLapse.isOn", to: "1")
        // Back to Video, then to the Settings list, which has Done.
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Video"].appears(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Done"].tap()

        let record = app.buttons["Record time-lapse"]
        XCTAssertTrue(record.appears(timeout: 10))
        try app.performCompleteAccessibilityAudit { _ in false }

        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        // A time-lapse dims the screen, as an interval series does, and the first tap only brightens
        // it (`SeriesScreenKeeper`). The dimmed screen is audited, then the bright one.
        let brighten = app.buttons["Brighten Screen"]
        XCTAssertTrue(brighten.appears(timeout: 5))
        try app.performCompleteAccessibilityAudit { _ in false }
        brighten.tap()
        XCTAssertTrue(brighten.waitForNonExistence(timeout: 5))
        try app.performCompleteAccessibilityAudit { _ in false }
        // The screen may have dimmed again during the audit.
        if brighten.exists { brighten.tap() }
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
    }

    /// With a timer set the pill shows it, a press counts down, and at zero the recording starts;
    /// with the battery low, the banner says so while it records and goes with the recording. The
    /// words and rules are unit tested; the audits need the running app.
    @MainActor
    func testTheTimerAndTheLowBatteryBannerPassTheAudit() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedDeviceStatus", "lowBattery"])
        let record = changeToVideo(app)
        app.buttons["Quick Menu"].tap()
        let timer = app.descendants(matching: .any)["quick.videoTimer"].firstMatch
        XCTAssertTrue(timer.appears(timeout: 5))
        timer.tap()
        app.buttons["3 seconds"].firstMatch.tap()
        app.buttons["Quick Menu"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["statePill.videoTimer"].firstMatch.appears(timeout: 5))
        // A notice goes under the sound meter, never on it.
        let meter = app.descendants(matching: .any)["soundMeter"].firstMatch
        XCTAssertTrue(meter.appears(timeout: 5))
        let chip = app.descendants(matching: .any)["warningChip.battery"].firstMatch
        XCTAssertTrue(chip.appears(timeout: 5))
        XCTAssertFalse(meter.frame.intersects(chip.frame), "\(chip.frame) lies on the sound meter at \(meter.frame)")
        try audit(app)

        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 10), "the recording starts at zero")
        let banner = app.descendants(matching: .any)["recordingBatteryBanner"].firstMatch
        XCTAssertTrue(banner.appears(timeout: 5))
        XCTAssertFalse(meter.frame.intersects(banner.frame), "\(banner.frame) lies on the sound meter at \(meter.frame)")
        try audit(app)
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
        XCTAssertFalse(banner.exists)
    }
}
