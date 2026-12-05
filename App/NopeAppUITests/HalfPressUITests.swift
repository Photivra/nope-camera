import XCTest
import notify

/// UI tests for Half-Press (issue #130; docs/design/release-1.1.md, section 3A): the menu in
/// Settings › Camera, Focus and Exposure by default, after Shutter Sound and before Burst Limit,
/// with one explanation; "Not Available" with its reason on a device without a Camera Control;
/// search; the lock pill while a simulated light press is held, also in clean view; and the
/// sentence on the Accessibility page. Each screen is audited, in night mode, at the largest text
/// size and right to left.
extension NopeAppUITests {
    /// The explanation under the menu (string 234).
    static let halfPressExplanation = "A light press on the Camera Control locks focus, or focus and exposure, while you hold it."

    /// The Accessibility page's sentence (string 237).
    static let halfPressAccessibilitySentence = "With Half-Press on in Settings › Camera, a light press on the Camera Control locks while you hold it."

    /// The arguments for a simulated light press (`SimulatedLightPress`, Debug builds only).
    static let simulatedLightPress = ["-NopeSimulatedLightPress"]

    /// Posts a simulated light press, or its release, to the app.
    private func lightPress(_ isPressed: Bool) {
        notify_post(
            isPressed
                ? "com.photivra.nope.debug.simulatedLightPress.press" : "com.photivra.nope.debug.simulatedLightPress.release")
    }

    /// The lock pill, a status rather than a button while a light press holds it.
    @MainActor
    private func halfPressPill(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Exposure and Focus Lock")).firstMatch
    }

    /// Opens Settings and checks the Half-Press row: after Shutter Sound and before Burst Limit,
    /// with its title.
    @MainActor @discardableResult
    func checkHalfPressRow(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        openSettingsScreen(app, file: file, line: line)
        let sound = settingsElement(app, "settings.shutterSound")
        XCTAssertTrue(sound.exists, "Shutter Sound is in Settings", file: file, line: line)
        let limit = settingsElement(app, "settings.burstLimit")
        XCTAssertTrue(limit.exists, "Burst Limit is in Settings", file: file, line: line)
        let row = settingsElement(app, "settings.halfPress")
        XCTAssertTrue(row.exists && row.isHittable, "Half-Press is in Settings", file: file, line: line)
        XCTAssertTrue(self.row(row, shows: "Half-Press"), row.debugDescription, file: file, line: line)
        XCTAssertLessThan(sound.frame.minY, row.frame.minY, "Half-Press follows Shutter Sound", file: file, line: line)
        XCTAssertLessThan(row.frame.minY, limit.frame.minY, "Half-Press comes before Burst Limit", file: file, line: line)
        return row
    }

