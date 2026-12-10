import XCTest

/// About › Notices and Trademarks (1.1.0 open item 12): the project's notice and the third-party
/// license texts the app ships, about 594 KB of text in a lazy column (`LegalTextView`). At the
/// default and the largest text size: the page opens in time, its text is in reading order from
/// the top, it scrolls in about the time the GNU General Public License page takes, and it passes the audit before and after
/// scrolling.
extension NopeAppUITests {
    /// The longest the page may take to show its first paragraph after the row is tapped, in
    /// seconds.
    static let noticesOpenLimit: TimeInterval = 5

    /// How many swipes up each page takes in the scrolling measure.
    static let noticesSwipes = 10

    /// How much longer the swipes up Notices and Trademarks may take than the same swipes up the
    /// GNU General Public License page, the same view with about 35 KB of text: a factor, plus
    /// ``noticesSwipesMargin``. XCTest's swipes take about 2.5 seconds each on a busy Mac, so the
    /// page is measured against the smaller one rather than against a fixed time.
    static let noticesSwipesFactor = 1.5

    /// The margin added to the GPL page's time, in seconds.
    static let noticesSwipesMargin: TimeInterval = 5

    /// Swipes up a page ``noticesSwipes`` times and returns the time taken, in seconds.
    @MainActor
    func timeNoticeSwipes(_ app: XCUIApplication) -> TimeInterval {
        let start = Date()
        for _ in 0..<Self.noticesSwipes { app.swipeUp() }
        return Date().timeIntervalSince(start)
    }

    /// Opens Notices and Trademarks from Settings › About and Licenses and returns the time from
    /// the row's tap until the notice's first paragraph showed, in seconds.
    @MainActor
    func openNoticesAndTrademarks(_ app: XCUIApplication) -> TimeInterval {
        openSettings(app)
        open(app, row: "About and Licenses")
        XCTAssertTrue(app.navigationBars["About and Licenses"].appears(timeout: 5))
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Notices and Trademarks")).firstMatch
        var swipes = 0
        while !(row.exists && row.isHittable) && swipes < 20 {
            app.swipeUp()
            swipes += 1
        }
        let start = Date()
        row.tap()
        // The notice's first paragraph: the app's name over its copyright line.
        let first = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Photivra Nope Camera", "Copyright")).firstMatch
        XCTAssertTrue(app.navigationBars["Notices and Trademarks"].appears(timeout: 30), "the page didn't open")
        XCTAssertTrue(first.appears(timeout: 30), "the notice didn't show")
        return Date().timeIntervalSince(start)
    }

    /// The texts of the page's column on screen, in accessibility order, with their frames.
    @MainActor
    func noticeTexts(_ app: XCUIApplication) -> [(label: String, frame: CGRect)] {
        let column = app.scrollViews["legalText"]
        let shown = column.frame
        return column.staticTexts.allElementsBoundByIndex
            .map { ($0.label, $0.frame) }
            .filter { !$0.1.isEmpty && $0.1.intersects(shown) }
    }

    @MainActor
    func testNoticesAndTrademarksOpenScrollAndPassTheAudit() throws {
        // The dark setting, as the other Settings pages are audited in it.
        useAppearance(.dark)
        for arguments in [[], Self.largestTextSize] {
            let name = arguments.isEmpty ? "default size" : "largest size"
            let app = launch("allow", extraArguments: arguments)
            let allow = app.buttons["Continue"]
            if allow.appears(timeout: 10) { allow.tap() }
            XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
            let opened = openNoticesAndTrademarks(app)
            NSLog("Notices and Trademarks, %@: opened in %.2f s", name, opened)
            XCTAssertLessThan(opened, Self.noticesOpenLimit, "\(name): the page took \(opened) s to open")
            XCTAssertTrue(app.navigationBars["Notices and Trademarks"].exists, name)

            // Reading order: the notice's first paragraph first, then each text below the one
            // before it.
            let texts = noticeTexts(app)
            NSLog("Notices and Trademarks, %@: first texts %@", name, texts.prefix(3).map { "\($0.label.prefix(40)) \($0.frame)" }.description)
            XCTAssertTrue(texts.first?.label.hasPrefix("Photivra Nope Camera") ?? false, "\(name): the first text is \(texts.first?.label.prefix(60) ?? "none")")
            for (earlier, later) in zip(texts, texts.dropFirst()) {
                XCTAssertLessThanOrEqual(earlier.frame.minY, later.frame.minY, "\(name): reading order goes up at \(later.label.prefix(40))")
            }
            // Dynamic Type is checked at the largest size, where the text is audited at its
            // biggest; at the default size the iOS 27.2 Simulator reports body text that grows as
            // "partially unsupported", as on the Settings screens
            // (`testSettingsScreensPassAccessibilityAudits`).
            let checksDynamicType = arguments == Self.largestTextSize
            try audit(app, checksDynamicType: checksDynamicType)

            // Swipes up the text: each answered, the text moving on, in about the time the same
            // swipes take on the GNU General Public License page.
            let firstLabel = texts.first?.label
            let swiped = timeNoticeSwipes(app)
            let after = noticeTexts(app)
            XCTAssertFalse(after.isEmpty, "\(name): no text on screen after scrolling")
            XCTAssertNotEqual(after.first?.label, firstLabel, "\(name): the text didn't scroll")
            for (earlier, later) in zip(after, after.dropFirst()) {
                XCTAssertLessThanOrEqual(earlier.frame.minY, later.frame.minY, "\(name): reading order goes up at \(later.label.prefix(40))")
            }
            try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType)
            app.navigationBars.buttons.element(boundBy: 0).tap()
            let license = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "GNU General Public License")).firstMatch
            var swipes = 0
            while !(license.exists && license.isHittable) && swipes < 20 {
                app.swipeDown()
                swipes += 1
            }
            license.tap()
            XCTAssertTrue(element(app, containing: "GNU GENERAL PUBLIC LICENSE").appears(timeout: 10), "\(name): the license didn't open")
            let licenseSwiped = timeNoticeSwipes(app)
            NSLog(
                "Notices and Trademarks, %@: %d swipes in %.2f s (the GPL page: %.2f s), now at %@", name, Self.noticesSwipes, swiped,
                licenseSwiped, String(after.first?.label.prefix(60) ?? "none"))
            XCTAssertLessThan(
                swiped, licenseSwiped * Self.noticesSwipesFactor + Self.noticesSwipesMargin,
                "\(name): \(Self.noticesSwipes) swipes took \(swiped) s, against \(licenseSwiped) s on the GPL page")
            app.terminate()
        }
    }
}
