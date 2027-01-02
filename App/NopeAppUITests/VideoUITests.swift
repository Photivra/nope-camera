import XCTest
import notify

/// UI tests for Video (issue #22; docs/design/release-1.3.md, sections 1 to 3) on the simulated
/// camera (`-NopeSimulatedVideo`): the flow from Photo to a saved recording and back is wired end
/// to end, and each state passes the accessibility audit. The rules behind it are unit tested
/// (`VideoModelTests`, `VideoControlsTests`).
extension NopeAppUITests {
    /// Checks that the line under Video names a format and ends with the time left. The time itself
    /// depends on the free space, so only its last word is checked.
    ///
    /// - Parameters:
    ///   - line: The line.
    ///   - format: What it starts with, with ordinary spaces.
    @MainActor
    private func assertFormatLine(_ line: XCUIElement, _ format: String, file: StaticString = #filePath, lineNumber: UInt = #line) {
        let label = plainSpaces(line.label)
        XCTAssertTrue(label.hasPrefix(format + " · ") && label.hasSuffix(" left"), label, file: file, line: lineNumber)
    }

    /// Checks the lens row beside the Photo and Video button at the default text size: a row with
    /// room shows Manual Controls' word, and wherever the word shows, the controls beside it are
    /// at least 12 points apart (`VideoLensRow.widthForWord(manual:lenses:flip:mode:)`, unit tested
    /// with given widths; only the running app has the real ones).
    @MainActor
    private func assertLensRowIsUncrowded(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        guard UIDevice.current.userInterfaceIdiom != .pad else { return }
        let manual = app.buttons["ManualControlsButton"].frame
        // The letter's circle is 44 points wide, the word's capsule about 90 or more.
        let showsWord = manual.width > 60
        let lenses = ["Ultra Wide", "Wide", "Telephoto"].map { app.buttons[$0] }.filter(\.exists)
            .map(\.frame).reduce(CGRect.null) { $0.union($1) }
        // Lens buttons in a column, as in the side strip of the iPhone Duo: there is no row, and Manual
        // Controls shows its letter, because the word is wider than the strip.
        if lenses.height > lenses.width { return }
        // The room on each side of the centered lens group, in the row's 16-point margins.
        let room = (app.windows.firstMatch.frame.width - 2 * 16 - lenses.width - 2 * 4) / 2
        if room >= 126 {
            XCTAssertTrue(showsWord, "\(context): the row has room for the word", file: file, line: line)
        }
        guard showsWord else { return }
        let row = ["ManualControlsButton", "Ultra Wide", "Wide", "Telephoto", "Switch Camera", "cameraModeButton"]
            .map { app.buttons[$0] }.filter(\.exists).map(\.frame)
        for frame in [row.dropFirst().first, row.last].compactMap({ $0 }) {
            XCTAssertEqual(frame.midY, manual.midY, accuracy: 2, "\(context): not one row", file: file, line: line)
        }
        let flip = app.buttons["Switch Camera"].frame
        if row.count > 1 {
            XCTAssertGreaterThanOrEqual(row[1].minX - manual.maxX, 11.5, "\(context): the lens buttons crowd the word", file: file, line: line)
        }
        XCTAssertGreaterThanOrEqual(app.buttons["cameraModeButton"].frame.minX - flip.maxX, 7.5, "\(context): the last two buttons are crowded", file: file, line: line)
    }

