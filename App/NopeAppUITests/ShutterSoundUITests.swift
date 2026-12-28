import XCTest

/// UI tests for Shutter Sound (issue #128; docs/design/release-1.1.md, section 2; issues #232 and
/// #233, docs/design/release-1.1-final.md, 5A and 5B): the switch on All Photo Settings, on by
/// default, after Shooting Modes and Pinch, last in the group, with the explanation of each state;
/// a stored choice kept; search by "sound" and "silent"; the row on the Accessibility page that
/// shows the value and opens the switch; the Honesty entry, last in What iOS May Still Do; presets
/// and Factory Defaults; no row where the system requires the sound. Each screen is audited in
/// light, dark and night mode, at the largest text size and right to left.
extension NopeAppUITests {
    /// The explanation while Shutter Sound is off (string 2).
    static let shutterSoundOffExplanation =
        "Off: Photivra Nope Camera asks iOS to take photos silently. iOS still plays the sound where it is required."

    /// The explanation while Shutter Sound is on (string 496, issue #232): it names Video and
    /// Silent Mode, and no device (the maintainer's wording of 2026-12-28).
    static let shutterSoundOnExplanation = "On: iOS plays its shutter sound for each photo, except in Video and in Silent Mode."

    /// The Honesty entry's statement where the person can choose (string 497, issue #233).
    static let shutterSoundHonesty =
        "The shutter sound belongs to iOS. While Shutter Sound is on, iOS plays it for each photo unless Silent Mode is on. While it is off, Photivra Nope Camera asks for silence. In Video it always asks for silence. In some countries and regions iOS always plays it."

    /// The Honesty entry's statement where iOS always plays the sound (string 498, issue #233).
    @MainActor static var shutterSoundHonestyWhereRequired: String {
        "The shutter sound belongs to iOS. On this \(isPadDevice ? "iPad" : "iPhone"), iOS always plays it for each photo, so Photivra Nope Camera has no Shutter Sound setting here."
    }

    /// Whether the tests run on an iPad.
    @MainActor static var isPadDevice: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    /// The arguments of a launch over a store with Shutter Sound off stored: the arguments
    /// domain, which the settings read as a stored value (`SimulatedShutterSound`).
    static let shutterSoundOffStored = ["-NopeSettings.shutterSound", "NO"]

