import XCTest

/// UI tests for the Rate or Review row, the last section of About and Licenses
/// (`docs/store/STORE-PAGE-PLAN.md`, section 12): hidden while the app has no App Store ID, and,
/// with one (`-NopeSimulatedAppStoreID`, Debug builds only), a plain link with its header and
/// footer, found by search, audited at the default and largest text sizes, right to left and in
/// night mode. The tests never tap the link: the Simulator has no App Store, and opening it is a
/// device check (`docs/TESTING.md`). XCUITest can't read an element's VoiceOver hint, so the
/// hint ("Opens the App Store.") is checked on the manual VoiceOver pass.
extension NopeAppUITests {
    /// An App Store ID for the tests: any digits make the row show.
    static let testAppStoreID = ["-NopeSimulatedAppStoreID", "1234567890"]

    /// Launch arguments that simulate an app with no App Store ID (the real one is set).
    static let noAppStoreID = ["-NopeSimulatedAppStoreID", "none"]

    /// The row's identifier (`SettingsID.rateOrReview`).
    static let rateOrReviewRow = "settings.about.rateOrReview"

    /// The footer under the row.
    static let rateOrReviewFooter = "Opens the App Store. Ratings and reviews there are public."

    /// The link rows at the foot of About and Licenses whose "Text clipped" findings
    /// ``testRateOrReviewIsALinkLastOnAbout()`` skips because it measures them instead, on iPhone
    /// before iOS 27. On the iPhone 17 Pro (iOS 26.5) the audit reported "Send Feedback" and "Rate
    /// or Review" in three of three rounds and "Report a Problem on GitHub" in two, while the
    /// recordings show each whole on one line in its 370-point row, as on iOS 27
    /// (``measuredDefaultTexts(onPad:)``). Measured by the maintainer's decisions of 2026-12-24.
    ///
    /// - Parameter onPad: Whether the test runs on iPad.
    /// - Returns: The rows measured instead: each one's identifier and label.
    static func measuredAboutFootRows(onPad: Bool) -> [(identifier: String, label: String)] {
        guard !onPad, ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27 else { return [] }
        return [
            (sendFeedbackRow, "Send Feedback"), (reportProblemRow, "Report a Problem on GitHub"),
            (rateOrReviewRow, "Rate or Review"),
        ]
    }

    /// Checks that the link rows at the foot of About and Licenses ("Send Feedback", "Report a Problem
    /// on GitHub", "Rate or Review") hold their whole text, on iPhone from iOS 27 on, and returns them as
    /// the texts whose "Text clipped" finding the audit then skips.
    ///
    /// On iPhone (iOS 27.2) the audit reported "Send Feedback" as clipped in all three rounds of build
    /// runs 51382692666 (the left-to-right sweep), 51694004806 (right to left) and 52073323885 (Night
    /// Mode), and "Report a Problem on GitHub" in run 52138370497, and the findings come and go. The
    /// recordings show each whole on one line. So every audit of the page at the default size measures
    /// the rows instead.
    ///
    /// - Parameter app: The app, showing About and Licenses at the default text size.
    /// - Returns: The measured texts, without a row that is scrolled off the page, for ``audit(_:afterScrolling:checksDynamicType:checksContrast:checksOnlyContrast:measuredTexts:alsoIgnoring:file:line:)``.
    @MainActor
    func measuredSendFeedback(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> [String] {
        guard !isPad, ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27 else { return [] }
        let rows = [
            (Self.sendFeedbackRow, "Send Feedback"), (Self.reportProblemRow, "Report a Problem on GitHub"),
            (Self.rateOrReviewRow, "Rate or Review"),
        ]
        return rows.compactMap { identifier, text in
            let link = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
            guard link.exists else { return nil }
            assertHoldsItsWholeText(link, text, style: .body, category: .large, in: app, file: file, line: line)
            return text
        }
    }

    /// Launches the app with the "denied" scenario and the arguments, and opens About and
    /// Licenses.
    @MainActor
    func openAbout(_ arguments: [String]) -> XCUIApplication {
        let app = launch("denied", extraArguments: arguments)
        openSettings(app)
        open(app, row: "About and Licenses")
        XCTAssertTrue(app.navigationBars["About and Licenses"].appears(timeout: 5))
        return app
    }

    /// The source code link, by its VoiceOver name, whatever element type it is reported as.
    @MainActor
    func sourceCodeLink(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Source code address")).firstMatch
    }

    /// Report a Problem on GitHub, the last row before the App Store section, whatever element
    /// type it is reported as.
    @MainActor
    func reportProblemLink(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: Self.reportProblemRow).firstMatch
    }

