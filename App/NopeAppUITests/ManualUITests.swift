import XCTest

/// UI tests for Help, the manual in the app (`docs/design/manual-1.1.md`, sections 9, 12 and
/// 20.1): the home page, a group, three topics (a task, a reference and a problem), a topic at a
/// heading, a link in the text, Open in Settings, the A to Z, search with and without results,
/// a feature the device lacks, pictures that show and that can't, a topic opened as from a "?",
/// and the file that can't be read; with accessibility audits in light, dark and Night Mode, at
/// the default and the largest text size, and right to left.
///
/// Until Help has its entry points (group ML), the Debug launch argument `-NopeSimulatedHelp` opens it
/// over the camera (`SimulatedHelp`), and `-NopeSimulatedHelpFile` reads a fixture in place of the file.
extension NopeAppUITests {
    /// Launches the app with Help open.
    ///
    /// - Parameters:
    ///   - place: Where Help opens: `home`, `a-z`, `search:<text>`, a topic, `<topic>#<anchor>` or
    ///     `link:<topic>`.
    ///   - scenario: The simulated camera; `denied` has no lenses, so the topics of Photo Size,
    ///     the Processed marker and Astro are about features the device lacks.
    ///   - file: A fixture file (`pictures`, `unreadable`), or `nil` for the bundled file.
    ///   - extraArguments: More launch arguments.
    @MainActor
    func launchHelp(
        _ place: String = "home", scenario: String = "allow", file: String? = nil, extraArguments: [String] = [],
        title: String = "Help", line: UInt = #line
    ) -> XCUIApplication {
        let app = launch(
            scenario,
            extraArguments: ["-NopeSimulatedHelp", place] + (file.map { ["-NopeSimulatedHelpFile", $0] } ?? []) + extraArguments)
        XCTAssertTrue(app.navigationBars[title].appears(timeout: 20), "Help didn't open at \(title)", line: line)
        return app
    }

    /// The element with an identifier, scrolled into view in Help's list.
    @MainActor
    func helpElement(_ app: XCUIApplication, _ identifier: String, line: UInt = #line) -> XCUIElement {
        let element = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        // Rows of a list are made as they scroll into view.
        _ = element.appears(timeout: 3)
        return helpElementMatching(app, element, line: line)
    }

    /// Audits a page of Help with ``audit(_:afterScrolling:checksDynamicType:checksContrast:file:line:)``,
    /// with the Dynamic Type check at the largest text size only.
    ///
    /// At the default size the audit reported "Dynamic Type font sizes are partially unsupported"
    /// on a different text of a topic in each run (a heading, a paragraph, the Related header;
    /// iPhone 18 Pro Simulator, iOS 27.2), all body and headline text of a list that the audits
    /// at the largest text size pass, where the same texts are drawn at that size and checked
    /// (``testHelpAtTheLargestTextSize()``, which uses `audit` with every check).
    ///
    /// `measured` names texts whose "Text clipped" finding is set aside because the test measures
    /// them whole at the largest text size instead (`audit(_:measuredTexts:)`).
    ///
    /// On iPad a finding on a row the sheet's lower edge cuts or hides is left out, as `audit` does
    /// at a popover's edge (``isPastTheSheetsLowerEdge(_:sheet:window:)``).
    @MainActor
    func auditHelp(
        _ app: XCUIApplication, afterScrolling: Bool = false, checksContrast: Bool = true, measured: [String] = [],
        line: UInt = #line
    ) throws {
        let sheet = settingsListFrame(app), window = app.windows.firstMatch.frame
        try audit(
            app, afterScrolling: afterScrolling, checksDynamicType: false, checksContrast: checksContrast,
            measuredTexts: measured,
            alsoIgnoring: { issue in
                issue.currentElement.map { Self.isPastTheSheetsLowerEdge($0.frame, sheet: sheet, window: window) } ?? false
            }, line: line)
    }

    /// Whether an element runs past the lower edge of the sheet its list is in, or lies wholly
    /// below it: the list keeps such a row in the accessibility tree while the sheet doesn't draw
    /// it, so the audit measures what is behind it. On the iPad Air 11-inch (M4) Simulator (iOS
    /// 27.2) it reported "Lenses, focus, exposure, flash, the grid" on Help's home at 922.5 points
    /// down, below the sheet's edge at about 919, at 1.02:1 in three audits; the same style of text
    /// measures 5.71:1 in view (docs/TESTING.md, "UI tests and accessibility audits").
    ///
    /// - Parameters:
    ///   - element: The element's frame.
    ///   - sheet: The frame of the sheet's list.
    ///   - window: The window's frame.
    /// - Returns: `false` when the list is as wide as the window, as on iPhone, where it isn't in a
    ///   sheet of its own, and for an element that isn't within the list's sides.
    static func isPastTheSheetsLowerEdge(_ element: CGRect, sheet: CGRect, window: CGRect) -> Bool {
        sheet.width < window.width && element.minX >= sheet.minX && element.maxX <= sheet.maxX && element.maxY > sheet.maxY
    }

