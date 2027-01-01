import XCTest

/// One status at a time (issue #171; docs/design/release-1.1.md, 26.2, 26.3, 26.6 and 26.7):
/// every state of the table in 26.3 shows exactly one status and at most one result, the main
/// button's label and whether it can be used, nothing cut by the bottom edge at the default text
/// size, the last result's chip and its sheet, the largest text size, right to left and Always On.
/// Run them on the 40 mm, 41 mm, 42 mm, 44 mm and 49 mm Simulators.
extension NopeWatchUITests {
    /// One row of the table in 26.3, as a simulated phone shows it.
    struct WatchState {
        /// The simulated phone's scenario.
        let scenario: String
        /// The status line's words.
        let status: String
        /// The main button's identifier.
        let button: String
        /// The main button's label.
        let label: String
        /// Whether the main button can be used.
        let isEnabled: Bool
        /// The screenshot's name.
        let figure: String
    }

    /// The states that show at launch, without a tap.
    static let statesAtLaunch = [
        WatchState(scenario: "connecting", status: "Connecting…", button: "WatchShutter", label: "Take Photo", isEnabled: false, figure: "watch-connecting"),
        WatchState(scenario: "unreachable", status: "Can't reach your phone", button: "WatchShutter", label: "Take Photo", isEnabled: false, figure: "watch-unreachable"),
        WatchState(scenario: "notRunning", status: "Camera not available", button: "WatchShutter", label: "Take Photo", isEnabled: false, figure: "watch-not-running"),
        WatchState(scenario: "needsPermission", status: "Camera access needed", button: "WatchShutter", label: "Take Photo", isEnabled: false, figure: "watch-no-access"),
        WatchState(scenario: "permissionDenied", status: "Camera access is off", button: "WatchShutter", label: "Take Photo", isEnabled: false, figure: "watch-access-off"),
        WatchState(scenario: "noCamera", status: "No camera to use", button: "WatchShutter", label: "Take Photo", isEnabled: false, figure: "watch-no-camera"),
        WatchState(scenario: "differentVersions", status: "Update the app on your phone and watch", button: "WatchShutter", label: "Take Photo", isEnabled: false, figure: "watch-update"),
        WatchState(scenario: "ready", status: "Camera ready", button: "WatchShutter", label: "Take Photo", isEnabled: true, figure: "watch-ready"),
        WatchState(scenario: "countdown", status: "Photo in 10 seconds", button: "WatchCancelTimer", label: "Cancel Timer", isEnabled: true, figure: "watch-countdown"),
        WatchState(scenario: "burst", status: "Burst ready", button: "WatchShutter", label: "Start Burst", isEnabled: true, figure: "watch-burst-ready"),
    ]

