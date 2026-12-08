import XCTest

/// UI tests for the Lock Screen camera's settings copy (issue #134; docs/design/release-1.1.md,
/// section 9): the notice at the top of Settings while the copy hasn't arrived, for each cause,
/// on the list, a page and the search results; Try Again, "Trying…" while it runs, and the
/// notice gone after a confirmed hand-off; the retry on return to the foreground; the notice kept
/// when Settings is closed and opened again. Audited in light and Night Mode, at the largest text
/// size in portrait and landscape, and right to left; on iPad, in the popover.
///
/// Each test launches with `-NopeSimulatedHandOff <value>` (`SimulatedHandOff`), which replaces
/// the system's hand-off and lets a settings change in a UI test run the hand-off code. That
/// VoiceOver announces the notice once can't be observed by XCTest; the notice's single element
/// and its label, which the announcement reads, are checked here, and when it is announced is
/// covered by `LockScreenCopyTests`.
extension NopeAppUITests {
    /// String 111.
    static let lockScreenCopyNotReceived =
        "The Lock Screen camera hasn't received this change. It is still using your earlier settings."

    /// String 111's first-launch form: the Lock Screen camera has no copy it can use.
    static let lockScreenCopyFirstLaunch =
        "The Lock Screen camera hasn't received your settings. It is using its first-launch settings."

    /// String 112's first-launch form: too large, and no usable copy on the Lock Screen camera.
    static let lockScreenCopyTooLargeFirstLaunch =
        "The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is using its first-launch settings."

    /// String 112.
    static let lockScreenCopyTooLarge =
        "The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is still using your earlier settings."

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

    /// The notice.
    @MainActor
    func lockScreenCopyNotice(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "lockScreenCopyNotice").firstMatch
    }

    /// The notice's sentence, one element with the warning first.
    @MainActor
    func lockScreenCopyMessage(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "lockScreenCopyNoticeMessage").firstMatch
    }

    /// Try Again.
    @MainActor
    func lockScreenCopyTryAgain(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["lockScreenCopyTryAgain"]
    }

    /// Opens Settings and changes a setting: Start in Clean View, on.
    ///
    /// The app also hands the copy over when it becomes active, at launch too, so with a failing
    /// hand-off the notice may already show. With `failsOnce` and `slow` that first hand-off is
    /// the one that fails, so those tests pass `changes: false` and keep it.
    ///
    /// - Parameter changes: Whether to change a setting after opening Settings.
    @MainActor
    func changeASetting(_ app: XCUIApplication, changes: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        openSettingsScreen(app, file: file, line: line)
        if changes { flipSwitch(settingsElement(app, "settings.startInCleanView")) }
    }

    /// Checks the notice with a sentence, below the navigation bar, with Try Again.
    @MainActor
    func assertLockScreenCopyNotice(
        _ app: XCUIApplication, says sentence: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let notice = lockScreenCopyNotice(app)
        XCTAssertTrue(notice.appears(timeout: 5), "the notice shows", file: file, line: line)
        let message = lockScreenCopyMessage(app)
        XCTAssertEqual(message.label, "Warning. " + sentence, file: file, line: line)
        let button = lockScreenCopyTryAgain(app)
        XCTAssertEqual(app.buttons.matching(identifier: "lockScreenCopyTryAgain").count, 1, "one Try Again", file: file, line: line)
        XCTAssertTrue(button.exists && button.isHittable, "Try Again is in view: \(button.debugDescription)", file: file, line: line)
        XCTAssertEqual(button.label, "Try Again", file: file, line: line)
        // Measured once still: just after a tap the pressed button measured 43.999 points.
        settle()
        XCTAssertGreaterThanOrEqual(button.frame.height, 44, "Try Again is at least 44 points high", file: file, line: line)
        let bar = app.navigationBars.firstMatch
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
            try audit(app, checksDynamicType: false, checksContrast: !isPad)
            // A page shows it too, and the list again on the way back.
            settingsElement(app, "settings.overlays").tap()
            XCTAssertTrue(app.navigationBars.element(boundBy: 0).appears(timeout: 5))
            assertLockScreenCopyNotice(app, says: sentence)
            app.navigationBars.buttons.element(boundBy: 0).tap()
            assertLockScreenCopyNotice(app, says: sentence)
            app.terminate()
        }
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
            let notice = lockScreenCopyNotice(app)
            XCTAssertTrue(notice.appears(timeout: 5))
            let button = lockScreenCopyTryAgain(app)
            XCTAssertTrue(button.isHittable, "Try Again stays in view under the scrolling sentence")
            // At most half the page under the bar, so a row below it can still be reached.
            let window = app.windows.firstMatch.frame
            XCTAssertLessThanOrEqual(notice.frame.height, window.height / 2 + 1, notice.debugDescription)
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
