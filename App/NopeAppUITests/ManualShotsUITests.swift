import XCTest

/// The manual's pictures (`docs/design/manual-1.1.md`, sections 11.2 and 20.5; `docs/TESTING.md`,
/// "The manual's pictures"): one test for each iPhone picture of `manual/shots.json`, named
/// `testManualShot` plus the picture's name in camel case. Each test reaches the screen the way
/// the topic's steps say, checks the three rules of 20.5 (what the step names is wholly in the
/// crop; the crop is at most 45% of the screen's height unless the picture is `whole`; no wider
/// than the screen, and each named control at least 44 points each way), and attaches the screen
/// and its crop for `scripts/capture-manual-shots.sh`.
///
/// The tests run in the UI test shards like any other, so a pictured screen that is no longer
/// reached as the manual says fails the run. `shows` and `whole` here must equal `shots.json`'s;
/// the capture script compares them.
extension NopeAppUITests {
    /// The store's still for the viewfinder (`-NopeSimulatedViewfinderImage`), when the capture
    /// script passes one (`TEST_RUNNER_NOPE_MANUAL_STILL`); without it the simulated picture shows.
    var manualShotStill: [String] {
        guard let path = ProcessInfo.processInfo.environment["NOPE_MANUAL_STILL"], !path.isEmpty else { return [] }
        return ["-NopeSimulatedViewfinderImage", path]
    }

    /// The pictures are taken on the iPhone (`shots.json`'s devices): on iPad the tests are skipped.
    @MainActor
    func skipUnlessShotDevice() throws {
        try XCTSkipIf(isPad, "The manual's pictures are taken on the iPhone (manual/shots.json)")
    }

    /// Launches the app for a picture: the scenario, the still unless `still` is `false` (focus
    /// peaking and the histogram measure the simulated frame, not the still), and the dark
    /// appearance of the capture settings. Skipped on iPad.
    @MainActor
    func launchForShot(_ scenario: String, _ arguments: [String] = [], still: Bool = true) throws -> XCUIApplication {
        try skipUnlessShotDevice()
        useAppearance(.dark)
        return launch(scenario, extraArguments: arguments + (still ? manualShotStill : []))
    }

    /// The element types the 44-point rule measures: controls, not text.
    static let manualShotControlTypes: Set<XCUIElement.ElementType> = [
        .button, .switch, .toggle, .slider, .cell, .segmentedControl, .stepper, .picker,
    ]

    /// Checks the three rules of 20.5 and attaches the picture.
    ///
    /// - Parameters:
    ///   - name: The picture's name in `shots.json`.
    ///   - app: The app.
    ///   - shows: Each control the step names: the key `shots.json` lists, and the element.
    ///   - around: Further elements the crop holds (by default only `shows`).
    ///   - extra: A further region the crop holds, in points.
    ///   - margin: Points added around the elements.
    ///   - fullWidth: Whether the crop spans the screen's width.
    ///   - whole: Why the crop may be most of the screen (`shots.json`'s `whole`).
    @MainActor
    func captureManualShot(
        _ name: String, _ app: XCUIApplication, shows: [(String, XCUIElement)], around: [XCUIElement] = [],
        extra: CGRect? = nil, margin: CGFloat = 12, fullWidth: Bool = true, whole: String? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        for (key, element) in shows {
            XCTAssertTrue(element.waitForExistence(timeout: 10), "\(name): \(key) is not on the screen", file: file, line: line)
        }
        settle()
        let screen = app.windows.firstMatch.frame
        XCTAssertGreaterThan(screen.width, 0, "\(name): no window", file: file, line: line)
        var region = (shows.map(\.1) + around).map(\.frame).reduce(CGRect.null) { $0.union($1) }
        if let extra { region = region.union(extra) }
        region = region.insetBy(dx: -margin, dy: -margin)
        if fullWidth { region = CGRect(x: screen.minX, y: region.minY, width: screen.width, height: region.height) }
        let crop = region.intersection(screen).integral.intersection(screen)
        // 1. The point is in the picture.
        for (key, element) in shows {
            let frame = element.frame
            XCTAssertTrue(
                crop.insetBy(dx: -0.5, dy: -0.5).contains(frame),
                "\(name): \(key) at \(frame) is not wholly inside the crop \(crop)", file: file, line: line)
        }
        // 2. Cropped to the point.
        if whole == nil {
            XCTAssertLessThanOrEqual(
                crop.height, screen.height * 0.45 + 0.5,
                "\(name): the crop is \(Int(crop.height)) of \(Int(screen.height)) points high; over 45% needs whole",
                file: file, line: line)
        }
        // 3. At a size to read.
        XCTAssertLessThanOrEqual(crop.width, screen.width + 0.5, "\(name): wider than the screen", file: file, line: line)
        var knownSmall: [() -> Void] = []
        for (key, element) in shows where Self.manualShotControlTypes.contains(element.elementType) {
            let frame = element.frame
            let check = {
                XCTAssertTrue(
                    frame.width >= 44 - 0.5 && frame.height >= 44 - 0.5,
                    "\(name): \(key) is \(frame.size), under 44 points", file: file, line: line)
            }
            if let handOff = Self.underMinimumTargets[key] {
                // Strict: once the control is fixed this passes, and the expectation fails until
                // the entry is removed. Measured after the attachments, since a failure, even an
                // expected one, ends the test (continueAfterFailure is false).
                knownSmall.append { XCTExpectFailure("\(key) is under 44 points: \(handOff)", strict: true) { check() } }
            } else {
                check()
            }
        }
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "manual-shot.\(name).png"
        picture.lifetime = .keepAlways
        add(picture)
        let record: [String: Any] = [
            "name": name, "device": "iphone",
            "screen": ["width": screen.width, "height": screen.height],
            "crop": ["x": crop.minX - screen.minX, "y": crop.minY - screen.minY, "width": crop.width, "height": crop.height],
            "shows": shows.map(\.0), "whole": whole ?? NSNull(),
        ]
        let data = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
        let crops = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        crops.name = "manual-shot.\(name).json"
        crops.lifetime = .keepAlways
        add(crops)
        for check in knownSmall { check() }
    }

