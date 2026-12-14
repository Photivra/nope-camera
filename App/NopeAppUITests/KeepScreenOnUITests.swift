import XCTest

/// UI tests for Keep Screen On (issue #97, `docs/design/keep-screen-on.md`) and for a series on
/// a screen that is already dark (issue #99): the row in Settings › Screen, off by default, its
/// explanation and search; the dimming and the Brighten Screen cover; not used under a sheet or
/// while Battery Low shows; with accessibility audits in light, dark and night mode, at the
/// largest text size and right to left.
///
/// The times are shortened with `-NopeKeepScreenOnSeconds` (``keepScreenOnTimes``), and the
/// screen's brightness starts at a known value with `-NopeSimulatedBrightness`. The idle timer
/// itself can't be read by XCTest; the unit tests (`KeepScreenOnTests`) cover it.
extension NopeAppUITests {
    /// Keep Screen On on, dimming after 4 seconds (2 in Low Power Mode), the limit after 60, on
    /// a screen at 80%.
    static let keepScreenOnTimes = [
        "-NopeSettings.keepsScreenOn", "YES", "-NopeKeepScreenOnSeconds", "4,2,60", "-NopeSimulatedBrightness", "0.8",
    ]

    /// As ``keepScreenOnTimes``, dimming after 15 seconds and the limit after 120: for the tests
    /// that must do something before the screen dims (open Settings, tap the shutter after the
    /// cover goes), which a slow runner didn't always do within 4 seconds.
    static let slowKeepScreenOnTimes = [
        "-NopeSettings.keepsScreenOn", "YES", "-NopeKeepScreenOnSeconds", "15,2,120", "-NopeSimulatedBrightness", "0.8",
    ]

    /// The Dim After note, under every choice.
    static let dimAfterNote = "With Keep Screen On, the screen dims after this long without a touch or photo."

    /// The Dim After note's addition with Never chosen. The string has device variants: it
    /// names the iPad on an iPad and the phone on an iPhone.
    @MainActor var dimAfterNeverNote: String {
        let device = isPad ? "iPad" : "phone"
        return "Never uses more battery and can warm the \(device). The screen still dims in Low Power Mode and when the \(device) is hot."
    }

    /// The cover of the dimmed screen.
    @MainActor
    func brightenScreen(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["Brighten Screen"]
    }

