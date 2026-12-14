import XCTest

/// UI tests for Shutter Sound (issue #128; docs/design/release-1.1.md, section 2; issues #232 and
/// #233, docs/design/release-1.1-final.md, 5A and 5B): the switch in Settings › Camera, on by
/// default, after Shooting Modes and Pinch, last in the group, with the explanation of each state;
/// a stored choice kept; search by "sound" and "silent"; the row on the Accessibility page that
/// shows the value and opens the switch; the Honesty entry, last in What iOS May Still Do; presets
/// and Factory Defaults; no row where the system requires the sound. Each screen is audited in
/// light, dark and night mode, at the largest text size and right to left.
extension NopeAppUITests {
    /// The explanation while Shutter Sound is off (string 2).
    static let shutterSoundOffExplanation =
        "Off: Photivra Nope Camera asks iOS to take photos silently. iOS still plays the sound where it is required."

    /// The explanation while Shutter Sound is on (string 496, issue #232): it names Silent Mode,
    /// and the iPad on iPad.
    @MainActor static var shutterSoundOnExplanation: String {
        "On: iOS plays its shutter sound for each photo, except when your \(isPadDevice ? "iPad" : "iPhone") is in Silent Mode."
    }

    /// The Honesty entry's statement where the person can choose (string 497, issue #233).
    static let shutterSoundHonesty =
        "The shutter sound belongs to iOS. While Shutter Sound is on, iOS plays it for each photo unless Silent Mode is on. While it is off, Photivra Nope Camera asks for silence. In some countries and regions iOS always plays it."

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
            let off = settingsElement(app, "settings.shutterSound")
            XCTAssertEqual(switchValue(off), "0")
            XCTAssertTrue(self.row(off, shows: Self.shutterSoundOffExplanation), off.debugDescription)
            XCTAssertFalse(self.row(off, shows: Self.shutterSoundOnExplanation), off.debugDescription)
            // And on again.
            flipSwitch(settingsElement(app, "settings.shutterSound"))
            let on = settingsElement(app, "settings.shutterSound")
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
            let row = settingsElement(app, "settings.shutterSound")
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
        XCTAssertTrue(row.appears(timeout: 5))
        settle()
        XCTAssertTrue(row.isHittable, "choosing the result scrolls to the row")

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

    /// The Accessibility page's Shutter Sound row grows at every text size, the measurement behind
    /// `isMeasuredShutterSoundRowFinding`: the title's and the value's sizes at each text size from
    /// Large to the largest, attached to the result, each larger than at the size before.
    @MainActor
    func testShutterSoundAccessibilityRowGrowsAtEveryTextSize() throws {
        let categories = [
            "L", "XL", "XXL", "XXXL", "AccessibilityM", "AccessibilityL", "AccessibilityXL", "AccessibilityXXL",
            "AccessibilityXXXL",
        ]
        let labels = Self.measuredShutterSoundRowLabels
        var previous: [String: CGFloat] = [:]
        var measured: [String] = []
        for category in categories {
            let app = launch("denied", extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + category])
            openSettings(app)
            open(app, row: "Accessibility")
            XCTAssertTrue(app.navigationBars["Accessibility"].appears(timeout: 5), category)
            let pointer = app.buttons["settings.accessibility.shutterSound"]
            var swipes = 0
            while !(pointer.exists && pointer.isHittable) && swipes < 30 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(pointer.exists && pointer.isHittable, "the row at \(category)")
            for label in labels {
                let text = pointer.staticTexts[label]
                guard text.exists else {
                    XCTFail("\(label) at \(category) isn't in the row")
                    continue
                }
                let frame = text.frame
                measured.append("\(category), \(label): \(frame.width) × \(frame.height)")
                // The text's area: a line that wraps gets narrower and taller.
                let area = frame.width * frame.height
                if let before = previous[label] {
                    XCTAssertGreaterThan(area, before, "\(label) isn't larger at \(category) than at the size before")
                }
                previous[label] = area
            }
            if category == categories.last {
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "Shutter Sound row at the largest text size"
                shot.lifetime = .keepAlways
                add(shot)
            }
            app.terminate()
        }
        let attachment = XCTAttachment(string: measured.joined(separator: "\n"))
        attachment.name = "Shutter Sound row sizes"
        attachment.lifetime = .keepAlways
        add(attachment)
        NSLog("Shutter Sound row sizes:\n%@", measured.joined(separator: "\n"))
    }

    /// The Accessibility page's row: its value in each state the person can choose, its hint,
    /// and that choosing it shows the switch in Settings › Camera. The second launch is over a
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

            pointer.tap()
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
            XCTAssertFalse(app.navigationBars["Accessibility"].exists)
            let row = app.descendants(matching: .any).matching(identifier: "settings.shutterSound").firstMatch
            XCTAssertTrue(row.appears(timeout: 5))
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
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
            app.terminate()
        }
    }

    @MainActor
    func testPresetsDontChangeShutterSoundAndFactoryDefaultsTurnsItOn() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        // Saved with the sound on, the default.
        openPresetsRow(app)
        savePreset(app, named: "Loud")
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.shutterSound")), "1")
        flipSwitch(settingsElement(app, "settings.shutterSound"))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.shutterSound")), "0")

        // Applying the preset keeps it off.
        openPresetsRow(app)
        app.buttons["Loud"].tap()
        XCTAssertTrue(element(app, containing: "applied.").appears(timeout: 5))
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.shutterSound")), "0", "a preset never changes it")

        // Factory Defaults turns it on (issue #233).
        openPresetsRow(app)
        factoryDefaults(app).tap()
        XCTAssertTrue(element(app, containing: "Factory Defaults applied.").appears(timeout: 5))
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        let row = settingsElement(app, "settings.shutterSound")
        XCTAssertEqual(switchValue(row), "1", "Factory Defaults turns it on")
        XCTAssertTrue(self.row(row, shows: Self.shutterSoundOnExplanation), row.debugDescription)
    }

    /// Where the system requires the sound (simulated hardware), Settings › Camera and the
    /// Accessibility page have no Shutter Sound row, search for "Shutter Sound" lists only the
    /// Honesty entry, and the entry shows string 498 (issue #233; design 5B).
    @MainActor
    func testShutterSoundHasNoRowWhereTheSystemRequiresIt() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedShutterSoundRequired"])
        continuePastFirstRun(app)
        openSettings(app)
        // The Camera group ends with its other rows: Shooting Modes is there, the row isn't.
        let modes = settingsElement(app, "settings.shootingModes")
        XCTAssertTrue(modes.exists, "Shooting Modes is in Settings")
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "settings.shutterSound").firstMatch.exists)
        XCTAssertFalse(app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Shutter Sound")).firstMatch.exists)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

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
            let row = settingsElement(app, "settings.shutterSound")
            flipSwitch(row)
            XCTAssertEqual(switchValue(settingsElement(app, "settings.shutterSound")), value)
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