    /// Controls a picture names that are drawn under 44 points today, each a finding handed to the
    /// group that has its file (docs/plans/notes-1.1/MP.md). Rule 3 measures them, as an expected
    /// failure, in any picture that names them; remove an entry when its control is fixed. None of
    /// the pictures 1.1.0 keeps names one, since the pictures no topic used were removed (FX3),
    /// so the four are kept here for the release that fixes them (the owner, 2026-12-07: 1.2).
    static let underMinimumTargets: [String: String] = [
        "appearance.done": "Appearance's Done, 36 × 36 (AppearanceSheet.swift)",
        "Divider": "the comparison's divider slider, 31 high (ComparisonScreen.swift)",
        "manualTools.exposureMode": "Manual Tools' Exposure Mode row, 34 high (ManualToolsSheet.swift)",
        "Selfie": "a saved preset's row, 20 high (PresetsScreen.swift, PresetRow)",
    ]

    /// The camera's shutter row: the shutter, the spot beside it and Q's button.
    @MainActor
    func shutterRow(_ app: XCUIApplication) -> [(String, XCUIElement)] {
        [("Take Photo", app.buttons["Take Photo"]), ("quickMenuButton", quickMenuButton(app))]
    }

    // MARK: - Choose what gets saved

    @MainActor
    func testManualShotCameraShutterRow() throws {
        let app = try launchForShot("aids")
        waitForTheShutter(app)
        try captureManualShot(
            "camera-shutter-row", app, shows: shutterRow(app) + [("openPhotos", app.buttons["openPhotos"])])
    }

    @MainActor
    func testManualShotCameraFormatStatus() throws {
        let app = try launchForShot("aids")
        waitForTheShutter(app)
        try captureManualShot(
            "camera-format-status", app,
            shows: [("Photo Format", app.buttons["Photo Format"]), ("FormatStatus.raw", app.buttons["FormatStatus.raw"])])
    }

    // MARK: - Frame and focus

    @MainActor
    func testManualShotCameraLensRow() throws {
        let app = try launchForShot("aids")
        waitForTheShutter(app)
        try captureManualShot(
            "camera-lens-row", app,
            shows: [
                ("ManualControlsButton", app.buttons["ManualControlsButton"]), ("Wide", app.buttons["Wide"]),
                ("Switch Camera", app.buttons["Switch Camera"]),
            ])
    }

    @MainActor
    func testManualShotCameraFocusLock() throws {
        // Lock stays while assistive technology is on, so the picture doesn't race its fade.
        let app = try launchForShot("aids", Self.assistiveTechnologyOn)
        waitForTheShutter(app)
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.waitForExistence(timeout: 10))
        viewfinder.tap()
        let lock = app.buttons["Lock Focus and Exposure"]
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        // The square is drawn above Lock, about its own size; it has no element of its own.
        let square = lock.frame.offsetBy(dx: 0, dy: -lock.frame.height * 2).insetBy(dx: -40, dy: -40)
        try captureManualShot("camera-focus-lock", app, shows: [("Lock Focus and Exposure", lock)], extra: square)
    }

    // MARK: - Manual Controls

    /// Manual Controls on.
    static let manualControlsOnForShots = ["-NopeSettings.showsManualControls", "YES"]

    // MARK: - The screen and how the app looks

    @MainActor
    func testManualShotCameraCleanView() throws {
        let app = try launchForShot("aids")
        waitForTheShutter(app)
        quickControl(app, "Hide Controls")
        let show = app.buttons["Show Controls"]
        XCTAssertTrue(show.waitForExistence(timeout: 10))
        try captureManualShot("camera-clean-view", app, shows: [("Take Photo", app.buttons["Take Photo"]), ("Show Controls", show)])
    }

    @MainActor
    func testManualShotQuickMenuPanel() throws {
        let app = try launchForShot("aids")
        waitForTheShutter(app)
        let panel = openQuickMenu(app)
        try captureManualShot(
            "quick-menu-panel", app,
            shows: [("quick.hideControls", app.buttons["quick.hideControls"]), ("Settings", app.buttons["Settings"])],
            around: [panel], whole: "Q's panel is the subject: every tile and its foot")
    }

    @MainActor
    func testManualShotCameraNightMode() throws {
        let app = try launchForShot("aids", Self.nightModeOn)
        waitForTheShutter(app)
        try captureManualShot(
            "camera-night-mode", app,
            shows: [("ManualControlsButton", app.buttons["ManualControlsButton"])] + shutterRow(app))
    }
}
