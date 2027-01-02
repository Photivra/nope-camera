import XCTest

/// UI tests for the viewfinder tools kept while the controls are hidden (issue #447): that each switch
/// reaches the camera in its own mode, where only the running app shows it, and the audits. What shows and
/// what is measured is unit-tested (`CleanViewToolsTests`, `CleanViewToolRowTests`).
extension NopeAppUITests {
    /// The histogram, the readout, the grid and the level on, the controls hidden from the start.
    private static let toolsInCleanView = [
        "-NopeSettings.startsInCleanView", "YES", "-NopeSettings.overlays.showsHistogram", "YES",
        "-NopeSettings.overlays.showsLiveReadout", "YES", "-NopeSettings.overlays.showsGrid", "YES",
        "-NopeSettings.overlays.showsLevel", "YES", "-NopeSimulatedGravity", "tilted",
    ]

    /// The launch arguments that keep tools: `CleanViewTools.storedValue`, 1 and 2 for Photo's scopes and
    /// guides, 4 and 8 for Video's.
    private static func keeping(_ value: Int) -> [String] {
        ["-NopeSettings.cleanViewTools", String(value)]
    }

    /// Checks that no control but the shutter and Show Controls is on the camera.
    @MainActor
    private func assertNoControls(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons["Show Controls"].exists, file: file, line: line)
        for name in ["Wide", "Settings", "ISO", "Photo Format", "Grid"] {
            XCTAssertFalse(app.buttons[name].exists, name, file: file, line: line)
        }
        XCTAssertFalse(quickMenuButton(app).exists, "Q", file: file, line: line)
    }

    /// Photo: with every switch off everything hides; each of Photo's switches keeps its own tools and
    /// no control; Video's change nothing.
    @MainActor
    func testToolsKeptInPhotoStayWithTheControlsHidden() throws {
        for (value, keepsScopes, keepsGuides) in [(0b1100, false, false), (0b0001, true, false), (0b0011, true, true)] {
            let app = launch("manual", extraArguments: Self.toolsInCleanView + Self.keeping(value))
            XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 20))
            if keepsScopes { XCTAssertTrue(app.otherElements["Histogram"].appears(timeout: 10), "\(value)") }
            if keepsGuides { XCTAssertTrue(app.otherElements["Level"].appears(timeout: 10), "\(value)") }
            if !keepsScopes || !keepsGuides { settle() }
            XCTAssertEqual(app.otherElements["Histogram"].exists, keepsScopes, "\(value)")
            XCTAssertEqual(app.otherElements["Live Camera Readout"].exists, keepsScopes, "\(value)")
            XCTAssertEqual(app.otherElements["Level"].exists, keepsGuides, "\(value)")
            XCTAssertTrue(app.buttons["Take Photo"].exists)
            assertNoControls(app)
            if keepsScopes, keepsGuides { try audit(app) }
            app.terminate()
        }
    }

    /// Video: Keep Scopes and Readout keeps the sound meter and the format line, which is only text then.
    /// With Photo's switches alone neither stays.
    @MainActor
    func testToolsKeptInVideoStayWithTheControlsHidden() throws {
        for (value, isKept) in [(0b0011, false), (0b1100, true)] {
            let app = launch(
                "manual",
                extraArguments: ["-NopeSimulatedVideo", "-NopeSettings.overlays.showsHistogram", "YES"] + Self.keeping(value))
            let mode = app.buttons["cameraModeButton"]
            XCTAssertTrue(mode.appears(timeout: 20))
            mode.tap()
            XCTAssertTrue(app.buttons["Record"].appears(timeout: 10))
            XCTAssertTrue(app.buttons["videoFormatLine"].appears(timeout: 5), "a button while the controls show")
            quickControl(app, "Hide Controls")
            XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 10))
            settle()
            let line = app.descendants(matching: .any)["videoFormatLine"]
            XCTAssertEqual(line.exists, isKept, "\(value)")
            XCTAssertEqual(app.descendants(matching: .any)["soundMeter"].exists, isKept, "\(value)")
            XCTAssertEqual(app.otherElements["Histogram"].exists, isKept, "\(value)")
            XCTAssertFalse(app.buttons["videoFormatLine"].exists, "only text with the controls hidden")
            assertNoControls(app)
            if isKept { try audit(app) }
            app.terminate()
        }
    }

    /// The two switches of each page are off at first, and each keeps its own value.
    @MainActor
    func testTheKeepSwitchesInSettings() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        openSettingsScreen(app)
        let guides = settingsListElement(app, "settings.cleanViewGuides")
        XCTAssertEqual(switchValue(guides), "0")
        flipSwitch(guides)
        XCTAssertEqual(switchValue(settingsElement(app, "settings.cleanViewGuides")), "1")
        XCTAssertEqual(switchValue(settingsElement(app, "settings.cleanViewScopes")), "0")
        let measured = Self.measuredHiddenControlsTexts(onPad: isPad)
        try audit(
            app, checksContrast: !isPad, alsoIgnoring: { Self.isMeasuredTextSizeFinding($0, on: measured) })
        leaveAllPhotoSettings(app)
        settingsElement(app, "settings.video").tap()
        let scopes = settingsElement(app, "settings.video.cleanViewScopes")
        XCTAssertEqual(switchValue(scopes), "0")
        flipSwitch(scopes)
        XCTAssertEqual(switchValue(settingsElement(app, "settings.video.cleanViewScopes")), "1")
        XCTAssertEqual(switchValue(settingsElement(app, "settings.video.cleanViewGuides")), "0", "Photo's switch changed only Photo")
        let isOpenDuo = Self.isOpenDuo(displays: XCUIScreen.screens.count, window: app.windows.firstMatch.frame.size)
        // Counted in each round, which is an audit of its own.
        var unnamed = 0
        try audit(
            app, checksContrast: !isPad,
            alsoIgnoring: { issue in
                if Self.isMeasuredTextSizeFinding(issue, on: measured) { return true }
                guard isOpenDuo == true,
                    Self.isApprovedWatchHapticsFinding(
                        issue.auditType, namesElement: issue.element != nil, isOpenDuo: isOpenDuo,
                        showsWatchHaptics: self.showsWatchHapticsRow(app), earlier: unnamed)
                else { return false }
                unnamed += 1
                return true
            }, beforeAnotherRound: { unnamed = 0 })
        if isOpenDuo == true { assertTheWatchHapticsRowGrows() }
    }

    /// The names of the two switches on All Photo Settings are whole at every one of the nine text sizes, and
    /// a line of each is larger at each size than at the one before. The measurement behind the audit's
    /// "Dynamic Type font sizes are unsupported" on Keep Guides and Exposure Aids at the default size (iPad
    /// Air 11-inch (M4) Simulator, iOS 27.2), which `testTheKeepSwitchesInSettings` sets aside. Nothing is set aside here.
    @MainActor
    func testTheKeepSwitchNamesGrowAtEveryTextSize() throws {
        continueAfterFailure = true
        let names = ["Keep Scopes and Readout", "Keep Guides and Exposure Aids"]
        var lineHeights: [String: [CGFloat]] = [:]
        try atEveryTextSize { size in
            launchOnSettingsPage(
                "manual", page: "settings.allPhotoSettings", row: "settings.cleanViewScopes", title: Self.allPhotoSettingsTitle,
                extraArguments: size)
        } measure: { app, category in
            for name in names {
                let text = app.cells.staticTexts[name].firstMatch
                scrollSettings(app, to: text)
                XCTAssertTrue(text.exists, "\(name) at \(category)")
                guard text.exists else { continue }
                assertHoldsItsWholeText(
                    text, name, style: .body,
                    category: UIContentSizeCategory(rawValue: "UICTContentSizeCategory" + category), in: app)
                // The lines the app broke it into, which can be one more than the text needs at the row's width
                // (Keep Scopes and Readout at XXXL on an iPhone).
                let height = text.frame.height
                let font = UIFont.preferredFont(
                    forTextStyle: .body,
                    compatibleWith: UITraitCollection(
                        preferredContentSizeCategory: UIContentSizeCategory(rawValue: "UICTContentSizeCategory" + category)))
                TextSizeRun.record(name, at: category, text.frame.size)
                lineHeights[name, default: []].append(height / max(1, (height / font.lineHeight).rounded()))
            }
        }
        for name in names {
            let grown = lineHeights[name] ?? []
            XCTAssertEqual(grown.count, Self.textSizeCategories.count, name)
            if let index = Self.firstSizeNotLarger(grown) {
                XCTFail("\(name) isn't larger at \(Self.textSizeCategories[index]) than at the size before (\(grown))")
            }
        }
    }
}