    /// Camera Modes, a menu on its row in Settings › Camera, reaches the camera: with Photo Only the
    /// button that changes to Video is gone.
    @MainActor
    func testCameraModesPhotoOnlyRemovesTheVideoButton() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        openSettingsScreen(app)
        let modes = settingsElement(app, "settings.cameraModes")
        XCTAssertTrue(row(modes, shows: "Camera Modes"), modes.debugDescription)
        XCTAssertTrue(row(modes, shows: "Photo and Video"), modes.debugDescription)
        chooseCopiesOption(app, "Photo Only", inRow: "settings.cameraModes")
        XCTAssertTrue(row(settingsElement(app, "settings.cameraModes"), shows: "Photo Only"))
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        closeSettingsToCamera(app)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        XCTAssertTrue(mode.waitForNonExistence(timeout: 5), "Photo Only has no button to change to Video")
    }

    /// The Photo and Video button changes the camera to Video, where the format line replaces the
    /// drive strip and the shutter records; while recording the button and the other lenses are
    /// disabled and the clock shows, and Take Photo in Last Photo's place saves a photo while the
    /// recording goes on; after the stop they are free again.
    @MainActor
    func testVideoRecordsAndReturnsToPhoto() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        XCTAssertEqual(mode.label, "Switch to Video")
        assertLensRowIsUncrowded(app, "Photo")
        mode.tap()

        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 10))
        XCTAssertEqual(mode.label, "Switch to Photo")
        assertLensRowIsUncrowded(app, "Video")
        let line = app.buttons["videoFormatLine"]
        XCTAssertTrue(line.appears(timeout: 5))
        assertFormatLine(line, "4K · 30 fps")
        // The format is named once, at the top.
        XCTAssertEqual(plainSpaces(app.buttons["videoFormatStatus"].value as? String ?? ""), "Apple Log · ProRes 422 HQ")
        try audit(app)

        // The line opens the formats in Settings; Back shows the Settings list, whose Video group
        // ends with All Video Settings, the row of the Video page.
        line.tap()
        let format = app.descendants(matching: .any)["settings.video.format.appleLogProRes"]
        XCTAssertTrue(format.appears(timeout: 5))
        assertTargetSize(format, "a video format's row")
        // This page's text size is checked at the largest size instead
        // (`testVideoFormatPageAtTheLargestTextSize`; docs/TESTING.md, "The texts of the Format page and under
        // Record Run").
        try audit(app, checksDynamicType: false)
        app.backButton.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        XCTAssertTrue(settingsElement(app, "settings.video.format").exists, "Format is a row of the Settings list")
        settingsElement(app, "settings.video").tap()
        XCTAssertTrue(app.descendants(matching: .any)["settings.video.formatLine"].appears(timeout: 5))
        // This page's text size is checked at the largest size instead
        // (`testVideoSettingsAtTheLargestTextSize`; docs/TESTING.md, "The Video page's text size").
        try audit(app, checksDynamicType: false)
        // Video's own page is above the Settings list, which has Done.
        app.backButton.tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(record.appears(timeout: 5))

        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["recordingClock"].appears(timeout: 5))
        // On an iPhone Duo with its controls beside the picture both buttons leave for a recording.
        XCTAssertFalse(mode.exists && mode.isEnabled, "the mode can't change while recording")
        let flip = app.buttons["Switch Camera"]
        XCTAssertFalse(flip.exists && flip.isEnabled, "nor the lens")
        XCTAssertFalse(app.buttons["Take Photo"].exists, "no photo during a recording (the maintainer's decision of 2026-12-31)")
        try audit(app)

        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["recordingClock"].waitForNonExistence(timeout: 5))
        mode.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        XCTAssertFalse(line.exists)
    }

    /// "Keep This Video?" (the maintainer's decisions of 2026-12-30): a video that still holds a detail the app
    /// leaves out waits for the person's answer, also while the app is in the background. Delete Video
    /// leaves no file and no Last Photo, Keep Video saves it, and the camera is ready after each. The
    /// audit changes the text size and with it the layout, which closed the alert on an iPad: it shows
    /// again. Escape is a device check (docs/TESTING.md, KB-8): a synthesized Escape didn't close the alert
    /// in the iOS 27.2 Simulator; the cause isn't known. The words and the rules are unit tested
    /// (`HeldRecordingTextTests`, `HeldRecordingQuestionTests`, `HeldRecordingTests`); this checks that the
    /// alert is wired to them, which needs the running app.
    @MainActor
    func testAVideoThatHoldsADetailIsKeptOrDeleted() throws {
        for answer in ["Delete Video", "Keep Video"] {
            let keeps = answer != "Delete Video"
            let app = launch("manual", extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedHeldVideo"])
            let mode = app.buttons["cameraModeButton"]
            XCTAssertTrue(mode.appears(timeout: 20), answer)
            mode.tap()
            let record = app.buttons["Record"]
            XCTAssertTrue(record.appears(timeout: 10), answer)
            record.tap()
            let stop = app.buttons["Stop Recording"]
            XCTAssertTrue(stop.appears(timeout: 5), answer)
            stop.tap()

            let alert = app.alerts["Keep This Video?"]
            XCTAssertTrue(alert.appears(timeout: 10), "the camera didn't ask, \(answer)")
            XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "It holds Location")).firstMatch.exists, answer)
            XCTAssertEqual(alert.buttons.allElementsBoundByIndex.map(\.label).sorted(), ["Delete Video", "Keep Video"], answer)
            XCTAssertFalse(app.buttons["Last Photo"].exists, "nothing is saved before the answer, \(answer)")
            if keeps {
                XCUIDevice.shared.press(.home)
                XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10) || app.state == .runningBackgroundSuspended)
                app.activate()
                XCTAssertTrue(alert.appears(timeout: 10), "the question is still there after the background")
                // A tap sent while the app is still returning can be lost.
                settle()
            } else {
                try audit(app)
                // Longer than the pause before a closed alert shows again.
                settle()
                XCTAssertTrue(alert.appears(timeout: 10), "the question is still there after the text size changed")
            }
            alert.buttons[answer].tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5), answer)
            XCTAssertTrue(record.appears(timeout: 10), "the camera isn't ready, \(answer)")
            XCTAssertTrue(waitUntil(timeout: .seconds(5)) { record.isEnabled }, "the camera isn't ready, \(answer)")
            if keeps {
                XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 10), "the kept video isn't in Last Photo")
            } else {
                settle()
                XCTAssertFalse(app.buttons["Last Photo"].exists, "a deleted video is in Last Photo")
            }
            app.terminate()
            XCTAssertEqual(scanTheContainer(), [], answer)
        }
    }

    /// While a video is signed and saved, only the spinner in the shutter's ring shows it (the maintainer's
    /// decision of 2026-12-30): it is drawn in the middle of the ring, also at the largest text size and in
    /// Night Mode, and VoiceOver reads the button's words. Several pictures are joined, since parts of the turning
    /// spinner are faint in each. Needs the running app: the system draws the spinner. The words of
    /// each step are unit tested (`VideoControlsTests`).
    @MainActor
    func testTheSavingSpinnerIsInTheMiddleOfTheShutter() throws {
        let runs = [
            ("normal", []), ("largest text", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]),
            ("Night Mode", ["-NopeSettings.isNightModeOn", "YES"]),
        ]
        for (name, arguments) in runs {
            let app = launch("manual", extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedSlowSave"] + arguments)
            let mode = app.buttons["cameraModeButton"]
            XCTAssertTrue(mode.appears(timeout: 20), name)
            mode.tap()
            let record = app.buttons["Record"]
            XCTAssertTrue(record.appears(timeout: 10), name)
            record.tap()
            let stop = app.buttons["Stop Recording"]
            XCTAssertTrue(stop.appears(timeout: 5), name)
            stop.tap()
            let signing = app.buttons["Signing video…"]
            XCTAssertTrue(signing.appears(timeout: 5), name)
            XCTAssertEqual(signing.value as? String, "40%", name)
            XCTAssertFalse(app.descendants(matching: .any)["recordingClock"].exists, name)
            XCTAssertFalse(app.staticTexts["Signing video…"].exists || app.progressIndicators.firstMatch.exists, name)
            let offset = try spinnerOffset(app, in: signing.frame, name)
            let text = "\(name): the spinner is \(offset.x), \(offset.y) points from the middle of the ring"
            XCTContext.runActivity(named: text) { _ in }
            // One pixel, as where the shutter's own place falls between two. Without the shift of
            // `ShutterStyle` it was two pixels at three a point and one and a half at two.
            let window = app.windows.firstMatch.frame
            let pixel = window.width / CGFloat(try XCTUnwrap(pictureOfTheDisplay(showing: window.size, isUpsideDown: false)).width)
            XCTAssertLessThanOrEqual(max(abs(offset.x), abs(offset.y)), pixel + 0.01, text)
            XCTAssertTrue(record.appears(timeout: 20), "the camera isn't ready, \(name)")
            app.terminate()
        }
    }

    /// How far the middle of the spinner is from the middle of the shutter's ring, in points, measured in
    /// screenshots.
    @MainActor
    private func spinnerOffset(_ app: XCUIApplication, in frame: CGRect, _ name: String) throws -> CGPoint {
        var brightest: [UInt8] = []
        var side = 0
        var scale: CGFloat = 1
        for _ in 0..<12 {
            if brightest.isEmpty {
                let attachment = XCTAttachment(screenshot: app.screenshot())
                attachment.name = "Saving, \(name)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
            // The window's own display: an open iPhone Duo's app has the dark outer display's picture and frame.
            let window = app.windows.firstMatch.frame
            let image = try XCTUnwrap(pictureOfTheDisplay(showing: window.size, isUpsideDown: false))
            scale = CGFloat(image.width) / window.width
            side = Int((frame.width * scale).rounded())
            let part = try XCTUnwrap(
                image.cropping(
                    to: CGRect(
                        x: (frame.minX * scale).rounded(), y: (frame.minY * scale).rounded(), width: CGFloat(side), height: CGFloat(side))))
            var bytes = [UInt8](repeating: 0, count: side * side)
            let context = try XCTUnwrap(
                CGContext(
                    data: &bytes, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side,
                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.draw(part, in: CGRect(x: 0, y: 0, width: side, height: side))
            brightest = brightest.isEmpty ? bytes : zip(brightest, bytes).map { max($0, $1) }
        }
        let radius = CGFloat(side) / 2
        /// The middle of what is brighter than halfway between the darkest and the brightest, between two
        /// parts of the ring's radius.
        func middle(from inner: CGFloat, to outer: CGFloat) throws -> CGPoint {
            var points: [(x: Int, y: Int, value: Int)] = []
            for y in 0..<side {
                for x in 0..<side {
                    let distance = hypot(CGFloat(x) + 0.5 - radius, CGFloat(y) + 0.5 - radius) / radius
                    if distance >= inner, distance <= outer { points.append((x, y, Int(brightest[y * side + x]))) }
                }
            }
            let low = try XCTUnwrap(points.map(\.value).min())
            let high = try XCTUnwrap(points.map(\.value).max())
            XCTAssertGreaterThan(high - low, 25, "nothing is drawn there, \(name)")
            let bright = points.filter { $0.value > (low + high) / 2 }
            let columns = bright.map(\.x).sorted()
            let rows = bright.map(\.y).sorted()
            return CGPoint(
                x: CGFloat(columns[0] + columns[columns.count - 1] + 1) / 2, y: CGFloat(rows[0] + rows[rows.count - 1] + 1) / 2)
        }
        // The spinner stays clear of the ring at every text size.
        for y in 0..<side {
            for x in 0..<side where (0.55...0.75).contains(hypot(CGFloat(x) + 0.5 - radius, CGFloat(y) + 0.5 - radius) / radius) {
                guard brightest[y * side + x] > 40 else { continue }
                XCTFail("the spinner reaches the ring, \(name)")
                return .zero
            }
        }
        let ring = try middle(from: 0.8, to: 1.02)
        let spinner = try middle(from: 0, to: 0.75)
        return CGPoint(x: (spinner.x - ring.x) / scale, y: (spinner.y - ring.y) / scale)
    }

    /// When an iPhone is turned during a recording, the sound meter, the format, the format line and the
    /// recording's clock are each shown once, in 16:9 and in open gate, whichever way the recording
    /// started: on a 440 × 956 point iPhone the meter and the line of an open gate recording started
    /// upright were beside the picture and on it after the turn (iOS 27.2 Simulator, 2026-12-30). Which
    /// rows are drawn where follows the turn of the running app, which a unit test can't make.
    @MainActor
    func testTheStatusIsShownOnceAfterATurnDuringARecording() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "the iPad's camera has one place for the status")
        defer { XCUIDevice.shared.orientation = .portrait }
        for (format, arguments) in [("16:9", []), ("open gate", ["-NopeSimulatedOpenGate"])] {
            for (start, end) in [(UIDeviceOrientation.portrait, UIDeviceOrientation.landscapeLeft), (.landscapeLeft, .portrait)] {
                let context = "\(format), started \(start == .portrait ? "upright" : "sideways")"
                XCUIDevice.shared.orientation = start
                let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + arguments)
                let mode = app.buttons["cameraModeButton"]
                XCTAssertTrue(mode.appears(timeout: 20), context)
                mode.tap()
                let record = app.buttons["Record"]
                XCTAssertTrue(record.appears(timeout: 10), context)
                record.tap()
                XCTAssertTrue(app.buttons["Stop Recording"].appears(timeout: 10), context)
                XCUIDevice.shared.orientation = end
                settle()
                for identifier in ["soundMeter", "videoFormatLine", "videoFormatStatus", "recordingClock"] {
                    let shown = app.descendants(matching: .any).matching(identifier: identifier)
                    /// The elements' frames, one for each place on the screen.
                    func places() -> [CGRect] {
                        shown.allElementsBoundByIndex.map(\.frame).filter { !$0.isEmpty }.reduce(into: []) { found, frame in
                            if !found.contains(where: { $0.intersects(frame) }) { found.append(frame) }
                        }
                    }
                    XCTAssertTrue(waitUntil(timeout: .seconds(5)) { places().count == 1 }, "\(context): \(identifier) at \(places())")
                }
                app.terminate()
            }
        }
    }

    /// When an open gate recording ends at another text size than it began at, in the camera's other
    /// arrangement, the picture and the shutter stand where they did before it once the size is back,
    /// with the iPhone upright and held sideways. The places held for a recording were let go only by
    /// the arrangement that held them, so they stayed held and were used for the other way of holding
    /// the iPhone too. The arrangement follows the text size of the running app, which a unit test
    /// can't change during a recording.
    @MainActor
    func testARecordingThatEndsAtAnotherTextSizeLeavesTheCameraInPlace() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "only an iPhone's camera holds places for a recording")
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .portrait
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedOpenGate", "-NopeSimulatedTextSizes"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        mode.tap()
        let record = app.buttons["Record"], stop = app.buttons["Stop Recording"]
        XCTAssertTrue(record.appears(timeout: 10))

        /// The picture's and the shutter's frames with the iPhone upright and held sideways.
        func places() -> [CGRect] {
            [UIDeviceOrientation.landscapeLeft, .portrait].flatMap { orientation in
                XCUIDevice.shared.orientation = orientation
                settle()
                let picture = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'camera.layout'")).firstMatch
                return [picture.frame, record.frame]
            }
        }
        /// Changes the running app's text size (`SimulatedTextSize`).
        func change(to size: String) {
            let applied = XCTDarwinNotificationExpectation(notificationName: "com.photivra.nope.debug.simulatedTextSizeApplied")
            notify_post("com.photivra.nope.debug.simulatedTextSize." + size)
            XCTAssertEqual(XCTWaiter().wait(for: [applied], timeout: 10), .completed, "the app didn't change to \(size)")
            settle()
        }

        let before = places()
        record.tap()
        XCTAssertTrue(stop.appears(timeout: 10))
        settle()
        change(to: "AccessibilityXXXL")
        XCTAssertTrue(stop.appears(timeout: 10))
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
        change(to: "L")
        let after = places()
        for (index, name) in ["picture, sideways", "shutter, sideways", "picture, upright", "shutter, upright"].enumerated() {
            for (old, new) in [
                (before[index].minX, after[index].minX), (before[index].minY, after[index].minY),
                (before[index].width, after[index].width), (before[index].height, after[index].height),
            ] {
                XCTAssertEqual(new, old, accuracy: 0.5, "\(name): \(after[index]), before the recording \(before[index])")
            }
        }
    }

    /// A video wider than a photo is as wide as the screen on an iPhone, upright and held sideways, with
    /// the format, the sound meter, the format line and the lens row on it (issue #439; the maintainer's
    /// decision of 2026-12-29). The size and what lies on the picture's end are unit tested
    /// (`VideoPictureFrameTests`); this checks that the camera lays the picture and its rows out that way,
    /// which needs the running app.
    @MainActor
    func testAWideVideoIsAsWideAsTheScreen() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "the iPad's camera keeps the picture beside its column")
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        mode.tap()
        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 10))

        let window = app.windows.firstMatch.frame
        let area = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'camera.layout'")).firstMatch
        /// An element's frame, by its identifier.
        func frame(_ identifier: String) -> CGRect {
            app.descendants(matching: .any)[identifier].firstMatch.frame
        }
        /// Taps an element 3 points above the middle of its lower edge.
        func tapNearLowerEdge(_ element: XCUIElement) {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: -3)).tap()
        }
        /// Whether an element's middle lies on the picture.
        func isOnThePicture(_ identifier: String) -> Bool {
            let frame = frame(identifier)
            return !frame.isEmpty && area.frame.contains(CGPoint(x: frame.midX, y: frame.midY))
        }

        // With the controls in a strip beside the picture, as on the closed iPhone Duo, the video has
        // its own shape in all the space beside the strip: as wide as that space or as tall as the
        // window, whichever it reaches first (362 x 644 of 382 x 678 measured, inside the safe area).
        // The record button is beside it, never on it. The stacked layout's rows are not there.
        if record.frame.minX >= area.frame.maxX - 0.5 {
            let besideStrip = record.frame.minX - window.minX
            let fillsTheSpace = {
                area.frame.width >= besideStrip * 0.87 || area.frame.height >= window.height * 0.87
            }
            XCTAssertTrue(waitUntil(timeout: .seconds(10)) { fillsTheSpace() }, "\(area.frame) in \(window), the record button \(record.frame)")
            XCTAssertEqual(area.frame.height / area.frame.width, 16.0 / 9.0, accuracy: 0.02)
            XCTAssertGreaterThanOrEqual(record.frame.width, 44.5, "the record button is too small: \(record.frame)")
            XCTAssertLessThanOrEqual(record.frame.maxX, window.maxX, "the record button leaves the screen")
            XCTAssertTrue(record.isHittable)
            try app.performCompleteAccessibilityAudit { _ in false }
            return
        }

        // Upright: the screen's width, or on an iPhone with a Home button as much of it as leaves the
        // smallest record button its row under the picture (0.88 of it), in the video's 16:9 shape.
        // On a lower screen, such as the closed iPhone Duo's, it is narrower still, but only where the record
        // button is already at its smallest and the picture ends right above it (6 points measured).
        let hasItsWidth = {
            area.frame.width >= window.width * 0.87
                || (record.frame.width <= 45.5 && area.frame.maxY >= record.frame.minY - 8)
        }
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { hasItsWidth() }, "\(area.frame) in \(window), the record button \(record.frame)")
        // The record button is smaller where the picture needs the room, and never under 45 points.
        XCTAssertGreaterThanOrEqual(record.frame.width, 44.5, "the record button is too small: \(record.frame)")
        XCTAssertEqual(record.frame.width, record.frame.height, accuracy: 0.5)
        // The record button is never on the picture (the maintainer's decision of 2026-12-29).
        XCTAssertGreaterThanOrEqual(record.frame.minY, area.frame.maxY - 0.5, "the record button lies on the picture")
        XCTAssertLessThanOrEqual(record.frame.maxY, window.maxY, "the record button leaves the screen")
        XCTAssertEqual(area.frame.height / area.frame.width, 16.0 / 9.0, accuracy: 0.02)
        for identifier in ["videoFormatStatus", "soundMeter", "videoFormatLine"] {
            XCTAssertTrue(isOnThePicture(identifier), "\(identifier) is not on the picture: \(frame(identifier))")
            XCTAssertLessThan(frame(identifier).midY, area.frame.midY, "\(identifier) is not at the picture's top")
        }
        XCTAssertFalse(frame("soundMeter").intersects(frame("videoFormatLine")), "the line covers the meter")
        // The lens row lies on the picture's end and takes touches there.
        XCTAssertTrue(area.frame.intersects(mode.frame), "the lens row is not on the picture: \(mode.frame)")
        XCTAssertTrue(mode.isHittable)
        try app.performCompleteAccessibilityAudit { _ in false }

        // Near its lower edge, which lies in the safe area's inset on an iPhone with a Home indicator:
        // the whole button takes the tap, not only its part inside the safe area.
        let meterTop = frame("soundMeter").minY
        let lineTop = frame("videoFormatLine").minY
        tapNearLowerEdge(record)
        XCTAssertTrue(app.buttons["Stop Recording"].appears(timeout: 5))
        // The format's name can take two lines beside REC, and the rows under it stay where they were.
        settle()
        XCTAssertEqual(frame("soundMeter").minY, meterTop, accuracy: 0.5, "the meter moved when the recording started")
        XCTAssertEqual(frame("videoFormatLine").minY, lineTop, accuracy: 0.5, "the format line moved when the recording started")
        let upright = area.frame
        // The iPhone Duo Simulator's outer display doesn't pass the turn to the app; the turned
        // layout is checked on a device there (docs/TESTING.md, "iPhone Duo").
        let turns: [UIDeviceOrientation] = isIPhoneDuoSimulator ? [] : [.landscapeLeft, .landscapeRight]
        for orientation in turns {
            XCUIDevice.shared.orientation = orientation
            settle()
            // The camera screen stays upright, so the picture keeps its frame: the screen's height as held.
            XCTAssertEqual(area.frame.width, upright.width, accuracy: 1, "\(orientation.rawValue)")
            XCTAssertEqual(area.frame.height, upright.height, accuracy: 1, "\(orientation.rawValue)")
            XCTAssertGreaterThanOrEqual(
                app.buttons["Stop Recording"].frame.minY, area.frame.maxY - 0.5, "the button lies on the picture, \(orientation.rawValue)")
            XCTAssertTrue(waitUntil(timeout: .seconds(10)) { isOnThePicture("recordingClock") }, "REC, \(orientation.rawValue)")
            for identifier in ["videoFormatStatus", "soundMeter", "videoFormatLine"] {
                XCTAssertTrue(isOnThePicture(identifier), "\(identifier), \(orientation.rawValue): \(frame(identifier))")
            }
            // The size, the frame rate and the time left are beside the meter (issue #425).
            XCTAssertFalse(
                frame("soundMeter").intersects(frame("videoFormatLine")), "the line covers the meter, \(orientation.rawValue)")
            // The format is at the picture's top as held, and the meter and the line are there with
            // it (the maintainer's decision of 2027-01-02), not at its lower edge.
            let formatIsLeft = frame("videoFormatStatus").midX < area.frame.midX
            for identifier in ["soundMeter", "videoFormatLine"] {
                XCTAssertEqual(
                    frame(identifier).midX < area.frame.midX, formatIsLeft, "\(identifier) is at the lower edge, \(orientation.rawValue)")
            }
        }
        tapNearLowerEdge(app.buttons["Stop Recording"])
        XCTAssertTrue(record.appears(timeout: 10))
    }

    /// On an iPad held upright a 16:9 video has the whole height beside the column of controls, with the
    /// format, the sound meter and the format line on it, and the record button beside it (the maintainer's
    /// decision of 2027-01-02). The rule is unit tested (`VideoPictureFrameTests`,
    /// `aColumnVideoKeepsNoRoomWhereItWouldBeSmaller`); this checks that the camera lays the picture and
    /// its status out that way, which needs the running app.
    @MainActor
    func testAnUprightVideoHasTheColumnsWholeHeight() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom != .pad, "the column beside an upright video is an iPad's")
        XCUIDevice.shared.orientation = .portrait
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        mode.tap()
        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 10))
        let window = app.windows.firstMatch.frame
        try XCTSkipIf(window.height <= window.width, "the window isn't upright")
        let area = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'camera.layout'")).firstMatch
        /// An element's frame, by its identifier.
        func frame(_ identifier: String) -> CGRect {
            app.descendants(matching: .any)[identifier].firstMatch.frame
        }
        // The height the camera has: the window's, less 32 points above the picture and 25 under it
        // (57 measured on four iPads, iOS 27.2 Simulator). With the rows above and under the picture it
        // was 169 points or more short of the window, so 60 tells the two apart on every iPad.
        XCTAssertTrue(
            waitUntil(timeout: .seconds(10)) { area.frame.height >= window.height - 60 }, "\(area.frame) in \(window)")
        XCTAssertEqual(area.frame.height / area.frame.width, 16.0 / 9.0, accuracy: 0.02)
        XCTAssertLessThanOrEqual(area.frame.maxY, window.maxY, "the picture leaves the window")
        XCTAssertGreaterThanOrEqual(area.frame.minY, window.minY, "the picture leaves the window")
        // The column with the record button stays beside the picture.
        XCTAssertGreaterThanOrEqual(record.frame.minX, area.frame.maxX - 0.5, "the record button lies on the picture")
        for identifier in ["videoFormatStatus", "soundMeter", "videoFormatLine"] {
            let part = frame(identifier)
            XCTAssertTrue(
                !part.isEmpty && area.frame.contains(CGPoint(x: part.midX, y: part.midY)),
                "\(identifier) is not on the picture: \(part)")
        }
        XCTAssertFalse(frame("soundMeter").intersects(frame("videoFormatLine")), "the line covers the meter")
        try audit(app, checksDynamicType: false, checksContrast: false)
        // Nothing moves when a recording starts.
        let meterTop = frame("soundMeter").minY
        let picture = area.frame
        record.tap()
        XCTAssertTrue(app.buttons["Stop Recording"].appears(timeout: 5))
        settle()
        XCTAssertEqual(area.frame.height, picture.height, accuracy: 0.5, "the picture changed size when the recording started")
        XCTAssertEqual(frame("soundMeter").minY, meterTop, accuracy: 0.5, "the meter moved when the recording started")
        app.buttons["Stop Recording"].tap()
        XCTAssertTrue(record.appears(timeout: 10))
    }

    /// Turning the iPhone moves neither the picture nor the shutter, the lens row's buttons or Last Photo:
    /// in Photo, 16:9 and open gate video, and whichever way it was held at the start (the maintainer's
    /// decision of 2027-01-02). A UI test, because only the running app is turned; the places themselves
    /// are unit tested (`VideoPictureFrameTests`).
    @MainActor
    func testNothingMovesWhenTheIPhoneIsTurned() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "the iPad's window turns for real")
        try XCTSkipIf(isIPhoneDuoSimulator, "the iPhone Duo Simulator doesn't pass the turn to the app")
        defer { XCUIDevice.shared.orientation = .portrait }
        let cases: [(name: String, isVideo: Bool, arguments: [String])] = [
            ("Photo", false, []), ("16:9", true, []), ("open gate", true, ["-NopeSimulatedOpenGate"]),
        ]
        for (name, isVideo, arguments) in cases {
            for start in [UIDeviceOrientation.portrait, .landscapeLeft] {
                let context = "\(name), started \(start == .portrait ? "upright" : "sideways")"
                XCUIDevice.shared.orientation = start
                let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + arguments)
                let mode = app.buttons["cameraModeButton"]
                XCTAssertTrue(mode.appears(timeout: 20), context)
                if isVideo { mode.tap() }
                let shutter = app.buttons[isVideo ? "Record" : "Take Photo"]
                XCTAssertTrue(shutter.appears(timeout: 10), context)
                settle()
                let picture = app.otherElements["Viewfinder"].firstMatch
                // The change to Video moves the picture calmly to its place, longer than `settle()` on a slow
                // Mac: read there, it was 23 points short of it (open gate, GitHub's iPhone 18 Pro).
                var last = CGRect.null
                XCTAssertTrue(
                    waitUntil(timeout: .seconds(15)) {
                        let before = last
                        last = picture.frame
                        settle()
                        return before == last && picture.frame == last
                    }, "the picture doesn't come to rest, \(context)")
                let places = [picture.frame, shutter.frame, mode.frame]
                for turned in [UIDeviceOrientation.landscapeRight, .portrait, .landscapeLeft] {
                    XCUIDevice.shared.orientation = turned
                    settle()
                    for (part, place) in zip([("the picture", picture), ("the shutter", shutter), ("the lens row", mode)], places) {
                        let frame = part.1.frame
                        XCTAssertEqual(frame.midX, place.midX, accuracy: 1, "\(part.0), \(context), \(turned.rawValue): \(place) to \(frame)")
                        XCTAssertEqual(frame.midY, place.midY, accuracy: 1, "\(part.0), \(context), \(turned.rawValue): \(place) to \(frame)")
                    }
                }
                app.terminate()
            }
        }
    }

    /// Save To asks for drives only from its button, then lists the drive; with it chosen, the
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
        XCTAssertTrue(app.descendants(matching: .any)["settings.video.format.appleLogProRes"].appears(timeout: 5))
        app.backButton.tap()

        // Save To is a row of the Settings list, under Format.
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        let recordTo = settingsElement(app, "settings.video.recordTo")
        recordTo.tap()
        let find = app.buttons["settings.video.recordTo.findDrives"]
        XCTAssertTrue(find.appears(timeout: 5))
        find.tap()
        let drive = app.buttons["T7 Drive"]
        XCTAssertTrue(drive.appears(timeout: 5))
        drive.tap()
        XCTAssertTrue(find.waitForNonExistence(timeout: 5))
        // Beside the iPad's popover the audit reports the camera's cut text with no element, as
        // `isTextCutByAPopover` documents. Asked before the audit: a query from inside its handler can
        // make it time out.
        let besideAPopover = app.popovers.firstMatch.exists
        try app.performCompleteAccessibilityAudit { issue in
            besideAPopover && issue.auditType == .elementDetection && issue.element == nil
        }
        // Back to the Settings list, which has Done.
        app.backButton.tap()
        XCTAssertTrue(recordTo.appears(timeout: 5))
        app.buttons["Done"].tap()

        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 5))
        assertFormatLine(line, "Drive · 4K · 30 fps")
        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        let recordingLine = app.descendants(matching: .any)["videoFormatLine"].firstMatch
        XCTAssertTrue(plainSpaces(recordingLine.label).hasPrefix("Recording to T7 Drive · "))
        try app.performCompleteAccessibilityAudit { _ in false }
        stop.tap()
        XCTAssertTrue(record.appears(timeout: 10))
        // The recording is on the drive, and nothing of it stays on the device (issue #135).
        XCTAssertEqual(scanTheContainer(), [])
    }

    /// Mark Good Take, wired end to end (issue #22): with Clip Names on, a video saved to the drive offers
    /// it, and the banner then says that the file was renamed. The words, the names and the renaming are
    /// unit tested (`ExternalDriveTextTests`, `GoodTakeTests`, `ClipNameTests`).
    @MainActor
    func testAGoodTakeIsMarkedOnADrive() throws {
        let app = launch(
            "manual",
            extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedDrive"]
                + Self.settingsPageArguments("settings.video", row: "settings.video.clipNames"))
        XCTAssertTrue(app.navigationBars["Video"].appears(timeout: 20))
        let clipNames = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Clip Names")).firstMatch
        scrollSettings(app, to: clipNames)
        flipSwitch(clipNames)
        // The rows of a name open under the switch, on iPad below the popover's lower edge.
        let take = app.steppers.matching(NSPredicate(format: "label CONTAINS %@", "Take")).firstMatch
        scrollSettings(app, to: take)
        XCTAssertTrue(take.appears(timeout: 5))
        app.navigationBars["Video"].buttons["BackButton"].tap()

        let recordTo = settingsElement(app, "settings.video.recordTo")
        recordTo.tap()
        let find = app.buttons["settings.video.recordTo.findDrives"]
        XCTAssertTrue(find.appears(timeout: 5))
        find.tap()
        let drive = app.buttons["T7 Drive"]
        XCTAssertTrue(drive.appears(timeout: 5))
        drive.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(recordTo.appears(timeout: 5))
        app.buttons["Done"].tap()

        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 10))
        mode.tap()
        let record = app.buttons["Record"]
        XCTAssertTrue(record.appears(timeout: 10))
        record.tap()
        let stop = app.buttons["Stop Recording"]
        XCTAssertTrue(stop.appears(timeout: 5))
        stop.tap()
        let mark = app.buttons["recordingBanner.markGoodTake"]
        XCTAssertTrue(mark.appears(timeout: 10))
        XCTAssertEqual(mark.label, "Mark Good Take")
        try audit(app)
        mark.tap()
        XCTAssertTrue(
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Good Take Marked")).firstMatch
                .appears(timeout: 5))
        XCTAssertTrue(mark.waitForNonExistence(timeout: 5), "a marked take has no button")
    }

    /// Settings › Save To, wired end to end (issue #251): the page asks for access, the drive is
    /// chosen, and the photo taken next is on it, so its viewer names the drive and has no Open in Photos.
    /// The words and the saving are unit tested (`PhotoDriveTextTests`, `PhotoDriveTests`).
    @MainActor
    func testPhotosAreSavedToADrive() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedDrive"])
        openSettings(app)
        let row = app.descendants(matching: .any)["settings.savePhotosTo"].firstMatch
        scrollUntilHittable(app, row)
        row.tap()
        let find = app.buttons["settings.savePhotosTo.findDrives"]
        XCTAssertTrue(find.appears(timeout: 5))
        find.tap()
        let drive = app.buttons["T7 Drive"]
        XCTAssertTrue(drive.appears(timeout: 5))
        drive.tap()
        XCTAssertTrue(find.waitForNonExistence(timeout: 5))
        try audit(app)
        app.backButton.tap()
        app.buttons["Done"].tap()

        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["warningChip.photoDrive"].exists)
        let format = app.buttons["Photo Format"]
        XCTAssertTrue(format.appears(timeout: 5))
        XCTAssertTrue((format.value as? String ?? "").contains("Drive, T7 Drive"), "\(String(describing: format.value))")
        try audit(app)
        shutter.tap()
        let lastPhoto = app.buttons["Last Photo"]
        XCTAssertTrue(lastPhoto.appears(timeout: 15))
        settle()
        lastPhoto.tap()
        XCTAssertTrue(app.descendants(matching: .any)["ViewerPhoto"].appears(timeout: 10), "a tap opens the viewer, not Photos")
        XCTAssertFalse(app.buttons["Open in Photos"].exists)
        let details = app.buttons["Photo Details"]
        XCTAssertTrue(details.appears(timeout: 5))
        XCTAssertTrue((details.value as? String ?? "").contains("On T7 Drive"), "\(String(describing: details.value))")
        try audit(app)
        // Nothing of the photo stays on the device outside the simulated drive (issue #135).
        XCTAssertEqual(scanTheContainer(), [])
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
        try audit(app)
        settle()
        lastPhoto.tap()

        let frame = app.descendants(matching: .any)["ViewerPhoto"]
        XCTAssertTrue(frame.appears(timeout: 10), "the viewer didn't open")
        settle()
        XCTAssertEqual(frame.label, "Video")
        let value = frame.value as? String ?? ""
        XCTAssertTrue(value.contains("Play it in Photos."), value)
        XCTAssertFalse(app.buttons["Share"].exists, "a video is never shared from the app")
        try audit(app)

        app.buttons["Video Details"].tap()
        XCTAssertTrue(app.navigationBars["What's in This Video"].appears(timeout: 10))
        // On iPad the Dynamic Type finding on the note under Sound is set aside too:
        // `testVideoDetailsTextsGrowAtEveryTextSize` measures that text instead.
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        // On a closed iPhone Duo the one on the heading "Picture", which this test measures at its end.
        let isOpenDuo = Self.isOpenDuo(displays: XCUIScreen.screens.count, window: app.windows.firstMatch.frame.size)
        try audit(app, alsoIgnoring: {
            self.isSetAsideInVideoDetails($0)
                || (isPad && Self.isMeasuredVideoNoteFinding($0, on: Self.measuredVideoMicrophoneText))
                || Self.isApprovedPictureHeadingFinding(
                    $0.auditType, label: $0.currentElement?.label, isOpenDuo: isOpenDuo,
                    showsVideoDetails: app.navigationBars["What's in This Video"].exists)
        })
        let everyTag = app.descendants(matching: .any)["VideoDetails.everyTag"].firstMatch
        scrollSheet(app, to: everyTag)
        XCTAssertTrue(everyTag.isHittable)
        // After the scroll the text size is checked at the largest size and measured instead
        // (`testVideoDetailsAtTheLargestTextSize`, `testVideoDetailsTextsGrowAtEveryTextSize`;
        // docs/TESTING.md, "The text size in What's in This Video").
        // The rows scrolled under the navigation bar are blurred by the system, and where the scroll
        // stops differs between runs: the audit is told that it follows a scroll.
        try audit(app, afterScrolling: true, checksDynamicType: false)
        everyTag.tap()
        XCTAssertTrue(app.navigationBars["Every Tag"].appears(timeout: 5))
        try audit(app)
        if isOpenDuo == false { assertThePictureHeadingGrows() }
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

    /// Quick Start has its page about video where the camera offers Video; its link opens Settings ›
    /// Video. The pages and their order are unit tested (`GuideTests`).
    @MainActor
    func testQuickStartHasAPageAboutVideo() throws {
        // Of the simulated cameras only this one has Video; it has no first-run screen.
        let app = launch("manual", extraArguments: Self.guideCard + ["-NopeSimulatedVideo"])
        XCTAssertTrue(guideCard(app).appears(timeout: 20), "no invitation card")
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

    /// Records a short simulated video and opens What's in This Video from the viewer.
    ///
    /// - Parameter extraArguments: More launch arguments, such as a text size.
    /// - Returns: The app, with the sheet open at its top.
    @MainActor
    func launchOnVideoDetails(extraArguments: [String]) -> XCUIApplication {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + extraArguments)
        let mode = app.buttons["cameraModeButton"]
        XCTAssertTrue(mode.appears(timeout: 20))
        // At the accessibility sizes the camera's controls are a list that scrolls.
        for _ in 0..<12 where !mode.isHittable { app.swipeUp() }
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
        settle()
        lastPhoto.tap()
        XCTAssertTrue(app.descendants(matching: .any)["ViewerPhoto"].appears(timeout: 10), "the viewer didn't open")
        settle()
        let details = app.buttons["Video Details"]
        for _ in 0..<12 where !details.isHittable { app.swipeUp() }
        details.tap()
        XCTAssertTrue(app.navigationBars["What's in This Video"].appears(timeout: 10))
        settle()
        return app
    }

    /// A text of What's in This Video, placed in the whole sheet: where its top is below the first
    /// position's, so two rows that say the same are told apart, and which parts of it have been in
    /// view in an audited position.
    private struct SheetText {
        /// What it says.
        let label: String

        /// Its top, in points from the window's top with the sheet at its top.
        let top: CGFloat

        /// Its height in points.
        let height: CGFloat

        /// The parts in view so far, from its top.
        var seen: [ClosedRange<CGFloat>] = []

        /// Whether it was in view whole, at once or, for a text taller than the sheet's visible
        /// part, a part at a time with nothing left out.
        ///
        /// - Parameter visibleHeight: The height of the visible part.
        func wasSeen(visibleHeight: CGFloat) -> Bool {
            if height <= visibleHeight { return seen.contains { $0.lowerBound <= 1 && $0.upperBound >= height - 1 } }
            var reached: CGFloat = 1
            for part in seen.sorted(by: { $0.lowerBound < $1.lowerBound }) where part.lowerBound <= reached {
                reached = max(reached, part.upperBound)
            }
            return reached >= height - 1
        }
    }

    /// The texts in What's in This Video's list now, with their frames, read in one snapshot.
    ///
    /// - Parameter list: The sheet's list.
    /// - Returns: Every text the list has loaded, on screen or not.
    @MainActor
    private func sheetTexts(_ list: XCUIElement) throws -> [(label: String, frame: CGRect)] {
        func texts(_ element: any XCUIElementSnapshot) -> [(label: String, frame: CGRect)] {
            let inside = element.children.flatMap(texts)
            guard inside.isEmpty, element.elementType == .staticText, !element.frame.isEmpty else { return inside }
            return [(element.label, element.frame)]
        }
        return try texts(list.snapshot())
    }

    /// Whether a finding on What's in This Video is set aside, and logged: on iPad, a Dynamic Type finding
    /// that names no element, by the rule of the Help pages in the iPad sheet
    /// (``isSetAsideOnAHelpSheet(_:namesElement:isPad:)``; the maintainer's decisions of 2026-12-25;
    /// docs/TESTING.md, "The text size in What's in This Video").
    ///
    /// - Parameter issue: The finding.
    /// - Returns: Whether it is set aside.
    @MainActor
    private func isSetAsideInVideoDetails(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let aside = Self.isSetAsideOnAHelpSheet(issue.auditType, namesElement: issue.element != nil, isPad: isPad)
        if aside { NSLog("Video details: set aside %@ with no element (decision of 2026-12-25)", issue.compactDescription) }
        return aside
    }

    /// What's in This Video at the largest text size, audited from its top to its end, a part of the
    /// sheet at a time. The test keeps every text the list loads, and fails unless each was in view
    /// whole in an audited position; a text taller than the sheet must have been in view part by part.
    ///
    /// Where it stops: at the first position, then just far enough down for the next text, then with the next
    /// text not yet seen under the bar. It doesn't stop with the summary's Length and signing rows
    /// scrolled partly away. There the audit reports "Dynamic Type font sizes are unsupported" and
    /// names no element: at 3 of 51 positions measured, all in that part. The cause isn't known. The
    /// four texts it fits are audited at the first position, where nothing is reported, and measured at
    /// every text size in ``testVideoDetailsTextsGrowAtEveryTextSize()`` (docs/TESTING.md, "The text size
    /// in What's in This Video").
    ///
    /// The first position is 50 points down on iPhone. At the top, and up to 40 points down, the audit
    /// reports the same kind of finding, again without an element, while the heading "Picture" is cut by
    /// the screen's lower edge. The cause isn't known either.
    ///
    /// The audit changes the text size and back, and the list then stands higher up than before, so
    /// each position is reached from the top of the sheet opened again, before every round.
    ///
    /// On iPad a Dynamic Type finding that names no element is set aside
    /// (``isSetAsideInVideoDetails(_:)``). Any finding on an element still fails, and so does every one on iPhone.
    @MainActor
    func testVideoDetailsAtTheLargestTextSize() throws {
        // A format whose name takes two lines, so the title, the summary and the heading "Picture" are in view
        // whole together at the first position.
        let app = launchOnVideoDetails(extraArguments: Self.largestTextSize + ["-NopeSimulatedProRes422"])
        let summary = app.collectionViews.containing(.any, identifier: "VideoDetails.summary").firstMatch
        XCTAssertTrue(summary.appears(timeout: 5))
        let name = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Apple Log'")).firstMatch.label
        // The label goes on with the lens and the time, after a comma.
        XCTAssertTrue(plainSpaces(name).hasPrefix("Apple Log · ProRes 422, "), "not a name of two lines: \(name)")
        // The list by its place among the lists, since the summary that names it scrolls away.
        let index = app.collectionViews.allElementsBoundByIndex.firstIndex { $0.frame == summary.frame }
        let list = app.collectionViews.element(boundBy: try XCTUnwrap(index, "the sheet's list"))
        let visible = visibleSettingsFrame(list.frame, in: app)
        let origin = app.coordinate(withNormalizedOffset: .zero)

        var known: [SheetText] = []
        var onScreen: [(label: String, frame: CGRect)] = []
        // How far the list is scrolled from its top, from the texts two readings share.
        var offset: CGFloat = 0
        func read() throws {
            let now = try sheetTexts(list)
            func once(_ texts: [(label: String, frame: CGRect)], _ label: String) -> CGRect? {
                let same = texts.filter { $0.label == label }
                return same.count == 1 ? same[0].frame : nil
            }
            if !onScreen.isEmpty {
                let moves = now.compactMap { text in
                    once(now, text.label).flatMap { new in once(onScreen, text.label).map { $0.minY - new.minY } }
                }
                offset += try XCTUnwrap(moves.sorted().dropFirst(moves.count / 2).first, "no text in common with the last reading")
            }
            onScreen = now
            for (label, frame) in now where !known.contains(where: { $0.label == label && abs($0.top - frame.minY - offset) < 30 }) {
                known.append(SheetText(label: label, top: frame.minY + offset, height: frame.height))
            }
        }
        // Drags the list by up to under half its height, held at the end so that it doesn't glide on.
        func drag(_ points: CGFloat) throws {
            let length = min(max(points, -visible.height * 0.45), visible.height * 0.45)
            let start = CGVector(dx: visible.midX, dy: visible.midY + length / 2)
            // The first ten points are the system's to tell a drag from a tap.
            let end = CGVector(dx: visible.midX, dy: visible.midY - length / 2 - (length < 0 ? -10 : 10))
            origin.withOffset(start).press(
                forDuration: 0.05, thenDragTo: origin.withOffset(end), withVelocity: .slow, thenHoldForDuration: 0.3)
            settle()
            try read()
        }
        // Opens the sheet again and scrolls it to a place, or to its end when that comes first.
        func place(_ target: CGFloat) throws {
            app.buttons["Done"].firstMatch.tap()
            let details = app.buttons["Video Details"]
            XCTAssertTrue(details.appears(timeout: 10))
            settle()
            details.tap()
            XCTAssertTrue(app.navigationBars["What's in This Video"].appears(timeout: 10))
            settle()
            onScreen = []
            offset = 0
            try read()
            var unmoved = 0
            while abs(target - offset) > 12 && unmoved < 2 {
                let before = offset
                try drag(target - offset)
                unmoved = abs(offset - before) < 2 ? unmoved + 1 : 0
            }
        }

        // On iPhone 50 points down: nearer the top the heading "Picture" is cut by the lower edge.
        var target: CGFloat = isPad ? 0 : 50
        var position = 0
        while true {
            position += 1
            guard position <= 40 else { return XCTFail("the sheet's end wasn't reached in 40 positions") }
            try place(target)
            for (label, frame) in onScreen {
                let part = frame.intersection(CGRect(x: frame.minX, y: visible.minY, width: frame.width, height: visible.height))
                guard !part.isNull, part.height > 0,
                    let text = known.firstIndex(where: { $0.label == label && abs($0.top - frame.minY - offset) < 30 })
                else { continue }
                known[text].seen.append((part.minY - frame.minY)...(part.maxY - frame.minY))
            }
            NSLog("Video details position %d: scrolled %.0f of %.0f points", position, offset, target)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "What's in This Video, position \(position)"
            shot.lifetime = .keepAlways
            add(shot)
            let atTarget = target
            try audit(app, alsoIgnoring: { self.isSetAsideInVideoDetails($0) }, beforeAnotherRound: {
                do { try place(atTarget) } catch { XCTFail("the sheet couldn't be scrolled back: \(error)") }
            })

            // The next text down that wasn't in view whole, or the end.
            func next() -> SheetText? {
                known.filter { !$0.wasSeen(visibleHeight: visible.height) }.min { $0.top < $1.top }
            }
            if next() == nil {
                // Every text loaded so far was seen: a drag shows whether the list goes on.
                try place(target)
                let before = offset
                try drag(visible.height * 0.45)
                if next() == nil && offset - before < 2 { break }
            }
            guard let text = next() else { continue }
            let reached = text.seen.map(\.upperBound).max() ?? 0
            let earlier = target
            if position == 1 {
                target = text.top + text.height + 20 - visible.maxY
            } else if text.height > visible.height, reached > 0 {
                // The rest of a text taller than the sheet, with a line of what was seen.
                target = text.top + reached - 60 - visible.minY
            } else {
                target = text.top - 12 - visible.minY
            }
            guard abs(target - earlier) > 1 else { return XCTFail("\"\(text.label)\" can't be brought into view whole") }
        }
        let missed = known.filter { !$0.wasSeen(visibleHeight: visible.height) }.map(\.label)
        XCTAssertEqual(missed, [], "never in view whole in an audited position")
        XCTAssertTrue(app.descendants(matching: .any)["VideoDetails.openInPhotos"].firstMatch.isHittable, "the sheet's end wasn't reached")
        NSLog("Video details: %d texts in view whole in %d positions, %d of them taller than the sheet's %.0f points", known.count,
            position, known.count { $0.height > visible.height }, visible.height)
    }

    /// The two texts under Content Credentials in What's in This Video that the audit reported, once
    /// scrolled into view, as "Dynamic Type font sizes are partially unsupported".
    static let measuredVideoDetailsTexts = ["Not signed", "Signing is off in Settings"]

    /// The four texts of the summary at the sheet's top that the audit's findings with no element fit
    /// (``testVideoDetailsAtTheLargestTextSize()``): a name and what matches it.
    static let measuredVideoSummaryTexts: [(name: String, predicate: String)] = [
        ("Length", "label == 'Length'"), ("Length's value", "label MATCHES '[0-9]+:[0-9][0-9]'"),
        ("the summary's Not signed", "label == 'Not signed'"),
        ("the summary's Signing is off in Settings", "label == 'Signing is off in Settings'"),
    ]

    /// The start of the text under Processing in What's in This Video, the longest one of a video in
    /// Apple Log. On iPad the audit reported it at the default size, where its row is near the sheet's
    /// lower edge, as "Dynamic Type font sizes are partially unsupported".
    static let measuredVideoProcessingText = "Apple Log keeps more light and color"

    /// The start of the note under Sound in What's in This Video. On iPad one audit of three reported it
    /// at the default size as "Dynamic Type font sizes are partially unsupported".
    static let measuredVideoMicrophoneText = "Only the kind of microphone is shown here."

    /// Each of ``measuredVideoDetailsTexts`` and ``measuredVideoSummaryTexts``, and the texts that start
    /// with ``measuredVideoMicrophoneText`` and ``measuredVideoProcessingText``, is larger at every one of the nine text sizes than at the
    /// size before, and stays inside the window (docs/TESTING.md, "The text size in What's in This
    /// Video"). The text under Processing is also as high as all its lines, so that none is cut.
    @MainActor
    func testVideoDetailsTextsGrowAtEveryTextSize() throws {
        // Every text and size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        var areas: [String: [CGFloat]] = [:]
        try atEveryTextSize { size in
            launchOnVideoDetails(extraArguments: size)
        } measure: { app, category in
            // The summary, with the sheet at its top: the highest element with each text.
            let top = app.collectionViews.containing(.any, identifier: "VideoDetails.summary").firstMatch
            XCTAssertTrue(top.exists, category)
            for (name, predicate) in Self.measuredVideoSummaryTexts {
                let frames = top.staticTexts.matching(NSPredicate(format: predicate)).allElementsBoundByIndex.map(\.frame)
                guard let frame = frames.min(by: { $0.minY < $1.minY }) else {
                    XCTFail("\(name) at \(category)")
                    continue
                }
                NSLog("Video details text %@: %@ %.1f x %.1f", category, name, frame.width, frame.height)
                XCTAssertGreaterThanOrEqual(frame.minX, 0, "\(name) at \(category)")
                XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX, "\(name) at \(category)")
                TextSizeRun.record(name, at: category, frame.size)
                areas[name, default: []].append(frame.width * frame.height)
            }
            // The note under Sound, which comes before Processing: the list makes a row only as it
            // scrolls near.
            let microphone = app.staticTexts.matching(
                NSPredicate(format: "label BEGINSWITH %@", Self.measuredVideoMicrophoneText)).firstMatch
            scrollSheet(app, to: microphone)
            settle()
            XCTAssertTrue(microphone.exists, "the note under Sound at \(category)")
            if microphone.exists {
                let frame = microphone.frame
                NSLog("Video details text %@: %@ %.1f x %.1f", category, "Microphone note", frame.width, frame.height)
                XCTAssertGreaterThanOrEqual(frame.minX, 0, "the note under Sound at \(category)")
                XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX, "the note under Sound at \(category)")
                TextSizeRun.record("microphone note", at: category, frame.size)
                areas[Self.measuredVideoMicrophoneText, default: []].append(frame.width * frame.height)
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "Microphone note \(category)"
                shot.lifetime = .keepAlways
                add(shot)
            }
            // The text under Processing.
            let processing = app.staticTexts.matching(
                NSPredicate(format: "label BEGINSWITH %@", Self.measuredVideoProcessingText)).firstMatch
            scrollSheet(app, to: processing)
            settle()
            XCTAssertTrue(processing.exists, "the text under Processing at \(category)")
            if processing.exists {
                let frame = processing.frame
                NSLog("Video details text %@: %@ %.1f x %.1f", category, "Processing", frame.width, frame.height)
                XCTAssertGreaterThanOrEqual(frame.minX, 0, "the text under Processing at \(category)")
                XCTAssertLessThanOrEqual(
                    frame.maxX, app.windows.firstMatch.frame.maxX, "the text under Processing at \(category)")
                // The frame is the list row's: the text is 20 points from its sides and 15 from its top
                // and bottom. A cut line is a whole one, and rounding is less than half.
                let (whole, textLine) = Self.wholeHeight(
                    of: processing.label, style: .body, size: "UICTContentSizeCategory" + category, width: frame.width - 40)
                NSLog("Video details text %@: Processing needs %.1f, has %.1f, a line is %.1f", category, whole, frame.height - 30, textLine)
                XCTAssertGreaterThan(
                    frame.height - 30, whole - textLine / 2, "the text under Processing is cut off at \(category)")
                TextSizeRun.record("processing", at: category, frame.size)
                areas[Self.measuredVideoProcessingText, default: []].append(frame.width * frame.height)
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "Processing \(category)"
                shot.lifetime = .keepAlways
                add(shot)
            }
            // Every Tag is the row under Content Credentials. The viewer behind the sheet and the
            // summary at the top say "Not signed" too, so only the sheet's list is read, and the
            // lowest element with the text is the one measured.
            let everyTag = app.descendants(matching: .any)["VideoDetails.everyTag"].firstMatch
            scrollSheet(app, to: everyTag)
            settle()
            let list = app.collectionViews.containing(.any, identifier: "VideoDetails.everyTag").firstMatch
            XCTAssertTrue(list.exists, category)
            // By its place among the lists: on a closed iPhone Duo at the largest sizes the row with these texts is
            // over the screen's upper edge once Every Tag is in view, and the other way round.
            let index = app.collectionViews.allElementsBoundByIndex.firstIndex { $0.frame == list.frame }
            let sheet = app.collectionViews.element(boundBy: try XCTUnwrap(index, "the sheet's list"))
            for label in Self.measuredVideoDetailsTexts {
                @MainActor func frames() -> [CGRect] {
                    sheet.staticTexts.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex.map(\.frame)
                }
                for _ in 0..<4 where frames().isEmpty {
                    let middle = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4))
                    middle.press(
                        forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: sheet.frame.height * 0.3)), withVelocity: .slow,
                        thenHoldForDuration: 0.3)
                    settle()
                }
                guard let frame = frames().max(by: { $0.minY < $1.minY }) else {
                    XCTFail("\(label) at \(category)")
                    continue
                }
                NSLog("Video details text %@: %@ %.1f x %.1f", category, label, frame.width, frame.height)
                XCTAssertGreaterThanOrEqual(frame.minX, 0, "\(label) at \(category)")
                XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX, "\(label) at \(category)")
                TextSizeRun.record("\(label), Content Credentials", at: category, frame.size)
                areas[label, default: []].append(frame.width * frame.height)
            }
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Content Credentials \(category)"
            shot.lifetime = .keepAlways
            add(shot)
        }
        let measured = Self.measuredVideoDetailsTexts + Self.measuredVideoSummaryTexts.map(\.name)
            + [Self.measuredVideoMicrophoneText, Self.measuredVideoProcessingText]
        for label in measured {
            let grown = areas[label] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, label)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(label) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }

    /// The texts of the Video page that the audit reported at the default text size as "Dynamic Type
    /// font sizes are partially unsupported", with the row that holds each, from the top down.
    static let measuredVideoTexts: [(name: String, row: String, predicate: String)] = [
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
        try atEveryTextSize { size in
            launchOnSettingsPage("manual", page: "settings.video", title: "Video", extraArguments: ["-NopeSimulatedVideo"] + size)
        } measure: { app, category in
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
                if identifier == "settings.video.sound" {
                    // The audit's finding on this row is set aside (`isMeasuredVideoSwitchFinding`), so
                    // the row is measured whole: a cut line is a whole one, and rounding is less than half.
                    let (whole, textLine) = Self.wholeHeight(
                        of: text.label, style: name == "Sound" ? .body : .footnote, size: "UICTContentSizeCategory" + category,
                        width: frame.width)
                    XCTAssertGreaterThan(frame.height, whole - textLine / 2, "\(name) is cut off at \(category)")
                }
                TextSizeRun.record(name, at: category, frame.size)
                areas[name, default: []].append(frame.width * frame.height)
            }
        }
        for (name, _, _) in Self.measuredVideoTexts {
            let grown = areas[name] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, name)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(name) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }

    /// The texts of the Frame Rate row on Settings, Video, Format, with their text styles, from the top
    /// down. At the default text size the audit reported them as "Dynamic Type font sizes are partially
    /// unsupported".
    static let measuredFrameRateTexts: [(name: String, style: UIFont.TextStyle, predicate: String)] = [
        ("Frame Rate", .body, "label == 'Frame Rate'"),
        ("30 fps", .body, "label == '30 fps'"),
        ("the slow motion line", .footnote, "label BEGINSWITH 'This lens has no rates above 60 fps'"),
    ]

    /// Each of ``measuredFrameRateTexts`` is larger at every one of the nine text sizes than at the size
    /// before, stays inside its row, and is as high as all its lines, so that none is cut. What is compared
    /// is the height of a line: on iPad the page is wider at the accessibility sizes, so a text of two
    /// lines becomes one, and its frame smaller, while its letters grow.
    @MainActor
    func testVideoFrameRateTextsGrowAtEveryTextSize() throws {
        // Every text and size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        var lineHeights: [String: [CGFloat]] = [:]
        try atEveryTextSize { size in
            launchOnSettingsPage("manual", page: "settings.video.format", title: "Format", extraArguments: ["-NopeSimulatedVideo"] + size)
        } measure: { app, category in
            let row = settingsElement(app, "settings.video.frameRate")
            for (name, style, predicate) in Self.measuredFrameRateTexts {
                let text = row.descendants(matching: .staticText).matching(NSPredicate(format: predicate)).firstMatch
                // The list makes a row only as it scrolls near.
                for _ in 0..<12 where !text.exists { app.swipeUp() }
                XCTAssertTrue(text.exists, "\(name) at \(category)")
                guard text.exists else { continue }
                let frame = text.frame
                NSLog("Video text %@: %@ %.1f x %.1f", category, name, frame.width, frame.height)
                XCTAssertTrue(row.frame.insetBy(dx: -1, dy: -1).contains(frame), "\(name) runs out of its row at \(category)")
                let (whole, textLine) = Self.wholeHeight(
                    of: text.label, style: style, size: "UICTContentSizeCategory" + category, width: frame.width)
                XCTAssertGreaterThan(frame.height, whole - textLine / 2, "\(name) is cut off at \(category)")
                TextSizeRun.record(name, at: category, frame.size)
                lineHeights[name, default: []].append(frame.height / max(1, (whole / textLine).rounded()))
            }
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Frame Rate \(category)"
            shot.lifetime = .keepAlways
            add(shot)
        }
        for (name, _, _) in Self.measuredFrameRateTexts {
            let grown = lineHeights[name] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, name)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(name) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }

    /// The height of a text's lines, when none is cut, and how large one line is.
    ///
    /// - Parameters:
    ///   - frame: The element's frame.
    ///   - text: The text it draws.
    ///   - style: Its style.
    ///   - category: The text size's category, without its prefix.
    ///   - margins: The points beside and above and below the text in the frame.
    /// - Returns: The height one line has in the frame, and whether every line fits it.
    static func lineHeight(
        in frame: CGRect, of text: String, style: UIFont.TextStyle, at category: String, margins: CGSize
    ) -> (line: CGFloat, isWhole: Bool) {
        let size = "UICTContentSizeCategory" + category
        let (whole, textLine) = wholeHeight(of: text, style: style, size: size, width: frame.width - margins.width)
        let oneLine = wholeHeight(of: "A", style: style, size: size, width: frame.width).height
        let height = frame.height - margins.height
        return (height / max(1, (whole / oneLine).rounded()), height > whole - textLine / 2)
    }

    /// The texts around the formats on the Format page, from the top down, which the audit reported at the
    /// default text size as "Dynamic Type font sizes are partially unsupported": the start of each, its
    /// style, and its row's margins in points.
    static let measuredFormatNotes: [(start: String, style: UIFont.TextStyle, margins: CGSize)] = [
        ("For color grading. ProRes 422 HQ keeps the most detail.", .footnote, CGSize(width: 40, height: 10)),
        ("The least processed standard video this device records.", .footnote, CGSize(width: 40, height: 10)),
    ]

    /// Each of ``measuredFormatNotes`` is larger at every one of the nine text sizes than at the size before,
    /// stays inside the window, and is as high as all its lines, so that none is cut. As for the Frame Rate
    /// row, what is compared is the height of a line, because the iPad's page is wider at the accessibility sizes.
    @MainActor
    func testVideoFormatNotesGrowAtEveryTextSize() throws {
        // Every text and size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        var lineHeights: [String: [CGFloat]] = [:]
        try atEveryTextSize { size in
            launchOnSettingsPage("manual", page: "settings.video.format", title: "Format", extraArguments: ["-NopeSimulatedVideo"] + size)
        } measure: { app, category in
            for (start, style, margins) in Self.measuredFormatNotes {
                let note = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
                // The list makes a row only as it scrolls near. The size before may have left it further
                // down; swiping down only while the note is missing never reaches the top and closes the sheet.
                for _ in 0..<6 where !note.exists { app.swipeUp(velocity: .slow) }
                for _ in 0..<12 where !note.exists { app.swipeDown(velocity: .slow) }
                XCTAssertTrue(note.exists, "\(start) at \(category)")
                guard note.exists else { continue }
                let frame = note.frame
                NSLog("Video text %@: %@ %.1f x %.1f", category, start, frame.width, frame.height)
                XCTAssertGreaterThanOrEqual(frame.minX, 0, "\(start) at \(category)")
                XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX, "\(start) at \(category)")
                let (line, isWhole) = Self.lineHeight(in: frame, of: note.label, style: style, at: category, margins: margins)
                XCTAssertTrue(isWhole, "\(start) is cut off at \(category)")
                TextSizeRun.record(start, at: category, frame.size)
                lineHeights[start, default: []].append(line)
            }
        }
        for (start, _, _) in Self.measuredFormatNotes {
            let grown = lineHeights[start] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, start)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(start) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }

    /// Settings, Video, Format at the largest text size, audited where it opens and again with the
    /// Frame Rate row in view. As on the other Video pages, contrast isn't checked in the iPad's popover.
    @MainActor
    func testVideoFormatPageAtTheLargestTextSize() throws {
        let app = launchOnSettingsPage(
            "manual", page: "settings.video.format", title: "Format", extraArguments: ["-NopeSimulatedVideo"] + Self.largestTextSize)
        try audit(app, checksContrast: UIDevice.current.userInterfaceIdiom != .pad)
        XCTAssertTrue(settingsElement(app, "settings.video.frameRate").exists)
        try audit(app, afterScrolling: true)
    }

    /// The privacy note under Record Run is larger at every one of the nine text sizes than at the size
    /// before, stays inside the window, and is as high as all its lines, so that none is cut. At the
    /// largest size the page is audited in full with the note in view.
    @MainActor
    func testRecordRunNoteGrowsAtEveryTextSize() throws {
        // Every size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        var areas: [CGFloat] = []
        try atEveryTextSize { size in
            launchOnSettingsPage("manual", page: "settings.video", title: "Video", extraArguments: ["-NopeSimulatedVideo"] + size)
        } measure: { app, category in
            let note = app.staticTexts["settings.video.recordRunPrivacyNote"]
            let timecode = settingsElement(app, "settings.video.timecode")
            if !note.exists {
                timecode.tap()
                let choice = app.buttons["Record Run"]
                XCTAssertTrue(choice.appears(timeout: 5), category)
                choice.tap()
            }
            // The list makes a row only as it scrolls near.
            for _ in 0..<12 where !note.exists { app.swipeUp() }
            XCTAssertTrue(note.exists, "the note under Record Run at \(category)")
            guard note.exists else { return }
            let frame = note.frame
            NSLog("Video text %@: %@ %.1f x %.1f", category, "Record Run note", frame.width, frame.height)
            XCTAssertGreaterThanOrEqual(frame.minX, 0, category)
            XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX, category)
            let (whole, textLine) = Self.wholeHeight(
                of: note.label, style: .footnote, size: "UICTContentSizeCategory" + category, width: frame.width)
            XCTAssertGreaterThan(frame.height, whole - textLine / 2, "the note is cut off at \(category)")
            TextSizeRun.record("Record Run note", at: category, frame.size)
            if category == Self.textSizeCategories.last { try audit(app, afterScrolling: true) }
            areas.append(frame.width * frame.height)
        }
        XCTAssertEqual(areas.count, Self.textSizeCategories.count)
        if let index = Self.firstSizeNotLarger(areas) {
            XCTFail("the note isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(areas))")
        }
    }

    /// The start of Record Run's explanation, under the Timecode row on Settings, Video. The audit reported it
    /// at the default text size as "Dynamic Type font sizes are partially unsupported".
    static let measuredRecordRunExplanation = "Each video starts where the last one ended."

    /// The texts under Record Run's explanation on Settings, Video, and the heading after them, from the top
    /// down: the element's label, the text it draws, its style, and the points its frame has beside the text
    /// (a row's or a heading's margins). At the default text size the audit reported them as "Dynamic Type
    /// font sizes are partially unsupported", and the timecode also as "Text clipped".
    static let measuredRecordRunRows: [(name: String, predicate: String, shown: String, style: UIFont.TextStyle, margins: CGFloat)] = [
        ("Next video starts at", "label == 'Next video starts at'", "Next video starts at", .body, 0),
        ("the timecode", "label == '0 seconds, frame 0'", "00:00:00:00", .body, 0),
        ("Reset Record Run", "label == 'Reset Record Run'", "Reset Record Run", .body, 40),
        ("Focus and exposure", "label == 'Focus and exposure'", "Focus and exposure", .headline, 0),
    ]

    /// Each of ``measuredRecordRunRows`` is higher at every one of the nine text sizes than at the size before,
    /// stays inside the window, and is as high as all its lines, so that none is cut. So is Record Run's
    /// explanation above them, whose lines are compared instead: the iPad's page is wider at the accessibility
    /// sizes. At the largest size the page is audited in full at its end.
    @MainActor
    func testRecordRunRowsGrowAtEveryTextSize() throws {
        // Every text and size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        var heights: [String: [CGFloat]] = [:]
        var explanationLines: [CGFloat] = []
        try atEveryTextSize { size in
            launchOnSettingsPage("manual", page: "settings.video", title: "Video", extraArguments: ["-NopeSimulatedVideo"] + size)
        } measure: { app, category in
            settingsElement(app, "settings.video.timecode").tap()
            let choice = app.buttons["Record Run"]
            XCTAssertTrue(choice.appears(timeout: 5), category)
            choice.tap()
            let explanation = app.staticTexts.matching(
                NSPredicate(format: "label BEGINSWITH %@", Self.measuredRecordRunExplanation)).firstMatch
            for _ in 0..<12 where !explanation.exists { app.swipeUp(velocity: .slow) }
            XCTAssertTrue(explanation.exists, "Record Run's explanation at \(category)")
            if explanation.exists {
                let frame = explanation.frame
                NSLog("Video text %@: %@ %.1f x %.1f", category, "Record Run's explanation", frame.width, frame.height)
                XCTAssertGreaterThanOrEqual(frame.minX, 0, "Record Run's explanation at \(category)")
                XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX, "Record Run's explanation at \(category)")
                let (line, isWhole) = Self.lineHeight(
                    in: frame, of: explanation.label, style: .footnote, at: category, margins: CGSize(width: 40, height: 28))
                XCTAssertTrue(isWhole, "Record Run's explanation is cut off at \(category)")
                TextSizeRun.record("Record Run's explanation", at: category, frame.size)
                explanationLines.append(line)
            }
            for (name, predicate, shown, style, margins) in Self.measuredRecordRunRows {
                let text = app.descendants(matching: .any).matching(NSPredicate(format: predicate)).firstMatch
                // The list makes a row only as it scrolls near.
                for _ in 0..<12 where !text.exists { app.swipeUp(velocity: .slow) }
                XCTAssertTrue(text.exists, "\(name) at \(category)")
                guard text.exists else { continue }
                let frame = text.frame
                NSLog("Video text %@: %@ %.1f x %.1f", category, name, frame.width, frame.height)
                XCTAssertGreaterThanOrEqual(frame.minX, 0, "\(name) at \(category)")
                XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX, "\(name) at \(category)")
                let (whole, textLine) = Self.wholeHeight(
                    of: shown, style: style, size: "UICTContentSizeCategory" + category, width: frame.width - margins)
                XCTAssertGreaterThan(frame.height, whole - textLine / 2, "\(name) is cut off at \(category)")
                TextSizeRun.record(name, at: category, frame.size)
                heights[name, default: []].append(frame.height)
            }
            if category == Self.textSizeCategories.last { try audit(app, afterScrolling: true) }
        }
        XCTAssertEqual(explanationLines.count, Self.textSizeCategories.count, "Record Run's explanation")
        if let index = Self.firstSizeNotLarger(explanationLines) {
            XCTFail("Record Run's explanation isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(explanationLines))")
        }
        for row in Self.measuredRecordRunRows {
            let grown = heights[row.name] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, row.name)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(row.name) isn't higher at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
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
            let onPad = isPad
            try audit(app, alsoIgnoring: { issue in
                Self.isMeasuredVideoSwitchFinding(issue)
                    || Self.isUnnamedVideoPageTextSizeFinding(issue.auditType, namesElement: issue.element != nil, onPad: onPad)
            })
            app.terminate()
        }
    }

    /// − and + of Take, under Clip Names, are seen in Night Mode, as Calibration's are
    /// (`testCalibrationsSignsAreSeenInNightModeAndInATheme`). The system draws them, so only the
    /// running app shows them; the colors chosen are unit-tested (`StepperColorsTests`).
    @MainActor
    func testTakesSignsAreSeenInNightMode() {
        let app = launch(
            "manual",
            extraArguments: ["-NopeSimulatedVideo", "-NopeSimulatedDrive", "-NopeSettings.isNightModeOn", "YES"]
                + Self.settingsPageArguments("settings.video", row: "settings.video.clipNames"))
        XCTAssertTrue(app.navigationBars["Video"].appears(timeout: 20))
        let clipNames = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Clip Names")).firstMatch
        scrollSettings(app, to: clipNames)
        // In Night Mode the app draws the switch, so the row has no switch inside it to tap. It is on
        // the title's line, at the row's trailing end: its center is 46 points from the end and 25
        // below the top (iPhone 18 Pro, iOS 27.2).
        clipNames.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0)).withOffset(CGVector(dx: -46, dy: 25)).tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { clipNames.value as? String == "1" }, "Clip Names didn't turn on")
        let take = app.steppers.matching(NSPredicate(format: "label CONTAINS %@", "Take")).firstMatch
        // In steps, not swipes: four swipes run past the row on an iPhone Duo open like a book.
        scrollSettings(app, to: take)
        XCTAssertTrue(take.exists, "Take shows once Clip Names is on")
        assertStepperSignsAreSeen(app, in: take, "Take, Night Mode")
    }
}
