import XCTest

/// UI tests for the controls the person chose to see (issue #441): the page in Settings, opened from
/// its row and from Manual Tools, and the camera's row and list with fewer controls. The rules are
/// unit-tested (`ManualControlVisibilityTests`, `ManualControlsSettingsTests`).
extension NopeAppUITests {
    /// Manual controls on, with only ISO, the shutter and white balance shown.
    private static let threeControls = [
        "-NopeSettings.showsManualControls", "YES",
        "-NopeSettings.hiddenManualControls", "(aperture, exposureCompensation, focus)",
    ]

    /// The switch of a control on the page, scrolled into view.
    @MainActor
    private func controlSwitch(_ app: XCUIApplication, _ control: String) -> XCUIElement {
        scrollSettings(app, to: app.switches.matching(identifier: "settings.manualControls.\(control)").firstMatch)
    }

    /// Hiding a control set by hand takes it out of the camera's row and puts it on Auto: shown again,
    /// it reads Auto. The page opens from Manual Tools.
    @MainActor
    func testHidingAManualControlTakesItOutOfTheRow() throws {
        let app = launch("manual", extraArguments: ["-NopeSettings.showsManualControls", "YES"])
        let iso = app.buttons["ISO"].firstMatch
        XCTAssertTrue(iso.appears(timeout: 20))
        iso.tap()
        app.buttons["Increase"].firstMatch.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { (iso.value as? String)?.hasPrefix("Manual") == true })
        iso.tap()

        openManualTools(app)
        let link = app.buttons["manualTools.controlsShown"]
        if !link.isHittable { scrollUntilHittable(app, link) }
        XCTAssertTrue(link.label.contains("All") || (link.value as? String)?.contains("All") == true, link.debugDescription)
        link.tap()
        XCTAssertTrue(app.navigationBars["Manual Controls"].appears(timeout: 10), "the page opens")
        flipSwitch(controlSwitch(app, "iso"))
        XCTAssertEqual(switchValue(controlSwitch(app, "iso")), "0")
        try audit(
            app, checksContrast: !isPad, alsoIgnoring: { Self.isMeasuredTextSizeFinding($0, on: Self.manualControlsNotes) })
        closeSettingsToCamera(app)
        XCTAssertTrue(app.buttons["Shutter"].firstMatch.appears(timeout: 10))
        XCTAssertFalse(app.buttons["ISO"].exists, "ISO left the row")