    /// Checks one state: exactly one status element with its words, at most one result, the
    /// main button, no element cut by the bottom edge, the audit, and a screenshot.
    ///
    /// - Parameters:
    ///   - state: The state.
    ///   - app: The running app, showing it.
    @MainActor
    func check(_ state: WatchState, in app: XCUIApplication) throws {
        XCTAssertTrue(waitForLabel(status(in: app), state.status), "\(state.scenario): \(status(in: app).label)")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "WatchStatus").count, 1, state.scenario)
        XCTAssertLessThanOrEqual(app.buttons.matching(identifier: "WatchResult").count, 1, state.scenario)
        let button = app.buttons[state.button]
        XCTAssertTrue(button.waitForExistence(timeout: 10), state.scenario)
        XCTAssertEqual(button.label, state.label, state.scenario)
        XCTAssertEqual(button.isEnabled, state.isEnabled, state.scenario)
        let window = app.windows.firstMatch.frame
        // At the default text size the column fits above the bottom bar (26.7; with the compact
        // fit on 40 mm, the owner's decision of 2026-11-30), measured by the app in Debug builds.
        XCTAssertTrue(columnFits(in: app), "\(state.scenario): the column scrolls at \(window.size): \(String(describing: app.descendants(matching: .any)["WatchScreen"].value))")
        if lastResult(in: app).exists {
            expectChipWhole(in: app, "\(state.scenario): ")
        }
        for element in [status(in: app), button, app.buttons["WatchDelay"]] {
            XCTAssertTrue(isInside(element.frame, window), "\(state.scenario): \(element) is cut by the edge of \(window): \(element.frame)")
        }
        attachScreenshot(of: app, named: state.figure)
        try audit(app)
    }

    @MainActor
    func testEveryStateShowsOneStatusAndNothingIsCut() throws {
        for state in Self.statesAtLaunch {
            let app = launch(state.scenario)
            XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
            try check(state, in: app)
            app.terminate()
        }
        // Taking a photo.
        let taking = takePhoto(in: "taking")
        try check(
            WatchState(scenario: "taking", status: "Taking photo…", button: "WatchShutter", label: "Take Photo", isEnabled: false, figure: "watch-taking"),
            in: taking)
    }

    /// A warning that fits above the bottom bar keeps the normal spacing, also as the first thing
    /// after launch: its main button is 56 points tall. Only the 40 mm watch draws it 44 points tall.
    /// "No camera to use" fits on every other size; "Camera not available" wraps on 41 mm and 44 mm
    /// and is too tall there.
    @MainActor
    func testAWarningThatFitsKeepsTheNormalSpacing() {
        let app = launch("noCamera")
        XCTAssertTrue(waitForLabel(status(in: app), "No camera to use"), status(in: app).label)
        let isSmallestWatch = app.windows.firstMatch.frame.height <= Self.smallestWatchHeight
        XCTAssertEqual(shutter(in: app).frame.height, isSmallestWatch ? 44 : 56, accuracy: 1)
        XCTAssertTrue(columnFits(in: app))
    }

    /// The issue's case: after a photo, the camera stops on the phone. One warning, and the
    /// earlier photo as a dated chip, not a second status line (figure panel 4).
    @MainActor
    func testAWarningAfterAPhotoKeepsTheResultAsTheChip() throws {
        let app = takePhoto(in: "becomesUnavailable")
        try check(
            WatchState(scenario: "becomesUnavailable", status: "Camera not available", button: "WatchShutter", label: "Take Photo", isEnabled: false, figure: "watch-warning-and-chip"),
            in: app)
        expectLastPhoto("No photo taken.", in: app)
    }

    // MARK: The chip and the sheet

    /// Opens the sheet from the chip, checks its title, age, result and lines, and closes it.
    ///
    /// - Parameters:
    ///   - app: The running app, with a result.
    ///   - title: The sheet's title.
    ///   - result: The result's words.
    ///   - lines: The lines after the result.
    ///   - figure: The screenshot's name.
    @MainActor
    func checkSheet(in app: XCUIApplication, title: String, result: String, lines: [String], figure: String) throws {
        XCTAssertTrue(lastResult(in: app).waitForExistence(timeout: 10))
        lastResult(in: app).tap()
        let sheetTitle = app.staticTexts["WatchSheetTitle"]
        XCTAssertTrue(sheetTitle.waitForExistence(timeout: 10))
        XCTAssertEqual(sheetTitle.label, title)
        XCTAssertEqual(app.staticTexts["WatchSheetAge"].label, "Just now")
        XCTAssertEqual(app.descendants(matching: .any)["WatchSheetResult"].label, result)
        for (index, line) in lines.enumerated() {
            XCTAssertEqual(app.staticTexts["WatchSheetLine\(index)"].label, line)
        }
        XCTAssertFalse(app.staticTexts["WatchSheetLine\(lines.count)"].exists, "no more lines")
        attachScreenshot(of: app, named: figure)
        try audit(app)
        if let last = lines.indices.last { scroll(to: app.staticTexts["WatchSheetLine\(last)"], in: app) }
        // The system's close button closes it. It is found by its identifier, not as the first
        // button: on watchOS 26 the main screen's buttons stay in the accessibility tree under
        // the sheet and come first, and a swipe down closes the sheet on neither watchOS 26 nor 27.
        let close = app.buttons.matching(identifier: "close-sheet").firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10), "the sheet has the system's close button")
        XCTAssertEqual(close.label, "Close")
        scroll(to: close, in: app)
        close.tap()
        XCTAssertTrue(sheetTitle.waitForNonExistence(timeout: 10))
    }

    @MainActor
    func testTheSheetNamesTheReasonForEachUnsignedCase() throws {
        let cases: [(scenario: String, result: String, lines: [String], figure: String)] = [
            ("ready", "Saved and signed", [], "watch-sheet-signed"),
            ("notSignedByChoice", "Saved, not signed", ["Sign Each File is off in the app's settings on your phone."], "watch-sheet-by-choice"),
            ("notSigned", "Saved, not signed", ["Signing failed, so the photo was saved without a signature. Open the photo on your phone for details."], "watch-sheet-failed"),
            ("notSignedNoReason", "Saved, not signed", [], "watch-sheet-no-reason"),
            ("severalNotSigned", "Photos saved, not all signed", ["Signing failed, so the photo was saved without a signature. Open the photo on your phone for details."], "watch-sheet-several"),
            ("notSaved", "Not saved. Your phone shows why.", [], "watch-sheet-not-saved"),
            ("busy", "The camera was busy. No photo taken.", [], "watch-sheet-busy"),
        ]
        for item in cases {
            let app = takePhoto(in: item.scenario)
            try checkSheet(in: app, title: "Last Photo", result: item.result, lines: item.lines, figure: item.figure)
            app.terminate()
        }
    }

    /// Teal and amber are never the only sign, and Timer canceled is the person's own action:
    /// plain, not amber (26.2). The chip is checked in the screenshot's pixels.
    @MainActor
    func testTimerCanceledIsPlainAndAWarningIsAmber() throws {
        let canceled = launch("countdown")
        XCTAssertTrue(canceled.buttons["WatchCancelTimer"].waitForExistence(timeout: 10))
        canceled.buttons["WatchCancelTimer"].tap()
        expectLastPhoto("Timer canceled. No photo taken.", in: canceled)
        XCTAssertEqual(amberPixels(in: lastResult(in: canceled), of: canceled), 0, "Timer canceled is plain")
        canceled.terminate()

        let busy = takePhoto(in: "busy")
        expectLastPhoto("The camera was busy. No photo taken.", in: busy)
        XCTAssertGreaterThan(amberPixels(in: lastResult(in: busy), of: busy), 0, "a warning is amber")
    }

    // MARK: Largest text size, right to left, Always On

    /// At an accessibility text size there is no bottom bar: the column is the status, the main
    /// button, the last result and Delay, in that order (26.7, panels 28 and 29).
    @MainActor
    func testTheLargestTextSizeHasNoBottomBar() throws {
        let app = launchAtTheLargestTextSize("ready", status: "Camera ready")
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        shutter(in: app).tap()
        XCTAssertTrue(lastResult(in: app).waitForExistence(timeout: 10))
        let order = [status(in: app), shutter(in: app), lastResult(in: app), app.buttons["WatchDelay"]]
        for (upper, lower) in zip(order, order.dropFirst()) {
            XCTAssertLessThanOrEqual(upper.frame.maxY, lower.frame.minY + 1, "\(upper) is above \(lower)")
        }
        // Rows, not bar items: each is about as wide as the column.
        XCTAssertGreaterThan(app.buttons["WatchDelay"].frame.width, app.windows.firstMatch.frame.width * 0.7)
        XCTAssertEqual(lastResult(in: app).label, "Last photo, just now, Saved and signed")
        scroll(to: lastResult(in: app), in: app)
        attachScreenshot(of: app, named: "watch-largest-last-result")
        try audit(app)
        lastResult(in: app).tap()
        let sheetTitle = app.staticTexts["WatchSheetTitle"]
        XCTAssertTrue(sheetTitle.waitForExistence(timeout: 10))
        scroll(to: app.descendants(matching: .any)["WatchSheetResult"], in: app)
        try audit(app)
    }

    /// Every state at the largest text size passes the audit on its first screen; the status
    /// line and the top of the main button are on it (26.7 and 26.8).
    @MainActor
    func testEveryStateAtTheLargestTextSize() throws {
        for state in Self.statesAtLaunch {
            let app = launch(state.scenario, extraArguments: Self.largestTextSize)
            XCTAssertTrue(waitForLabel(status(in: app), state.status), "\(state.scenario): \(status(in: app).label)")
            XCTAssertEqual(textSize(in: app), Self.largestTextSizeName, "\(state.scenario): the largest text size was not applied")
            let window = app.windows.firstMatch.frame
            XCTAssertTrue(isInside(status(in: app).frame, window), state.scenario)
            XCTAssertLessThan(app.buttons[state.button].frame.minY, window.maxY, "\(state.scenario): the button starts on the first screen")
            attachScreenshot(of: app, named: "\(state.figure)-largest")
            try audit(app)
            app.terminate()
        }
    }

    /// With the wrist down the main button is an outline, with no fill (26.7, panel 25). The
    /// condition is simulated (`-NopeSimulatedLuminanceReduced`), because a UI test can't lower
    /// the wrist.
    @MainActor
    func testAlwaysOnDrawsTheButtonAsAnOutline() throws {
        let lit = launch("ready")
        XCTAssertTrue(waitUntilEnabled(shutter(in: lit)))
        XCTAssertGreaterThan(fillLevel(of: shutter(in: lit), in: lit), Self.darkLevel, "a usable button is filled")
        lit.terminate()
        let dimmed = launch("ready", extraArguments: [Self.luminanceReduced])
        XCTAssertTrue(waitUntilEnabled(shutter(in: dimmed)))
        XCTAssertLessThanOrEqual(fillLevel(of: shutter(in: dimmed), in: dimmed), Self.darkLevel, "only the outline is drawn")
        attachScreenshot(of: dimmed, named: "watch-always-on")
    }

    /// The launch argument that simulates the wrist down in Always On (Debug builds only).
    static let luminanceReduced = "-NopeSimulatedLuminanceReduced"

    /// The brightest a pixel of the black background may be, on a scale of 0 to 255.
    static let darkLevel = 20

    // MARK: Pixels

    /// The screenshot's pixels inside a frame, as RGB on a scale of 0 to 255.
    ///
    /// - Parameters:
    ///   - frame: The frame, in points.
    ///   - app: The running app.
    /// - Returns: The pixels, row by row.
    @MainActor
    func pixels(inFrame frame: CGRect, of app: XCUIApplication) -> [(red: Int, green: Int, blue: Int)] {
        guard let cgImage = app.screenshot().image.cgImage else { return [] }
        let scale = CGFloat(cgImage.width) / app.windows.firstMatch.frame.width
        let crop = CGRect(x: frame.minX * scale, y: frame.minY * scale, width: frame.width * scale, height: frame.height * scale)
            .integral.intersection(CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height))
        guard let part = cgImage.cropping(to: crop) else { return [] }
        let width = part.width, height = part.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(part, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return [] }
        return stride(from: 0, to: bytes.count, by: 4).map { (Int(bytes[$0]), Int(bytes[$0 + 1]), Int(bytes[$0 + 2])) }
    }

    /// How many of an element's pixels are amber, the warning color: strong red, middling green,
    /// little blue.
    ///
    /// - Parameters:
    ///   - element: The element.
    ///   - app: The running app.
    /// - Returns: The count.
    @MainActor
    func amberPixels(in element: XCUIElement, of app: XCUIApplication) -> Int {
        pixels(inFrame: element.frame, of: app).filter { $0.red > 200 && (90...200).contains($0.green) && $0.blue < 90 }.count
    }

    /// The brightness of a button's fill: the median of a small patch inside its leading end,
    /// clear of its outline and its label.
    ///
    /// - Parameters:
    ///   - button: The button.
    ///   - app: The running app.
    /// - Returns: The median level, 0 to 255.
    @MainActor
    func fillLevel(of button: XCUIElement, in app: XCUIApplication) -> Int {
        let frame = button.frame
        let patch = CGRect(x: frame.minX + frame.height * 0.3, y: frame.midY - 4, width: 6, height: 8)
        let levels = pixels(inFrame: patch, of: app).map { ($0.red + $0.green + $0.blue) / 3 }.sorted()
        return levels.isEmpty ? 0 : levels[levels.count / 2]
    }
}
