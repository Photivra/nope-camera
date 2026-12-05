import XCTest

/// UI tests for About's Feedback section (issue #144; `docs/design/release-1.1.md`, section 14):
/// Send Feedback and Report a Problem on GitHub, between Source Code and App Store, each a link
/// with its address as its value and its footer; the state when the mail link did not open, with
/// the address as selectable text, which stays until About is closed; and audits at the default and largest text sizes, right to
/// left and in Night Mode, on iPhone and in the iPad's Settings popover.
///
/// The Simulator has no mail app, so every test that taps Send Feedback sets the system's answer
/// with `-NopeSimulatedMailOpen` (Debug builds only): `fail` reports that the link did not open,
/// `open` that it opened, without opening anything. Report a Problem on GitHub is never tapped,
/// so no browser opens and nothing goes online. XCUITest can't read an element's VoiceOver hint
/// or hear an announcement, so the hints ("Opens Mail.", "Opens in your browser.") and the one
/// announcement of string 141 are checked on the manual VoiceOver pass (`docs/TESTING.md`).
extension NopeAppUITests {
    /// Send Feedback's identifier.
    static let sendFeedbackRow = "settings.about.sendFeedback"

    /// The identifier of the address shown when the mail app did not open.
    static let feedbackAddress = "settings.about.feedbackAddress"

    /// Report a Problem on GitHub's identifier.
    static let reportProblemRow = "settings.about.reportProblem"

    /// The project's address, Send Feedback's value.
    static let feedbackAddressText = "hello@photivra.com"

    /// The first tap on Send Feedback doesn't open the mail app; every later tap does.
    static let mailFailsThenOpens = ["-NopeSimulatedMailOpen", "fail,open"]

    /// Every tap on Send Feedback fails to open the mail app.
    static let mailFails = ["-NopeSimulatedMailOpen", "fail"]

    /// The footer's first paragraph (string 136), with "iPadOS" on iPad.
    @MainActor
    var sendFeedbackFooter: String {
        deviceText(
            "Opens Mail with a message to hello@photivra.com. It starts with the app's version and your iOS version; you can edit or delete them. Photivra Nope Camera sends nothing itself.",
            iPad:
                "Opens Mail with a message to hello@photivra.com. It starts with the app's version and your iPadOS version; you can edit or delete them. Photivra Nope Camera sends nothing itself.")
    }

    /// The footer's second paragraph (string 136b), the support page's sentence.
    static let mailHandlingFooter =
        "If you write, your message and your email address are forwarded to us by Cloudflare Email Routing and stored by our email provider. We use them only to answer you. We delete messages after 1 year, and sooner if you ask."

    /// The sentence when the mail link did not open (string 141).
    static let mailDidNotOpen =
        "Mail didn't open. You can write to this address from any mail app. Touch and hold the address to copy it."

    /// Report a Problem on GitHub's footer (string 139).
    static let reportProblemFooter =
        "Opens in your browser. Issues are public and need a free GitHub account. Don't include personal information, and attach a photo only if you're willing to make it public: a photo can carry its location and other details."

    /// Any element whose label is exactly the text.
    @MainActor
    func element(_ app: XCUIApplication, labeled text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", text)).firstMatch
    }

    /// Taps Send Feedback, scrolled into view.
    @MainActor
    func tapSendFeedback(_ app: XCUIApplication) {
        let row = settingsElement(app, Self.sendFeedbackRow)
        XCTAssertTrue(row.exists)
        row.tap()
    }

