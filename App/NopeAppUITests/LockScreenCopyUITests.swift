import XCTest

/// UI tests for the Lock Screen camera's settings copy (issues #134, #221; docs/design/
/// release-1.1.md, section 9; release-1.1-final.md, 3.3 to 3.5): the notice card while the copy
/// hasn't arrived, for each cause, as the first group of the Settings list, of a page and of the
/// search results, scrolling with the list (decision 101 (a)), and above a page without a list;
/// Try Again, "Trying…" while it runs, and the card gone after a confirmed hand-off; the retry on
/// return to the foreground; the card kept when Settings is closed and opened again. Audited in
/// light and Night Mode, at the largest text size in portrait and landscape, and right to left;
/// on iPad, in the popover.
///
/// Each test launches with `-NopeSimulatedHandOff <value>` (`SimulatedHandOff`), which replaces
/// the system's hand-off and lets a settings change in a UI test run the hand-off code. That
/// VoiceOver announces the card once can't be observed by XCTest; the card's text element, its
/// label and value, which the announcement reads, are checked here, and when it is announced is
/// covered by `LockScreenCopyTests` and `LockScreenCopyTextTests`.
extension NopeAppUITests {
    /// String 412: the card's title.
    static let lockScreenCopyTitle = "Lock Screen Camera Not Updated"

    /// String 413.
    static let lockScreenCopyNotReceived = "It hasn't received this change and is still using your earlier settings."

    /// String 414: the Lock Screen camera has no copy it can use.
    static let lockScreenCopyFirstLaunch = "It hasn't received your settings and is using its first-launch settings."

    /// String 415's first-launch form: too large, and no usable copy on the Lock Screen camera.
    static let lockScreenCopyTooLargeFirstLaunch =
        "These settings are too large for iOS to pass on. It is using its first-launch settings."

    /// String 415.
    static let lockScreenCopyTooLarge =
        "These settings are too large for iOS to pass on. It is still using your earlier settings."

    /// Launches with a simulated hand-off.
    ///
    /// - Parameters:
    ///   - behavior: A `SimulatedHandOff.Behavior` raw value.
    ///   - extraArguments: More launch arguments.
    /// - Returns: The app.
    @MainActor
    func launchWithHandOff(_ behavior: String, extraArguments: [String] = []) -> XCUIApplication {
        launch("denied", extraArguments: ["-NopeSimulatedHandOff", behavior] + extraArguments)
    }