    /// Audits a page of Help (the A to Z, a topic's foot) with the checks asked for, setting aside
    /// the findings on the system's section index on the A to Z's trailing edge (its 15-point hit
    /// area and its letters' contrast), the system's own control, as in Contacts
    /// (`docs/design/manual-1.1.md`, 20.1), left to the design lead (`docs/plans/notes-1.1/MA.md`).
    /// As `audit` does, a finding fails only when each of three audits reports it, and a finding
    /// on no element or on an element not wholly on screen is left out.
    ///
    /// `measured` names elements whose "Text clipped" finding is set aside because a test measures
    /// them whole at the largest text size instead.
    ///
    /// The audit goes through `performCompleteAccessibilityAudit`, as every audit does, so a
    /// contrast finding on text measured at 7:1 or more is set aside (docs/TESTING.md, "Contrast
    /// findings set aside by measurement"). The iOS 26.5 Simulator reports the A to Z's first
    /// section header, "A", black on the list's light gray; its frame is as wide as the list, so
    /// the header is measured on its letter (``XCUIApplication/isSetAsideByMeasuredLetterHeader(_:)``).
    @MainActor
    func auditSettingAside(
        _ app: XCUIApplication, checksDynamicType: Bool = true, checksContrast: Bool = true, measured: Set<String> = [],
        line: UInt = #line
    ) throws {
        let types = Self.auditTypes(contrast: checksContrast, dynamicType: checksDynamicType)
        // The list's frame: in the iPad sheet a row cut by the sheet's lower edge is measured at the
        // cut, as `audit` leaves out a row cut by a popover's edge.
        let list = app.collectionViews.firstMatch
        let window = list.exists ? list.frame : app.windows.firstMatch.frame
        var remaining: [String]?
        for _ in 1...3 {
            settle()
            var found: [String] = []
            try app.performCompleteAccessibilityAudit(for: types, line: line) { issue in
                // Only the section index's hit area and its letters' contrast (owner, 2026-11-30).
                // The element is read once, through `currentElement`: a row laid out again during
                // the audit is gone, and reading it would fail the test (docs/TESTING.md,
                // "Findings on an element that is gone"). A finding on it is kept for the next audit.
                guard issue.element != nil else { return true }
                guard let element = issue.currentElement else {
                    found.append(issue.failureDescription)
                    return true
                }
                let isSectionIndexFinding =
                    element.label == "Section index" && (issue.auditType == .hitRegion || issue.auditType == .contrast)
                // A one-letter section header's contrast is measured on its letter
                // (``XCUIApplication/isSetAsideByMeasuredLetterHeader(_:)``).
                guard !isSectionIndexFinding, window.contains(element.frame), !app.isSetAsideByMeasuredLetterHeader(issue),
                    !self.isApprovedAuditException(issue),
                    !(issue.auditType == .textClipped && measured.contains(element.identifier))
                else { return true }
                found.append("\(issue.compactDescription): \(element.label) \(element.identifier)")
                return true
            }
            remaining = remaining.map { earlier in found.filter(earlier.contains) } ?? found
            if remaining?.isEmpty == true { return }
        }
        for finding in remaining ?? [] { XCTFail(finding, line: line) }
    }

    /// The pixels that aren't black or red on a pushed page, its back button included: in Night
    /// Mode the page draws its own back button in the night red (`nightBarBack()`; items 30 and
    /// 35), where the system's glass stayed gray. Only the iPad window corner is left out.
    @MainActor
    func nonRedPixelsOnPage(_ app: XCUIApplication) -> Int {
        nonRedPixels(app, outside: .zero)
    }

    /// Types into Help's search field: the system's, or the red one in Night Mode.
    @MainActor
    func searchHelp(_ app: XCUIApplication, _ text: String, line: UInt = #line) {
        let night = nightSearchField(app)
        let field = night.appears(timeout: 2) ? night : app.searchFields["Search Help"]
        XCTAssertTrue(field.appears(timeout: 10), "no Search Help field", line: line)
        field.tap()
        // In CI (run 49976211729, an iPad shard) the keys were typed before the keyboard was up:
        // the field read "zq" of "zqxj" seconds later and Return never arrived. So the typing waits
        // for the keyboard, and Return waits until the field holds the whole text.
        XCTAssertTrue(app.keyboards.firstMatch.appears(timeout: 10), "the keyboard didn't open", line: line)
        field.typeText(text)
        XCTAssertTrue(
            waitUntil(timeout: .seconds(10)) { field.value as? String == text },
            "the field reads \(field.value as? String ?? "nothing"), not \(text)", line: line)
        field.typeText("\n")
    }

    @MainActor
    func testHelpHomeShowsSearchTheGroupsAndTheAToZ() throws {
        let app = launchHelp()
        XCTAssertTrue(app.searchFields["Search Help"].exists, "the field's prompt is Search Help")
        XCTAssertTrue(app.buttons["help.topic.take-a-photo"].firstMatch.exists, "Start here lists its topics")
        XCTAssertTrue(element(app, containing: "What do you want to do?").exists)
        XCTAssertTrue(app.buttons["help.group.saving"].firstMatch.label.contains("Choose what gets saved"))
        XCTAssertTrue(app.buttons["help.group.saving"].firstMatch.label.contains("RAW, HEIF and JPEG copies"))
        try auditHelp(app)
        let aToZ = helpElement(app, "help.aToZ")
        XCTAssertTrue(aToZ.label.contains("A to Z") && aToZ.label.contains("Every feature and setting"))
        // Quick Start, with "A short tour of the camera" under it (issue #237, decision 123).
        let quickStart = helpElement(app, "help.howToUse")
        XCTAssertTrue(quickStart.label.hasPrefix("Quick Start"), quickStart.label)
        XCTAssertTrue(quickStart.label.contains("A short tour of the camera"), quickStart.label)
        let foot = helpElement(app, "help.foot")
        XCTAssertTrue(foot.label.hasPrefix("Help is part of the app. It works without a connection. It describes version "))
        // After a scroll: the bar with its search field covers and blurs the rows under it (1.05:1 in
        // build run 52073323885, iPad). Their contrast is audited above, before the scroll.
        try auditHelp(app, afterScrolling: true)
        // The guide opens from the foot, as from Settings › More.
        helpElement(app, "help.howToUse").tap()
        XCTAssertTrue(guideTitle(app, is: Self.guideTitles[0]), "the guide didn't open from Help")
        XCTAssertTrue(app.navigationBars["Quick Start"].exists, "the guide's title isn't Quick Start")
    }