    @MainActor
    func testHalfPressRowIsFocusAndExposureByDefaultAndOffersEachChoice() throws {
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            useAppearance(appearance)
            let app = launch("denied")
            let row = checkHalfPressRow(app)
            XCTAssertTrue(self.row(row, shows: "Focus and Exposure"), "the default: \(row.debugDescription)")
            XCTAssertTrue(self.row(row, shows: Self.halfPressExplanation), row.debugDescription)
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
            for choice in ["Off", "Focus", "Focus and Exposure"] {
                chooseCopiesOption(app, choice, inRow: "settings.halfPress")
                let chosen = settingsElement(app, "settings.halfPress")
                XCTAssertTrue(self.row(chosen, shows: choice), "\(choice): \(chosen.debugDescription)")
                XCTAssertTrue(self.row(chosen, shows: Self.halfPressExplanation), "one explanation for every choice")
            }
            app.terminate()
        }
        useAppearance(.light)
    }

    @MainActor
    func testHalfPressRowIsNotAvailableWithoutACameraControl() throws {
        for arguments in [[String](), Self.nightModeOn] {
            let app = launch("denied", extraArguments: ["-NopeSimulatedNoCameraControl"] + arguments)
            let row = checkHalfPressRow(app)
            XCTAssertTrue(self.row(row, shows: "Not Available"), row.debugDescription)
            XCTAssertTrue(self.row(row, shows: "has no Camera Control."), row.debugDescription)
            XCTAssertFalse(self.row(row, shows: Self.halfPressExplanation), "no menu: \(row.debugDescription)")
            XCTAssertFalse(row.buttons.firstMatch.exists, "a value, not a dimmed menu")
            if arguments == Self.nightModeOn {
                XCTAssertEqual(nonRedPixels(app, outside: .zero), 0)
            }
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
            app.terminate()
        }
    }

    @MainActor
    func testHalfPressRowInNightModeAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.nightModeOn, Self.largestTextSize, Self.rightToLeft] {
            let app = launch("denied", extraArguments: arguments)
            openSettingsScreen(app)
            let row = settingsElement(app, "settings.halfPress")
            XCTAssertTrue(row.exists && row.isHittable, "Half-Press is in Settings")
            XCTAssertTrue(self.row(row, shows: Self.halfPressExplanation), "the explanation isn't cut: \(row.debugDescription)")
            if arguments == Self.nightModeOn {
                XCTAssertEqual(nonRedPixels(app, outside: .zero), 0)
            }
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
            app.terminate()
        }
    }

    @MainActor
    func testSettingsSearchFindsHalfPress() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        for (index, word) in ["half", "focus lock", "camera control"].enumerated() {
            let field = app.searchFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            if index > 0 {
                field.buttons.firstMatch.tap()
                field.tap()
            }
            field.typeText(word + "\n")
            let result = app.buttons["settings.search.settings.halfPress"]
            XCTAssertTrue(result.waitForExistence(timeout: 5), "search for \"\(word)\" finds Half-Press")
            XCTAssertTrue(result.label.contains("Camera"), result.label)
        }
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        app.buttons["settings.search.settings.halfPress"].tap()
        let row = app.descendants(matching: .any).matching(identifier: "settings.halfPress").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        settle()
        XCTAssertTrue(row.isHittable, "choosing the result scrolls to the row")
    }

    @MainActor
    func testALightPressShowsTheLockPillUntilLetGo() throws {
        let app = launch("manual", extraArguments: Self.simulatedLightPress)
        XCTAssertTrue(app.buttons["Take Photo"].waitForExistence(timeout: 20))
        let pill = halfPressPill(app)
        XCTAssertFalse(pill.exists)
        lightPress(true)
        XCTAssertTrue(pill.waitForExistence(timeout: 10), "the lock pill shows while the light press is held")
        XCTAssertEqual(pill.value as? String, "AE/AF")
        XCTAssertFalse(app.buttons["Exposure and Focus Lock"].exists, "a status, not a button: letting go is the unlock")
        try audit(app)
        lightPress(false)
        XCTAssertTrue(pill.waitForNonExistence(timeout: 10), "letting go unlocks")

        // In clean view too, where it is the only sign of the lock.
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].waitForExistence(timeout: 20))
        lightPress(true)
        XCTAssertTrue(pill.waitForExistence(timeout: 10), "the lock pill stays in clean view")
        try audit(app)
        lightPress(false)
        XCTAssertTrue(pill.waitForNonExistence(timeout: 10))
    }

    @MainActor
    func testALightPressWithFocusInNightModeAndAtTheLargestTextSize() throws {
        for arguments in [Self.nightModeOn, Self.largestTextSize, Self.rightToLeft] {
            let app = launch(
                "manual", extraArguments: Self.simulatedLightPress + ["-NopeSettings.halfPress", "focus"] + arguments)
            XCTAssertTrue(app.buttons["Take Photo"].waitForExistence(timeout: 20))
            lightPress(true)
            let pill = halfPressPill(app)
            XCTAssertTrue(pill.waitForExistence(timeout: 10))
            XCTAssertEqual(pill.value as? String, "AF-L")
            try audit(app, checksDynamicType: arguments == Self.largestTextSize)
            lightPress(false)
            XCTAssertTrue(pill.waitForNonExistence(timeout: 10))
            app.terminate()
        }
    }

    @MainActor
    func testALightPressDoesNothingWhenOffOrWithManualControls() throws {
        for arguments in [["-NopeSettings.halfPress", "off"], ["-NopeSettings.showsManualControls", "YES"]] {
            let app = launch("manual", extraArguments: Self.simulatedLightPress + arguments)
            XCTAssertTrue(app.buttons["Take Photo"].waitForExistence(timeout: 20))
            lightPress(true)
            XCTAssertFalse(halfPressPill(app).waitForExistence(timeout: 3), "\(arguments)")
            lightPress(false)
            app.terminate()
        }
    }

    /// The sentence on the Accessibility page, in Focus and Exposure Lock, only on a device with a
    /// Camera Control.
    ///
    /// As for the Shutter Sound row on this page, Dynamic Type is audited at the largest text size,
    /// where the sentence must also be taller than at the default size. At the default size, with
    /// the sentence scrolled to the middle of the iPhone screen, the audit reports it as "Dynamic
    /// Type font sizes are partially unsupported" (docs/plans/notes-1.1/F.md, open question 4).
    @MainActor
    func testTheAccessibilityPageSaysWhatALightPressDoes() throws {
        var defaultHeight: CGFloat = 0
        for arguments in [[String](), Self.largestTextSize] {
            let app = launch("denied", extraArguments: arguments)
            openSettings(app)
            open(app, row: "Accessibility")
            XCTAssertTrue(app.navigationBars["Accessibility"].waitForExistence(timeout: 5))
            let sentence = element(app, containing: Self.halfPressAccessibilitySentence)
            scrollUntilHittable(app, sentence)
            XCTAssertTrue(sentence.exists, "the sentence is in Focus and Exposure Lock")
            if arguments.isEmpty {
                // In the same section, after the tap to focus and Lock, and before the VoiceOver
                // sentence: all three are on screen at the default size.
                let tap = element(app, containing: "Lock appears under the focus square for a few seconds.")
                let voiceOver = element(app, containing: "With VoiceOver or Switch Control on, the focus square and Lock stay")
                XCTAssertTrue(tap.exists && voiceOver.exists)
                XCTAssertLessThan(tap.frame.minY, sentence.frame.minY)
                XCTAssertLessThan(sentence.frame.minY, voiceOver.frame.minY)
                defaultHeight = sentence.frame.height
            } else {
                XCTAssertGreaterThan(sentence.frame.height, defaultHeight * 1.5, "the sentence grows with the text size")
            }
            try audit(
                app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
            app.terminate()
        }
        // Without a Camera Control the page doesn't name it.
        let app = launch("denied", extraArguments: ["-NopeSimulatedNoCameraControl"])
        openSettings(app)
        open(app, row: "Accessibility")
        XCTAssertTrue(app.navigationBars["Accessibility"].waitForExistence(timeout: 5))
        XCTAssertFalse(element(app, containing: Self.halfPressAccessibilitySentence).exists)
    }
}
