import XCTest

/// UI tests for Shutter Sound (issue #128; docs/design/release-1.1.md, section 2): the switch in
/// Settings › Camera, off by default, after Shooting Modes and Pinch, last in the group, with the explanation of
/// each state; search by "sound" and "silent"; the row on the Accessibility page that shows the
/// value and opens the switch; the Honesty entry, last in What iOS May Still Do; presets and
/// Factory Defaults. Each screen is audited in light, dark and night mode, at the largest text
/// size and right to left.
extension NopeAppUITests {
    /// The explanation while Shutter Sound is off (string 2).
    static let shutterSoundOffExplanation =
        "Off: Photivra Nope Camera asks iOS to take photos silently. iOS still plays the sound where it is required."

    /// The explanation while Shutter Sound is on (string 3b).
    static let shutterSoundOnExplanation = "On: iOS plays its shutter sound for each photo."

    /// The Honesty entry's statement (string 6).
    static let shutterSoundHonesty =
        "The shutter sound belongs to iOS. Photivra Nope Camera asks for silence unless you turn on Shutter Sound, but in some countries and regions iOS always plays it."

    /// Opens Settings and checks the Shutter Sound row: after Focus on Faces and Shooting Modes
    /// (and Pinch, where the device has it), with its title.
    @MainActor @discardableResult
    func checkShutterSoundRow(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        openSettingsScreen(app, file: file, line: line)
        // Each neighbor is scrolled into view, then the row, which sits between them: the three
        // rows are next to each other (the "denied" scenario knows no lens, so there is no Pinch
        // row), so all three are on screen once the row is.
        let faces = settingsElement(app, "settings.focusOnFaces")
        XCTAssertTrue(faces.exists, "Focus on Faces is in Settings", file: file, line: line)
        let modes = settingsElement(app, "settings.shootingModes")
        XCTAssertTrue(modes.exists, "Shooting Modes is in Settings", file: file, line: line)
        let row = settingsElement(app, "settings.shutterSound")
        XCTAssertTrue(row.exists && row.isHittable, "Shutter Sound is in Settings", file: file, line: line)
        XCTAssertTrue(self.row(row, shows: "Shutter Sound"), row.debugDescription, file: file, line: line)
        XCTAssertTrue(faces.exists && modes.exists, "the neighbors are laid out above the row", file: file, line: line)
        XCTAssertLessThan(faces.frame.minY, modes.frame.minY, "Shooting Modes follows Focus on Faces", file: file, line: line)
        XCTAssertLessThan(modes.frame.minY, row.frame.minY, "Shutter Sound follows Shooting Modes", file: file, line: line)
        let pinch = app.descendants(matching: .any).matching(identifier: "settings.pinch").firstMatch
        if pinch.exists {
            XCTAssertLessThan(pinch.frame.minY, row.frame.minY, "Shutter Sound follows Pinch", file: file, line: line)
        }
        return row
    }

