import UIKit
import XCTest

/// Clipped text on every Settings page (issue #220, section 5): the Settings list, each page it
/// opens and the Quick Start guide, audited on iPhone and iPad at the default and the largest text
/// size, and on iPhone also sideways. The plan (3.4) asks for the iPhone sweep at 375 points wide,
/// which the issue's audit did not cover. The CI shards and the full local run use the iPhone 18
/// Pro, which is wider, so running these tests on a 375-point iPhone (the iPhone 13 mini Simulator)
/// is handed to integration; the largest-size sweep passed there at review (iOS 27.2).
///
/// The audits leave out the Dynamic Type check: this sweep is about clipped text, and each page's
/// own tests audit Dynamic Type at the largest size. (At the largest size the audit reported the
/// Assistant Access page's switch title as "Dynamic Type font sizes are partially unsupported",
/// a page whose own test makes the same choice; recorded for group BF, plan 3.31.)
///
/// Each test visits every page in one launch (plan, section 6): a launch per device, size and
/// orientation. Upright, a page's top is audited only where no other test audits it (issue #331,
/// ``NopeAppUITests/clippedTextTopsAuditedHere(largest:)``); its foot always is. At the largest size it also checks that no title or button is narrower than its
/// longest word (findings 3.3 and 3.5): "Accessibility" broken as "Accessibili-" / "ty", and the
/// guide's Next reading one letter a line.
extension NopeAppUITests {
    /// The pages the Settings list opens, by the row that opens each and the page's title. Photo
    /// Size is shown in the `noRAW` scenario, whose lenses have no RAW. HEIF and JPEG Copies and
    /// Photo Size are opened from All Photo Settings (``settingsListElement(_:_:file:line:)``).
    static let clippedTextPages: [(row: String, title: String)] = [
        ("settings.presets", "Presets"), ("settings.formats", "Format"),
        ("settings.allPhotoSettings", allPhotoSettingsTitle), ("settings.copies", "HEIF and JPEG Copies"),
        ("settings.photoSize", "Photo Size"), ("settings.fastShutter", "Fast Shutter"),
        ("settings.shootingModes", "Shooting Modes"), ("settings.details", "Details in Each File"),
        ("settings.whenSharing", "When Sharing"), ("settings.assistantAccess", "Assistant Access"),
        ("settings.overlays", "Viewfinder Overlays"), ("settings.overlayOpacity", "Overlay Opacity"),
        ("settings.manualControls", "Manual Controls"),
        ("settings.accessibility", "Accessibility"),
        ("settings.honesty", "Honesty"), ("settings.about", "About and Licenses"),
    ]

    /// Texts the audit reports as "Text clipped" with the iPhone sideways although they are whole,
    /// by page title, which the sideways sweep measures instead (the pattern of issue #141). The
    /// Accessibility page's keyboard sentence: the audit reported it clipped on the iPhone 18 Pro
    /// Simulator (iOS 27.2) at the default size, sideways, in three audit rounds, while the screen
    /// recording at the same moment showed it whole on one line. Recorded for group BF, which
    /// owns the bugs found in files outside this group (plan, 3.31).
    static let measuredSidewaysTexts: [String: [String]] = [
        "Accessibility": ["With a hardware keyboard, the Space bar takes a photo."]
    ]

    /// Texts the audit reports as "Text clipped" at the largest size although they are whole, by
    /// page title, measured instead. The Assistant Access switch's title: reported on iPhone and
    /// iPad (iOS 27.2 Simulators) in every audit round, while the screen recording at the same
    /// moment showed it whole above its switch. The switch is not this group's (plan, 5.3: NA);
    /// recorded for group BF.
    static let measuredLargestTexts: [String: [String]] = [
        "Assistant Access": ["Assistant Access", assistantAccessExplanation]
    ]