    @MainActor
    func testHelpInTheDarkAppearance() throws {
        useAppearance(.dark)
        let app = launchHelp()
        try auditHelp(app)
        app.buttons["help.group.saving"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Choose what gets saved"].appears(timeout: 5))
        try auditHelp(app)
        app.buttons["help.topic.shoot-raw"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Shoot RAW"].appears(timeout: 5))
        try auditHelp(app)
    }

    @MainActor
    func testHelpGroupListsItsTopicsWithTheirSummaries() throws {
        let app = launchHelp()
        app.buttons["help.group.saving"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Choose what gets saved"].appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "RAW, HEIF and JPEG copies, size, LUTs").exists, "the group's second line")
        let shootRAW = app.buttons["help.topic.shoot-raw"].firstMatch
        XCTAssertTrue(shootRAW.exists)
        XCTAssertTrue(shootRAW.label.hasPrefix("Shoot RAW"))
        XCTAssertGreaterThan(shootRAW.label.count, "Shoot RAW".count + 20, "the row has the summary")
        try auditHelp(app)
        shootRAW.tap()
        XCTAssertTrue(app.navigationBars["Shoot RAW"].appears(timeout: 5))
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Choose what gets saved"].appears(timeout: 5), "back returns to the group")
    }

    @MainActor
    func testHelpTaskTopicHasStepsRelatedAndOpenInSettings() throws {
        let app = launchHelp("shoot-raw", title: "Shoot RAW")
        XCTAssertTrue(app.staticTexts["help.topic.summary"].exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "help.heading.check").firstMatch.exists)
        let step = app.descendants(matching: .any).matching(identifier: "help.step.1").firstMatch
        XCTAssertTrue(step.exists)
        // The step contains its elements; its first sentence reads the step's number.
        let spoken = step.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Step 1 of 3, ")).firstMatch
        XCTAssertTrue(spoken.exists, "VoiceOver reads the step's number with its text")
        XCTAssertTrue(app.staticTexts["help.title"].firstMatch.exists, "the whole title is the first row")
        try auditHelp(app)
        // The foot's last row, Open Formats in Settings, ends the list: near the sheet's lower
        // edge on iPad, where the audit enlarges it past the edge and reports it clipped although
        // the list scrolls. It is measured at the largest text size instead
        // (testHelpAtTheLargestTextSize: it grows and stays whole), so that one finding is set
        // aside here. So is the Related header's: on iPhone, at the end of the list, the header
        // is in the list's lowest third; the audit enlarges it past the lower edge and reports it
        // clipped (iPhone 18 Pro Simulator, since the topic's pictures draw at their size; item
        // 43 of the 1.1 bug list).
        XCTAssertTrue(helpElement(app, "help.related.processed-marker").exists)
        try auditSettingAside(
            app, checksDynamicType: false, checksContrast: false, measured: ["help.openSetting.settings.formats", "help.related"])
        let open = helpElement(app, "help.openSetting.settings.formats")
        XCTAssertEqual(open.label, "Open Formats in Settings")
        open.tap()
        XCTAssertTrue(app.navigationBars["Formats"].appears(timeout: 5), "Settings opens at Formats")
    }

    @MainActor
    func testHelpReferenceAndProblemTopics() throws {
        let app = launchHelp("fast-shutter", title: "Fast Shutter")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "help.heading.choices").firstMatch.exists)
        try auditHelp(app)
        XCTAssertTrue(helpElement(app, "help.openSetting.settings.fastShutter").exists)
        let problem = launchHelp("photo-not-saved", title: "A photo was not saved")
        XCTAssertTrue(problem.descendants(matching: .any).matching(identifier: "help.heading.see").firstMatch.exists)
        try auditHelp(problem)
        XCTAssertFalse(problem.buttons["help.allTopics"].firstMatch.exists, "All Help Topics is only for a topic opened from a ?")
    }