    @MainActor
    func testShutterSoundRowIsOffByDefaultAndExplainsEachState() throws {
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            useAppearance(appearance)
            let app = launch("denied")
            let row = checkShutterSoundRow(app)
            XCTAssertEqual(switchValue(row), "0", "off by default")
            XCTAssertTrue(self.row(row, shows: Self.shutterSoundOffExplanation), row.debugDescription)
            XCTAssertFalse(self.row(row, shows: Self.shutterSoundOnExplanation), row.debugDescription)
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

            flipSwitch(row)
            let on = settingsElement(app, "settings.shutterSound")
            XCTAssertEqual(switchValue(on), "1")
            XCTAssertTrue(self.row(on, shows: Self.shutterSoundOnExplanation), on.debugDescription)
            XCTAssertFalse(self.row(on, shows: Self.shutterSoundOffExplanation), on.debugDescription)
            // Not the ringer or the volume: string 3 is not in the build.
            XCTAssertFalse(self.row(on, shows: "ringer"), on.debugDescription)
            // And off again.
            flipSwitch(settingsElement(app, "settings.shutterSound"))
            let off = settingsElement(app, "settings.shutterSound")
            XCTAssertEqual(switchValue(off), "0")
            XCTAssertTrue(self.row(off, shows: Self.shutterSoundOffExplanation), off.debugDescription)
            app.terminate()
        }
        useAppearance(.light)
    }

    @MainActor
    func testShutterSoundRowInNightMode() throws {
        let night = launch("denied", extraArguments: Self.nightModeOn + ["-NopeSettings.shutterSound", "YES"])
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
            let row = settingsElement(app, "settings.shutterSound")
            XCTAssertTrue(row.exists && row.isHittable, "Shutter Sound is in Settings")
            XCTAssertTrue(self.row(row, shows: Self.shutterSoundOffExplanation), "the explanation isn't cut: \(row.debugDescription)")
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
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            if index > 0 {
                field.buttons.firstMatch.tap()
                field.tap()
            }
            field.typeText(word + "\n")
            let result = app.buttons["settings.search.settings.shutterSound"]
            XCTAssertTrue(result.waitForExistence(timeout: 5), "search for \"\(word)\" finds Shutter Sound")
            XCTAssertTrue(result.label.contains("Camera"), result.label)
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

        // Choosing the switch scrolls to it.
        app.buttons["settings.search.settings.shutterSound"].tap()
        let row = app.descendants(matching: .any).matching(identifier: "settings.shutterSound").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        settle()
        XCTAssertTrue(row.isHittable, "choosing the result scrolls to the row")

        // Choosing the Honesty entry opens Honesty at the entry.
        searchSettings(app, for: "silent")
        let entryResult = app.buttons["settings.search.settings.honesty.shutterSound"]
        XCTAssertTrue(entryResult.waitForExistence(timeout: 5))
        entryResult.tap()
        XCTAssertTrue(app.navigationBars["Honesty"].waitForExistence(timeout: 5))
        let entry = app.descendants(matching: .any)["settings.honesty.shutterSound"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        settle()
        XCTAssertTrue(entry.isHittable, "the entry is scrolled into view")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testShutterSoundHonestyEntryIsLastInWhatIOSMayStillDo() throws {
        let app = launch("denied")
        openSettings(app)
        open(app, row: "Honesty")
        XCTAssertTrue(app.navigationBars["Honesty"].waitForExistence(timeout: 5))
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

    /// The Accessibility page's row: its value in each state the person can choose, its hint,
    /// and that choosing it shows the switch in Settings › Camera. The "Always On" state needs a
    /// device where the system requires the sound; its test comes with the simulated camera's
    /// launch argument for it (docs/plans/notes-1.1/C.md).
    @MainActor
    func testShutterSoundAccessibilityRowShowsTheValueAndOpensTheSwitch() throws {
        for (arguments, value) in [([String](), "Off"), (["-NopeSettings.shutterSound", "YES"], "On")] {
            let app = launch("denied", extraArguments: arguments)
            openSettings(app)
            open(app, row: "Accessibility")
            XCTAssertTrue(app.navigationBars["Accessibility"].waitForExistence(timeout: 5))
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

            pointer.tap()
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.navigationBars["Accessibility"].exists)
            let row = app.descendants(matching: .any).matching(identifier: "settings.shutterSound").firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            settle()
            XCTAssertTrue(row.isHittable, "Settings is scrolled to the Shutter Sound row")
            XCTAssertEqual(switchValue(row), value == "On" ? "1" : "0")
            app.terminate()
        }
    }

    @MainActor
    func testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize() throws {
        for arguments in [Self.nightModeOn, Self.largestTextSize] {
            let app = launch("denied", extraArguments: arguments)
            openSettings(app)
            open(app, row: "Accessibility")
            XCTAssertTrue(app.navigationBars["Accessibility"].waitForExistence(timeout: 5))
            let pointer = app.buttons["settings.accessibility.shutterSound"]
            var swipes = 0
            while !(pointer.exists && pointer.isHittable) && swipes < 30 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(pointer.exists && pointer.isHittable, "the row is on the Accessibility page")
            XCTAssertTrue(pointer.label.contains("Off"), pointer.label)
            if arguments == Self.nightModeOn {
                // The back button is the system's glass, outside night mode's reach on every pushed
                // Settings page; only it is left out, as in the Assistant Access page's test.
                let back = app.navigationBars.buttons.element(boundBy: 0).frame.insetBy(dx: -6, dy: -6)
                XCTAssertEqual(nonRedPixels(app, outside: back), 0)
            }
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
            app.terminate()
        }
    }

    @MainActor
    func testPresetsDontChangeShutterSoundAndFactoryDefaultsTurnsItOff() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        // Saved with the sound off.
        openPresetsRow(app)
        savePreset(app, named: "Quiet")
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        flipSwitch(settingsElement(app, "settings.shutterSound"))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.shutterSound")), "1")

        // Applying the preset keeps it on.
        openPresetsRow(app)
        app.buttons["Quiet"].tap()
        XCTAssertTrue(element(app, containing: "applied.").waitForExistence(timeout: 5))
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.shutterSound")), "1", "a preset never changes it")

        // Factory Defaults turns it off.
        openPresetsRow(app)
        factoryDefaults(app).tap()
        XCTAssertTrue(element(app, containing: "Factory Defaults applied.").waitForExistence(timeout: 5))
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.shutterSound")), "0", "Factory Defaults turns it off")
    }

    /// Where the system requires the sound (simulated hardware), the row shows the value Always
    /// On with its reason, never a switch (design 2.2 and 2.4), and the Accessibility row says
    /// Always On.
    @MainActor
    func testShutterSoundIsAlwaysOnWhereTheSystemRequiresIt() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedShutterSoundRequired"])
        continuePastFirstRun(app)
        openSettings(app)
        let row = settingsElement(app, "settings.shutterSound")
        XCTAssertTrue(self.row(row, shows: "Always On"), row.debugDescription)
        XCTAssertFalse(row.switches.firstMatch.exists, "a value, not a switch")
        let reason = isPad
            ? "On this iPad, iOS always plays the shutter sound. The app can't turn it off."
            : "On this iPhone, iOS always plays the shutter sound. The app can't turn it off."
        XCTAssertTrue(self.row(row, shows: reason), row.debugDescription)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        open(app, row: "Accessibility")
        XCTAssertTrue(app.navigationBars["Accessibility"].waitForExistence(timeout: 5))
        let pointer = app.buttons["settings.accessibility.shutterSound"]
        var swipes = 0
        while !(pointer.exists && pointer.isHittable) && swipes < 10 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(pointer.exists, "the row is on the Accessibility page")
        XCTAssertTrue(pointer.label.contains("Always On"), pointer.label)
    }

    /// The switch changes the capture itself: with Shutter Sound off a photo asks the camera for
    /// silence, after turning it on the next photo doesn't, and after turning it off again the
    /// next one does. The simulated camera records each request's `silent`
    /// (`-NopeSimulatedSilenceLog`).
    @MainActor
    func testTheShutterSoundSwitchChangesTheCapture() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedSilenceLog"])
        continuePastFirstRun(app)
        let log = app.staticTexts["SimulatedSilenceLog"]
        XCTAssertTrue(log.waitForExistence(timeout: 10))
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
            let row = settingsElement(app, "settings.shutterSound")
            flipSwitch(row)
            XCTAssertEqual(switchValue(settingsElement(app, "settings.shutterSound")), value)
            let done = app.buttons["Done"]
            if done.exists { done.tap() } else { app.otherElements["PopoverDismissRegion"].firstMatch.tap() }
            XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        }

        takePhoto(expecting: "silent: yes")
        setShutterSound("1")
        takePhoto(expecting: "silent: yes, no")
        setShutterSound("0")
        takePhoto(expecting: "silent: yes, no, yes")
    }
}
