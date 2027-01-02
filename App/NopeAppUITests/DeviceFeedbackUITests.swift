import XCTest

/// UI tests for the device feedback of 1.0.0 (docs/design/device-feedback-1.0.md): Open Photos
/// in the Last Photo spot, the Honesty entries and About Close-Up Focus, the close-up hint after
/// a realistic sweep, the steady hint with Manual Controls, and the fade of the focus square and
/// Lock. Use the Whole Range is in FocusBracketUITests.
extension NopeAppUITests {
    /// The launch argument that makes the app behave as with VoiceOver or Switch Control on.
    static let assistiveTechnologyOn = ["-NopeSimulatedAssistiveTechnology"]

    /// Open Photos, in the Last Photo spot.
    @MainActor
    private func openPhotos(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["openPhotos"]
    }

    /// The Honesty entry Lenses Never Switch on Their Own.
    @MainActor
    private func closeUpEntry(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["settings.honesty.closeUpFocus"]
    }

    /// Waits until the camera can take a photo: Take Photo enabled, up to 30 seconds.
    @MainActor
    func waitForTheShutter(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: app.buttons["Take Photo"])
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 30), .completed, "the camera didn't start", file: file, line: line)
    }

    // MARK: - 1. Open Photos

    /// Before the first photo the spot holds Open Photos, with its name and hint; pressing it
    /// brings Photos to the front. After a photo, Last Photo has the spot; a new launch shows
    /// Open Photos again.
    @MainActor
    func testOpenPhotosBeforeTheFirstPhoto() throws {
        var app = launch("slowSaving")
        let button = openPhotos(app)
        XCTAssertTrue(button.appears(timeout: 20))
        XCTAssertEqual(button.label, "Open Photos")
        XCTAssertFalse(app.descendants(matching: .any)["Last Photo"].exists)
        try audit(app)
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 20))
        XCTAssertFalse(button.exists, "Open Photos doesn't come back in the session")
        try audit(app)

        app = launch("slowSaving")
        XCTAssertTrue(openPhotos(app).appears(timeout: 20), "a new launch starts with Open Photos")
        openPhotos(app).tap()
        let photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        XCTAssertTrue(photos.wait(for: .runningForeground, timeout: 30), "Photos didn't come to the front")
        photos.terminate()
    }

    /// The Lock Screen camera can't open Photos, so the spot is empty; a countdown before the
    /// first photo hides Open Photos, since leaving would interrupt it.
    @MainActor
    func testOpenPhotosIsNotOfferedWhereItCantBeUsed() throws {
        let locked = launch("slowSaving", extraArguments: ["-NopeSimulatedLockScreenCamera"])
        XCTAssertTrue(locked.buttons["Take Photo"].appears(timeout: 20))
        waitForTheShutter(locked)
        XCTAssertFalse(openPhotos(locked).exists)
        XCTAssertFalse(locked.descendants(matching: .any)["Last Photo"].exists)

        let app = launch("slowSaving")
        XCTAssertTrue(openPhotos(app).appears(timeout: 20))
        waitForTheShutter(app)
        chooseDrive(app, "Timer: 10s")
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(app.buttons["Cancel Timer"].appears(timeout: 5))
        XCTAssertFalse(openPhotos(app).exists, "Open Photos during the countdown")
        app.buttons["Cancel Timer"].tap()
        XCTAssertTrue(openPhotos(app).appears(timeout: 5))
        // The audit runs in a second countdown that nothing after it depends on, which then
        // ends with its photo: an audit can outlast ten seconds.
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(app.buttons["Cancel Timer"].appears(timeout: 5))
        XCTAssertTrue(app.buttons["Cancel Timer"].waitForNonExistence(timeout: 20), "the second countdown didn't end")
    }

    /// Open Photos at the largest text size and right to left, and red in night mode.
    @MainActor
    func testOpenPhotosAtTheLargestTextSizeRightToLeftAndInNightMode() throws {
        let large = launch("slowSaving", extraArguments: Self.largestTextSize)
        XCTAssertTrue(openPhotos(large).appears(timeout: 20))
        try auditScrollingScreen(large)

        let mirrored = launch("slowSaving", extraArguments: Self.rightToLeft)
        XCTAssertTrue(openPhotos(mirrored).appears(timeout: 20))
        try audit(mirrored)

        let night = launch("slowSaving", extraArguments: Self.nightModeOn)
        XCTAssertTrue(openPhotos(night).appears(timeout: 20))
        settle()
        XCTAssertEqual(nonRedPixels(night, outside: night.otherElements["Viewfinder"].frame), 0, "Open Photos isn't red")
        try audit(night)
    }

    // MARK: - Reading order

    /// The order VoiceOver reads the app's elements in: the accessibility tree, depth first, as
    /// one snapshot.
    @MainActor
    private func readingOrder(_ app: XCUIApplication) throws -> [XCUIElementSnapshot] {
        var order: [XCUIElementSnapshot] = []
        func walk(_ element: XCUIElementSnapshot) {
            order.append(element)
            element.children.forEach(walk)
        }
        walk(try app.snapshot())
        return order
    }

    /// Asserts that VoiceOver reaches Take Photo before the photos button (Open Photos or Last
    /// Photo), and in the shutter row before Q too.
    @MainActor
    private func assertTakePhotoIsReadFirst(
        _ app: XCUIApplication, photos: String, _ name: String, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let order = try readingOrder(app)
        let shutter = order.firstIndex { $0.elementType == .button && $0.label == "Take Photo" }
        let photosButton = order.firstIndex { $0.identifier == photos || $0.label == photos }
        guard let shutter, let photosButton else {
            return XCTFail("\(name): Take Photo or \(photos) isn't on screen", file: file, line: line)
        }
        XCTAssertLessThan(shutter, photosButton, "\(name): Take Photo is read before \(photos)", file: file, line: line)
        // In the shutter row (not the iPad's column, where Q is above the shutter) Q comes after.
        let quick = order.firstIndex { $0.identifier == "quickMenuButton" || $0.label == "Quick Menu" }
        if let quick, order[quick].frame.midY > order[shutter].frame.minY {
            XCTAssertLessThan(shutter, quick, "\(name): Take Photo is read before Q", file: file, line: line)
        }
    }

    /// The owner's decision of 2026-12-07: VoiceOver reads Take Photo before the photos button
    /// beside it, though the row is drawn with the photos button first. Only the reading order
    /// changes: at the default and the largest text size, after a photo, and in the Lock Screen
    /// camera; on iPad the control column already reads the shutter first.
    @MainActor
    func testVoiceOverReadsTakePhotoBeforeThePhotosButton() throws {
        var app = launch("slowSaving")
        XCTAssertTrue(openPhotos(app).appears(timeout: 20))
        waitForTheShutter(app)
        try assertTakePhotoIsReadFirst(app, photos: "openPhotos", "before the first photo")
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 20))
        try assertTakePhotoIsReadFirst(app, photos: "Last Photo", "after a photo")

        app = launch("slowSaving", extraArguments: Self.largestTextSize)
        XCTAssertTrue(openPhotos(app).appears(timeout: 20))
        waitForTheShutter(app)
        try assertTakePhotoIsReadFirst(app, photos: "openPhotos", "at the largest text size")

        app = launch("slowSaving", extraArguments: ["-NopeSimulatedLockScreenCamera"])
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 20))
        try assertTakePhotoIsReadFirst(app, photos: "Last Photo", "in the Lock Screen camera")
    }

    // MARK: - 3. Close-up focus

    /// The close-up hint has About Close-Up Focus, which opens Settings on Honesty with Lenses
    /// Never Switch on Their Own on screen; the entry names the ultra wide lens, which can focus
    /// here. The hint's three buttons pass the audit.
    @MainActor
    func testAboutCloseUpFocusOpensTheHonestyEntry() throws {
        let app = launch("tooClose")
        let about = app.buttons["About Close-Up Focus"]
        XCTAssertTrue(about.appears(timeout: 20))
        XCTAssertTrue(app.buttons["Dismiss"].exists)
        XCTAssertTrue(app.buttons["Switch to Ultra Wide"].exists)
        try audit(app)
        about.tap()
        XCTAssertTrue(app.navigationBars["Honesty"].appears(timeout: 10))
        let entry = closeUpEntry(app)
        XCTAssertTrue(entry.appears(timeout: 5))
        XCTAssertTrue(entry.isHittable, "the entry is scrolled into view")
        XCTAssertTrue(entry.label.contains("Lenses Never Switch on Their Own"))
        XCTAssertTrue(entry.label.contains("try the Ultra Wide lens (0.5×)"))
        XCTAssertFalse(entry.label.contains(" cm"), "a distance is shown")
        try audit(app, afterScrolling: true)
    }

    /// The hint at the largest text size: Switch to Ultra Wide wraps within the hint, and the
    /// hint's buttons lie inside the window, so the column doesn't widen (issue #221).
    @MainActor
    func testTheCloseUpHintAtTheLargestTextSize() throws {
        let app = launch("tooClose", extraArguments: Self.largestTextSize)
        let about = app.buttons["About Close-Up Focus"]
        XCTAssertTrue(about.appears(timeout: 20))
        assertInsideWindowWidth(app, [
            ("Switch to Ultra Wide", app.buttons["Switch to Ultra Wide"]),
            ("Dismiss", app.buttons["Dismiss"].firstMatch),
            ("About Close-Up Focus", about),
        ])
        try auditScrollingScreen(app, checksContrast: !isPad)
    }

    /// The realistic close-up: autofocus searches on the way in to the nearest position, then
    /// the lens rests there; the hint comes.
    @MainActor
    func testACloseUpSweepBringsTheHint() throws {
        let app = launch("closeUpSweep")
        XCTAssertTrue(element(app, containing: "The subject may be too close to focus.").appears(timeout: 20))
        XCTAssertTrue(app.buttons["Switch to Ultra Wide"].exists)
    }

    /// Too Close Hint in Settings › Screen: on by default, and off, the hint leaves the camera. A UI
    /// test, because the switch's way to the camera screen needs the running app; the rules are
    /// unit-tested (`AutoControlsTests`, `ShootingModesSettingsTests`).
    @MainActor
    func testTheTooCloseHintSwitch() throws {
        let app = launch("tooClose")
        let hint = element(app, containing: "The subject may be too close to focus.")
        XCTAssertTrue(hint.appears(timeout: 20), "on by default")
        openSettingsScreen(app)
        let row = settingsListElement(app, "settings.tooCloseHint")
        XCTAssertTrue(self.row(row, shows: "Too Close Hint"), row.debugDescription)
        XCTAssertEqual(switchValue(row), "1")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        // Found again: the audit scrolls the list, and can leave the row under a bar.
        flipSwitch(settingsListElement(app, "settings.tooCloseHint"))
        XCTAssertEqual(switchValue(settingsListElement(app, "settings.tooCloseHint")), "0")
        closeSettingsToCamera(app)
        XCTAssertFalse(hint.appears(timeout: 3), "off: no hint")
    }

    /// Lens Buttons in mm in Settings › Screen: off by default, and on, the lens buttons name the
    /// lenses by focal length. A UI test, because the switch's way to the camera's lens buttons
    /// needs the running app; the rules are unit-tested (`LensFocalLengthTests`,
    /// `NopeSettingsTests`). The scenario's lenses are 13 mm and 24 mm.
    @MainActor
    func testTheLensButtonsInMillimetersSwitch() throws {
        let app = launch("tooClose")
        let wide = app.buttons["Wide"]
        XCTAssertTrue(wide.appears(timeout: 20))
        XCTAssertEqual(wide.value as? String, "1×", "off by default")
        openSettingsScreen(app)
        let row = settingsListElement(app, "settings.lensButtonsInMillimeters")
        XCTAssertTrue(self.row(row, shows: "Lens Buttons in mm"), row.debugDescription)
        XCTAssertEqual(switchValue(row), "0")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        // Found again: the audit scrolls the list, and can leave the row under a bar.
        flipSwitch(settingsListElement(app, "settings.lensButtonsInMillimeters"))
        XCTAssertEqual(switchValue(settingsListElement(app, "settings.lensButtonsInMillimeters")), "1")
        closeSettingsToCamera(app)
        XCTAssertEqual(app.buttons["Wide"].value as? String, "24 millimeters")
        XCTAssertEqual(app.buttons["Ultra Wide"].value as? String, "13 millimeters")
    }

    /// The Honesty page with the new entries at the largest text size, right to left and in
    /// night mode.
    @MainActor
    func testHonestyEntriesAtTheLargestTextSizeRightToLeftAndInNightMode() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft, Self.nightModeOn] {
            let app = launch("aids", extraArguments: arguments)
            openSettings(app)
            // Through search: at the largest text size the Honesty row is far down the list.
            searchSettings(app, for: "macro")
            let result = app.buttons["settings.search.settings.honesty"]
            XCTAssertTrue(result.appears(timeout: 5))
            result.tap()
            XCTAssertTrue(app.navigationBars["Honesty"].appears(timeout: 5))
            let entry = closeUpEntry(app)
            scrollUntilHittable(app, entry)
            XCTAssertTrue(entry.exists)
            try audit(app, afterScrolling: true, checksContrast: !isPad || arguments != Self.nightModeOn)
        }
    }

    // MARK: - 4. The steady hint

    /// The dim scene shows the hint with Manual Controls off; turning them on removes it, and
    /// it stays away while a 1 s shutter is set.
    @MainActor
    func testTheSteadyHintLeavesWithManualControls() throws {
        let app = launch("dimLight")
        let hint = element(app, containing: "Hold it steady or use a tripod.")
        XCTAssertTrue(hint.appears(timeout: 20))
        let manual = app.buttons["ManualControlsButton"]
        XCTAssertTrue(manual.appears(timeout: 5))
        manual.tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 5), "the hint stays with Manual Controls on")
        let shutter = app.buttons["Shutter"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        let slider = app.sliders["Shutter"]
        XCTAssertTrue(slider.appears(timeout: 10))
        slider.adjust(toNormalizedSliderPosition: 1)
        XCTAssertFalse(hint.appears(timeout: 3))
        try audit(app)
    }

    // MARK: - 5. The focus square and Lock

    /// A tap shows Lock, which fades after three seconds; a second tap brings it back; touch
    /// and hold locks, and AE/AF never fades.
    @MainActor
    func testTheFocusSquareAndLockFadeAfterATap() throws {
        let app = launch("aids")
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 20))
        waitForTheShutter(app)
        viewfinder.tap()
        let lock = app.buttons["Lock Focus and Exposure"]
        // A fast poll: Lock shows for three seconds.
        XCTAssertTrue(waitUntil(timeout: .seconds(5), poll: .milliseconds(50)) { lock.exists }, "Lock didn't show")
        XCTAssertTrue(lock.waitForNonExistence(timeout: 8), "Lock didn't fade")
        // The viewfinder keeps its action, so the lock needs no timing.
        XCTAssertTrue(viewfinder.exists)
        viewfinder.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5), poll: .milliseconds(50)) { lock.exists }, "a second tap brings Lock back")
        // On the iPad Simulator the test's press and hold arrives as a tap (docs/TESTING.md,
        // issue #146).
        guard !isPad else { return }
        viewfinder.press(forDuration: 1.2)
        let unlock = app.buttons["Unlock Focus and Exposure"]
        XCTAssertTrue(unlock.appears(timeout: 10))
        // Fixed wait: the test checks that a locked square doesn't fade, so time has to pass.
        Thread.sleep(forTimeInterval: 5)
        XCTAssertTrue(unlock.exists, "a locked square faded")
        XCTAssertTrue(app.buttons["Exposure and Focus Lock"].exists)
        try audit(app)
    }

    /// With VoiceOver or Switch Control on (simulated: the Simulator runs neither), Lock stays;
    /// the tapped state passes the audit and is red in night mode.
    @MainActor
    func testTheFocusSquareStaysWithAssistiveTechnology() throws {
        let app = launch("aids", extraArguments: Self.assistiveTechnologyOn + Self.nightModeOn)
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 20))
        waitForTheShutter(app)
        viewfinder.tap()
        let lock = app.buttons["Lock Focus and Exposure"]
        XCTAssertTrue(lock.appears(timeout: 5))
        // Fixed wait: the test checks that Lock doesn't fade with assistive technology on, so time has to
        // pass.
        Thread.sleep(forTimeInterval: 5)
        XCTAssertTrue(lock.exists, "Lock faded with assistive technology on")
        XCTAssertEqual(nonRedPixels(app, outside: viewfinder.frame), 0, "Lock isn't red")
        try audit(app)
        lock.tap()
        XCTAssertTrue(app.buttons["Unlock Focus and Exposure"].appears(timeout: 10))
        try audit(app)
    }

    /// The Accessibility page says how the lock works now.
    @MainActor
    func testTheAccessibilityPageExplainsTheFade() throws {
        let app = launch("aids")
        openSettings(app)
        open(app, row: "Accessibility")
        XCTAssertTrue(app.navigationBars["Accessibility"].appears(timeout: 5))
        let first = element(app, containing: "Lock appears under the focus square for a few seconds.")
        scrollUntilHittable(app, first)
        XCTAssertTrue(first.exists)
        XCTAssertTrue(element(app, containing: "With VoiceOver or Switch Control on, the focus square and Lock stay").exists)
        try audit(app, afterScrolling: true)
    }
}
