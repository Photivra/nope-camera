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
    /// group that has its file (docs/plans/notes-1.1/MP.md). Rule 3 still measures them, as an
    /// expected failure; remove an entry when its control is fixed.
    static let underMinimumTargets: [String: String] = [
        "appearance.done": "Appearance's Done, 36 × 36 (AppearanceSheet.swift)",
        "Divider": "the comparison's divider slider, 31 high (ComparisonScreen.swift)",
        "exposure-mode": "Pro Tools' Exposure Mode row, 34 high (ProToolsSheet.swift)",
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
    func testManualShotCameraWholeScreen() throws {
        let app = try launchForShot("aids")
        waitForTheShutter(app)
        try captureManualShot(
            "camera-whole-screen", app,
            shows: [("Photo Format", app.buttons["Photo Format"]), ("Wide", app.buttons["Wide"])] + shutterRow(app),
            extra: app.windows.firstMatch.frame, margin: 0, whole: "The topic is about the whole camera screen")
    }

    @MainActor
    func testManualShotCameraFormatStatus() throws {
        let app = try launchForShot("aids")
        waitForTheShutter(app)
        try captureManualShot(
            "camera-format-status", app,
            shows: [("Photo Format", app.buttons["Photo Format"]), ("FormatStatus.raw", app.buttons["FormatStatus.raw"])])
    }

    @MainActor
    func testManualShotFormatsRawHeif() throws {
        let app = try launchForShot("aids")
        waitForTheShutter(app)
        app.buttons["Photo Format"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10))
        let heif = app.buttons["HEIF"]
        XCTAssertTrue(heif.waitForExistence(timeout: 5))
        heif.tap()
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Look'")).firstMatch.waitForExistence(timeout: 5),
            "HEIF is on")
        try captureManualShot(
            "formats-raw-heif", app, shows: [("RAW (DNG)", app.buttons["RAW (DNG)"]), ("HEIF", heif)])
    }

    @MainActor
    func testManualShotCameraProcessedMarker() throws {
        let app = try launchForShot("noRAW")
        waitForTheShutter(app)
        try captureManualShot(
            "camera-processed-marker", app,
            shows: [
                ("Photo Format", app.buttons["Photo Format"]),
                ("FormatStatus.processedMarker", app.buttons["FormatStatus.processedMarker"]),
            ])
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

    @MainActor
    func testManualShotCameraCloseUpHint() throws {
        let app = try launchForShot("tooClose")
        let about = app.buttons["About Close-Up Focus"]
        XCTAssertTrue(about.waitForExistence(timeout: 20))
        try captureManualShot(
            "camera-close-up-hint", app,
            shows: [
                ("About Close-Up Focus", about), ("Switch to Ultra Wide", app.buttons["Switch to Ultra Wide"]),
                ("Dismiss", app.buttons["Dismiss"]),
            ])
    }

    @MainActor
    func testManualShotCameraFocusPeaking() throws {
        let app = try launchForShot("manual", ["-NopeSettings.overlays.showsFocusPeaking", "YES"], still: false)
        waitForTheShutter(app)
        // The highlights are drawn on the picture with no element of their own: the crop is the
        // picture.
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.waitForExistence(timeout: 10))
        try captureManualShot(
            "camera-focus-peaking", app, shows: [("Viewfinder", viewfinder)], margin: 0,
            whole: "The highlights are on the whole picture; the crop is the picture without the controls")
    }

    @MainActor
    func testManualShotCameraGridLevel() throws {
        let app = try launchForShot(
            "manual",
            ["-NopeSettings.overlays.showsGrid", "YES", "-NopeSettings.overlays.showsLevel", "YES", "-NopeSimulatedGravity", "tilted"])
        let level = app.otherElements["Level"]
        XCTAssertTrue(level.waitForExistence(timeout: 20))
        let picture = app.otherElements["Viewfinder"].frame
        let middle = CGRect(x: picture.minX, y: level.frame.midY - picture.height * 0.2, width: picture.width, height: picture.height * 0.4)
        try captureManualShot("camera-grid-level", app, shows: [("Level", level)], extra: middle.intersection(picture), margin: 0)
    }

    @MainActor
    func testManualShotCameraLevelUp() throws {
        let app = try launchForShot("manual", ["-NopeSimulatedGravity", "up", "-NopeSettings.overlays.showsLevel", "YES"])
        XCTAssertTrue(levelReads(app, "Pointing straight up, level"))
        let level = app.otherElements["Level"]
        try captureManualShot("camera-level-up", app, shows: [("Level", level)], margin: 24)
    }

    @MainActor
    func testManualShotCameraHistogramReadout() throws {
        let app = try launchForShot(
            "manual",
            [
                "-NopeSettings.showsManualControls", "YES", "-NopeSettings.overlays.showsHistogram", "YES",
                "-NopeSettings.overlays.showsLiveReadout", "YES",
            ], still: false)
        let histogram = app.otherElements["Histogram"]
        XCTAssertTrue(histogram.waitForExistence(timeout: 20))
        try captureManualShot(
            "camera-histogram-readout", app,
            shows: [("Histogram", histogram), ("Live Camera Readout", app.otherElements["Live Camera Readout"])])
    }

    @MainActor
    func testManualShotCameraFastShutterPill() throws {
        let app = try launchForShot("aids", ["-NopeSettings.fastShutter", "freezeMotion"])
        waitForTheShutter(app)
        try captureManualShot(
            "camera-fast-shutter-pill", app,
            shows: [("Photo Format", app.buttons["Photo Format"]), ("Fast Shutter", app.buttons["Fast Shutter"])])
    }

    @MainActor
    func testManualShotQuickMenuFlashLight() throws {
        // The burst scenario's simulated lens has a flash and a light; Single stays chosen.
        let app = try launchForShot("burst")
        waitForTheShutter(app)
        _ = openQuickMenu(app)
        try captureManualShot(
            "quick-menu-flash-light", app, shows: [("quick.flash", app.buttons["quick.flash"]), ("quick.light", app.buttons["quick.light"])])
    }

    // MARK: - Manual Controls

    /// Manual Controls on.
    static let manualControlsOnForShots = ["-NopeSettings.showsManualControls", "YES"]

    @MainActor
    func testManualShotCameraManualControlsRow() throws {
        let app = try launchForShot("manual", Self.manualControlsOnForShots)
        waitForTheShutter(app)
        try captureManualShot(
            "camera-manual-controls-row", app,
            shows: [
                ("ManualControlsButton", app.buttons["ManualControlsButton"]), ("ISO", app.buttons["ISO"]),
                ("Shutter", app.buttons["Shutter"]), ("Focus", app.buttons["Focus"]),
                ("White Balance", app.buttons["White Balance"]),
            ])
    }

    @MainActor
    func testManualShotManualShutterDial() throws {
        let app = try launchForShot("manual", Self.manualControlsOnForShots)
        waitForTheShutter(app)
        let shutter = app.buttons["Shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 10))
        shutter.tap()
        let increase = app.buttons["Increase"]
        XCTAssertTrue(increase.waitForExistence(timeout: 5))
        try captureManualShot(
            "manual-shutter-dial", app,
            shows: [("Shutter", shutter), ("Decrease", app.buttons["Decrease"]), ("Increase", increase), ("Auto", app.buttons["Auto"])])
    }

    @MainActor
    func testManualShotManualFocusDial() throws {
        let app = try launchForShot("manual", Self.manualControlsOnForShots)
        waitForTheShutter(app)
        quickControl(app, "Magnify")
        closeTray(app)
        XCTAssertTrue(app.buttons["Magnify"].waitForExistence(timeout: 5), "Magnify is on")
        let focus = app.buttons["Focus"]
        XCTAssertTrue(focus.waitForExistence(timeout: 5))
        scrollUntilHittable(app, focus)
        focus.tap()
        let increase = app.buttons["Increase"]
        XCTAssertTrue(increase.waitForExistence(timeout: 5))
        try captureManualShot(
            "manual-focus-dial", app,
            shows: [("Focus", focus), ("Decrease", app.buttons["Decrease"]), ("Increase", increase), ("Auto", app.buttons["Auto"])])
    }

    @MainActor
    func testManualShotProToolsSheet() throws {
        let app = try launchForShot("manual", Self.manualControlsOnForShots)
        waitForTheShutter(app)
        manualMenu(app, "Pro Tools")
        let mode = app.descendants(matching: .any)["exposure-mode"].firstMatch
        XCTAssertTrue(mode.waitForExistence(timeout: 10))
        let bar = app.navigationBars["Pro Tools"]
        try captureManualShot(
            "pro-tools-sheet", app, shows: [("Pro Tools", bar), ("exposure-mode", mode)],
            whole: "The sheet is the subject: its rows are what the topic describes")
    }

    @MainActor
    func testManualShotCameraLightMeterScale() throws {
        let app = try launchForShot("lightMeter", Self.manualControlsOnForShots)
        waitForTheShutter(app)
        let iso = app.buttons["ISO"]
        XCTAssertTrue(iso.waitForExistence(timeout: 10))
        iso.tap()
        let increase = app.buttons["Increase"]
        XCTAssertTrue(increase.waitForExistence(timeout: 5))
        increase.tap()
        iso.tap()
        let scale = app.descendants(matching: .any)["meterScale"].firstMatch
        XCTAssertTrue(scale.waitForExistence(timeout: 10))
        try captureManualShot("camera-light-meter-scale", app, shows: [("meterScale", scale), ("ISO", iso)])
    }

    @MainActor
    func testManualShotLightMeterSheet() throws {
        let app = try launchForShot("lightMeter", Self.manualControlsOnForShots)
        waitForTheShutter(app)
        manualMenu(app, "Pro Tools")
        let row = app.buttons["lightMeterRow"]
        scrollUntilHittable(app, row)
        row.tap()
        XCTAssertTrue(app.navigationBars["Light Meter"].waitForExistence(timeout: 10))
        let reading = app.descendants(matching: .any)["lightMeterReading"].firstMatch
        XCTAssertTrue(reading.waitForExistence(timeout: 10))
        let hold = app.buttons["lightMeterHold"]
        try captureManualShot("light-meter-sheet", app, shows: [("lightMeterReading", reading), ("lightMeterHold", hold)])
    }

    // MARK: - Timer, burst and series

    @MainActor
    func testManualShotCameraTimerMode() throws {
        let app = try launchForShot("noRAW")
        waitForTheShutter(app)
        chooseDrive(app, "Timer")
        let timer = app.buttons.matching(NSPredicate(format: "label == 'Timer' AND selected == YES")).firstMatch
        try captureManualShot("camera-timer-mode", app, shows: [("Timer", timer), ("Take Photo", app.buttons["Take Photo"])])
    }

    @MainActor
    func testManualShotCameraTimerCountdown() throws {
        let app = try launchForShot("noRAW")
        waitForTheShutter(app)
        chooseDrive(app, "Timer: 10s")
        app.buttons["Take Photo"].tap()
        let cancel = app.buttons["Cancel Timer"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        try captureManualShot("camera-timer-countdown", app, shows: [("Cancel Timer", cancel)], around: [element(app, containing: "Photo in")])
    }

    @MainActor
    func testManualShotCameraBurstCount() throws {
        let app = try launchForShot("burst")
        waitForTheShutter(app)
        chooseDrive(app, "Burst")
        app.buttons["Start Burst"].tap()
        let stop = app.buttons["Stop Burst"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        let count = element(app, containing: "Photos taken")
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        try captureManualShot("camera-burst-count", app, shows: [("Stop Burst", stop)], around: [count])
        stop.tap()
    }

    @MainActor
    func testManualShotBracketSettings() throws {
        let app = try launchForShot("manual")
        waitForTheShutter(app)
        chooseBracket(app)
        openBracketSettings(app)
        let bar = app.navigationBars["Bracket Settings"]
        let frames = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Frames'")).firstMatch
        try captureManualShot(
            "bracket-settings", app, shows: [("Bracket Settings", bar), ("Frames", frames)],
            whole: "The sheet is the subject: its rows are what the topic describes")
    }

    @MainActor
    func testManualShotCameraIntervalCard() throws {
        let app = try launchForShot("noRAW")
        waitForTheShutter(app)
        chooseDrive(app, "Interval")
        XCTAssertTrue(app.buttons["Interval Settings"].waitForExistence(timeout: 5))
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "photos taken").waitForExistence(timeout: 20))
        let brighten = app.buttons["Brighten Screen"]
        if brighten.waitForExistence(timeout: 5) { brighten.tap() }
        let stop = app.buttons["Stop"]
        XCTAssertTrue(stop.waitForExistence(timeout: 10))
        try captureManualShot("camera-interval-card", app, shows: [("Stop", stop)], around: [element(app, containing: "Next photo in")])
        stop.tap()
    }

    @MainActor
    func testManualShotAstroSettings() throws {
        let app = try launchForShot("manual")
        waitForTheShutter(app)
        turnOnAstro(app, closesSheet: false)
        let bar = app.navigationBars["Interval Shooting"]
        let astro = app.descendants(matching: .any)["IntervalAstroSwitch"].firstMatch
        try captureManualShot(
            "astro-settings", app, shows: [("Interval Shooting", bar), ("IntervalAstroSwitch", astro)],
            whole: "The sheet is the subject: its settings are what the topic describes")
    }

    // MARK: - Check what you took

    @MainActor
    func testManualShotComparisonSplit() throws {
        let app = try launchForShot("allow")
        continuePastFirstRun(app)
        quickControl(app, "Compare")
        closeTray(app)
        XCTAssertTrue(element(app, containing: "Two photos are taken, a moment apart.").waitForExistence(timeout: 10))
        app.buttons["Take Photo"].tap()
        let picture = app.descendants(matching: .any)["ComparisonPicture"].firstMatch
        XCTAssertTrue(picture.waitForExistence(timeout: 20))
        try captureManualShot(
            "comparison-split", app,
            shows: [("ComparisonPicture", picture), ("Split", app.buttons["Split"]), ("Divider", app.sliders["Divider"])],
            whole: "The comparison view is the subject: both pictures and the divider")
    }

    @MainActor
    func testManualShotCameraLastPhoto() throws {
        let app = try launchForShot("allow", Self.signingOn)
        continuePastFirstRun(app)
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved"))
        try captureManualShot(
            "camera-last-photo", app, shows: [("Last Photo", app.buttons["Last Photo"]), ("Take Photo", app.buttons["Take Photo"])])
    }

    @MainActor
    func testManualShotViewerBar() throws {
        let app = try launchForShot("allow", Self.signingOn)
        continuePastFirstRun(app)
        waitForTheShutter(app)
        takeAPhotoAndOpenTheViewer(app)
        try captureManualShot(
            "viewer-bar", app,
            shows: [
                ("Close", app.buttons["Close"]), ("Photo Details", app.buttons["Photo Details"]),
                ("Open in Photos", app.buttons["Open in Photos"]),
            ])
    }

    @MainActor
    func testManualShotPhotoDetailsSummary() throws {
        let app = try launchForShot("manual")
        waitForTheShutter(app)
        openPhotoDetails(app)
        let summary = app.descendants(matching: .any)["PhotoDetails.summary"].firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 10))
        try captureManualShot(
            "photo-details-summary", app, shows: [("PhotoDetails.summary", summary)],
            around: [app.navigationBars["What's in This Photo"]])
    }

    @MainActor
    func testManualShotShareCopySummary() throws {
        let app = try launchForShot("manual", Self.detailsKept + Self.signingOn + Self.whenSharing("withoutOptionalDetails"))
        waitForTheShutter(app)
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        let title = shareElement(app, "share.summary.title")
        XCTAssertTrue(title.waitForExistence(timeout: 15))
        let location = shareElement(app, "share.summary.location")
        try captureManualShot(
            "share-copy-summary", app, shows: [("share.summary.title", title), ("share.summary.location", location)])
    }

    // MARK: - Privacy and signing

    @MainActor
    func testManualShotDetailsInEachPhotoTop() throws {
        let app = try launchForShot("denied")
        openSettings(app)
        open(app, row: "Details in Each Photo")
        let bar = app.navigationBars["Details in Each Photo"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        let master = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Remove All Optional Details'")).firstMatch
        try captureManualShot(
            "details-in-each-photo-top", app, shows: [("Remove All Optional Details", master)], around: [bar])
    }

    @MainActor
    func testManualShotCameraNotSigned() throws {
        let app = try launchForShot("signingFails", Self.signingOn)
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Not signed"))
        let chip = app.buttons["Not Signed"]
        try captureManualShot("camera-not-signed", app, shows: [("Not Signed", chip)], margin: 24)
    }

    @MainActor
    func testManualShotCameraWarningStorage() throws {
        let app = try launchForShot("noRAW", ["-NopeSimulatedDeviceStatus", "lowStorage"])
        let chip = app.buttons["Storage Low"]
        XCTAssertTrue(chip.waitForExistence(timeout: 20))
        chip.tap()
        let explanation = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Photos that still fit on this device'")).firstMatch
        XCTAssertTrue(explanation.waitForExistence(timeout: 5), "the explanation opens")
        // The explanation's bubble reaches past its text: a wider margin keeps it whole.
        try captureManualShot("camera-warning-storage", app, shows: [("Storage Low", chip)], around: [explanation], margin: 32)
    }

    @MainActor
    func testManualShotCameraPhotoNotSaved() throws {
        let app = try launchForShot("photosDenied")
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        let key = "Not saved: nope. isn't allowed to add photos. You can allow it in the Settings app."
        let message = app.staticTexts[key]
        XCTAssertTrue(message.waitForExistence(timeout: 10))
        try captureManualShot("camera-photo-not-saved", app, shows: [(key, message)])
    }

    @MainActor
    func testManualShotCameraAccessDeclined() throws {
        let app = try launchForShot("denied")
        let title = app.staticTexts["Camera Access Is Off"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        try captureManualShot(
            "camera-access-declined", app, shows: [("Camera Access Is Off", title), ("Open Settings", app.buttons["Open Settings"])])
    }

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

    @MainActor
    func testManualShotAppearanceSheet() throws {
        let app = try launchForShot("aids")
        waitForTheShutter(app)
        openAppearance(app)
        try captureManualShot(
            "appearance-sheet", app,
            shows: [
                ("appearance.theme.standard", app.buttons["appearance.theme.standard"]),
                ("appearance.theme.custom", app.buttons["appearance.theme.custom"]), ("appearance.done", app.buttons["appearance.done"]),
            ],
            whole: "The sheet is the subject: its themes are what the topic describes")
    }

    @MainActor
    func testManualShotPresetsPage() throws {
        let app = try launchForShot("allow")
        continuePastFirstRun(app)
        openPresetsInSettings(app)
        savePreset(app, named: "Selfie")
        try captureManualShot(
            "presets-page", app,
            shows: [("Selfie", app.buttons["Selfie"]), ("Save Current Settings", app.buttons["Save Current Settings"])])
    }

    @MainActor
    func testManualShotSettingsSearchResult() throws {
        let app = try launchForShot("denied")
        openSettingsScreen(app)
        searchSettings(app, for: "gps")
        let result = app.buttons["settings.search.settings.details.location"]
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        try captureManualShot(
            "settings-search-result", app, shows: [("settings.search.settings.details.location", result)],
            around: [app.searchFields.firstMatch])
    }

    @MainActor
    func testManualShotShootingModesPage() throws {
        let app = try launchForShot("manual")
        waitForTheShutter(app)
        openShootingModes(app)
        let single = app.descendants(matching: .any)["settings.shootingModes.single"].firstMatch
        let burst = shootingModeSwitch(app, "burst")
        try captureManualShot(
            "shooting-modes-page", app, shows: [("settings.shootingModes.single", single), ("settings.shootingModes.burst", burst)])
    }

    @MainActor
    func testManualShotLockScreenNotice() throws {
        try skipUnlessShotDevice()
        useAppearance(.dark)
        let app = launchWithHandOff("fails", extraArguments: manualShotStill)
        changeASetting(app)
        let message = app.descendants(matching: .any)["lockScreenCopyNoticeMessage"].firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 20))
        try captureManualShot(
            "lock-screen-notice", app,
            shows: [("lockScreenCopyNoticeMessage", message), ("lockScreenCopyTryAgain", app.buttons["lockScreenCopyTryAgain"])])
    }
}