    /// Opens Settings, then All Photo Settings, and checks the Shutter Sound row: after HEIF and
    /// JPEG Copies, the first of the rows on how a photo is taken, before Fast Shutter, with its
    /// title. It was in the Camera group of the Settings list before 1.3.0.
    @MainActor @discardableResult
    func checkShutterSoundRow(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        openSettingsScreen(app, file: file, line: line)
        // The row is not on the Settings list any more.
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "settings.shutterSound").firstMatch.exists,
            "Shutter Sound is still on the Settings list", file: file, line: line)
        openAllPhotoSettings(app, file: file, line: line)
        // The page is short at the default text size, so the row and its neighbors are laid out
        // together: HEIF and JPEG Copies above it, Fast Shutter below.
        let copies = settingsElement(app, "settings.copies")
        XCTAssertTrue(copies.exists, "HEIF and JPEG Copies is on All Photo Settings", file: file, line: line)
        let row = settingsListElement(app, "settings.shutterSound")
        XCTAssertTrue(row.exists && row.isHittable, "Shutter Sound is on All Photo Settings", file: file, line: line)
        XCTAssertTrue(self.row(row, shows: "Shutter Sound"), row.debugDescription, file: file, line: line)
        XCTAssertTrue(copies.exists, "HEIF and JPEG Copies is laid out above the row", file: file, line: line)
        XCTAssertLessThan(copies.frame.minY, row.frame.minY, "Shutter Sound follows the rows on what a photo is saved as", file: file, line: line)
        let fastShutter = app.descendants(matching: .any).matching(identifier: "settings.fastShutter").firstMatch
        if fastShutter.exists {
            XCTAssertLessThan(row.frame.minY, fastShutter.frame.minY, "Fast Shutter follows Shutter Sound", file: file, line: line)
        }
        return row
    }

    /// A fresh install (an empty store) has the switch on with string 496 (issue #233).
    @MainActor
    func testShutterSoundRowIsOnByDefaultAndExplainsEachState() throws {
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            useAppearance(appearance)
            let app = launch("denied")
            let row = checkShutterSoundRow(app)
            XCTAssertEqual(switchValue(row), "1", "on by default")
            XCTAssertTrue(self.row(row, shows: Self.shutterSoundOnExplanation), row.debugDescription)
            XCTAssertFalse(self.row(row, shows: Self.shutterSoundOffExplanation), row.debugDescription)
            // Not the ringer or the volume: string 3 is not in the build.
            XCTAssertFalse(self.row(row, shows: "ringer"), row.debugDescription)
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

            flipSwitch(row)
            let off = settingsListElement(app, "settings.shutterSound")
            XCTAssertEqual(switchValue(off), "0")
            XCTAssertTrue(self.row(off, shows: Self.shutterSoundOffExplanation), off.debugDescription)
            XCTAssertFalse(self.row(off, shows: Self.shutterSoundOnExplanation), off.debugDescription)
            // And on again.
            flipSwitch(settingsListElement(app, "settings.shutterSound"))
            let on = settingsListElement(app, "settings.shutterSound")
            XCTAssertEqual(switchValue(on), "1")
            XCTAssertTrue(self.row(on, shows: Self.shutterSoundOnExplanation), on.debugDescription)
            app.terminate()
        }
        useAppearance(.light)
    }

    /// A store written by 1.0.0 holds other settings and no Shutter Sound value: the switch is on
    /// (decision 143), and the other settings are as stored.
    @MainActor
    func testShutterSoundIsOnOverAStoreWrittenBy100() throws {
        let app = launch("denied", extraArguments: ["-NopeSettings.followsFaces", "YES"])
        let row = checkShutterSoundRow(app)
        XCTAssertEqual(switchValue(row), "1", "on over a 1.0.0 store")
        XCTAssertTrue(self.row(row, shows: Self.shutterSoundOnExplanation), row.debugDescription)
        leaveAllPhotoSettings(app)
        XCTAssertEqual(switchValue(settingsElement(app, "settings.focusOnFaces")), "1", "the store's own setting")
    }

    @MainActor
    func testShutterSoundRowInNightMode() throws {
        let night = launch("denied", extraArguments: Self.nightModeOn)
        let row = checkShutterSoundRow(night)
        XCTAssertEqual(switchValue(row), "1")
        XCTAssertTrue(self.row(row, shows: Self.shutterSoundOnExplanation), row.debugDescription)
        XCTAssertEqual(nonRedPixels(night, outside: .zero), 0)
        try audit(night, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testShutterSoundRowAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("denied", extraArguments: arguments)
            openSettingsScreen(app)
            let row = settingsListElement(app, "settings.shutterSound")
            XCTAssertTrue(row.exists && row.isHittable, "Shutter Sound is in Settings")
            XCTAssertTrue(self.row(row, shows: Self.shutterSoundOnExplanation), "the explanation isn't cut: \(row.debugDescription)")
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
            app.terminate()
        }
    }

    @MainActor
    func testSettingsSearchFindsShutterSoundAndItsHonestyEntry() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        for (index, word) in ["sound", "silent", "mute", "Shutter Sound"].enumerated() {
            let field = app.searchFields.firstMatch
            XCTAssertTrue(field.appears(timeout: 5))
            field.tap()
            if index > 0 {
                field.buttons.firstMatch.tap()
                field.tap()
            }
            field.typeText(word + "\n")
            let result = app.buttons["settings.search.settings.shutterSound"]
            XCTAssertTrue(result.appears(timeout: 5), "search for \"\(word)\" finds Shutter Sound")
            XCTAssertTrue(result.label.contains("All Photo Settings"), result.label)
            if ["sound", "silent"].contains(word) {
                let entry = app.buttons["settings.search.settings.honesty.shutterSound"]
                XCTAssertTrue(entry.exists, "search for \"\(word)\" finds the Honesty entry")
                XCTAssertTrue(entry.label.contains("The Shutter Sound"), entry.label)
                XCTAssertTrue(entry.label.contains("Honesty"), entry.label)
            }
            XCTAssertFalse(
                app.buttons["settings.search.settings.accessibility.shutterSound"].exists, "the Accessibility row isn't listed")
        }
        try audit(app, checksDynamicType: false, checksContrast: !isPad)

        // Choosing the switch opens All Photo Settings and scrolls to it.
        app.buttons["settings.search.settings.shutterSound"].tap()
        XCTAssertTrue(app.navigationBars[Self.allPhotoSettingsTitle].appears(timeout: 5))
        let row = app.descendants(matching: .any).matching(identifier: "settings.shutterSound").firstMatch
        XCTAssertTrue(row.appears(timeout: 5))
        settle()
        XCTAssertTrue(row.isHittable, "choosing the result scrolls to the row")
        leaveAllPhotoSettings(app)

        // Choosing the Honesty entry opens Honesty at the entry.
        searchSettings(app, for: "silent")
        let entryResult = app.buttons["settings.search.settings.honesty.shutterSound"]
        XCTAssertTrue(entryResult.appears(timeout: 5))
        entryResult.tap()
        XCTAssertTrue(app.navigationBars["Honesty"].appears(timeout: 5))
        let entry = app.descendants(matching: .any)["settings.honesty.shutterSound"]
        XCTAssertTrue(entry.appears(timeout: 5))
        settle()
        XCTAssertTrue(entry.isHittable, "the entry is scrolled into view")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testShutterSoundHonestyEntryIsLastInWhatIOSMayStillDo() throws {
        let app = launch("denied")
        openSettings(app)
        open(app, row: "Honesty")
        XCTAssertTrue(app.navigationBars["Honesty"].appears(timeout: 5))
        let entry = app.descendants(matching: .any)["settings.honesty.shutterSound"]
        var swipes = 0
        while !(entry.exists && entry.isHittable) && swipes < 10 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(entry.exists && entry.isHittable)
        // A heading (string 230) and its statement (string 6), read as one element.
        XCTAssertTrue(entry.label.hasPrefix("The Shutter Sound"), entry.label)
        XCTAssertTrue(entry.label.contains(Self.shutterSoundHonesty), entry.label)
        // After Keep Screen On, and before the next section. The page is one scrolling column, so
        // every statement and heading exists with its frame wherever it is scrolled.
        let keepScreenOn = element(app, containing: "Keep Screen On stops the screen from locking")
        XCTAssertTrue(keepScreenOn.exists)
        XCTAssertLessThan(keepScreenOn.frame.minY, entry.frame.minY, "after Keep Screen On")
        let limits = app.staticTexts["What No App Can Remove"]
        scrollUntilHittable(app, limits)
        XCTAssertTrue(limits.exists && limits.isHittable)
        XCTAssertLessThan(entry.frame.maxY, limits.frame.minY, "the last entry of What iOS May Still Do")
        try audit(app, afterScrolling: true, checksContrast: !isPad)
    }

    /// The Accessibility page's Shutter Sound row at the largest text size on iPad, where the audit
    /// reported the Dynamic Type finding that `isMeasuredShutterSoundRowFinding` sets aside: the
    /// title and the value are in the row, each at least one line of the body style at that size
    /// high, with the screenshot attached. That both grow at every text size is the unit test
    /// `ShutterSoundTests.theAccessibilityRowsTitleAndValueGrowAtEveryTextSize` (issue #331, S3),
    /// which replaced the nine launches this test made, on both devices.
    @MainActor
    func testShutterSoundAccessibilityRowAtTheLargestTextSizeOnIPad() throws {
        try XCTSkipUnless(isPad, "the finding was reported on iPad; the growth is a unit test (issue #331)")
        let app = launch("denied", extraArguments: Self.largestTextSize)
        openSettings(app)
        open(app, row: "Accessibility")
        XCTAssertTrue(app.navigationBars["Accessibility"].appears(timeout: 5))
        let pointer = app.buttons["settings.accessibility.shutterSound"]
        var swipes = 0
        while !(pointer.exists && pointer.isHittable) && swipes < 30 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(pointer.exists && pointer.isHittable, "the row is on the Accessibility page")
        // The body style's line at the largest accessibility size, as UIKit reports it.
        let largest = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
        let line = UIFont.preferredFont(forTextStyle: .body, compatibleWith: largest).lineHeight
        var measured: [String] = []
        for label in Self.measuredShutterSoundRowLabels {
            let text = pointer.staticTexts[label]
            XCTAssertTrue(text.exists, "\(label) is in the row")
            let frame = text.frame
            measured.append("\(label): \(frame.width) × \(frame.height)")
            XCTAssertGreaterThanOrEqual(frame.height, line.rounded(.down), "\(label) is drawn at the largest text size")
            XCTAssertTrue(pointer.frame.insetBy(dx: -1, dy: -1).contains(frame), "\(label) is inside the row")
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Shutter Sound row at the largest text size"
        shot.lifetime = .keepAlways
        add(shot)
        let sizes = XCTAttachment(string: measured.joined(separator: "\n"))
        sizes.name = "Shutter Sound row sizes"
        sizes.lifetime = .keepAlways
        add(sizes)
    }

    /// The Accessibility page's row: its value in each state the person can choose, its hint,
    /// and that choosing it shows the switch on All Photo Settings. The second launch is over a
    /// store with Off stored, which stays off (issue #233). Where the system requires the sound
    /// there is no row (``testShutterSoundHasNoRowWhereTheSystemRequiresIt()``).
    @MainActor
    func testShutterSoundAccessibilityRowShowsTheValueAndOpensTheSwitch() throws {
        for (arguments, value) in [([String](), "On"), (Self.shutterSoundOffStored, "Off")] {
            let app = launch("denied", extraArguments: arguments)
            openSettings(app)
            open(app, row: "Accessibility")
            XCTAssertTrue(app.navigationBars["Accessibility"].appears(timeout: 5))
            let pointer = app.buttons["settings.accessibility.shutterSound"]
            var swipes = 0
            while !(pointer.exists && pointer.isHittable) && swipes < 10 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(pointer.exists && pointer.isHittable, "the row is on the Accessibility page")
            XCTAssertTrue(pointer.label.hasPrefix("Shutter Sound"), pointer.label)
            XCTAssertTrue(pointer.label.contains(value), pointer.label)
            // A row that acts, not the switch: the switch is never on this page.
            XCTAssertFalse(app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Shutter Sound")).firstMatch.exists)
            // After the VoiceOver sentence, in Feedback.
            let spoken = element(app, containing: "VoiceOver says when each photo is saved")
            XCTAssertTrue(spoken.exists, "the VoiceOver sentence is beside the row")
            XCTAssertLessThan(spoken.frame.minY, pointer.frame.minY, "after the VoiceOver sentence")
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

            // The audit scrolled the page, and in the iPad popover the list then let the row go:
            // in CI (run 49976211729, an iPad shard) it was no longer there to tap. Back into view
            // first, as the Settings tests reach a row.
            XCTAssertTrue(scrollSettings(app, to: pointer).isHittable, "the row is back in view")
            pointer.tap()
            // The switch is on All Photo Settings since 1.3.0.
            XCTAssertTrue(app.navigationBars[Self.allPhotoSettingsTitle].appears(timeout: 5))
            XCTAssertFalse(app.navigationBars["Accessibility"].exists)
            let row = app.descendants(matching: .any).matching(identifier: "settings.shutterSound").firstMatch
            XCTAssertTrue(row.appears(timeout: 5))
            settle()
            XCTAssertTrue(row.isHittable, "All Photo Settings is scrolled to the Shutter Sound row")
            XCTAssertEqual(switchValue(row), value == "On" ? "1" : "0")
            app.terminate()
        }
    }

    // In build 50777708348 (ui-tests-ipad 4/7), on a runner that was failing outside the tests
    // (a 2.5-minute boot, `simctl spawn` past 60 seconds), the audit's first pass reported "Text
    // clipped" for "Shutter Sound"; the recording shows the words drawn whole, 1 to 2 points inside
    // the finding's frame, and the test passed 5 of 5 on a Mac and in build 50552561171. By the
    // maintainer's decision of 2026-12-21 the test was not changed, and its pass in the targeted
    // rerun counts, this once.
    @MainActor
    func testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize() throws {
        for arguments in [Self.nightModeOn, Self.largestTextSize] {
            let app = launch("denied", extraArguments: arguments)
            openSettings(app)
            open(app, row: "Accessibility")
            XCTAssertTrue(app.navigationBars["Accessibility"].appears(timeout: 5))
            let pointer = app.buttons["settings.accessibility.shutterSound"]
            var swipes = 0
            while !(pointer.exists && pointer.isHittable) && swipes < 30 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(pointer.exists && pointer.isHittable, "the row is on the Accessibility page")
            XCTAssertTrue(pointer.label.contains("On"), pointer.label)
            if arguments == Self.nightModeOn {
                // The back button included (items 30 and 35).
                XCTAssertEqual(nonRedPixelsOnPage(app), 0)
            }
            // At the default size on iPad the title is measured instead of audited for clipped text
            // (``measuredDefaultTexts(onPad:)``).
            let measured = arguments == Self.nightModeOn ? Self.measuredDefaultTexts(onPad: isPad)["Accessibility"] ?? [] : []
            assertMeasuredTextsWhole(app, measured, category: .large)
            try audit(
                app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad,
                measuredTexts: measured)
            app.terminate()
        }
    }

    /// Where the system requires the sound (simulated hardware), All Photo Settings and the
    /// Accessibility page have no Shutter Sound row, search for "Shutter Sound" lists only the
    /// Honesty entry, and the entry shows string 498 (issue #233; design 5B).
    @MainActor
    func testShutterSoundHasNoRowWhereTheSystemRequiresIt() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedShutterSoundRequired"])
        continuePastFirstRun(app)
        openSettings(app)
        // All Photo Settings has its other rows: Fast Shutter is there, the row isn't.
        let fastShutter = settingsListElement(app, "settings.fastShutter")
        XCTAssertTrue(fastShutter.exists, "Fast Shutter is on All Photo Settings")
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "settings.shutterSound").firstMatch.exists)
        XCTAssertFalse(app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Shutter Sound")).firstMatch.exists)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        leaveAllPhotoSettings(app)

        // No row on the Accessibility page, so VoiceOver meets no row that does nothing.
        open(app, row: "Accessibility")
        XCTAssertTrue(app.navigationBars["Accessibility"].appears(timeout: 5))
        let spoken = element(app, containing: "VoiceOver says when each photo is saved")
        scrollUntilHittable(app, spoken)
        XCTAssertTrue(spoken.exists, "the Feedback group is there")
        XCTAssertFalse(app.buttons["settings.accessibility.shutterSound"].exists, "no Shutter Sound row")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))

        // Search lists the Honesty entry only (`SettingsSearch.Availability.offersShutterSoundRow`).
        searchSettings(app, for: "Shutter Sound")
        let entryResult = app.buttons["settings.search.settings.honesty.shutterSound"]
        XCTAssertTrue(entryResult.appears(timeout: 5), "search finds the Honesty entry")
        XCTAssertFalse(app.buttons["settings.search.settings.shutterSound"].exists, "search doesn't list the row")
        XCTAssertFalse(app.buttons["settings.search.settings.accessibility.shutterSound"].exists)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)

        // The entry, with string 498: SettingsScreen passes the device's answer to HonestyScreen.
        entryResult.tap()
        XCTAssertTrue(app.navigationBars["Honesty"].appears(timeout: 5))
        let entry = app.descendants(matching: .any)["settings.honesty.shutterSound"]
        XCTAssertTrue(entry.appears(timeout: 5))
        settle()
        XCTAssertTrue(entry.isHittable, "the entry is scrolled into view")
        XCTAssertTrue(entry.label.hasPrefix("The Shutter Sound"), entry.label)
        XCTAssertTrue(entry.label.contains(Self.shutterSoundHonestyWhereRequired), entry.label)
        XCTAssertFalse(entry.label.contains(Self.shutterSoundHonesty), entry.label)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    /// The switch changes the capture itself: with Shutter Sound on, the default, a photo asks
    /// the camera for nothing, after turning it off the next photo asks for silence, and after
    /// turning it on again the next one doesn't. The simulated camera records each request's `silent`
    /// (`-NopeSimulatedSilenceLog`).
    @MainActor
    func testTheShutterSoundSwitchChangesTheCapture() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedSilenceLog"])
        continuePastFirstRun(app)
        let log = app.staticTexts["SimulatedSilenceLog"]
        XCTAssertTrue(log.appears(timeout: 10))
        XCTAssertEqual(log.label.trimmingCharacters(in: .whitespaces), "silent:", "no photo asked for anything yet")

        func takePhoto(expecting expected: String) {
            waitForTheShutter(app)
            app.buttons["Take Photo"].tap()
            let predicate = NSPredicate(format: "label == %@", expected)
            let recorded = XCTNSPredicateExpectation(predicate: predicate, object: log)
            XCTAssertEqual(XCTWaiter().wait(for: [recorded], timeout: 20), .completed, log.label)
        }
        func setShutterSound(_ value: String) {
            openSettings(app)
            let row = settingsListElement(app, "settings.shutterSound")
            flipSwitch(row)
            XCTAssertEqual(switchValue(settingsListElement(app, "settings.shutterSound")), value)
            leaveAllPhotoSettings(app)
            let done = app.buttons["Done"]
            if done.exists { done.tap() } else { app.otherElements["PopoverDismissRegion"].firstMatch.tap() }
            XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        }

        takePhoto(expecting: "silent: no")
        setShutterSound("0")
        takePhoto(expecting: "silent: no, yes")
        setShutterSound("1")
        takePhoto(expecting: "silent: no, yes, no")
    }
}