    /// The card.
    @MainActor
    func lockScreenCopyNotice(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "lockScreenCopyNotice").firstMatch
    }

    /// The card's words, one element: the warning's word and the title as its label, the
    /// sentence as its value.
    @MainActor
    func lockScreenCopyMessage(_ app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label == %@", "Warning. " + Self.lockScreenCopyTitle)).firstMatch
    }

    /// Try Again.
    @MainActor
    func lockScreenCopyTryAgain(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["lockScreenCopyTryAgain"]
    }

    /// Opens Settings and changes a setting: Start in Clean View, on.
    ///
    /// The app also hands the copy over when it becomes active, at launch too, so with a failing
    /// hand-off the card may already show. With `failsOnce` and `slow` that first hand-off is
    /// the one that fails, so those tests pass `changes: false` and keep it.
    ///
    /// - Parameter changes: Whether to change a setting after opening Settings.
    @MainActor
    func changeASetting(_ app: XCUIApplication, changes: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        openSettingsScreen(app, file: file, line: line)
        if changes { flipSwitch(settingsElement(app, "settings.startInCleanView")) }
    }

    /// Checks the card with a sentence, scrolled into view below the navigation bar: the title
    /// read after the warning's word, the sentence as the value, and Try Again.
    @MainActor
    func assertLockScreenCopyNotice(
        _ app: XCUIApplication, says sentence: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        // The card is the list's first group and scrolls with it: bring it into view first, then
        // its top out from under the bar, with a slow, held drag that doesn't coast (a swipe down
        // at the list's top would pull the sheet down instead).
        _ = lockScreenCopyNotice(app).appears(timeout: 3)
        scrollSettings(app, to: lockScreenCopyTryAgain(app))
        let notice = lockScreenCopyNotice(app)
        XCTAssertTrue(notice.appears(timeout: 5), "the notice shows", file: file, line: line)
        let bar = app.navigationBars.firstMatch
        if bar.exists, notice.frame.minY < bar.frame.maxY - 1 {
            let start = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: notice.frame.minX + 20, dy: min(notice.frame.maxY + 30, app.windows.firstMatch.frame.maxY - 80)))
            start.press(
                forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: bar.frame.maxY - notice.frame.minY + 24)),
                withVelocity: .slow, thenHoldForDuration: 0.3)
            settle()
        }
        let message = lockScreenCopyMessage(app)
        XCTAssertTrue(message.exists, "the warning's word, then the title", file: file, line: line)
        XCTAssertEqual(message.value as? String, sentence, file: file, line: line)
        let button = lockScreenCopyTryAgain(app)
        XCTAssertEqual(app.buttons.matching(identifier: "lockScreenCopyTryAgain").count, 1, "one Try Again", file: file, line: line)
        XCTAssertTrue(button.exists && button.isHittable, "Try Again is in view: \(button.debugDescription)", file: file, line: line)
        XCTAssertEqual(button.label, "Try Again", file: file, line: line)
        // Measured once still: just after a tap the pressed button measured 43.999 points, and
        // the compact capsule's 44-point target measures 43.99999999999997 (layout rounding).
        settle()
        XCTAssertGreaterThanOrEqual(button.frame.height, 44 - 0.01, "Try Again is at least 44 points high", file: file, line: line)
        // The words, then Try Again under them, then Learn More beside it (release-1.1-final.md,
        // 3.3, form 5).
        XCTAssertLessThan(message.frame.minY, button.frame.minY, "the words above Try Again", file: file, line: line)
        if bar.exists {
            XCTAssertGreaterThanOrEqual(notice.frame.minY, bar.frame.maxY - 1, "under the navigation bar", file: file, line: line)
        }
    }

    @MainActor
    func testLockScreenCopyNoticeForEachCause() throws {
        for (behavior, sentence) in [
            ("fails", Self.lockScreenCopyNotReceived), ("differs", Self.lockScreenCopyNotReceived),
            ("tooLarge", Self.lockScreenCopyTooLarge),
        ] {
            let app = launchWithHandOff(behavior)
            changeASetting(app)
            assertLockScreenCopyNotice(app, says: sentence)
            assertLockScreenCopyCardIsTheFirstGroup(app, before: "settings.presets")
            try audit(app, checksDynamicType: false, checksContrast: !isPad)
            // A page shows it too, and the list again on the way back.
            settingsElement(app, "settings.overlays").tap()
            XCTAssertTrue(app.navigationBars.element(boundBy: 0).appears(timeout: 5))
            assertLockScreenCopyNotice(app, says: sentence)
            app.navigationBars.buttons["BackButton"].firstMatch.tap()
            assertLockScreenCopyNotice(app, says: sentence)
            app.terminate()
        }
    }

    /// Checks that the card is the first group of the list: above the first row, with the
    /// grouped row's width, inside the list.
    @MainActor
    func assertLockScreenCopyCardIsTheFirstGroup(
        _ app: XCUIApplication, before firstRow: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let notice = lockScreenCopyNotice(app)
        let row = app.descendants(matching: .any).matching(identifier: firstRow).firstMatch
        XCTAssertTrue(row.appears(timeout: 5), "\(firstRow) is there", file: file, line: line)
        XCTAssertLessThan(notice.frame.maxY, row.frame.minY, "the card is above \(firstRow)", file: file, line: line)
        // The grouped row's inset: the card's leading edge is the row's text edge or after it,
        // not the screen's edge.
        XCTAssertGreaterThan(notice.frame.minX, app.windows.firstMatch.frame.minX + 8, file: file, line: line)
    }

    /// The card is the first group of the list and scrolls with it (decision 101 (a)): scrolled
    /// to the list's end, it has left the view; back at the top, it is there again. A page with
    /// no list, Honesty, shows it above the page.
    @MainActor
    func testLockScreenCopyCardScrollsWithTheList() throws {
        let app = launchWithHandOff("fails")
        changeASetting(app)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        let bar = app.navigationBars.firstMatch
        let about = settingsElement(app, "settings.about")
        XCTAssertTrue(about.isHittable)
        let notice = lockScreenCopyNotice(app)
        XCTAssertTrue(
            !notice.exists || notice.frame.maxY <= bar.frame.maxY + 1 || !lockScreenCopyTryAgain(app).isHittable,
            "the card scrolled away with the list: \(notice.debugDescription)")
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)

        // Honesty has no list: the card is above the page, and stays while it scrolls.
        settingsElement(app, "settings.honesty").tap()
        XCTAssertTrue(app.navigationBars.element(boundBy: 0).appears(timeout: 5))
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        // Audited before the swipe: after it the page's heading sits under the card and the bar,
        // and a contrast check would measure it there.
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        app.swipeUp()
        XCTAssertTrue(lockScreenCopyTryAgain(app).isHittable, "above the page, not in it")
    }

    /// With no copy the Lock Screen camera can use, never received or damaged, the notice says it
    /// uses its first-launch settings (the first-launch form of 111, or of 112 for a copy over the
    /// limit), with Try Again.
    @MainActor
    func testLockScreenCopyNoticeWhenTheLockScreenCameraHasNoUsableCopy() throws {
        for (behavior, sentence) in [
            ("noCopy", Self.lockScreenCopyFirstLaunch), ("empty", Self.lockScreenCopyFirstLaunch),
            ("damaged", Self.lockScreenCopyFirstLaunch), ("tooLargeNoCopy", Self.lockScreenCopyTooLargeFirstLaunch),
        ] {
            let app = launchWithHandOff(behavior)
            changeASetting(app)
            assertLockScreenCopyNotice(app, says: sentence)
            if behavior == "noCopy" { try audit(app, checksDynamicType: false, checksContrast: !isPad) }
            app.terminate()
        }
    }

    @MainActor
    func testLockScreenCopyNoticeGoesAfterTryAgainConfirms() throws {
        let app = launchWithHandOff("failsOnce")
        changeASetting(app, changes: false)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        lockScreenCopyTryAgain(app).tap()
        XCTAssertTrue(lockScreenCopyNotice(app).waitForNonExistence(timeout: 5), "the notice goes after a confirmed hand-off")
        // Further changes are confirmed too: no notice comes back.
        flipSwitch(settingsElement(app, "settings.startInCleanView"))
        XCTAssertFalse(lockScreenCopyNotice(app).appears(timeout: 2))
    }

    @MainActor
    func testLockScreenCopyTryAgainShowsTryingWhileItRuns() throws {
        let app = launchWithHandOff("slow")
        changeASetting(app, changes: false)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        lockScreenCopyTryAgain(app).tap()
        let button = lockScreenCopyTryAgain(app)
        XCTAssertTrue(button.appears(timeout: 2))
        XCTAssertEqual(button.label, "Trying…")
        XCTAssertFalse(button.isEnabled, "disabled while its retry runs")
        XCTAssertTrue(lockScreenCopyNotice(app).exists, "the notice stays while the retry runs")
        // No contrast check: "Trying…" lasts three seconds (`SimulatedHandOff.slowSeconds`), and
        // the contrast check, the audit's slowest part, outlasts it, so the notice would change
        // under the audit. The notice and its button are contrast-checked in
        // `testLockScreenCopyNoticeForEachCause`.
        try audit(app, checksDynamicType: false, checksContrast: false)
        XCTAssertTrue(lockScreenCopyNotice(app).waitForNonExistence(timeout: 10), "the slow hand-off is confirmed")
    }

    @MainActor
    func testLockScreenCopyRetriesOnReturnToTheForeground() throws {
        let app = launchWithHandOff("failsOnce")
        changeASetting(app, changes: false)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(lockScreenCopyNotice(app).waitForNonExistence(timeout: 10), "the retry on return confirmed the copy")
    }

    /// Save Preset and Rename Preset leave the card out: it would sit above the focused name
    /// field, measured against the Presets page (NS hand-off 7). It shows on Presets, and again
    /// when either page closes.
    @MainActor
    func testLockScreenCopyCardLeavesThePresetNamePages() throws {
        let app = launchWithHandOff("fails")
        changeASetting(app)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        openPresetsRow(app)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)

        tapListButton(app, "Save Current Settings")
        XCTAssertTrue(app.navigationBars["Save Preset"].appears(timeout: 5))
        XCTAssertTrue(app.textFields.firstMatch.appears(timeout: 5))
        // Gone once the push has ended: during it the Presets page, with its card, is still
        // in the tree.
        XCTAssertTrue(lockScreenCopyNotice(app).waitForNonExistence(timeout: 5), "the card is on Save Preset")
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)

        savePreset(app, named: "Card")
        tapListButton(app, "More for Card")
        let rename = app.buttons["Rename"]
        XCTAssertTrue(rename.appears(timeout: 5))
        rename.tap()
        XCTAssertTrue(app.navigationBars["Rename Preset"].appears(timeout: 5))
        XCTAssertTrue(app.textFields.firstMatch.appears(timeout: 5))
        // Gone once the push has ended: during it the Presets page, with its card, is still
        // in the tree.
        XCTAssertTrue(lockScreenCopyNotice(app).waitForNonExistence(timeout: 5), "the card is on Rename Preset")
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Presets"].appears(timeout: 5))
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
    }

    @MainActor
    func testLockScreenCopyNoticeStaysWhenSettingsIsOpenedAgainAndAboveSearch() throws {
        let app = launchWithHandOff("fails")
        changeASetting(app)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        openSettingsScreen(app)
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        // A failed Try Again keeps it.
        lockScreenCopyTryAgain(app).tap()
        XCTAssertTrue(lockScreenCopyTryAgain(app).appears(timeout: 5))
        XCTAssertEqual(lockScreenCopyTryAgain(app).label, "Try Again")
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        // Above the search results.
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.appears(timeout: 5))
        field.tap()
        field.typeText("night\n")
        XCTAssertTrue(app.buttons["settings.search.settings.nightMode"].appears(timeout: 5))
        assertLockScreenCopyNotice(app, says: Self.lockScreenCopyNotReceived)
        XCTAssertLessThan(lockScreenCopyNotice(app).frame.maxY, app.buttons["settings.search.settings.nightMode"].frame.minY + 1)
        try audit(app, checksDynamicType: false)
    }

    @MainActor
    func testLockScreenCopyNoticeAtTheLargestTextSize() throws {
        let orientations: [UIDeviceOrientation] = isPad ? [.portrait] : [.portrait, .landscapeLeft]
        defer { XCUIDevice.shared.orientation = .portrait }
        for orientation in orientations {
            let app = launchWithHandOff("tooLarge", extraArguments: Self.largestTextSize)
            changeASetting(app)
            XCUIDevice.shared.orientation = orientation
            // The turn ends before the list is scrolled (issue #300): on iOS 26.5, right after
            // the orientation was set, the window still read 544 by 793 points and the list
            // wasn't found, so the drags were placed for the upright screen and Try Again was
            // never reached; two seconds later the window read 874 by 402 and the same scroll
            // reached it (iPhone 17 Pro Simulator).
            let isLandscape = orientation.isLandscape
            XCTAssertTrue(
                waitUntil(timeout: .seconds(10)) {
                    let window = app.windows.firstMatch.frame
                    return window.origin == .zero && (window.width > window.height) == isLandscape
                }, "the window didn't turn: \(app.windows.firstMatch.frame)")
            settle()
            let button = scrollSettings(app, to: lockScreenCopyTryAgain(app))
            let notice = lockScreenCopyNotice(app)
            XCTAssertTrue(notice.appears(timeout: 5))
            XCTAssertTrue(button.isHittable, "Try Again stays in view under the scrolling words")
            // At most half the page under the bar, words, actions and padding together, while
            // the words can give way. In landscape at this size the actions alone, one per line,
            // and one touch target of words are taller than half the page: there the card is
            // still on one screen with its words scrolling, and because it is a group of the
            // list, which scrolls, every row below it can still be reached (decision 101 (a)).
            let window = app.windows.firstMatch.frame
            let limit = orientation == .portrait ? window.height / 2 + 1 : window.height
            XCTAssertLessThanOrEqual(notice.frame.height, limit, notice.debugDescription)
            XCTAssertLessThanOrEqual(button.frame.maxY, notice.frame.maxY + 1, "Try Again inside the card")
            let row = settingsElement(app, "settings.startInCleanView")
            XCTAssertTrue(row.isHittable, "a Settings row is reachable under the notice")
            try audit(app, afterScrolling: true, checksDynamicType: true, checksContrast: false)
            XCUIDevice.shared.orientation = .portrait
            app.terminate()
        }
    }

    @MainActor
    func testLockScreenCopyNoticeInNightModeAndRightToLeft() throws {
        let night = launchWithHandOff("fails", extraArguments: Self.nightModeOn)
        changeASetting(night)
        assertLockScreenCopyNotice(night, says: Self.lockScreenCopyNotReceived)
        XCTAssertEqual(nonRedPixels(night, outside: .zero), 0, "red on black in Night Mode")
        try audit(night, checksDynamicType: false, checksContrast: !isPad)
        night.terminate()

        let rightToLeft = launchWithHandOff("fails", extraArguments: Self.rightToLeft)
        changeASetting(rightToLeft)
        assertLockScreenCopyNotice(rightToLeft, says: Self.lockScreenCopyNotReceived)
        // The triangle leads on the right: the sentence ends on the left, within the notice.
        let notice = lockScreenCopyNotice(rightToLeft)
        let message = lockScreenCopyMessage(rightToLeft)
        XCTAssertGreaterThanOrEqual(message.frame.minX, notice.frame.minX)
        XCTAssertLessThanOrEqual(message.frame.maxX, notice.frame.maxX)
        try audit(rightToLeft, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testLockScreenCopyNoNoticeAfterAConfirmedChange() throws {
        let app = launchWithHandOff("succeeds")
        changeASetting(app)
        XCTAssertFalse(lockScreenCopyNotice(app).appears(timeout: 2), "a confirmed change shows nothing")
        app.terminate()

        // That a change hands the copy over at all: with a failing hand-off the notice is there
        // from the hand-off at launch, so only a notice that goes on a change shows it. The
        // first hand-off fails; the change's own hand-off is the second, and is confirmed.
        let retried = launchWithHandOff("failsOnce")
        changeASetting(retried, changes: false)
        assertLockScreenCopyNotice(retried, says: Self.lockScreenCopyNotReceived)
        flipSwitch(settingsElement(retried, "settings.startInCleanView"))
        XCTAssertTrue(
            lockScreenCopyNotice(retried).waitForNonExistence(timeout: 5), "the change's hand-off was confirmed, with no Try Again")
    }
}