    @MainActor
    func testKeepScreenOnRow() throws {
        // Light, then dark in the same run on iPhone (``inLightAndDark(navigationBar:_:_:)``).
        try inLightAndDark(navigationBar: "Settings", {
            let app = launch("denied")
            openSettingsScreen(app)
            return app
        }) { app in
            let red = settingsElement(app, "settings.redViewfinder")
            let row = settingsElement(app, "settings.keepScreenOn")
            XCTAssertTrue(row.exists, "Keep Screen On is in Settings")
            XCTAssertTrue(row.label.hasPrefix("Keep Screen On"), row.label)
            XCTAssertTrue(row.label.contains("While the camera is showing, the screen stays on for 30 minutes"), row.label)
            XCTAssertTrue(row.label.contains("Not used while Battery Low shows."), row.label)
            // The dimming moved to Dim After (issue #119).
            XCTAssertFalse(row.label.contains("dims after"), row.label)
            if red.exists {
                XCTAssertLessThan(red.frame.minY, row.frame.minY, "Keep Screen On comes after Red Viewfinder")
            }
            XCTAssertEqual(row.switches.firstMatch.value as? String, "0", "off by default")
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        }
        let night = launch("denied", extraArguments: Self.nightModeOn)
        openSettingsScreen(night)
        let row = settingsElement(night, "settings.keepScreenOn")
        XCTAssertTrue(row.exists)
        // The night row is the switch itself (NightModeSwitch).
        XCTAssertEqual(row.value as? String ?? row.switches.firstMatch.value as? String, "0")
        XCTAssertEqual(nonRedPixels(night, outside: .zero), 0)
        try audit(night, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        // Night Mode's explanation no longer says the app never changes the brightness.
        let nightMode = settingsElement(night, "settings.nightMode")
        XCTAssertTrue(nightMode.label.contains("Night Mode doesn't change the screen's brightness."), nightMode.label)
    }

    @MainActor
    func testKeepScreenOnRowAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("denied", extraArguments: arguments)
            openSettingsScreen(app)
            // Near the end of a long list at the largest size: short drags inside the list until it
            // is in view below the navigation bar.
            let row = settingsElement(app, "settings.keepScreenOn")
            XCTAssertTrue(row.exists && row.isHittable, "Keep Screen On is in Settings")
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
            app.terminate()
        }
    }

    @MainActor
    func testKeepScreenOnDimsAndBrightens() throws {
        let app = launch("allow", extraArguments: Self.slowKeepScreenOnTimes)
        continuePastFirstRun(app)
        let cover = brightenScreen(app)
        XCTAssertTrue(cover.appears(timeout: 40), "the screen didn't dim")
        XCTAssertEqual(cover.value as? String, "Screen dimmed to save battery. Tap to brighten it.")
        try audit(app)
        // The first touch only brightens.
        cover.tap()
        XCTAssertTrue(cover.waitForNonExistence(timeout: 5))
        XCTAssertFalse(lastPhoto(app, says: "Saved", timeout: 1), "the touch took no photo")
        // It dims again after the same time without a touch.
        XCTAssertTrue(cover.appears(timeout: 40), "the screen didn't dim again")
        // A photo from a hardware shutter or Siri while dimmed is taken; the screen stays dimmed.
        cover.tap()
        XCTAssertTrue(cover.waitForNonExistence(timeout: 5))
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 15))
    }

    @MainActor
    func testKeepScreenOnInNightMode() throws {
        let app = launch("allow", extraArguments: Self.keepScreenOnTimes + Self.nightModeOn)
        continuePastFirstRun(app)
        let cover = brightenScreen(app)
        XCTAssertTrue(cover.appears(timeout: 20), "the screen didn't dim")
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0, "the cover isn't red on black")
        try audit(app)
    }

    @MainActor
    func testKeepScreenOffDoesNotDim() throws {
        let app = launch("allow", extraArguments: ["-NopeKeepScreenOnSeconds", "2,1,60", "-NopeSimulatedBrightness", "0.8"])
        continuePastFirstRun(app)
        XCTAssertFalse(brightenScreen(app).appears(timeout: 8), "the screen dimmed with Keep Screen On off")
    }

    @MainActor
    func testKeepScreenOnNotUsedUnderASheet() throws {
        let app = launch("allow", extraArguments: Self.slowKeepScreenOnTimes)
        continuePastFirstRun(app)
        openSettings(app)
        // Settings over the camera: not used, so nothing dims under it, for longer than the
        // 15 seconds after which the camera would dim.
        XCTAssertFalse(brightenScreen(app).appears(timeout: 20), "the screen dimmed under Settings")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        // Back on the camera, the count starts again: no cover at once, then after the time.
        XCTAssertFalse(brightenScreen(app).exists, "the screen dimmed at once after the sheet closed")
        XCTAssertTrue(brightenScreen(app).appears(timeout: 40), "the screen didn't dim on the camera")
    }

    @MainActor
    func testKeepScreenOnNotUsedWhileBatteryLowShows() throws {
        let app = launch("noRAW", extraArguments: Self.keepScreenOnTimes + ["-NopeSimulatedDeviceStatus", "lowBattery"])
        let chip = app.buttons["Warning. Battery Low"]
        XCTAssertTrue(chip.appears(timeout: 10))
        XCTAssertTrue(
            (chip.value as? String)?.contains("Charge the device soon to keep taking photos. Keep Screen On is not used now.") == true,
            chip.value as? String ?? "")
        XCTAssertFalse(brightenScreen(app).appears(timeout: 8), "the screen dimmed while Battery Low shows")
        try audit(app)
        app.terminate()
        // Low Power Mode has its own sentence, with the same addition.
        let lowPower = launch("noRAW", extraArguments: Self.keepScreenOnTimes + ["-NopeSimulatedDeviceStatus", "lowBatteryLowPower"])
        let lowPowerChip = lowPower.buttons["Warning. Battery Low"]
        XCTAssertTrue(lowPowerChip.appears(timeout: 10))
        XCTAssertTrue(
            (lowPowerChip.value as? String)?.contains("Low Power Mode is on. Keep Screen On is not used now.") == true,
            lowPowerChip.value as? String ?? "")
        lowPower.terminate()
        // With the switch off, the warning says nothing about it.
        let off = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", "lowBattery"])
        let offChip = off.buttons["Warning. Battery Low"]
        XCTAssertTrue(offChip.appears(timeout: 10))
        XCTAssertFalse((offChip.value as? String)?.contains("Keep Screen On") == true)
    }

    @MainActor
    func testSettingsSearchFindsKeepScreenOn() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        for (index, word) in ["auto-lock", "awake", "Keep Screen On"].enumerated() {
            let field = app.searchFields.firstMatch
            XCTAssertTrue(field.appears(timeout: 5))
            field.tap()
            if index > 0 {
                field.buttons.firstMatch.tap()
                // As in testSettingsSearchFindsEveryRootRowByName: clearing ends the search on iPad.
                field.tap()
            }
            field.typeText(word + "\n")
            let result = app.buttons["settings.search.settings.keepScreenOn"]
            XCTAssertTrue(result.appears(timeout: 5), "search for \"\(word)\" finds Keep Screen On")
            XCTAssertTrue(result.label.contains("Screen"), result.label)
        }
        app.buttons["settings.search.settings.keepScreenOn"].tap()
        let row = app.descendants(matching: .any).matching(identifier: "settings.keepScreenOn").firstMatch
        XCTAssertTrue(row.appears(timeout: 5))
        settle()
        XCTAssertTrue(row.isHittable, "choosing the result scrolls to the row")
    }

    @MainActor
    func testKeepScreenOnPresetRoundTrip() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        let row = settingsElement(app, "settings.keepScreenOn")
        flipSwitch(row)
        XCTAssertEqual(switchValue(row), "1")
        settle()
        openPresetsRow(app)
        savePreset(app, named: "Tripod")
        // Factory Defaults turns it off; the preset turns it on again.
        factoryDefaults(app).tap()
        XCTAssertTrue(element(app, containing: "Factory Defaults applied.").appears(timeout: 5))
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.keepScreenOn")), "0", "Factory Defaults turns it off")
        openPresetsRow(app)
        app.buttons["Tripod"].tap()
        XCTAssertTrue(element(app, containing: "applied.").appears(timeout: 5))
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        XCTAssertEqual(switchValue(settingsElement(app, "settings.keepScreenOn")), "1", "the preset turns it on")
    }

    /// A Settings switch's value: the system switch inside a row, or the row itself in night mode.
    @MainActor
    func switchValue(_ row: XCUIElement) -> String? {
        let inner = row.switches.firstMatch
        return (inner.exists ? inner.value : row.value) as? String
    }

    /// Issue #99: an interval series on a screen already at 10% or darker doesn't dim it and
    /// shows no Brighten Screen cover; above 10% it still does.
    @MainActor
    func testSeriesDoesNotDimAScreenAlreadyDark() throws {
        let app = launch("allow", extraArguments: ["-NopeSimulatedBrightness", "0.05"])
        continuePastFirstRun(app)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20))
        chooseDrive(app, "Interval")
        shutter.tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        XCTAssertFalse(brightenScreen(app).appears(timeout: 8), "a dark screen was dimmed")
        app.terminate()
        let bright = launch("allow", extraArguments: ["-NopeSimulatedBrightness", "0.5"])
        continuePastFirstRun(bright)
        let brightShutter = bright.buttons["Take Photo"]
        XCTAssertTrue(brightShutter.appears(timeout: 20))
        chooseDrive(bright, "Interval")
        brightShutter.tap()
        XCTAssertTrue(brightenScreen(bright).appears(timeout: 15), "the series didn't dim the screen")
    }

    // MARK: - Dim After (issue #119)

    /// Checks the Dim After row of Settings, opened at launch on the row
    /// (``dimAfterRowAtLaunch``): right after Keep Screen On, 2 Minutes by default, with its note
    /// and without the note for Never.
    @MainActor @discardableResult
    func checkDimAfterRow(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 20), file: file, line: line)
        let keep = settingsElement(app, "settings.keepScreenOn")
        let row = settingsElement(app, "settings.dimAfter")
        XCTAssertTrue(row.exists, "Dim After is in Settings", file: file, line: line)
        XCTAssertTrue(row.label.contains("Dim After") || self.row(row, shows: "Dim After"), row.debugDescription, file: file, line: line)
        XCTAssertTrue(self.row(row, shows: Self.dimAfterNote), row.debugDescription, file: file, line: line)
        if keep.exists, keep.isHittable {
            XCTAssertLessThan(keep.frame.minY, row.frame.minY, "Dim After follows Keep Screen On", file: file, line: line)
        }
        return row
    }

    /// The launch arguments that open Settings on its list at the Dim After row (issue #157). The
    /// Dim After tests only need the row's state; the list and its Keep Screen On row beside Dim
    /// After are opened by tapping in `testKeepScreenOnRow`.
    static let dimAfterRowAtLaunch = settingsPageArguments("settings", row: "settings.dimAfter")

    @MainActor
    func testDimAfterRow() throws {
        // Light, then dark in the same run on iPhone (``inLightAndDark(navigationBar:_:_:)``). The
        // checks end on 2 Minutes, the default, as they start.
        try inLightAndDark(navigationBar: "Settings", { launch("denied", extraArguments: Self.dimAfterRowAtLaunch) }) { app in
            let row = checkDimAfterRow(app)
            XCTAssertTrue(self.row(row, shows: "2 Minutes"), "2 Minutes by default: \(row.debugDescription)")
            XCTAssertFalse(self.row(row, shows: "Never uses more battery"), "no Never note by default")
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
            // Usable with Keep Screen On off; each choice shows, and Never adds its cost.
            for choice in ["1 Minute", "5 Minutes", "Never", "2 Minutes"] {
                chooseCopiesOption(app, choice, inRow: "settings.dimAfter")
                let chosen = settingsElement(app, "settings.dimAfter")
                XCTAssertTrue(self.row(chosen, shows: choice), "\(choice): \(chosen.debugDescription)")
                XCTAssertTrue(self.row(chosen, shows: Self.dimAfterNote), choice)
                XCTAssertEqual(self.row(chosen, shows: dimAfterNeverNote), choice == "Never", choice)
                if choice == "Never" {
                    try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
                }
            }
        }
        // Night mode: red on black, with the Never note.
        let night = launch("denied", extraArguments: Self.nightModeOn + ["-NopeSettings.dimAfter", "never"] + Self.dimAfterRowAtLaunch)
        let row = checkDimAfterRow(night)
        XCTAssertTrue(self.row(row, shows: dimAfterNeverNote), row.debugDescription)
        XCTAssertEqual(nonRedPixels(night, outside: .zero), 0)
        try audit(night, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testDimAfterRowAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("denied", extraArguments: arguments + ["-NopeSettings.dimAfter", "never"] + Self.dimAfterRowAtLaunch)
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 20))
            // Dragged wholly into view, so no row is left cut at the list's edge for the audit.
            let row = settingsElement(app, "settings.dimAfter")
            for _ in 0..<30 where !(row.exists && row.isHittable) { app.swipeUp() }
            XCTAssertTrue(row.exists && row.isHittable, "Dim After is in Settings")
            XCTAssertTrue(self.row(row, shows: dimAfterNeverNote), "the note isn't cut: \(row.debugDescription)")
            try audit(app, afterScrolling: true, checksDynamicType: arguments == Self.largestTextSize, checksContrast: !isPad)
            app.terminate()
        }
    }

    /// The Settings clipped-text exception (issue #153) matches the Live Activity row's own texts
    /// only: not the Dim After row's texts, which #220's choice row no longer needs set aside
    /// (#141), not another clipped text, not a longer label that starts with the row's title, and
    /// not a part of its explanation.
    @MainActor
    func testTheClippedTextExceptionMatchesOnlyTheRowsTexts() {
        let rowTexts = [
            "Live Activity", "\u{200E}Live Activity\u{200E}",
            "Shows a series' progress on the Lock Screen and in the Dynamic Island when you leave Photivra Nope Camera. Counts only; the app sends nothing.",
        ]
        for text in rowTexts {
            XCTAssertTrue(Self.isLiveActivityRowText(text), text)
        }
        let otherTexts = [
            "Dim After", "\u{200E}Dim After\u{200E}", Self.dimAfterNote,
            "Never uses more battery and can warm the phone. The screen still dims in Low Power Mode and when the phone is hot.",
            "Keep Screen On", "Dim After, 2 Minutes", "Live Activity, Off", "With Keep Screen On",
            "Pinching to switch lenses is optional. The lens buttons do the same.", "2 Minutes", "Never", "", "Shows a series",
        ]
        for text in otherTexts {
            XCTAssertFalse(Self.isLiveActivityRowText(text), text)
        }
    }

    @MainActor
    func testDimAfterNeverDoesNotDim() throws {
        let app = launch("allow", extraArguments: Self.keepScreenOnTimes + ["-NopeSettings.dimAfter", "never"])
        continuePastFirstRun(app)
        XCTAssertFalse(brightenScreen(app).appears(timeout: 10), "the screen dimmed with Never")
        // Low Power Mode and heat still dim with Never: `KeepScreenOnTests` (the Simulator has
        // neither) and the device check in docs/TESTING.md.
    }

    @MainActor
    func testSettingsSearchFindsDimAfter() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        for (index, word) in ["dim", "brightness", "never", "Dim After"].enumerated() {
            let field = app.searchFields.firstMatch
            XCTAssertTrue(field.appears(timeout: 5))
            field.tap()
            if index > 0 {
                field.buttons.firstMatch.tap()
                field.tap()
            }
            field.typeText(word + "\n")
            let result = app.buttons["settings.search.settings.dimAfter"]
            XCTAssertTrue(result.appears(timeout: 5), "search for \"\(word)\" finds Dim After")
            XCTAssertTrue(result.label.contains("Screen"), result.label)
        }
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        app.buttons["settings.search.settings.dimAfter"].tap()
        let row = app.descendants(matching: .any).matching(identifier: "settings.dimAfter").firstMatch
        XCTAssertTrue(row.appears(timeout: 5))
        settle()
        XCTAssertTrue(row.isHittable, "choosing the result scrolls to the row")
    }
}
