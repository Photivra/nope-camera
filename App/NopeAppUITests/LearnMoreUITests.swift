import XCTest

/// UI tests for Help opened from screens outside Settings (`docs/design/manual-1.1.md`, 5.2 and
/// 20.4): the Every Tag page's "?", and Learn More on the share step and its summary, the
/// camera-access screens, a warning chip's explanation and the Lock Screen copy notice. Each opens
/// its topic as a sheet with Done, which returns to the screen below, unchanged; the Lock Screen
/// copy notice is inside Settings, so its topic is pushed, with Back. The Lock Screen camera
/// draws none. Audited on the topic, and in Night Mode the topic is all red.
///
/// The "?" on every Settings page and sheet, the Help rows and Settings search's Help section are
/// in `HelpLinksUITests`.
extension NopeAppUITests {
    /// A Help control by the screen it is on: `help.button.<screen>` or `help.learnMore.<screen>`.
    @MainActor
    func helpControl(_ app: XCUIApplication, _ kind: String, _ screen: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "help.\(kind).\(screen)").firstMatch
    }

    /// Opens a Help control's topic, checks the topic's sheet, and closes it with Done.
    ///
    /// - Parameters:
    ///   - control: The "?" or Learn More.
    ///   - title: The topic's title, the sheet's navigation title.
    ///   - audits: Whether to audit the topic.
    @MainActor
    func openHelpTopic(
        _ app: XCUIApplication, from control: XCUIElement, title: String, audits: Bool = true, lacksFeature: Bool? = nil,
        inNightMode: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        XCTAssertTrue(control.waitForExistence(timeout: 5), "the control is drawn", file: file, line: line)
        control.tap()
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "the topic opened", file: file, line: line)
        if let lacksFeature {
            // The topic is drawn with this device's capabilities, not Help's default ones.
            let note = app.descendants(matching: .any).matching(identifier: "help.topic.lacksFeature").firstMatch
            XCTAssertEqual(note.exists, lacksFeature, "the note that the device lacks the feature", file: file, line: line)
        }
        let allTopics = app.descendants(matching: .any).matching(identifier: "help.allTopics").firstMatch
        XCTAssertTrue(allTopics.exists || app.collectionViews.firstMatch.exists, file: file, line: line)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "help.openSetting.")).firstMatch
                .exists, "no Open in Settings over a stack of sheets", file: file, line: line)
        if audits {
            try auditHelpTopic(app, title: title, inNightMode: inNightMode, file: file, line: line)
        }
        // The topic's Done: a sheet whose title is the topic's (Appearance) has a bar of the same
        // title below; the topic's sheet is the one drawn lowest on screen.
        let bars = app.navigationBars.matching(identifier: title)
        XCTAssertTrue(app.navigationBars[title].buttons["Done"].waitForExistence(timeout: 5), "no Done", file: file, line: line)
        let done =
            bars.allElementsBoundByIndex.map { $0.buttons["Done"] }.filter(\.exists).max { $0.frame.minY < $1.frame.minY }
            ?? app.navigationBars[title].buttons["Done"]
        let open = bars.count
        done.tap()
        // Gone when one bar of that title fewer is left. Not by where the topic's Done was: on
        // iOS 26.5 the sheet under a topic of the same title (What's in This Photo) has its Done
        // at the same place once the topic is gone (iPhone 17 Pro Simulator).
        XCTAssertTrue(waitUntil(timeout: .seconds(5)) { bars.count == open - 1 }, "Done closes the topic", file: file, line: line)
    }

    /// Audits a topic opened from a Help control, with the rules of `helpTopicAuditPass`. The
    /// bar's inline title can be cut short, so the topic's first row (`help.title`) holds it
    /// whole; that row is checked here.
    ///
    /// The list's lower edge (the sheet's edge on iPad, the window's on iPhone) can cut the
    /// topic's last visible row, which the audit then measures against what lies past the edge. A
    /// contrast finding on a row that reaches past the bottom of the topic's list is set aside,
    /// the list is scrolled until that row ends above the edge, and the topic is audited again
    /// there; a row set aside a second time fails.
    ///
    /// In Night Mode on iPad the audit's contrast check reports findings on sheets with no visible
    /// cause (docs/TESTING.md, "iPad"), so there contrast is left out and the red title is
    /// measured from the screenshot instead: night red on black is 5.2:1, over the 4.5:1 for text. On iPhone the full audit (`audit`) skips rows cut by the window's edge, so a contrast-only audit finds them for the same scroll.
    @MainActor
    func auditHelpTopic(
        _ app: XCUIApplication, title: String, inNightMode: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let titleRow = app.descendants(matching: .any).matching(identifier: "help.title").firstMatch
        XCTAssertTrue(titleRow.exists, "the topic's first row holds its title", file: file, line: line)
        XCTAssertEqual(titleRow.label, title, "the first row holds the whole title", file: file, line: line)
        if !isPad {
            try audit(app, checksDynamicType: false, measuredTexts: [title], file: file, line: line)
        }
        settle()
        // The topic's list: the sheet's area below its bar, where its rows can be seen.
        let list = app.collectionViews.containing(.any, identifier: "help.title").firstMatch
        // Below the topic's own bar. The first bar the app reports is the page's under the topic, whose
        // edge is higher on iPad: a bullet that had scrolled under the topic's bar, blurred, was then
        // judged as in view (build run 52138370497). A page can have the topic's title too; the
        // topic's bar is the one drawn lowest.
        let bar = app.navigationBars.matching(identifier: title).allElementsBoundByIndex.map(\.frame).max { $0.minY < $1.minY }
        let shown = list.exists ? Self.frame(list.frame, below: bar) : nil
        // On iPhone the first pass only looks for cut rows: everything else was judged above.
        if isPad, inNightMode {
            _ = try helpTopicAuditPass(
                app, title: title, shown: nil, judgesAll: true, afterScrolling: false, checksContrast: false, file: file, line: line)
            assertThemeContrast(app, titleRow, atLeast: 4.5, "the topic's title in Night Mode", file: file, line: line)
            return
        }
        // iPad: the summary, the one text in the secondary color, is measured every time, with
        // a margin over WCAG's 4.5:1 so that a lighter gray fails here before the audit's floor
        // (#66666B on the light Settings popover's #F0F0F0 is 5.01:1; the earlier #6D6D72
        // measured 4.52:1).
        if isPad {
            let summary = app.descendants(matching: .any).matching(identifier: "help.topic.summary").firstMatch
            assertThemeContrast(app, summary, atLeast: 4.9, "the topic's summary, with a margin", file: file, line: line)
        }
        var pending = try helpTopicAuditPass(app, title: title, shown: shown, judgesAll: isPad, afterScrolling: false, file: file, line: line)
        // Each scroll moves the rows, so the findings of the audit after it replace the pending
        // ones. A topic is a few screens long: more scrolls than this means the rows don't move.
        var scrolls = 0
        while let cut = pending.first, let shown {
            guard scrolls < 6 else {
                return XCTFail("Contrast findings still set aside after \(scrolls) scrolls, on \"\(cut.label)\"", file: file, line: line)
            }
            scrolls += 1
            // The row is moved by where the audit measured it, not found again by a query: the
            // list is found by its title row, and once that row scrolls away a query through the
            // list finds no row (build run 50292800840, iPad: "The row of the contrast finding on
            // "•" wasn't found" after the first scroll).
            scrollHelpTopic(app, shown: shown, by: cut.frame.maxY - shown.maxY)
            let next = try helpTopicAuditPass(app, title: title, shown: shown, judgesAll: true, afterScrolling: true, file: file, line: line)
            // The same row at the same place again: the list didn't move.
            if next.contains(where: { $0.label == cut.label && $0.frame == cut.frame }) {
                return XCTFail("Contrast finding on \"\(cut.label)\" set aside twice: the row is still cut by the list's edge after scrolling", file: file, line: line)
            }
            pending = next
        }
    }

    /// The part of a list's frame below a bar's lower edge.
    ///
    /// - Parameters:
    ///   - list: The list's frame.
    ///   - bar: The bar's frame, or `nil` without one.
    /// - Returns: The visible part, or the whole frame where the bar doesn't cover it.
    private static func frame(_ list: CGRect, below bar: CGRect?) -> CGRect {
        let top = max(list.minY, bar?.maxY ?? list.minY)
        guard top < list.maxY else { return list }
        return CGRect(x: list.minX, y: top, width: list.width, height: list.maxY - top)
    }

    /// A row whose contrast finding was set aside because the list's lower edge cuts it.
    private struct CutHelpRow {
        /// The row's label.
        let label: String
        /// The row's frame when the finding was made.
        let frame: CGRect
    }

    /// One audit of a Help topic: fails each finding the rules below don't skip, and returns the
    /// rows whose contrast finding was set aside because the list's lower edge cuts
    /// them. Issues are collected during the audit and judged after it, as in `audit`, because
    /// querying the app from inside the audit's handler can make the audit time out.
    ///
    /// On iPad the topic is a sheet over the screen below, and the audit reports that screen's
    /// text cut by the sheet's edge as "Potentially inaccessible text" (or element) with no
    /// element, as it does beside a popover (`isTextCutByAPopover`) and beside Bracket Settings
    /// (`auditBracketSettings`). The screen below is behind a modal sheet, so its text is not
    /// meant to be reached. There only that element-less finding, element-less contrast and
    /// "Text clipped" findings, and "Text clipped" on the bar's title are skipped; every other
    /// finding on an element still fails, contrast included. The bar's inline title can be cut
    /// short, so the topic's first row (`help.title`) holds it whole, and a "Text clipped"
    /// finding on that row still fails.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - title: The topic's title.
    ///   - shown: The visible part of the topic's list, or `nil` when there is no list.
    ///   - judgesAll: Whether findings other than the cut rows are judged here: on iPad, and on
    ///     iPhone after a scroll (the iPhone's full audit judged the first view).
    ///   - afterScrolling: Whether the list was scrolled for a cut row: rows that scrolled under
    ///     the bar were audited in place before, and are measured against the bar now.
    ///   - checksContrast: Whether the audit checks contrast (on iPad).
    @MainActor
    private func helpTopicAuditPass(
        _ app: XCUIApplication, title: String, shown: CGRect?, judgesAll: Bool, afterScrolling: Bool,
        checksContrast: Bool = true, file: StaticString, line: UInt
    ) throws -> [CutHelpRow] {
        // iPhone: contrast only, as its full audit already ran the other checks.
        let types = isPad ? Self.auditTypes(contrast: checksContrast, dynamicType: false) : .contrast
        var issues: [XCUIAccessibilityAuditIssue] = []
        // Evidence for the iPad finding that reports every text of the topic (its cause is not
        // known): the audit's message, each element and a screenshot of what the screen showed.
        // Read before measurement sets any finding aside, as those at 7:1 or more never reach
        // the handler.
        try app.performCompleteAccessibilityAudit(for: types, reported: { reported in
            let contrastFindings = reported.filter { $0.auditType == .contrast }
            guard contrastFindings.count >= 3 else { return }
            NSLog("Contrast findings on %d elements in one pass:", contrastFindings.count)
            for issue in contrastFindings {
                let element = issue.currentElement
                NSLog(
                    "  %@: \"%@\" (%@) at %@", issue.compactDescription, element?.label ?? "no element", element?.identifier ?? "",
                    element.map { "\($0.frame)" } ?? "no frame")
            }
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Contrast findings on \(contrastFindings.count) elements"
            shot.lifetime = .keepAlways
            self.add(shot)
        }) { issue in
            issues.append(issue)
            return true
        }
        var cut: [CutHelpRow] = []
        for issue in issues {
            let element = issue.currentElement
            if issue.auditType == .contrast, let shown, let element {
                let frame = element.frame
                if frame.maxY > shown.maxY {
                    NSLog("Contrast finding set aside: \"%@\" at %@, cut by the list's edge at %.1f", element.label, "\(frame)", shown.maxY)
                    if !cut.contains(where: { $0.frame == frame }) { cut.append(CutHelpRow(label: element.label, frame: frame)) }
                    continue
                }
                if afterScrolling && frame.minY < shown.minY { continue }
            }
            guard judgesAll else { continue }
            if issue.auditType == .elementDetection, issue.element == nil, isPad { continue }
            // The dimmed screen below is measured where the sheet's edge cuts it, with no element
            // (as in `auditBracketSettings`); contrast on every element still fails. Text
            // clipped with no element is the same cut text, measured at the sheet's edge. On
            // iPhone an element-less contrast finding comes from a row cut by the window's edge,
            // as `audit` treats it.
            if issue.element == nil, issue.auditType == .contrast || (isPad && issue.auditType == .textClipped) { continue }
            if isPad, issue.auditType == .textClipped, let element, element.label == title, element.identifier != "help.title" { continue }
            // iPad: in some runs the contrast check reports every text of the topic, black text on
            // the light Settings popover's #F0F0F0 included (the title measured 18.43:1 and was
            // set aside); the cause is not known (docs/TESTING.md describes it). The summary is
            // the one text in the secondary color, #66666B, 5.01:1 on #F0F0F0, under the 7:1
            // that sets a finding aside and over WCAG's 4.5:1 for its size. A finding on it is
            // measured against 4.5:1 instead (docs/TESTING.md, "UI tests and accessibility
            // audits"; the iPhone audit checks it); `auditHelpTopic` measures it against 4.9:1
            // in every run.
            if isPad, issue.auditType == .contrast, let element, element.identifier == "help.topic.summary" {
                let summary = app.descendants(matching: .any).matching(identifier: "help.topic.summary").firstMatch
                assertThemeContrast(app, summary, atLeast: 4.5, "the topic's summary", file: file, line: line)
                continue
            }
            XCTFail(issue.failureDescription, file: file, line: line)
        }
        return cut
    }

    /// Scrolls a Help topic's list up with one slow held drag inside the list, far enough that
    /// a row reaching past the list's lower edge by a distance ends above it, with a margin; at
    /// most half the list.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - shown: The visible part of the topic's list, in the window's coordinates.
    ///   - overlap: How far the row reaches past the list's lower edge, in points.
    @MainActor
    private func scrollHelpTopic(_ app: XCUIApplication, shown: CGRect, by overlap: CGFloat) {
        let distance = min(overlap + 24, shown.height / 2)
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: shown.midX, dy: shown.maxY - 20))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -distance)), withVelocity: .slow, thenHoldForDuration: 0.3)
        settle()
    }

    @MainActor
    func testEveryTagHelpOpensItsTopic() throws {
        let app = launch("manual", extraArguments: Self.detailsKept)
        openPhotoDetails(app)
        let raw = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "RAW (DNG), ")).firstMatch
        XCTAssertTrue(scrollDetails(app, to: raw))
        raw.tap()
        XCTAssertTrue(app.navigationBars["RAW (DNG)"].waitForExistence(timeout: 5))
        let help = helpControl(app, "button", "screen.everyTag")
        XCTAssertTrue(help.waitForExistence(timeout: 5))
        XCTAssertEqual(help.label, "Help: What's in This Photo")
        XCTAssertTrue(app.navigationBars["RAW (DNG)"].buttons["help.button.screen.everyTag"].exists, "the \"?\" is in the bar")
        try openHelpTopic(app, from: help, title: "What's in This Photo")
        XCTAssertTrue(app.navigationBars["RAW (DNG)"].exists, "back on the Every Tag page")
        // The sheet's Done is in the page's bar too, after the "?", and closes the whole sheet,
        // not only the page (docs/design/release-1.1-final.md, 19).
        let done = app.navigationBars["RAW (DNG)"].buttons["Done"]
        XCTAssertTrue(done.exists, "no Done on the Every Tag page")
        XCTAssertLessThan(help.frame.midX, done.frame.midX, "Done isn't after the \"?\"")
        XCTAssertEqual(help.frame.midY, done.frame.midY, accuracy: 1, "the \"?\" and Done aren't in one row")
        done.tap()
        XCTAssertTrue(app.navigationBars["RAW (DNG)"].waitForNonExistence(timeout: 5), "the page didn't close")
        XCTAssertFalse(app.navigationBars["What's in This Photo"].exists, "Done closed only the page, not the sheet")
        XCTAssertTrue(app.buttons["Photo Details"].appears(timeout: 5), "not back on the viewer")
    }

    @MainActor
    func testShareStepAndSummaryLearnMore() throws {
        let app = launch("manual", extraArguments: Self.detailsKept + Self.signingOn + Self.whenSharing("askEachTime"))
        takeAPhotoAndOpenTheViewer(app)
        tapShare(app)
        XCTAssertTrue(app.navigationBars["Share a Copy"].waitForExistence(timeout: 5), "the share step wasn't shown")
        let step = revealShareElement(app, "help.learnMore.screen.shareStep")
        XCTAssertEqual(step.label, "Learn more about Share a copy")
        XCTAssertGreaterThanOrEqual(step.frame.height, 44, "a full-size target")
        XCTAssertGreaterThan(step.frame.minY, shareElement(app, "share.note").frame.minY, "under the note")
        try openHelpTopic(app, from: step, title: "Share a copy")
        XCTAssertTrue(app.navigationBars["Share a Copy"].exists, "back on the share step")
        // The summary of the copy without optional details has its own.
        revealShareElement(app, "share.step.withoutOptionalDetails").tap()
        revealShareElement(app, "share.continue").tap()
        XCTAssertTrue(shareElement(app, "share.summary.title").waitForExistence(timeout: 15), "the summary wasn't shown")
        let summary = revealShareElement(app, "help.learnMore.screen.shareSummary")
        try openHelpTopic(app, from: summary, title: "Share a copy", audits: false)
        XCTAssertTrue(shareElement(app, "share.summary.title").exists, "back on the summary")
        revealShareElement(app, "share.cancel").tap()
        waitForTheShareToClose(app)
    }

    @MainActor
    func testCameraAccessScreensLearnMore() throws {
        let denied = launch("denied")
        XCTAssertTrue(denied.staticTexts["Camera Access Is Off"].waitForExistence(timeout: 10))
        let link = helpControl(denied, "learnMore", "screen.cameraAccess")
        XCTAssertEqual(link.label, "Learn more about The camera asks for access")
        try openHelpTopic(denied, from: link, title: "The camera asks for access")
        XCTAssertTrue(denied.staticTexts["Camera Access Is Off"].exists)
        denied.terminate()

        let firstRun = launch("allow")
        XCTAssertTrue(firstRun.buttons["Continue"].waitForExistence(timeout: 10))
        let note = element(firstRun, containing: "Photos access is asked the first time you save")
        let underNote = helpControl(firstRun, "learnMore", "screen.cameraAccess")
        XCTAssertTrue(underNote.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(underNote.frame.minY, note.frame.minY, "under the explanation")
        try openHelpTopic(firstRun, from: underNote, title: "The camera asks for access", audits: false)
        continuePastFirstRun(firstRun)
    }

    @MainActor
    func testLearnMoreAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("denied", extraArguments: arguments)
            XCTAssertTrue(app.staticTexts["Camera Access Is Off"].waitForExistence(timeout: 10))
            let link = helpControl(app, "learnMore", "screen.cameraAccess")
            XCTAssertTrue(link.waitForExistence(timeout: 5))
            XCTAssertGreaterThanOrEqual(link.frame.height, 44, "a full-size target")
            // Not audited here: testDeniedAndUnavailableScreens audits this screen, with its
            // link, at the largest text size and right to left (one audit per state, issue #157).
            app.terminate()
        }
    }

    @MainActor
    func testWarningExplanationLearnMore() throws {
        let app = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", "lowStorage"])
        let chip = app.buttons["Warning. Storage Low"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        let link = helpControl(app, "learnMore", "screen.warning")
        XCTAssertEqual(link.label, "Learn more about What a warning means")
        try openHelpTopic(app, from: link, title: "What a warning means")
        XCTAssertTrue(chip.isHittable, "back on the camera, the popover closed")
    }

    /// A warning's topic is a sheet over the camera, so on iPhone it turns with the phone as the
    /// camera's other sheets do, and the camera is upright again after Done.
    @MainActor
    func testWarningTopicTurnsWithTheIPhone() throws {
        guard !isPad else { throw XCTSkip("The iPad interface turns freely.") }
        let app = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", "lowStorage"])
        let chip = app.buttons["Warning. Storage Low"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        let link = helpControl(app, "learnMore", "screen.warning")
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        link.tap()
        let bar = app.navigationBars["What a warning means"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        settle()
        let upright = bar.frame.width
        XCUIDevice.shared.orientation = .landscapeLeft
        let turned = NSPredicate { _, _ in bar.frame.width > upright + 100 }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: turned, object: nil)], timeout: 10), .completed, "the topic turned")
        XCUIDevice.shared.orientation = .portrait
        let back = NSPredicate { _, _ in abs(bar.frame.width - upright) < 1 }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: back, object: nil)], timeout: 10), .completed, "upright again")
        bar.buttons["Done"].tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5))
        XCTAssertTrue(chip.isHittable, "back on the camera")
    }

    @MainActor
    func testWarningTopicInNightModeIsAllRed() throws {
        let app = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", "lowStorage"] + Self.nightModeOn)
        let chip = app.buttons["Warning. Storage Low"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        let link = helpControl(app, "learnMore", "screen.warning")
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        link.tap()
        XCTAssertTrue(app.navigationBars["What a warning means"].waitForExistence(timeout: 5))
        settle()
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "the topic isn't all red")
        // On iPad the audit's contrast check reports findings on sheets with no visible cause
        // (docs/TESTING.md, "iPad"); there the red title is measured from the screenshot instead.
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        if isPad {
            assertThemeContrast(
                app, app.descendants(matching: .any).matching(identifier: "help.title").firstMatch, atLeast: 4.5,
                "the topic's title in Night Mode")
        }
    }

    @MainActor
    func testLockScreenNoticeLearnMore() throws {
        let app = launchWithHandOff("fails")
        changeASetting(app)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        let link = helpControl(app, "learnMore", "screen.lockScreenNotice")
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        XCTAssertTrue(link.isHittable, "in view with Try Again")
        // The card's words, then Try Again and Learn More in one row under them
        // (release-1.1-final.md, 3.3, form 5).
        let tryAgain = lockScreenCopyTryAgain(app)
        XCTAssertGreaterThan(link.frame.minY, lockScreenCopyMessage(app).frame.minY, "after the words")
        XCTAssertEqual(link.frame.midY, tryAgain.frame.midY, accuracy: 1, "not in one row with Try Again")
        XCTAssertGreaterThan(link.frame.minX, tryAgain.frame.maxX - 1, "not after Try Again")
        // The notice is inside Settings, so its topic is pushed, with Back (docs/design/manual-1.1.md,
        // 5.2).
        let title = "When the Lock Screen camera hasn't received a changed setting"
        link.tap()
        let bar = app.navigationBars[title]
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "the topic didn't open")
        XCTAssertFalse(bar.buttons["Done"].exists, "pushed, not a sheet")
        try auditHelpTopic(app, title: title)
        bar.buttons["BackButton"].tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5), "Back didn't return")
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
    }

    @MainActor
    func testTheLockScreenCameraHasNoLearnMore() throws {
        let app = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", "lowStorage", "-NopeSimulatedLockScreenCamera"])
        let chip = app.buttons["Warning. Storage Low"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        XCTAssertTrue(element(app, containing: "Photos that still fit on this device").waitForExistence(timeout: 5))
        XCTAssertFalse(helpControl(app, "learnMore", "screen.warning").exists, "the Lock Screen camera has no Help")
    }
}