    /// Texts the audit reports as "Text clipped" upright at the default size although they are
    /// whole, by page title, measured instead (issue #299). Both were reported on the iOS 26.5
    /// Simulators, in the run of 1.1.0 and when the test ran alone, and not on iOS 27.2: the
    /// Assistant Access page's sentence under What Assistants Get (iPhone 17 Pro, frame (16, 482,
    /// 370, 182)) and the Accessibility page's Shutter Sound row (iPad Air 11-inch (M4), frame
    /// (250, 546.75, 109.5, 20.5), after scrolling). The screen recordings at the moment of each
    /// finding show the sentence whole, on seven lines inside its row, and "Shutter Sound" whole
    /// on one line beside "On". Each is measured only where it was reported: on its device, before
    /// iOS 27.
    ///
    /// On iOS 27, on iPhone: "Send Feedback" at the foot of About and Licenses. On the iPhone 18
    /// Pro (iOS 27.2) the audit reported it in all three rounds of build run 51382692666 and in
    /// two of three in run 51140403445; the recording of the first shows it whole on one line
    /// after each round, about 117 points wide in its 370-point row. Measured instead by the
    /// maintainer's decision of 2026-12-23. Also the Assistant Access page's sentence on what
    /// assistants can see: the audit reported it in all three rounds of one run (iPhone 18 Pro,
    /// iOS 27.2, frame (16, 545, 370, 138.3)), while a picture of the page at that frame shows
    /// all five lines whole. Also the heading "When controls are hidden" on All Photo Settings, by the
    /// maintainer's decision of 2026-12-31: the audit reported it in all three rounds (iPhone 18 Pro,
    /// iOS 27.2), while `testTheHiddenControlsHeadingIsWholeAtEveryTextSize` measures it whole at every
    /// text size.
    ///
    /// On iOS 27, on iPad: the Accessibility page's Shutter Sound row again. Build run 52073323885
    /// (iPad Air 11-inch (M4), iOS 27.2) reported it in all three rounds; the recording shows it whole
    /// on one line each time, its letters 107 by 13 points inside the 109.5 by 20.5 frame, more than
    /// 150 points from the popover's edges.
    ///
    /// - Parameter onPad: Whether the test runs on iPad.
    /// - Returns: The texts measured instead, by page title.
    static func measuredDefaultTexts(onPad: Bool) -> [String: [String]] {
        guard ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27 else {
            return onPad
                ? ["Accessibility": ["Shutter Sound"]]
                : [
                    "About and Licenses": ["Send Feedback"], "Assistant Access": [assistantAccessPresetNames],
                    allPhotoSettingsTitle: ["When controls are hidden"],
                ]
        }
        return onPad ? ["Accessibility": ["Shutter Sound"]] : ["Assistant Access": [assistantAccessScope]]
    }

    /// The Assistant Access page's sentence on what the setting covers
    /// (``measuredDefaultTexts(onPad:)``).
    static let assistantAccessScope =
        "This covers Photivra Nope Camera\u{2019}s own actions. The shutter, the volume buttons, Camera Control, the Apple Watch app and the Control Center controls are not affected. Photos saved to Photos, and what Siri or other apps can see or do outside the app, are up to iOS."

    /// The Assistant Access page's sentence on what assistants can see while access is on
    /// (``measuredDefaultTexts(onPad:)``).
    static let assistantAccessPresetNames =
        "While access is on, assistants can see the names of your presets. No action changes a Privacy setting, and a preset applied this way leaves your privacy settings as they are."

    /// The Assistant Access switch's explanation. At integration, once the iPad panel took the
    /// page sizing at the largest size (612 points of text instead of about 400), the iPad audit
    /// reported it as "Text clipped" in all three audit rounds (iPad Air 11-inch (M4) Simulator,
    /// iOS 27.2), while the screen recording at the same moment showed it whole under the switch's
    /// title, as for the title above. Measured in the footnote style, the explanation's own
    /// (``footnoteMeasuredTexts``); recorded for group BF with the title.
    static let assistantAccessExplanation =
        "Lets Siri, Shortcuts and other assistants on this device use Photivra Nope Camera's actions, such as taking a photo or switching lenses. While this is off, the app refuses its actions."

    /// The measured texts set in the footnote style, measured in it; the others are measured in
    /// the body style.
    static let footnoteMeasuredTexts: Set<String> = [assistantAccessExplanation]