    @MainActor
    func testFeedbackSectionHasBothLinksBetweenSourceCodeAndAppStore() throws {
        let app = openAbout(Self.testAppStoreID)
        let send = settingsElement(app, Self.sendFeedbackRow)
        XCTAssertTrue(send.exists)
        // Links, not buttons, like the other rows on About.
        XCTAssertEqual(send.elementType, .link, "\(send.elementType.rawValue)")
        XCTAssertEqual(send.label, "Send Feedback")
        XCTAssertEqual(send.value as? String, Self.feedbackAddressText)
        XCTAssertTrue(app.staticTexts["Feedback"].exists)
        XCTAssertTrue(element(app, containing: sendFeedbackFooter).exists)
        XCTAssertTrue(element(app, containing: Self.mailHandlingFooter).exists)
        // No address is drawn until the mail link fails.
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: Self.feedbackAddress).firstMatch.exists)
        XCTAssertFalse(element(app, containing: Self.mailDidNotOpen).exists)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

        let report = settingsElement(app, Self.reportProblemRow)
        XCTAssertTrue(report.exists)
        XCTAssertEqual(report.elementType, .link, "\(report.elementType.rawValue)")
        XCTAssertEqual(report.label, "Report a Problem on GitHub")
        XCTAssertEqual(report.value as? String, "github.com/Photivra/nope-camera/issues")
        XCTAssertTrue(element(app, containing: Self.reportProblemFooter).exists)
        // Below Send Feedback, and above the App Store section.
        XCTAssertLessThan(send.frame.minY, report.frame.minY)
        let rate = settingsElement(app, Self.rateOrReviewRow)
        XCTAssertTrue(rate.exists)
        XCTAssertLessThan(report.frame.minY, rate.frame.minY)
        // Below the source code address.
        let source = scrollSettings(app, to: sourceCodeLink(app))
        XCTAssertTrue(source.exists)
        XCTAssertLessThan(source.frame.minY, settingsElement(app, Self.sendFeedbackRow).frame.minY)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testWhenMailDoesNotOpenTheAddressShowsUntilALaterTapOpensIt() throws {
        let app = openAbout(Self.mailFailsThenOpens)
        tapSendFeedback(app)
        let address = app.descendants(matching: .any).matching(identifier: Self.feedbackAddress).firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        // One element, text, not a button: "Email address", with the address as its value, as
        // the source code row reads.
        XCTAssertEqual(address.label, "Email address")
        XCTAssertEqual(address.value as? String, Self.feedbackAddressText)
        XCTAssertEqual(address.elementType, .staticText, "\(address.elementType.rawValue)")
        // The footer is below the address: the row after it is scrolled into view, so the
        // footer is laid out and the whole address is above the screen's bottom edge.
        settingsElement(app, Self.reportProblemRow)
        XCTAssertTrue(element(app, containing: Self.mailDidNotOpen).waitForExistence(timeout: 5))
        // String 141 replaces the first paragraph; the second stays.
        XCTAssertFalse(element(app, containing: sendFeedbackFooter).exists)
        XCTAssertTrue(element(app, containing: Self.mailHandlingFooter).exists)
        // The row stays, below it the address.
        let send = settingsElement(app, Self.sendFeedbackRow)
        XCTAssertTrue(send.exists)
        XCTAssertLessThan(send.frame.minY, address.frame.minY)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)

        // Touch and hold selects the address: the system's own menu offers Copy.
        settingsElement(app, Self.reportProblemRow)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(address.frame), "the address isn't wholly on screen")
        // On the drawn text, near the row's leading edge: the element spans the row, and a
        // press in its middle lands beside the text.
        address.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).press(forDuration: 1.2)
        let copy = app.menuItems["Copy"]
        let copyButton = app.buttons["Copy"]
        waitUntil(timeout: .seconds(5)) { copy.exists || copyButton.exists }
        XCTAssertTrue(copy.exists || copyButton.exists, "no Copy after touch and hold on the address")
        // Dismiss the menu without copying.
        app.navigationBars["About and Licenses"].tap()

        // A later tap opens the mail app: the address and the sentence go, the footer is back.
        tapSendFeedback(app)
        waitUntil(timeout: .seconds(5)) { !address.exists }
        XCTAssertFalse(address.exists)
        settingsElement(app, Self.reportProblemRow)
        XCTAssertFalse(element(app, containing: Self.mailDidNotOpen).exists)
        XCTAssertTrue(element(app, containing: sendFeedbackFooter).exists)
        XCTAssertTrue(element(app, containing: Self.mailHandlingFooter).exists)
    }

    @MainActor
    func testTheAddressGoesWhenAboutIsClosed() throws {
        let app = openAbout(Self.mailFails)
        tapSendFeedback(app)
        let address = app.descendants(matching: .any).matching(identifier: Self.feedbackAddress).firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        // Back to Settings, and About again.
        app.navigationBars["About and Licenses"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        open(app, row: "About and Licenses")
        XCTAssertTrue(app.navigationBars["About and Licenses"].waitForExistence(timeout: 5))
        XCTAssertTrue(settingsElement(app, Self.sendFeedbackRow).exists)
        XCTAssertFalse(address.exists)
        XCTAssertFalse(element(app, containing: Self.mailDidNotOpen).exists)
        XCTAssertTrue(element(app, containing: sendFeedbackFooter).exists)
    }

    /// The address stays while About is open: opening a page from About and coming back keeps it
    /// (the owner, 2026-11-29: it goes only when About is closed).
    @MainActor
    func testTheAddressStaysAfterAPageOpenedFromAbout() throws {
        let app = openAbout(Self.mailFails)
        tapSendFeedback(app)
        let address = app.descendants(matching: .any).matching(identifier: Self.feedbackAddress).firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        // The license page, and back.
        let license = settingsElement(app, "settings.about.license")
        XCTAssertTrue(license.exists)
        license.tap()
        let about = app.navigationBars["About and Licenses"]
        waitUntil(timeout: .seconds(5)) { !about.exists }
        XCTAssertFalse(about.exists, "the license page didn't open")
        app.navigationBars.firstMatch.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(about.waitForExistence(timeout: 5))
        XCTAssertTrue(settingsElement(app, Self.feedbackAddress).exists, "the address went when a page opened from About")
        settingsElement(app, Self.reportProblemRow)
        XCTAssertTrue(element(app, containing: Self.mailDidNotOpen).exists)
        XCTAssertFalse(element(app, containing: sendFeedbackFooter).exists)
    }

    @MainActor
    func testFeedbackAtTheLargestTextSize() throws {
        let app = openAbout(Self.mailFails + Self.largestTextSize)
        let send = settingsElement(app, Self.sendFeedbackRow)
        XCTAssertEqual(send.label, "Send Feedback")
        XCTAssertTrue(element(app, containing: sendFeedbackFooter).exists)
        // The audit's Dynamic Type and clipped-text checks cover the rows and the footers.
        try audit(app, afterScrolling: true, checksContrast: !isPad)
        let report = settingsElement(app, Self.reportProblemRow)
        XCTAssertEqual(report.label, "Report a Problem on GitHub")
        XCTAssertTrue(element(app, containing: Self.reportProblemFooter).exists)
        try audit(app, afterScrolling: true, checksContrast: !isPad)
        // With the address and string 141.
        tapSendFeedback(app)
        let address = app.descendants(matching: .any).matching(identifier: Self.feedbackAddress).firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        scrollSettings(app, to: address)
        XCTAssertTrue(element(app, containing: Self.mailDidNotOpen).exists)
        try audit(app, afterScrolling: true, checksContrast: !isPad)
    }

    @MainActor
    func testFeedbackRightToLeft() throws {
        let app = openAbout(Self.mailFails + Self.rightToLeft)
        let send = settingsElement(app, Self.sendFeedbackRow)
        XCTAssertTrue(send.exists)
        // The row's element spans the list, so the drawn text is checked: all in the right half.
        let frame = send.frame
        let (left, right) = frame.divided(atDistance: frame.width / 2, from: .minXEdge)
        let paper = CGPoint(x: frame.midX, y: frame.minY + 3)
        XCTAssertGreaterThan(inkPixels(app, in: right, background: paper), 0, "no link text in the row's right half")
        XCTAssertEqual(inkPixels(app, in: left, background: paper), 0, "link text in the row's left half")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        tapSendFeedback(app)
        let address = app.descendants(matching: .any).matching(identifier: Self.feedbackAddress).firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        // The value is the address as written, character for character, right to left too.
        XCTAssertEqual(address.value as? String, Self.feedbackAddressText)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testFeedbackInNightModeIsAllRed() throws {
        let app = openAbout(Self.mailFails + Self.nightModeOn)
        tapSendFeedback(app)
        let address = app.descendants(matching: .any).matching(identifier: Self.feedbackAddress).firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        settingsElement(app, Self.reportProblemRow)
        settle()
        // The back button is the system's glass, outside Night Mode's reach on every pushed
        // Settings page, as in the Rate or Review test.
        let back = app.navigationBars.buttons.element(boundBy: 0).frame.insetBy(dx: -6, dy: -6)
        let pixels = nonRedPixels(app, outside: back)
        if pixels != 0 {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "About, Feedback, Night Mode"
            shot.lifetime = .keepAlways
            add(shot)
        }
        XCTAssertEqual(pixels, 0, "white, blue or other colors remain in the Feedback section")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    /// Settings search finds Send Feedback by "feedback", "email", "mail" and "contact", and Report
    /// a Problem on GitHub by "bug", "issue", "problem", "report" and "GitHub"; choosing a result
    /// opens About at the row (owner decision 2).
    @MainActor
    func testSettingsSearchFindsTheFeedbackRows() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        for (words, row) in [
            (["feedback", "email", "mail", "contact"], Self.sendFeedbackRow),
            (["bug", "issue", "problem", "report", "GitHub"], Self.reportProblemRow),
        ] {
            for word in words {
                // The field keeps the last search; its Clear button empties it.
                let clear = app.searchFields.firstMatch.buttons["Clear text"]
                if clear.exists { clear.tap() }
                searchSettings(app, for: word)
                XCTAssertTrue(app.buttons["settings.search." + row].waitForExistence(timeout: 5), "\(word) finds \(row)")
            }
        }
        app.buttons["settings.search." + Self.reportProblemRow].tap()
        XCTAssertTrue(app.navigationBars["About and Licenses"].waitForExistence(timeout: 5))
        let found = app.descendants(matching: .any).matching(identifier: Self.reportProblemRow).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 5))
        settle()
        XCTAssertTrue(found.isHittable, "About is scrolled to the row")
    }

    /// Sign Each Photo's explanation is string 131, which says "cryptographic" first and names
    /// the app by its full name (issue #139), at the default and the largest text size.
    @MainActor
    func testSignEachPhotoExplanationSaysCryptographic() throws {
        let explanation =
            "Adds a cryptographic signature to each photo. It lets anyone check that the photo hasn't changed since it was signed. The signature names Photivra Nope Camera and its version as the maker. It is not proof: anyone could make a file that says the same."
        for arguments in [[String](), Self.largestTextSize] {
            let app = launch("denied", extraArguments: arguments)
            openSettingsScreen(app)
            let row = settingsElement(app, "settings.signEachPhoto")
            XCTAssertTrue(self.row(row, shows: explanation), row.debugDescription)
            // The Settings list's Dynamic Type findings are other rows' (AssistantAccessUITests).
            try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
            app.terminate()
        }
    }
}
