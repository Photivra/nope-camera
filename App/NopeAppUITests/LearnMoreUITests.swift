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
        _ app: XCUIApplication, from control: XCUIElement, title: String, audits: Bool = true, file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        XCTAssertTrue(control.waitForExistence(timeout: 5), "the control is drawn", file: file, line: line)
        control.tap()
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "the topic opened", file: file, line: line)
        let allTopics = app.descendants(matching: .any).matching(identifier: "help.allTopics").firstMatch
        XCTAssertTrue(allTopics.exists || app.collectionViews.firstMatch.exists, file: file, line: line)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "help.openSetting.")).firstMatch
                .exists, "no Open in Settings over a stack of sheets", file: file, line: line)
        if audits {
            try auditHelpTopic(app, title: title, file: file, line: line)
        }
        // The topic's Done: a sheet whose title is the topic's (Appearance) has a bar of the same
        // title below; the topic's sheet is the one drawn lowest on screen.
        let bars = app.navigationBars.matching(identifier: title)
        XCTAssertTrue(app.navigationBars[title].buttons["Done"].waitForExistence(timeout: 5), "no Done", file: file, line: line)
        let done =
            bars.allElementsBoundByIndex.map { $0.buttons["Done"] }.filter(\.exists).max { $0.frame.minY < $1.frame.minY }
            ?? app.navigationBars[title].buttons["Done"]
        let frame = done.frame
        done.tap()
        // Gone when no Done of that title is left where the topic's was.
        XCTAssertTrue(
            waitUntil(timeout: .seconds(5)) {
                let open = bars.allElementsBoundByIndex
                guard !open.isEmpty else { return !app.navigationBars[title].exists }
                return !open.contains { $0.buttons["Done"].exists && $0.buttons["Done"].frame == frame }
            }, "Done closes the topic", file: file, line: line)
    }

    /// Audits a topic opened from a Help control. On iPad the topic is a sheet over the screen
    /// below, and the audit reports that screen's text cut by the sheet's edge as "Potentially
    /// inaccessible text" (or element) with no element, as it does beside a popover
    /// (`isTextCutByAPopover`) and beside Bracket Settings (`auditBracketSettings`). The screen
    /// below is behind a modal sheet, so its text is not meant to be reached. There only that
    /// element-less finding, element-less contrast and "Text clipped" findings, and "Text clipped"
    /// on the bar's title are skipped; every other finding on an element still fails, contrast included.
    ///
    /// The bar's inline title can be cut short, so the topic's first row (`help.title`) holds
    /// it whole; that row is checked here, and on iPad a "Text clipped" finding on it still fails.
    ///
    /// On iPad the sheet's bottom edge can cut the topic's last row in two. A contrast finding on
    /// such a row is measured only where the sheet shows it (``XCUIApplication/isSetAsideByMeasuredContrast(_:shownIn:)``):
    /// the part below the edge is the dimmed screen below. A row the edge hides entirely isn't
    /// shown, and is measured once scrolled into view, as on iPhone.
    @MainActor
    func auditHelpTopic(_ app: XCUIApplication, title: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let titleRow = app.descendants(matching: .any).matching(identifier: "help.title").firstMatch
        XCTAssertTrue(titleRow.exists, "the topic's first row holds its title", file: file, line: line)
        XCTAssertEqual(titleRow.label, title, "the first row holds the whole title", file: file, line: line)
        guard isPad else {
            try audit(app, checksDynamicType: false, measuredTexts: [title], file: file, line: line)
            return
        }
        settle()
        // The topic's list: the sheet's area below its bar, where its rows can be seen.
        let list = app.collectionViews.containing(.any, identifier: "help.title").firstMatch
        let shown = list.exists ? list.frame : nil
        try app.performCompleteAccessibilityAudit(for: Self.auditTypes(contrast: true, dynamicType: false)) { issue in
            if issue.auditType == .elementDetection, issue.element == nil { return true }
            if issue.auditType == .contrast, let shown, let element = issue.currentElement, !shown.contains(element.frame) {
                let part = element.frame.intersection(shown)
                guard part.height >= 1 else {
                    NSLog("Contrast finding set aside: \"%@\" at %@, below the sheet's edge %@", element.label, "\(element.frame)", "\(shown)")
                    return true
                }
                return app.isSetAsideByMeasuredContrast(issue, shownIn: shown)
            }
            // The dimmed screen below is measured where the sheet's edge cuts it, with no element
            // (as in `auditBracketSettings`); contrast on every element still fails.
            // Text clipped with no element is the same cut text, measured at the sheet's edge.
            guard issue.element != nil else { return issue.auditType == .contrast || issue.auditType == .textClipped }
            guard issue.auditType == .textClipped, let element = issue.currentElement else { return false }
            return element.label == title && element.identifier != "help.title"
        }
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
        let chip = app.buttons["Storage Low"]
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
        let chip = app.buttons["Storage Low"]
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
        let chip = app.buttons["Storage Low"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        let link = helpControl(app, "learnMore", "screen.warning")
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        link.tap()
        XCTAssertTrue(app.navigationBars["What a warning means"].waitForExistence(timeout: 5))
        settle()
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "the topic isn't all red")
        try audit(app, checksDynamicType: false, checksContrast: false)
    }

    @MainActor
    func testLockScreenNoticeLearnMore() throws {
        let app = launchWithHandOff("fails")
        changeASetting(app)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        let link = helpControl(app, "learnMore", "screen.lockScreenNotice")
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        XCTAssertTrue(link.isHittable, "in view with Try Again")
        XCTAssertGreaterThan(link.frame.minY, lockScreenCopyMessage(app).frame.minY, "after the sentence")
        XCTAssertLessThan(link.frame.minY, lockScreenCopyTryAgain(app).frame.minY, "before Try Again")
        // The notice is inside Settings, so its topic is pushed, with Back (docs/design/manual-1.1.md,
        // 5.2).
        let title = "When the Lock Screen camera hasn't received a changed setting"
        link.tap()
        let bar = app.navigationBars[title]
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "the topic didn't open")
        XCTAssertFalse(bar.buttons["Done"].exists, "pushed, not a sheet")
        try auditHelpTopic(app, title: title)
        bar.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5), "Back didn't return")
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
    }

    @MainActor
    func testTheLockScreenCameraHasNoLearnMore() throws {
        let app = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", "lowStorage", "-NopeSimulatedLockScreenCamera"])
        let chip = app.buttons["Storage Low"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        XCTAssertTrue(element(app, containing: "Photos that still fit on this device").waitForExistence(timeout: 5))
        XCTAssertFalse(helpControl(app, "learnMore", "screen.warning").exists, "the Lock Screen camera has no Help")
    }
}