    @MainActor
    func testHelpTopicOpensAtItsHeading() throws {
        // A heading in the middle of a long topic, with more below it than the screen holds.
        let app = launchHelp("details-in-each-photo#details", title: "Choose the details in each file")
        let heading = app.descendants(matching: .any).matching(identifier: "help.heading.details").firstMatch
        XCTAssertTrue(heading.appears(timeout: 5))
        let bar = app.navigationBars["Choose the details in each file"].frame
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) { heading.isHittable && heading.frame.minY < bar.maxY + 60 },
            "the page starts at the heading: \(heading.frame) under \(bar)")
        XCTAssertFalse(app.staticTexts["help.topic.summary"].isHittable, "the top of the page is scrolled away")
    }

    @MainActor
    func testHelpLinkInTheTextOpensItsTopic() throws {
        let app = launchHelp("unprocessed", title: #"What "as little processing as the camera allows" means"#)
        let link = app.links["Shoot RAW"].firstMatch
        XCTAssertTrue(link.appears(timeout: 5), "the link is in the text")
        link.tap()
        XCTAssertTrue(app.navigationBars["Shoot RAW"].appears(timeout: 5))
    }

    @MainActor
    func testHelpAToZListsEveryEntryWithItsPlace() throws {
        let app = launchHelp("a-z", title: "A to Z")
        XCTAssertTrue(app.searchFields["Search Help"].exists)
        try auditSettingAside(app)
        let fastShutter = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fast Shutter")).firstMatch
        let found = helpElementMatching(app, fastShutter)
        XCTAssertTrue(found.label.contains("All Photo Settings"), "the place Settings search uses: \(found.label)")
        found.tap()
        XCTAssertTrue(app.navigationBars["Fast Shutter"].appears(timeout: 5))
    }

    /// Scrolls Help's list until an element found by a query is hittable, and in Night Mode clear
    /// of the red search field's band: down the list in drags
    /// of a third of its height, then back up, so no row is skipped (in the iPad sheet a full
    /// swipe flings past rows); then, while the list can scroll, out of its lowest third. At most 80
    /// drags each way: Help's A to Z has over 640 entries, and "Fast Shutter" is its 164th.
    @MainActor
    func helpElementMatching(_ app: XCUIApplication, _ element: XCUIElement, line: UInt = #line) -> XCUIElement {
        let list = app.collectionViews.firstMatch
        // In Night Mode the list runs up under the red search field's band, where a row reads as
        // hittable while a tap on it lands on the band: such a row is not found yet.
        func canBeTapped() -> Bool {
            guard element.exists, element.isHittable else { return false }
            guard let bandBottom = nightSearchBandBottom(app) else { return true }
            return element.frame.midY > bandBottom
        }
        for direction in [CGFloat(-1), 1] {
            var drags = 0
            while !canBeTapped() && drags < 80 {
                let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: direction < 0 ? 0.7 : 0.35))
                let end = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: direction < 0 ? 0.35 : 0.7))
                start.press(forDuration: 0.05, thenDragTo: end)
                drags += 1
            }
        }
        XCTAssertTrue(canBeTapped(), "not found in the list", line: line)
        // Away from the list's lower edge, where the audit enlarges text past the edge and
        // reports it clipped (`isEnlargedPastTheLowerEdge` in NopeAppUITests).
        var nudges = 0
        while element.exists && element.frame.maxY > list.frame.maxY - list.frame.height / 3 && nudges < 4 {
            list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
            nudges += 1
        }
        return element
    }

    @MainActor
    func testHelpSearchFindsTopicsAndSettings() throws {
        let app = launchHelp()
        searchHelp(app, "raw")
        XCTAssertTrue(element(app, containing: "Help Topics").appears(timeout: 5))
        let result = app.buttons["help.result.shoot-raw"].firstMatch
        XCTAssertTrue(result.exists)
        XCTAssertTrue(result.label.contains("Choose what gets saved"), "the result names its group: \(result.label)")
        try auditHelp(app)
        result.tap()
        XCTAssertTrue(app.navigationBars["Shoot RAW"].appears(timeout: 5))
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.buttons["help.result.shoot-raw"].firstMatch.appears(timeout: 5), "back keeps the search")
        XCTAssertTrue(helpElement(app, "help.setting.settings.formats").exists, "the Formats setting is listed")
        XCTAssertTrue(element(app, containing: "In Settings").exists)
        try auditHelp(app, afterScrolling: true)
    }

    @MainActor
    func testHelpSearchWithNoResult() throws {
        let app = launchHelp()
        searchHelp(app, "zqxj")
        let none = app.descendants(matching: .any).matching(identifier: "help.noResults").firstMatch
        XCTAssertTrue(none.appears(timeout: 5))
        XCTAssertTrue(none.label.contains("No Results for “zqxj”"))
        XCTAssertTrue(none.label.contains("Check the spelling, or look in the A to Z."))
        try auditHelp(app)
        app.buttons["help.noResults.aToZ"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["A to Z"].appears(timeout: 5))
    }

    @MainActor
    func testHelpTopicOfAFeatureTheDeviceLacks() throws {
        let app = launchHelp(scenario: "denied")
        app.buttons["help.group.saving"].firstMatch.tap()
        let row = helpElement(app, "help.topic.processed-marker")
        XCTAssertTrue(row.label.contains("Not on this"), "the row says the device lacks it: \(row.label)")
        row.tap()
        let lacks = app.descendants(matching: .any).matching(identifier: "help.topic.lacksFeature").firstMatch
        XCTAssertTrue(lacks.appears(timeout: 5))
        XCTAssertTrue(lacks.label.contains("doesn't have this feature."))
        XCTAssertFalse(app.buttons["help.openSetting.settings.showProcessedMarker"].firstMatch.exists, "no button for a setting Settings doesn't show")
        try auditHelp(app)
    }

    @MainActor
    func testHelpPicturesShowOpenAndFallBackToTheirText() throws {
        let app = launchHelp("pictures", file: "pictures", title: "Pictures in Help")
        let picture = app.descendants(matching: .any).matching(identifier: "help.figure.fixture-shown").firstMatch
        XCTAssertTrue(picture.appears(timeout: 5))
        XCTAssertEqual(picture.label, "A white frame around a white bar, on black.")
        XCTAssertEqual(picture.value as? String, "The picture that shows.", "the caption is the picture's value")
        XCTAssertLessThanOrEqual(picture.frame.width, 390.5, "at most its natural size")
        let missing = helpElement(app, "help.figure.missing.fixture-missing")
        XCTAssertTrue(missing.label.contains("A picture whose file is not in the app."))
        XCTAssertTrue(element(app, containing: "The picture that can't be shown.").exists || app.staticTexts["The picture that can't be shown."].exists)
        try auditHelp(app)
        // Found again: the audit enlarges the text and sets it back, which can leave the list
        // scrolled to another place, where it holds no row for the picture. One swipe down was not
        // always enough to bring it back (CI, build run 51341485805).
        helpElement(app, "help.figure.fixture-shown").tap()
        let open = app.descendants(matching: .any).matching(identifier: "help.figure.open").firstMatch
        XCTAssertTrue(open.appears(timeout: 5), "the picture opens over the page")
        try auditHelp(app)
        // Zoom in, then pan: the zoomed picture is wider than the window and moves with a drag.
        let window = app.windows.firstMatch.frame
        let fitted = open.frame
        open.pinch(withScale: 3, velocity: 2)
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { open.frame.width > fitted.width * 1.5 }, "the picture zooms: \(open.frame)")
        XCTAssertGreaterThan(open.frame.width, window.width, "zoomed past the window's width")
        let before = open.frame.minX
        app.swipeLeft()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { open.frame.minX < before - 10 }, "the zoomed picture pans")
        // A double tap goes back to the full width.
        open.doubleTap()
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { abs(open.frame.width - fitted.width) < 2 }, "back to the full width")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(open.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testHelpFileThatCantBeRead() throws {
        let app = launchHelp(file: "unreadable")
        let message = app.descendants(matching: .any).matching(identifier: "help.unreadable").firstMatch
        XCTAssertTrue(message.appears(timeout: 5))
        XCTAssertTrue(message.label.contains("Help Couldn't Be Opened"))
        XCTAssertTrue(message.label.contains("nope.photivra.com/help"))
        XCTAssertTrue(app.buttons["help.howToUse"].firstMatch.exists)
        // Only the address is checked: the screen under Help can have a Learn more link of its own.
        let address = app.links.matching(NSPredicate(format: "label CONTAINS %@", "photivra.com")).firstMatch
        XCTAssertFalse(address.exists, "the address is words, not a link")
        try auditHelp(app)
    }

    @MainActor
    func testHelpTopicOpenedAsFromAHelpButton() throws {
        let app = launchHelp("link:fast-shutter", title: "Fast Shutter")
        let all = helpElement(app, "help.allTopics")
        XCTAssertEqual(all.label, "All Help Topics")
        // The audit reported the page's Open … in Settings buttons as clipped in every run,
        // measuring them at a larger text size than the rows were drawn at; their labels wrap
        // (`ManualTopicView`, `fixedSize(horizontal: false, vertical: true)`), so they are
        // measured whole at the largest text size below instead.
        try auditHelp(app, afterScrolling: true, measured: Self.fastShutterSettingButtons.map(\.label))
        // Found again: the audit enlarges the text and sets it back, which can leave the list
        // scrolled to another place, where it holds no row for the button.
        helpElement(app, "help.allTopics").tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5), "All Help Topics opens the home page")
        // Done is on the first page, as in Settings.
        app.navigationBars["Help"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Fast Shutter"].appears(timeout: 5))
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Fast Shutter"].waitForNonExistence(timeout: 5), "Done closes Help")
        app.terminate()

        // At the largest text size each button holds its whole label, on as many lines as it takes.
        let largest = launchHelp("link:fast-shutter", extraArguments: Self.largestTextSize, title: "Fast Shutter")
        for (identifier, label) in Self.fastShutterSettingButtons {
            let open = helpElement(largest, identifier)
            XCTAssertEqual(open.label, label)
            assertHoldsItsWholeText(open, label, style: .body, category: .accessibilityExtraExtraExtraLarge, in: largest)
        }
    }

    /// The Fast Shutter topic's buttons that open a setting: their identifiers and labels.
    static let fastShutterSettingButtons = [
        (identifier: "help.openSetting.settings.fastShutter", label: "Open Fast Shutter in Settings"),
        (identifier: "help.openSetting.settings.showSteadyHint", label: "Open Show Steady Hint in Settings"),
    ]

    @MainActor
    func testHelpInNightModeIsAllRed() throws {
        let app = launchHelp(file: "pictures", extraArguments: Self.nightModeOn)
        XCTAssertTrue(nightSearchField(app).appears(timeout: 10), "Night Mode has the red field")
        XCTAssertEqual(nightSearchField(app).label, "Search Help")
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "the home page isn't all red")
        // On iPad the audit's contrast check reports findings on sheets with no visible cause
        // (docs/TESTING.md, "iPad"), so there the red text is measured from the screenshot instead:
        // night red on black is 5.2:1 (docs/design/device-feedback-1.0.md), over the 4.5:1 for text.
        try auditHelp(app, checksContrast: !isPad)
        if isPad {
            // The pictures file lists its topic on the home page, not the bundled file's groups.
            assertThemeContrast(app, app.buttons["help.topic.pictures"].firstMatch, atLeast: 4.5, "a topic row in Night Mode")
            assertThemeContrast(app, app.buttons["help.aToZ"].firstMatch, atLeast: 4.5, "the A to Z row in Night Mode")
        }
        app.buttons["help.topic.pictures"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Pictures in Help"].appears(timeout: 5))
        settle()
        XCTAssertEqual(nonRedPixelsOnPage(app), 0, "the topic with a picture isn't all red")
        app.descendants(matching: .any).matching(identifier: "help.figure.fixture-shown").firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "help.figure.open").firstMatch.appears(timeout: 5))
        settle()
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "the full-screen picture isn't all red")
        app.buttons["Done"].firstMatch.tap()
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        searchHelp(app, "pictures")
        waitForKeyboardToClose(app)
        XCTAssertTrue(app.buttons["help.result.pictures"].firstMatch.appears(timeout: 5))
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "the results aren't all red")
    }

    @MainActor
    func testHelpAToZAndTopicInNightMode() throws {
        let app = launchHelp("a-z", extraArguments: Self.nightModeOn, title: "A to Z")
        settle()
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "the A to Z isn't all red")
        // On iPad contrast is measured from the screenshot, as in `testHelpInNightModeIsAllRed`.
        try auditSettingAside(app, checksDynamicType: false, checksContrast: !isPad)
        if isPad {
            assertThemeContrast(app, app.collectionViews.firstMatch.buttons.firstMatch, atLeast: 4.5, "an A to Z entry in Night Mode")
        }
        let topic = launchHelp("shoot-raw", extraArguments: Self.nightModeOn, title: "Shoot RAW")
        settle()
        XCTAssertEqual(nonRedPixelsOnPage(topic), 0, "the topic isn't all red")
        try auditHelp(topic, checksContrast: !isPad)
        if isPad {
            assertThemeContrast(topic, helpElement(topic, "help.title"), atLeast: 4.5, "the topic's title in Night Mode")
            // The step's words, not the whole step: the step also holds its picture, whose black
            // was the most common color of the step's frame, so the measurement took the dimmed
            // text behind the sheet for the step's text (1.997:1; item 43 of the 1.1 bug list).
            // Found by its words: the step's first text is its number, which VoiceOver skips
            // and which is never hittable.
            let step = helpElement(topic, "help.step.1")
            let words = helpElementMatching(
                topic, step.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Look at the top of the camera")).firstMatch)
            XCTAssertGreaterThanOrEqual(
                words.frame.minY, topic.navigationBars["Shoot RAW"].frame.maxY, "the step's words are under the bar")
            assertThemeContrast(topic, words, atLeast: 4.5, "the topic's first step in Night Mode")
        }
        // Checked last, because finding the picture scrolls the topic: the title then moves into
        // the bar, over red content, and the audit above must measure the page unscrolled.
        // The bundled picture draws: 780 by 132 pixels, so far wider than tall. Undecoded, it was
        // an empty black square (item 43 of the 1.1 bug list).
        let picture = helpElement(topic, "help.figure.camera-format-status")
        XCTAssertLessThan(picture.frame.height, picture.frame.width / 3, "the picture is drawn: \(picture.frame)")
        XCTAssertGreaterThan(redPixels(topic, inside: picture.frame), 0, "the picture's RAW isn't drawn")
    }

    @MainActor
    func testHelpAtTheLargestTextSize() throws {
        let app = launchHelp(extraArguments: Self.largestTextSize)
        try auditHelpPageRowByRow(app)
        // The rows below are found by scrolling, from the top.
        app.terminate()
        let shootRAW = launchHelp("shoot-raw", extraArguments: Self.largestTextSize, title: "Shoot RAW")
        // The last row grows with the text and is whole: taller than the default row (52 points)
        // and inside the window.
        let open = helpElement(shootRAW, "help.openSetting.settings.formats")
        XCTAssertGreaterThan(open.frame.height, 70, "Open Formats in Settings grows: \(open.frame)")
        XCTAssertTrue(shootRAW.windows.firstMatch.frame.contains(open.frame), "Open Formats in Settings is whole on screen")
        // The Related header grows too (about 22 points tall at the default size) and is whole.
        let related = helpElement(shootRAW, "help.related")
        XCTAssertGreaterThan(related.frame.height, 30, "the Related header grows: \(related.frame)")
        XCTAssertTrue(shootRAW.windows.firstMatch.frame.contains(related.frame), "the Related header is whole on screen")
        let index = launchHelp("a-z", extraArguments: Self.largestTextSize, title: "A to Z")
        try auditSettingAside(index)
    }

    /// Two topics at the largest text size, each audited to its end.
    @MainActor
    func testHelpTopicsAtTheLargestTextSize() throws {
        let topic = launchHelp("shoot-raw", extraArguments: Self.largestTextSize, title: "Shoot RAW")
        XCTAssertTrue(helpElement(topic, "help.step.1").exists)
        try auditHelpPageRowByRow(topic)
        let problem = launchHelp("photo-not-saved", extraArguments: Self.largestTextSize, title: "A photo was not saved")
        try auditHelpPageRowByRow(problem)
    }

    /// The results of a search at the largest text size. "raw" finds over 30 topics, more than a
    /// test can scroll through, so its first screen is audited; "paired raw" finds a few topics and
    /// settings, audited to their end.
    @MainActor
    func testHelpSearchAtTheLargestTextSize() throws {
        let long = launchHelp("search:raw", extraArguments: Self.largestTextSize)
        XCTAssertTrue(long.buttons["help.result.shoot-raw"].firstMatch.appears(timeout: 5))
        try audit(long)
        let results = launchHelp("search:paired raw", extraArguments: Self.largestTextSize)
        XCTAssertTrue(results.buttons["help.result.paired-with-raw"].firstMatch.appears(timeout: 5))
        try auditHelpPageRowByRow(results)
    }

    /// Whether a finding on a Help page is set aside by ``auditHelpPageRowByRow(_:)``: on iPad,
    /// where Help is a sheet, a Dynamic Type finding that names no element.
    ///
    /// The maintainer's decision of 2026-12-18. In build run 50185300955 (iPad) every audit of the
    /// topic "A photo was not saved" at the largest text size reported "User will not be able to
    /// change the font size of this element" with no element, and on the Mac's iPad Simulator two
    /// audits of three did. Which text it measured couldn't be found: with the topic's bulleted
    /// list removed it reported nothing; with the list's first three lines, once; with its last
    /// three, or any one line, nothing. It depends on how far the page runs, as a row cut by the
    /// sheet's lower edge does, not on a text; the bullet dots, and the screen under the sheet,
    /// were ruled out. A finding cut at the window's edge is set aside the same way by
    /// ``audit(_:afterScrolling:checksDynamicType:checksContrast:measuredTexts:alsoIgnoring:file:line:)``,
    /// and every row is audited whole as the page is scrolled.
    ///
    /// ``testVideoDetailsAtTheLargestTextSize()`` and ``testVideoInLastPhotoAndItsDetails()`` use the same
    /// rule for What's in This Video, a sheet too (the maintainer's decisions of 2026-12-25;
    /// docs/TESTING.md, "The text size in What's in This Video").
    ///
    /// - Parameters:
    ///   - type: The finding's audit type.
    ///   - namesElement: Whether the finding names an element.
    ///   - isPad: Whether the device is an iPad.
    /// - Returns: Whether the finding is set aside.
    static func isSetAsideOnAHelpSheet(_ type: XCUIAccessibilityAuditType, namesElement: Bool, isPad: Bool) -> Bool {
        isPad && type == .dynamicType && !namesElement
    }

    /// Audits a Help page at the top, then as often as it takes for every text to have been in view
    /// in an audit, setting aside only what ``isSetAsideOnAHelpSheet(_:namesElement:isPad:)`` does.
    /// Each finding set aside is logged. A page whose end isn't reached, or a text that never comes
    /// into view, fails.
    ///
    /// An audit can leave the list somewhere else, so a count of scrolls doesn't say what was
    /// checked: until 1.3.0 this stopped after 12 scrolls, short of every long page's end. The page
    /// is read to its end first, for its texts in order; then the texts not audited yet are scrolled
    /// to, from the last to the first.
    @MainActor
    func auditHelpPageRowByRow(_ app: XCUIApplication, line: UInt = #line) throws {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let setAside: (XCUIAccessibilityAuditIssue) -> Bool = { issue in
            let aside = Self.isSetAsideOnAHelpSheet(issue.auditType, namesElement: issue.element != nil, isPad: isPad)
            if aside { NSLog("Help sheet: set aside %@ with no element (decision of 2026-12-18)", issue.compactDescription) }
            return aside
        }
        let list = app.collectionViews.firstMatch
        guard list.exists else { return try audit(app, alsoIgnoring: setAside, line: line) }
        settle()
        var audited = Set(wholeHelpTexts(app, list))
        try audit(app, alsoIgnoring: setAside, line: line)

        let (order, repeated) = readHelpPageToItsEnd(app, list, line: line)
        var audits = 1
        while let target = order.last(where: { !audited.contains($0) && !repeated.contains($0) }) {
            guard scrollHelp(app, list, to: target, order: order, repeated: repeated) else {
                return XCTFail("\"\(target)\" didn't come into view", line: line)
            }
            settle()
            audited.formUnion(wholeHelpTexts(app, list))
            // Counted even if it moved a little while the screen settled, so the loop ends.
            audited.insert(target)
            try audit(app, afterScrolling: true, alsoIgnoring: setAside, line: line)
            audits += 1
        }
        NSLog("Help page: %ld texts, %ld audits, in view only by chance: %@", order.count, audits, "\(repeated.subtracting(audited).sorted())")
    }

    /// The texts of a Help page that show, from the top, with their frames, and the part of the
    /// list they show in.
    @MainActor
    private func shownHelpTexts(_ app: XCUIApplication, _ list: XCUIElement) -> (texts: [(label: String, frame: CGRect)], area: CGRect) {
        guard let root = try? list.snapshot() else { return ([], .null) }
        let area = visibleSettingsFrame(root.frame, in: app)
        var texts: [(label: String, frame: CGRect)] = []
        func collect(_ element: any XCUIElementSnapshot) {
            let isText = element.elementType == .staticText || element.elementType == .button
            if isText, !element.label.isEmpty, element.frame.intersects(area) { texts.append((element.label, element.frame)) }
            element.children.forEach(collect)
        }
        collect(root)
        return (texts.sorted { $0.frame.minY < $1.frame.minY }, area)
    }

    /// The texts of a Help page that are whole on screen; a text too tall for that counts while it
    /// fills half of the list.
    @MainActor
    private func wholeHelpTexts(_ app: XCUIApplication, _ list: XCUIElement) -> [String] {
        let (texts, area) = shownHelpTexts(app, list)
        return texts.filter { text in
            text.frame.minY >= area.minY - 1 && text.frame.maxY <= area.maxY + 1
                || text.frame.intersection(area).height >= area.height / 2
        }.map(\.label)
    }

    /// Drags a Help page by a part of its height, without a throw: up for a positive part.
    @MainActor
    private func dragHelp(_ list: XCUIElement, by part: CGFloat) {
        let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55 + part / 2))
        let end = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55 - part / 2))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0.2)
    }

    /// Drags a Help page slowly by what is cut off of a text that shows in part. A drag of a fixed
    /// length glided on by 305 points on the iPad at the largest text size and jumped to and fro over the
    /// 265 points in which a long text is whole.
    @MainActor
    private func bringWhole(_ list: XCUIElement, _ text: CGRect, _ area: CGRect) {
        let isBelow = text.maxY > area.maxY && text.minY > area.minY
        // Twenty points more: the first ten are the system's to tell a drag from a tap.
        let cutOff = (isBelow ? text.maxY - area.maxY : area.minY - text.minY) + 20
        let distance = min(max(cutOff, 20), area.height * 0.4) * (isBelow ? 1 : -1)
        let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).withOffset(CGVector(dx: 0, dy: distance / 2))
        start.press(
            forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -distance)), withVelocity: .slow,
            thenHoldForDuration: 0.3)
    }

    /// Scrolls a Help page to its end and returns its texts in order, and those that are there more
    /// than once, which say nothing about where the page is.
    @MainActor
    private func readHelpPageToItsEnd(_ app: XCUIApplication, _ list: XCUIElement, line: UInt) -> (order: [String], repeated: Set<String>) {
        var order: [String] = []
        var repeated: Set<String> = []
        var before: [String] = []
        var unmoved = 0
        for _ in 0..<120 {
            let texts = shownHelpTexts(app, list).texts
            let labels = texts.map(\.label)
            for (index, label) in labels.enumerated() {
                if labels.firstIndex(of: label) != index || (order.contains(label) && !before.contains(label)) {
                    repeated.insert(label)
                }
                if !order.contains(label) { order.append(label) }
            }
            before = labels
            dragHelp(list, by: 0.5)
            let after = shownHelpTexts(app, list).texts
            unmoved = after.map(\.frame) == texts.map(\.frame) && after.map(\.label) == labels ? unmoved + 1 : 0
            // Twice, so one drag the list didn't take isn't the end.
            if unmoved == 2 { return (order, repeated) }
        }
        XCTFail("the page's end wasn't reached", line: line)
        return (order, repeated)
    }

    /// Scrolls a Help page until a text is whole on screen.
    @MainActor
    private func scrollHelp(
        _ app: XCUIApplication, _ list: XCUIElement, to target: String, order: [String], repeated: Set<String>
    ) -> Bool {
        guard let goal = order.firstIndex(of: target) else { return false }
        for _ in 0..<120 {
            if wholeHelpTexts(app, list).contains(target) { return true }
            let (texts, area) = shownHelpTexts(app, list)
            if let frame = texts.first(where: { $0.label == target })?.frame {
                bringWhole(list, frame, area)
            } else {
                let places = texts.filter { !repeated.contains($0.label) }.compactMap { order.firstIndex(of: $0.label) }
                dragHelp(list, by: (places.max() ?? order.count) < goal ? 0.5 : -0.5)
            }
        }
        return false
    }

    @MainActor
    func testHelpRightToLeft() throws {
        let app = launchHelp(extraArguments: Self.rightToLeft)
        // The list mirrors: the header over the groups starts at the trailing side of the window.
        let header = element(app, containing: "What do you want to do?")
        XCTAssertTrue(header.appears(timeout: 5))
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(header.frame.maxX, window.midX + header.frame.width / 2 - 1, "the header is right-aligned: \(header.frame)")
        try auditHelp(app)
        let topic = launchHelp("shoot-raw", extraArguments: Self.rightToLeft, title: "Shoot RAW")
        try auditHelp(topic)
        let index = launchHelp("a-z", extraArguments: Self.rightToLeft, title: "A to Z")
        try auditSettingAside(index)
    }

    @MainActor
    func testHelpSearchIsGoneWhenItsPageLeaves() throws {
        let app = launchHelp()
        helpElement(app, "help.aToZ").tap()
        XCTAssertTrue(app.navigationBars["A to Z"].appears(timeout: 5))
        searchHelp(app, "raw")
        XCTAssertTrue(app.buttons["help.result.shoot-raw"].firstMatch.appears(timeout: 5))
        // Back to the home page, then the A to Z again: its search is gone with the page.
        // End the search with the round button beside the field (Cancel or Close by the iOS
        // version), as a person does; the field is the system's. The iPad's field has none: Back
        // shows beside it.
        let end = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cancel", "Close"])).firstMatch
        if end.appears(timeout: 3) { end.tap() }
        // The system's back button, named for the page below.
        let back = app.buttons["BackButton"].firstMatch
        XCTAssertTrue(back.appears(timeout: 5), "no back button")
        back.tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5), "back on the home page")
        helpElement(app, "help.aToZ").tap()
        XCTAssertTrue(app.navigationBars["A to Z"].appears(timeout: 5))
        XCTAssertFalse(app.buttons["help.result.shoot-raw"].firstMatch.exists, "the search was kept")
    }

    @MainActor
    func testHelpSearchIsGoneWhenNightModeChanges() throws {
        // Night Mode turns on 12 seconds after launch, from outside Help, as Siri or Control
        // Center do (SimulatedNightModeSwitch); the search is cleared, as Settings' is.
        let app = launchHelp("search:raw", extraArguments: ["-NopeSimulatedNightModeSwitch", "12"])
        XCTAssertTrue(app.buttons["help.result.shoot-raw"].firstMatch.appears(timeout: 10))
        XCTAssertTrue(nightSearchField(app).appears(timeout: 20), "Night Mode came on")
        XCTAssertTrue(app.buttons["help.result.shoot-raw"].firstMatch.waitForNonExistence(timeout: 5), "the search was kept")
        XCTAssertTrue(app.buttons["help.group.saving"].firstMatch.appears(timeout: 5), "the home page's list is back")
    }
}