    /// The rows of the Settings list whose title is one word and that show no value: at the
    /// largest size each title must stay on one line, whole (finding 3.3).
    static let oneWordRows = ["settings.accessibility", "settings.honesty"]

    /// The pages whose top the upright sweeps audit, by title, at the default or the largest size
    /// (issue #331, docs/plans/notes-1.2/ui-sweeps.md, S1). Every other page's top is audited, in
    /// the light setting at the same size and with the same checks or more, by the page's own
    /// tests, named per page in those notes (at the largest size, the light run checks contrast
    /// and the dark run every other check, S2). Format stays because its choices depend on the
    /// lens's RAW (the sweep's lens has none); When Sharing at the largest size because no other
    /// test checks its contrast there.
    static func clippedTextTopsAuditedHere(largest: Bool) -> Set<String> {
        largest ? ["Format", "Presets", "When Sharing", "Shooting Modes"] : ["Format", "Shooting Modes"]
    }

    /// Audits the open page at its top and, if it scrolls, at its foot, and at the largest size
    /// checks the width of every title and button against its longest word.
    ///
    /// - Parameters:
    ///   - measuredTexts: Texts whose "Text clipped" findings are skipped because this test measures
    ///     them instead: each one on screen is checked to hold its whole text in the body style
    ///     (``measuredSidewaysTexts``).
    ///   - auditsTop: Whether the page's top is audited; `false` where another test already
    ///     audits it (``clippedTextTopsAuditedHere(largest:)``). The measured texts and the word
    ///     widths are checked there all the same.
    @MainActor
    func auditSettingsPage(
        _ app: XCUIApplication, largest: Bool, measuredTexts: [String] = [], auditsTop: Bool = true,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let category: UIContentSizeCategory = largest ? .accessibilityExtraExtraExtraLarge : .large
        let isApproved = { (issue: XCUIAccessibilityAuditIssue) in !largest && self.isApprovedClippedScope(issue, in: app) }
        // The page can still be sliding in when its title is there: a text was read 104 points left
        // of the window, and a button of the page before was counted and then gone.
        settle()
        assertMeasuredTextsWhole(app, measuredTexts, category: category, file: file, line: line)
        if auditsTop {
            try audit(
                app, checksDynamicType: false, checksContrast: !isPad, measuredTexts: measuredTexts, alsoIgnoring: isApproved, file: file,
                line: line)
        }
        if largest { assertNoWordWiderThanItsElement(app, file: file, line: line) }
        let before = app.windows.firstMatch.screenshot().pngRepresentation
        for _ in 0..<12 { app.asHeld.swipeUp(velocity: .fast) }
        settle()
        guard app.windows.firstMatch.screenshot().pngRepresentation != before else { return }
        assertMeasuredTextsWhole(app, measuredTexts, category: category, file: file, line: line)
        try audit(
            app, afterScrolling: true, checksDynamicType: false, checksContrast: false, measuredTexts: measuredTexts,
            alsoIgnoring: isApproved, file: file, line: line)
        if largest { assertNoWordWiderThanItsElement(app, file: file, line: line) }
    }

    /// Checks the texts whose "Text clipped" findings a sweep skips: the system search field's
    /// placeholder is inside the field, on screen (the system draws it at a size it caps); any
    /// other text holds its whole text in the body style at the text size of the sweep.
    @MainActor
    func assertMeasuredTextsWhole(
        _ app: XCUIApplication, _ texts: [String], category: UIContentSizeCategory, file: StaticString = #filePath, line: UInt = #line
    ) {
        let window = app.windows.firstMatch.frame
        for text in texts {
            if Self.systemSearchTexts.contains(text) {
                let field = app.searchFields.firstMatch
                guard field.exists else { continue }
                XCTAssertTrue(window.contains(field.frame), "the search field is on screen: \(field.frame)", file: file, line: line)
                XCTAssertTrue(field.placeholderValue == text || field.label == text, field.debugDescription, file: file, line: line)
                continue
            }
            // In the page's rows, not the navigation bar's title of the same words.
            let element = app.cells.descendants(matching: .any).matching(NSPredicate(format: "label == %@", text)).firstMatch
            guard element.exists else { continue }
            let style: UIFont.TextStyle = Self.footnoteMeasuredTexts.contains(text) ? .footnote : .body
            assertHoldsItsWholeText(element, text, style: style, category: category, in: app, file: file, line: line)
        }
    }