        openSettingsScreen(app)
        let row = settingsListElement(app, "settings.manualControls")
        XCTAssertTrue(self.row(row, shows: "5 of 6"), row.debugDescription)
        row.tap()
        flipSwitch(controlSwitch(app, "iso"))
        closeSettingsToCamera(app)
        XCTAssertTrue(iso.appears(timeout: 10))
        XCTAssertTrue((iso.value as? String)?.hasPrefix("Auto") == true, "it starts on Auto: \(iso.debugDescription)")
    }

    /// Three controls share the row, all in sight, in their order, with Manual Tools at its end.
    @MainActor
    func testTheRowWithThreeManualControls() throws {
        let app = launch("manual", extraArguments: Self.threeControls)
        let tools = manualToolsButton(app)
        XCTAssertTrue(tools.appears(timeout: 20))
        let frames = ["ISO", "Shutter", "White Balance"].map { app.buttons[$0].firstMatch.frame }
        for (first, second) in zip(frames, frames.dropFirst() + [tools.frame]) {
            XCTAssertLessThan(first.maxX, second.minX, "the row's order, with nothing out of sight")
        }
        for hidden in ["Aperture", "Exposure Compensation", "Focus"] {
            XCTAssertFalse(app.buttons[hidden].exists, hidden)
        }
        try audit(app)
    }

    /// The list of the largest text sizes shows the same controls.
    @MainActor
    func testTheListWithThreeManualControls() throws {
        let app = launch("manual", extraArguments: Self.threeControls + Self.largestTextSize)
        let tools = manualToolsButton(app)
        XCTAssertTrue(tools.appears(timeout: 20))
        XCTAssertTrue(app.staticTexts["ISO"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["Aperture"].exists)
        XCTAssertFalse(app.staticTexts["Focus"].exists)
    }

    /// The page with one control left: its switch is disabled and the page says why; at the largest
    /// text size, right to left.
    @MainActor
    func testTheLastManualControlStaysOn() throws {
        let one = ["-NopeSettings.hiddenManualControls", "(aperture, exposureCompensation, focus, iso, whiteBalance)"]
        for arguments in [[], Self.largestTextSize + Self.rightToLeft] {
            let app = launchOnSettingsPage(
                "manual", page: "settings.manualControls", title: "Manual Controls", extraArguments: one + arguments)
            XCTAssertTrue(controlSwitch(app, "iso").isEnabled)
            let last = controlSwitch(app, "shutter")
            XCTAssertEqual(switchValue(last), "1")
            XCTAssertFalse(last.isEnabled)
            try audit(
                app, checksContrast: !isPad, alsoIgnoring: { Self.isMeasuredTextSizeFinding($0, on: Self.manualControlsNotes) })
            // At the largest text size the note is below the screen, and the list loads it only when it comes near.
            let note = element(app, containing: "At least one control stays on")
            scrollSettings(app, to: note)
            XCTAssertTrue(note.exists)
        }
    }

    /// The notes of the Manual Controls page that the audit reported at the default text size as "Dynamic
    /// Type font sizes are partially unsupported" (iPhone 18 Pro, iOS 27.2): the start of each.
    static let manualControlsNotes = ["At least one control stays on", "A control that is off stays on Auto"]

    /// Each of ``manualControlsNotes`` is larger at every one of the nine text sizes than at the size before,
    /// stays inside the window, and is as high as all its lines, so that none is cut. As for the notes on the
    /// Format page, what is compared is the height of a line.
    @MainActor
    func testManualControlsNotesGrowAtEveryTextSize() throws {
        // Every text and size is measured, and each failure reported, not only the first.
        continueAfterFailure = true
        var lineHeights: [String: [CGFloat]] = [:]
        try atEveryTextSize { size in
            launchOnSettingsPage(
                "manual", page: "settings.manualControls", title: "Manual Controls",
                extraArguments: ["-NopeSettings.hiddenManualControls", "(aperture, exposureCompensation, focus, iso, whiteBalance)"] + size)
        } measure: { app, category in
            for start in Self.manualControlsNotes {
                let note = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
                // The list makes a row only as it scrolls near.
                for _ in 0..<12 where !note.exists { app.asHeld.swipeUp(velocity: .slow) }
                XCTAssertTrue(note.exists, "\(start) at \(category)")
                guard note.exists else { continue }
                let frame = note.frame
                NSLog("Manual Controls note %@: %@ %.1f x %.1f", category, start, frame.width, frame.height)
                XCTAssertGreaterThanOrEqual(frame.minX, 0, "\(start) at \(category)")
                XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX, "\(start) at \(category)")
                // The list keeps 28 points above and below a note between two sections.
                let (line, isWhole) = Self.lineHeight(
                    in: frame, of: note.label, style: .footnote, at: category, margins: CGSize(width: 40, height: 28))
                XCTAssertTrue(isWhole, "\(start) is cut off at \(category)")
                TextSizeRun.record(start, at: category, frame.size)
                // The row itself where its width is the same at every size, as on every iPhone: a row of one
                // line is 6 points higher than its line and the 28, so there a line's height misleads
                // (the open iPhone Duo, whose first note takes one line up to XL).
                lineHeights[start, default: []].append(isPad ? line : frame.height)
            }
        }
        for start in Self.manualControlsNotes {
            let grown = lineHeights[start] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, start)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(start) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }
}