    @MainActor
    func testRateOrReviewIsHiddenWithoutAnAppStoreID() throws {
        let app = openAbout(Self.noAppStoreID)
        scrollToTheEndOfTheSettingsPage(app)
        XCTAssertTrue(reportProblemLink(app).exists, "the page's end is on screen")
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: Self.rateOrReviewRow).firstMatch.exists)
        XCTAssertFalse(element(app, containing: Self.rateOrReviewFooter).exists)
        XCTAssertFalse(app.staticTexts["App Store"].exists)
        // Search doesn't list a row that isn't there.
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        searchSettings(app, for: "review")
        XCTAssertFalse(app.buttons["settings.search." + Self.rateOrReviewRow].appears(timeout: 2))
    }

    @MainActor
    func testRateOrReviewIsALinkLastOnAbout() throws {
        let app = openAbout(Self.testAppStoreID)
        let row = settingsElement(app, Self.rateOrReviewRow)
        XCTAssertTrue(row.exists)
        // A link, not a button, on every device and OS: the row adds the link trait and removes
        // the button trait iOS 26 reports for a `Link` in a `Form`.
        XCTAssertEqual(row.elementType, .link, "\(row.elementType.rawValue)")
        XCTAssertEqual(row.label, "Rate or Review")
        // No value: the address tells a listener nothing the hint doesn't.
        XCTAssertTrue((row.value as? String ?? "").isEmpty)
        XCTAssertTrue(app.staticTexts["App Store"].exists)
        XCTAssertTrue(element(app, containing: Self.rateOrReviewFooter).exists)
        // Last: below Report a Problem on GitHub, the section before it. The source code link,
        // further up, may be scrolled off the screen, where the list holds no row for it.
        let problem = reportProblemLink(app)
        XCTAssertTrue(problem.exists, "Report a Problem on GitHub is on screen with the row")
        XCTAssertLessThan(problem.frame.minY, row.frame.minY)
        let measured = Self.measuredAboutFootRows(onPad: isPad)
        for row in measured {
            // By identifier, not as a button: each row reads as a link (``AboutScreen`` replaces the
            // button trait). On iOS 26.5 it is one link in its cell with no text element inside it,
            // so the row's own frame is measured.
            let link = app.descendants(matching: .any).matching(identifier: row.identifier).firstMatch
            assertHoldsItsWholeText(link, row.label, style: .body, category: .large, in: app)
        }
        try audit(
            app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad,
            measuredTexts: measured.map(\.label) + measuredSendFeedback(app))
    }

    @MainActor
    func testSettingsSearchFindsRateOrReview() throws {
        for word in ["rating"] {
            let app = launch("denied", extraArguments: Self.testAppStoreID)
            openSettingsScreen(app)
            searchSettings(app, for: word)
            let result = app.buttons["settings.search." + Self.rateOrReviewRow]
            XCTAssertTrue(result.appears(timeout: 5), word)
            result.tap()
            XCTAssertTrue(app.navigationBars["About and Licenses"].appears(timeout: 5), word)
            let row = app.descendants(matching: .any).matching(identifier: Self.rateOrReviewRow).firstMatch
            XCTAssertTrue(row.appears(timeout: 5), word)
        }
    }

    @MainActor
    func testRateOrReviewAtTheLargestTextSize() throws {
        let app = openAbout(Self.testAppStoreID + Self.largestTextSize)
        let row = settingsElement(app, Self.rateOrReviewRow)
        XCTAssertTrue(row.exists)
        XCTAssertEqual(row.label, "Rate or Review")
        scrollToTheEndOfTheSettingsPage(app)
        XCTAssertTrue(element(app, containing: Self.rateOrReviewFooter).exists)
        // The audit's Dynamic Type and clipped-text checks cover the row and the footer.
        try audit(app, afterScrolling: true, checksContrast: !isPad)
    }

    @MainActor
    func testRateOrReviewRightToLeft() throws {
        let app = openAbout(Self.testAppStoreID + Self.rightToLeft)
        let row = settingsElement(app, Self.rateOrReviewRow)
        XCTAssertTrue(row.exists)
        // The row's element spans the list in both directions, so the drawn text is checked:
        // "Rate or Review" is all in the right half of the row, none in the left half.
        let frame = row.frame
        let (left, right) = frame.divided(atDistance: frame.width / 2, from: .minXEdge)
        let paper = CGPoint(x: frame.midX, y: frame.minY + 3)
        let leftInk = inkPixels(app, in: left, background: paper)
        let rightInk = inkPixels(app, in: right, background: paper)
        XCTAssertGreaterThan(rightInk, 0, "no link text in the row's right half")
        XCTAssertEqual(leftInk, 0, "link text in the row's left half")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad, measuredTexts: measuredSendFeedback(app))
    }

    @MainActor
    func testRateOrReviewInNightModeIsAllRed() throws {
        let app = openAbout(Self.testAppStoreID + Self.nightModeOn)
        let row = settingsElement(app, Self.rateOrReviewRow)
        XCTAssertTrue(row.exists)
        settle()
        // The back button included (items 30 and 35); the iPad window corner is left out by
        // the count.
        let pixels = nonRedPixelsOnPage(app)
        if pixels != 0 {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "About, Rate or Review, night mode"
            shot.lifetime = .keepAlways
            add(shot)
        }
        XCTAssertEqual(pixels, 0, "white, blue or other colors remain on About")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad, measuredTexts: measuredSendFeedback(app))
    }
}