    /// The system search field's placeholder. At the largest size with the iPhone sideways the
    /// audit reported it as "Text clipped" in every audit round, while the screen recording at the
    /// same moment showed "Search" whole inside the field (iPhone 18 Pro Simulator, iOS 27.2). The
    /// field and its placeholder are drawn by iOS (`searchable`), which caps their size.
    static let systemSearchTexts = ["Search"]

    /// The width of a word in the footnote style at the largest accessibility text size, in
    /// points: the smallest style of a row's text (explanations and notes), so a word in any row
    /// text is at least this wide when whole. A title in the body style is wider still, so a title
    /// broken mid-word is narrower than this too whenever the break was forced (finding 3.3's
    /// "Accessibility" is also checked line by line, ``assertOneWordTitleIsWhole(_:_:file:line:)``).
    static func largestRowTextWidth(of word: String) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
        let font = UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traits)
        return (word as NSString).size(withAttributes: [.font: font]).width
    }

    /// The longest word of a label, without the punctuation around it.
    static func longestWord(of label: String) -> String {
        label.split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: .punctuationCharacters.union(.symbols)) }
            .max { largestRowTextWidth(of: $0) < largestRowTextWidth(of: $1) } ?? ""
    }

    /// Checks that no button or text on screen, outside the navigation bar, is narrower than its
    /// longest word at the largest size, less 2 points for the font's own side bearings. A word
    /// can only be narrower than its element when the element breaks it.
    @MainActor
    func assertNoWordWiderThanItsElement(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.firstMatch.frame
        let bar = app.navigationBars.firstMatch.frame
        // Only the page's rows: the camera stays in the tree behind Settings, and its round
        // shutter is named "Take Photo" with no text drawn.
        let rows = app.cells
        for element in rows.buttons.allElementsBoundByIndex + rows.staticTexts.allElementsBoundByIndex {
            guard element.exists else { continue }
            let frame = element.frame
            guard window.contains(frame), !frame.isEmpty, !bar.intersects(frame) else { continue }
            let word = Self.longestWord(of: element.label)
            guard word.count > 1, word.rangeOfCharacter(from: .letters) != nil else { continue }
            XCTAssertGreaterThanOrEqual(
                frame.width + 2, Self.largestRowTextWidth(of: word),
                "\"\(element.label)\" (\(element.identifier)) is narrower than \"\(word)\"", file: file, line: line)
        }
    }

    /// Checks that a one-word title without a value stays on one line, whole: one line of ink in
    /// the row's leading half, whatever line the mark is on.
    @MainActor
    func assertOneWordTitleIsWhole(_ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let row = settingsElement(app, identifier)
        guard let measured = lineLeadingEdges(row) else {
            XCTFail("no lines in \(identifier)", file: file, line: line)
            return
        }
        XCTAssertEqual(measured.edges.count, 1, "\(identifier): the title is one line, not broken", file: file, line: line)
    }

    /// Visits every page and the guide in one launch, auditing each.
    ///
    /// - Parameters:
    ///   - largest: Whether the text is at the largest size.
    ///   - sideways: Whether the iPhone is turned sideways once Settings is open.
    @MainActor
    func sweepSettingsForClippedText(largest: Bool, sideways: Bool = false, file: StaticString = #filePath, line: UInt = #line) throws {
        // Every page is visited, and each finding reported, not only the first page's.
        continueAfterFailure = true
        // Settings opens at launch: at the largest size the camera's Settings button is inside
        // its scrolling panel, and this test is about Settings, not the way to it.
        let app = launchOnSettingsPage(
            "noRAW", page: "settings", title: "Settings", extraArguments: largest ? Self.largestTextSize : [], file: file, line: line)
        defer { XCUIDevice.shared.orientation = .portrait }
        if sideways {
            XCUIDevice.shared.orientation = .landscapeLeft
            try skipIfTheDuoDidNotTurn(app)
            settle()
        }
        try auditSettingsPage(app, largest: largest, measuredTexts: sideways && largest ? Self.systemSearchTexts : [], file: file, line: line)
        // Upright only: sideways, an element's screenshot comes back unrotated, so its lines of
        // ink can't be counted as rows.
        if largest && !sideways {
            for identifier in Self.oneWordRows { assertOneWordTitleIsWhole(app, identifier, file: file, line: line) }
        }
        for (index, page) in Self.clippedTextPages.enumerated() {
            let row = settingsListElement(app, page.row, file: file, line: line)
            XCTAssertTrue(row.exists, "\(page.row) is in Settings", file: file, line: line)
            row.tap()
            XCTAssertTrue(app.navigationBars[page.title].appears(timeout: 10), "\(page.title) opened", file: file, line: line)
            try auditSettingsPage(
                app, largest: largest,
                measuredTexts: (sideways ? Self.measuredSidewaysTexts[page.title] ?? [] : [])
                    + (largest ? Self.measuredLargestTexts[page.title] ?? [] : [])
                    + (!largest && !sideways ? Self.measuredDefaultTexts(onPad: isPad)[page.title] ?? [] : []),
                auditsTop: sideways || Self.clippedTextTopsAuditedHere(largest: largest).contains(page.title),
                file: file, line: line)
            app.backButton.tap()
            // The pages All Photo Settings opens follow each other, so it stays open between them: at the
            // largest size, finding its row in the Settings list took minutes.
            let next = Self.clippedTextPages.dropFirst(index + 1).first?.row
            if let next, Self.rowsOnAllPhotoSettings.contains(page.row), Self.rowsOnAllPhotoSettings.contains(next) {
                XCTAssertTrue(
                    app.navigationBars[Self.allPhotoSettingsTitle].appears(timeout: 10), "back to All Photo Settings from \(page.title)",
                    file: file, line: line)
                continue
            }
            leaveAllPhotoSettings(app, after: page.row, file: file, line: line)
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 10), "back to Settings from \(page.title)", file: file, line: line)
        }
        // The guide, page 1: Next on one line beside or under the page number (finding 3.5).
        settingsElement(app, "settings.howToUse").tap()
        let next = app.buttons["guide.next"]
        XCTAssertTrue(next.appears(timeout: 10), file: file, line: line)
        try audit(app, checksDynamicType: false, checksContrast: !isPad, file: file, line: line)
        if largest {
            XCTAssertGreaterThan(next.frame.width, next.frame.height, "Next is on one line: \(next.frame)", file: file, line: line)
        }
        app.buttons["guide.close"].tap()
    }

    @MainActor
    func testSettingsPagesHaveNoClippedTextAtTheDefaultSize() throws {
        try sweepSettingsForClippedText(largest: false)
    }

    @MainActor
    func testSettingsPagesHaveNoClippedTextAtTheLargestSize() throws {
        try sweepSettingsForClippedText(largest: true)
    }

    @MainActor
    func testSettingsPagesHaveNoClippedTextSidewaysAtTheDefaultSize() throws {
        try XCTSkipIf(isPad, "the iPad turns its whole window; covered upright on iPad")
        try sweepSettingsForClippedText(largest: false, sideways: true)
    }

    @MainActor
    func testSettingsPagesHaveNoClippedTextSidewaysAtTheLargestSize() throws {
        try XCTSkipIf(isPad, "the iPad turns its whole window; covered upright on iPad")
        try sweepSettingsForClippedText(largest: true, sideways: true)
    }

    /// "When controls are hidden", the heading over Keep Scopes and Readout on All Photo Settings, grows
    /// at every text size and isn't cut (issue #447): the measurement behind the audit's "Text clipped"
    /// on it at the default size, while the screen recording showed it whole on one line (iPhone 18 Pro
    /// Simulator, iOS 27.2). Measured in the footnote style, the smallest a section heading is set in.
    @MainActor
    func testTheHiddenControlsHeadingIsWholeAtEveryTextSize() throws {
        let words = "When controls are hidden"
        var previous: CGFloat?
        var measured: [String] = []
        try atEveryTextSize { size in
            launchOnSettingsPage(
                "manual", page: "settings.allPhotoSettings", row: "settings.cleanViewScopes", title: Self.allPhotoSettingsTitle,
                extraArguments: size)
        } measure: { app, category in
            let heading = app.staticTexts[words].firstMatch
            let window = app.windows.firstMatch.frame
            let bar = app.navigationBars.firstMatch.frame
            // In Settings' own list: on an iPad the middle of the window isn't on it.
            scrollSettings(app, to: heading)
            settle()
            XCTAssertTrue(heading.exists, category)
            let frame = heading.frame
            XCTAssertTrue(frame.minY >= bar.maxY && frame.maxY <= window.maxY, "the heading is on screen at \(category): \(frame)")
            assertHoldsItsWholeText(
                heading, words, style: .footnote,
                category: UIContentSizeCategory(rawValue: "UICTContentSizeCategory" + category), in: app)
            measured.append("\(category): \(frame.width) × \(frame.height)")
            if let previous { XCTAssertGreaterThan(frame.height, previous, "the heading isn't taller at \(category)") }
            previous = frame.height
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "The heading at \(category)"
            shot.lifetime = .keepAlways
            add(shot)
        }
        let attachment = XCTAttachment(string: measured.joined(separator: "\n"))
        attachment.name = "When controls are hidden heights"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Sideways at the largest size, the search field scrolls away with the list (finding 3.6):
    /// once the list is scrolled, the field is no longer on screen.
    @MainActor
    func testSettingsSearchFieldScrollsAwaySidewaysAtTheLargestSize() throws {
        try XCTSkipIf(isPad, "only an iPhone has a compact height")
        let app = launchOnSettingsPage("denied", page: "settings", title: "Settings", extraArguments: Self.largestTextSize)
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        try skipIfTheDuoDidNotTurn(app)
        settle()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.exists, "the search field is shown at the list's top")
        // Down the list to its last group, the way the other Settings tests reach a row.
        XCTAssertTrue(settingsElement(app, "settings.about").exists)
        settle()
        let window = app.windows.firstMatch.frame
        XCTAssertFalse(
            field.exists && field.isHittable && window.contains(field.frame),
            "the search field scrolled away: \(field.debugDescription)")
    }

    /// On iPad at the largest text size the Settings panel takes the page sizing, the window less
    /// 64 points on each side, so the larger text has room; it is never smaller than 480 × 720
    /// (issue #220, finding 3.7; ``SettingsScreen/panelSize(in:textSize:)``, whose rule
    /// `SettingsPanelSizeTests` checks).
    @MainActor
    func testIPadSettingsPanelTakesThePageSizingAtTheLargestSize() throws {
        try XCTSkipUnless(isPad, "on iPhone Settings is a sheet that takes the screen")
        let app = launchOnSettingsPage("denied", page: "settings", title: "Settings", extraArguments: Self.largestTextSize)
        let popover = app.popovers.firstMatch
        XCTAssertTrue(popover.appears(timeout: 5), "Settings is a popover on iPad")
        settle()
        let window = app.windows.firstMatch.frame
        let panel = popover.frame
        // The system keeps a popover inside the safe area and draws its arrow, so the panel may
        // be a little smaller than its ideal size; it is still far wider than 480 points.
        XCTAssertGreaterThan(panel.width, 480 + 64, "the panel grows past 480 points: \(panel) in \(window)")
        XCTAssertGreaterThanOrEqual(panel.width, window.width - 2 * 64 - 32, "the window less 64 points a side: \(panel) in \(window)")
        XCTAssertLessThanOrEqual(panel.width, window.width, "never wider than the window: \(panel) in \(window)")
        XCTAssertGreaterThan(panel.height, 720, "the panel grows past 720 points: \(panel) in \(window)")
    }
}
