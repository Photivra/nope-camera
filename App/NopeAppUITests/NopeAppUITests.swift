import XCTest

/// UI tests for the camera screen against the simulated backend (the Simulator has no camera):
/// every state passes the accessibility audit, at the default and largest text sizes and in
/// right-to-left layout.
final class NopeAppUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
        iPhoneSideways = false
    }

    /// Every test ends with the app closed, in portrait and in the system's light setting, the
    /// Simulator's default, in which every screen is dark (AppearanceUITests). The app is closed
    /// first, so turning the device or changing the setting doesn't make the system redraw a
    /// running app between tests. The setting is changed only by the tests that need it
    /// (``useAppearance(_:)``) and restored only if it changed.
    ///
    /// Before closing it, it waits (up to 30 seconds) until no photo is being saved, so the app
    /// isn't closed in the middle of adding photos to the library: on the iPad runner the app,
    /// closed right after an astro run stopped, left the screen but its process didn't exit
    /// within XCTest's limit ("Failed to terminate"), twice.
    override func tearDown() {
        // XCTest calls this on the main thread; Swift 6 can't see that the closure stays there.
        nonisolated(unsafe) let test = self
        MainActor.assumeIsolated {
            let app = XCUIApplication()
            if app.state == .runningForeground {
                let saving = app.descendants(matching: .any)["Saving…"]
                _ = XCTWaiter().wait(
                    for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: saving)],
                    timeout: 30)
            }
            test.measureTextFindings()
            if app.state != .notRunning {
                app.terminate()
                _ = app.wait(for: .notRunning, timeout: 30)
            }
            XCUIDevice.shared.orientation = .portrait
            if XCUIDevice.shared.appearance == .dark { XCUIDevice.shared.appearance = .light }
        }
    }

    /// Sets the system's light or dark setting, if it differs, and waits up to five seconds until
    /// the device reports it; tearDown restores light.
    ///
    /// A change that takes XCTest's own two seconds is recorded (``StuckAppearance``): that is
    /// how a Simulator that no longer passes the setting to running apps showed, and the
    /// appearance assertions then say so.
    ///
    /// - Parameter appearance: The setting.
    @MainActor
    func useAppearance(_ appearance: XCUIDevice.Appearance, file: StaticString = #filePath, line: UInt = #line) {
        guard XCUIDevice.shared.appearance != appearance else { return }
        let start = ContinuousClock.now
        XCUIDevice.shared.appearance = appearance
        if ContinuousClock.now - start >= StuckAppearance.limit { StuckAppearance.wasSeen = true }
        waitUntil(timeout: .seconds(5)) { XCUIDevice.shared.appearance == appearance }
        XCTAssertEqual(XCUIDevice.shared.appearance, appearance, "the device's light or dark setting didn't change", file: file, line: line)
    }

    /// The launch arguments for the largest accessibility text size.
    static let largestTextSize = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    /// The launch arguments for right-to-left layout.
    static let rightToLeft = ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"]

    /// The launch arguments that turn signing on, which is off by default (issue #80), for the
    /// tests of the signing messages.
    static let signingOn = ["-NopeSimulatedSigning"]

    /// Whether the tests run on an iPad, where the interface rotates and the controls are in a
    /// trailing column.
    @MainActor
    var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// The English text the app shows on this device, for a string with an iPad variant: the
    /// catalog's iPhone text names the phone, and its iPad text names the iPad.
    ///
    /// - Parameters:
    ///   - phone: The iPhone text.
    ///   - iPad: The iPad text.
    /// - Returns: The text for the device the tests run on.
    @MainActor
    func deviceText(_ phone: String, iPad: String) -> String { isPad ? iPad : phone }

    /// Turns the simulated device and waits for the app to follow: on iPad until the window has
    /// the new shape, on iPhone (whose camera layout stays in portrait) for the icons to turn.
    ///
    /// It polls the window's frame directly instead of using an `XCTWaiter` expectation: a
    /// predicate that queries the app from inside the waiter stalled the test runner on CI.
    @MainActor
    func rotate(_ app: XCUIApplication, to orientation: UIDeviceOrientation, file: StaticString = #filePath, line: UInt = #line) {
        // From one landscape to the other an iPad's window keeps its shape, so nothing shows that the turn
        // has begun: after a fixed wait of half a second a tap still landed where Q had been before it
        // (iPad Pro 13-inch Simulator, two test runs at once). By way of portrait each turn has a shape
        // to wait for.
        let previous = XCUIDevice.shared.orientation
        if isPad, previous.isLandscape, orientation.isLandscape, previous != orientation {
            rotate(app, to: .portrait, file: file, line: line)
        }
        XCUIDevice.shared.orientation = orientation
        if isPad {
            let window = app.windows.firstMatch
            let shaped = waitUntil(timeout: .seconds(10)) {
                let frame = window.frame
                return frame.width > 0 && (frame.width > frame.height) == orientation.isLandscape
            }
            XCTAssertTrue(shaped, "the window didn't rotate", file: file, line: line)
        }
        iPhoneSideways = !isPad && orientation.isLandscape
        // UIKit's rotation animation takes about 0.4 s: frames are read once the layout holds
        // still, at most the 1.5 seconds this used to sleep (issue #334).
        waitForStillLayout(app, timeout: .milliseconds(1500))
    }

    /// The error a sideways test throws when the app never showed the turn.
    struct TurnNotShown: Error, CustomStringConvertible {
        /// The orientation asked for.
        let orientation: UIDeviceOrientation

        /// What went wrong.
        var description: String {
            "The app didn't show the turn to orientation \(orientation.rawValue) within 10 seconds."
        }
    }

    /// Whether the tests run on the iPhone Duo Simulator, whose outer display doesn't pass a turn
    /// of the device to the app (its turned layout is checked on a device; docs/TESTING.md,
    /// iPhone Duo). CI doesn't run on it. Known by its model, iPhone19,4, whatever the Simulator is
    /// called; by its name only if the Simulator gives no model.
    var isIPhoneDuoSimulator: Bool {
        let environment = ProcessInfo.processInfo.environment
        if let model = environment["SIMULATOR_MODEL_IDENTIFIER"] { return model == "iPhone19,4" }
        return environment["SIMULATOR_DEVICE_NAME"]?.localizedCaseInsensitiveContains("duo") == true
    }

    /// Whether the camera's controls are in a column beside the picture, as on an iPad and an
    /// iPhone Duo, rather than in rows under it: read from the viewfinder's identifier.
    ///
    /// - Parameter app: The app, showing the camera.
    @MainActor
    func hasControlsBesideThePicture(_ app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'camera.layout.column'")).firstMatch.exists
    }

    /// Skips a test of a sideways page on the iPhone Duo Simulator, only if the window hasn't turned
    /// within 10 seconds (``isIPhoneDuoSimulator``). It does nothing on any other device, where the
    /// test itself fails if the turn doesn't come.
    ///
    /// - Parameter app: The app, showing a page that turns with the device, such as Settings.
    @MainActor
    func skipIfTheDuoDidNotTurn(_ app: XCUIApplication) throws {
        guard isIPhoneDuoSimulator else { return }
        let window = app.windows.firstMatch
        if !waitUntil(timeout: .seconds(10), { window.frame.width > window.frame.height }) {
            throw XCTSkip("The iPhone Duo Simulator's outer display doesn't pass the turn to the app; checked on a device.")
        }
    }

    /// Turns the iPhone on its side and waits until the camera shows it: the drive mode named on
    /// the picture (`DriveModePill`, which shows only sideways), turned to the new side, at rest
    /// for two polls in a row. It
    /// polls every 0.2 seconds for up to 10 seconds, as ``rotate(_:to:file:line:)`` does, rather
    /// than sleeping a fixed time; an `XCTWaiter` predicate that queries the app stalled the test
    /// runner on CI.
    ///
    /// A turn the app never shows fails the test (it throws ``TurnNotShown``), so a sideways
    /// layout can't go untested while the run stays green. The one exception is the iPhone Duo
    /// Simulator (``isIPhoneDuoSimulator``), which never passes the turn on; the test is skipped
    /// there, and CI doesn't use it.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - orientation: `.landscapeLeft` or `.landscapeRight`.
    ///   - mode: The selected drive mode's word, which the pill shows, such as "Single".
    @MainActor
    func turnSideways(_ app: XCUIApplication, to orientation: UIDeviceOrientation = .landscapeLeft, mode: String = "Single") throws {
        let pill = app.staticTexts[mode].firstMatch
        let before = pill.exists ? pill.frame : nil
        XCUIDevice.shared.orientation = orientation
        var last: CGRect?
        let turned = waitUntil(timeout: .seconds(10)) {
            let frame = pill.exists ? pill.frame : nil
            defer { last = frame }
            guard let frame else { return false }
            return frame != before && frame == last
        }
        if turned {
            iPhoneSideways = true
            settle()
            return
        }
        XCUIDevice.shared.orientation = .portrait
        if isIPhoneDuoSimulator {
            throw XCTSkip("The iPhone Duo Simulator's outer display doesn't pass the turn to the app; checked on a device.")
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Not turned"
        shot.lifetime = .keepAlways
        add(shot)
        throw TurnNotShown(orientation: orientation)
    }

    /// Whether the iPhone is turned on its side, so the camera's icons and text are drawn turned
    /// a quarter turn inside the portrait layout (see ``audit(_:afterScrolling:file:line:)``).
    private var iPhoneSideways = false

    /// The text findings of this test that ``measureTextFindings()`` measures when it is over (on
    /// trial; docs/TESTING.md, "Trial: text findings settled by measurement").
    var textFindings: [MeasuredTextFinding] = []

    /// Waits for the format chip and returns whether its VoiceOver value contains the text,
    /// such as "single-frame RAW" or "Processed: no RAW on this lens".
    @MainActor
    private func formatChip(_ app: XCUIApplication, says text: String, timeout: TimeInterval = 10) -> Bool {
        let chip = app.buttons["Photo Format"]
        let predicate = NSPredicate(format: "value CONTAINS %@", text)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: chip)], timeout: timeout)
            == .completed
    }

    /// Waits for the last-photo thumbnail and returns whether its VoiceOver value contains the
    /// text, such as "Saved and signed.".
    @MainActor
    func lastPhoto(_ app: XCUIApplication, says text: String, timeout: TimeInterval = 10) -> Bool {
        let thumbnail = app.descendants(matching: .any)["Last Photo"]
        let predicate = NSPredicate(format: "value CONTAINS %@", text)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: thumbnail)], timeout: timeout)
            == .completed
    }

    /// Opens Q, the quick menu (docs/design/BUILD-SPEC.md, 3.6), and presses one of its tiles
    /// or foot buttons by name, such as "Grid" or "Hide Controls". At the largest text sizes Q is
    /// a list; the item is scrolled into view first.
    @MainActor
    func quickControl(_ app: XCUIApplication, _ name: String) {
        let quick = quickMenuButton(app)
        XCTAssertTrue(quick.appears(timeout: 20))
        scrollUntilHittable(app, quick)
        quick.tap()
        XCTAssertTrue(app.descendants(matching: .any)["quickMenu"].appears(timeout: 10))
        let item = app.buttons[name]
        scrollUntilHittable(app, item)
        XCTAssertTrue(item.appears(timeout: 5), name)
        item.tap()
    }

    /// Swipes up until the element exists and can be tapped, at most eight times: at the largest
    /// text sizes the camera and Q's list scroll, and the list creates rows only as they scroll
    /// into view.
    @MainActor
    func scrollUntilHittable(_ app: XCUIApplication, _ element: XCUIElement) {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < 8 {
            app.asHeld.swipeUp()
            swipes += 1
        }
    }

    /// Opens Settings: from its button where the screen has one (the iPad's column, and the
    /// screens before the camera is ready), otherwise from Q, where the stacked camera keeps it
    /// (docs/design/BUILD-SPEC.md, 3.1).
    @MainActor
    func openSettings(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let settings = app.buttons["Settings"]
        let quick = quickMenuButton(app)
        waitUntil(timeout: .seconds(20)) { settings.exists || quick.exists }
        if !settings.exists {
            XCTAssertTrue(quick.exists, "no Settings button and no Q", file: file, line: line)
            scrollUntilHittable(app, quick)
            quick.tap()
            XCTAssertTrue(app.descendants(matching: .any)["quickMenu"].appears(timeout: 10), file: file, line: line)
            // At the largest text sizes Settings is the last row of Q's list.
            scrollUntilHittable(app, settings)
            XCTAssertTrue(settings.exists, file: file, line: line)
        }
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5), file: file, line: line)
    }

    /// Closes Manual Tools with Done, the check mark in its top bar (decision 128).
    @MainActor
    func closeManualTools(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let bar = app.navigationBars["Manual Tools"]
        let done = bar.buttons["Done"]
        XCTAssertTrue(done.appears(timeout: 5), "no Done in Manual Tools' top bar", file: file, line: line)
        done.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 10), "Manual Tools didn't close", file: file, line: line)
    }

    /// The manual readout row's last button, which opens Manual Tools, found by its identifier
    /// (docs/design/release-1.1-final.md, sections 2B and 16).
    @MainActor
    func manualToolsButton(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["manualRowManualTools"].firstMatch
    }

    /// Opens Manual Tools with one tap on the readout row's last button, scrolling to it in the
    /// list of the largest text sizes.
    @MainActor
    func openManualTools(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = manualToolsButton(app)
        XCTAssertTrue(button.appears(timeout: 20), "no Manual Tools button", file: file, line: line)
        if !button.isHittable { scrollUntilHittable(app, button) }
        button.tap()
        XCTAssertTrue(app.navigationBars["Manual Tools"].appears(timeout: 10), "Manual Tools didn't open", file: file, line: line)
    }

    /// Opens Manual Tools and taps Set All Controls to Auto, which closes it.
    @MainActor
    func setAllControlsToAuto(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        openManualTools(app, file: file, line: line)
        let button = app.buttons["manualTools.setAllAuto"]
        XCTAssertTrue(button.appears(timeout: 5), file: file, line: line)
        button.tap()
        XCTAssertTrue(app.navigationBars["Manual Tools"].waitForNonExistence(timeout: 10), "Manual Tools stayed open", file: file, line: line)
    }

    /// Launches the app with a simulated camera scenario (`SimulatedCameraLaunch.Scenario`).
    @MainActor
    func launch(_ scenario: String, extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeSimulatedCamera", scenario] + extraArguments
        app.launchAfterThePreviousRunExits()
        return app
    }

    /// The launch arguments that open Settings at launch on a page (`page`: `settings` for the
    /// list, or the identifier of the row that opens the page), scrolled to a row if one is given
    /// (`SimulatedSettingsPage`; issue #157). A test that only needs a page's state opens it this
    /// way; each page is still opened by tapping in at least one test (docs/TESTING.md, "Audit
    /// coverage").
    static func settingsPageArguments(_ page: String, row: String? = nil) -> [String] {
        ["-NopeSimulatedSettingsPage", page] + (row.map { ["-NopeSimulatedSettingsRow", $0] } ?? [])
    }

    /// Launches the app with Settings open on a page (``settingsPageArguments(_:row:)``) and waits
    /// for the page's navigation title.
    ///
    /// - Parameters:
    ///   - scenario: The simulated camera scenario.
    ///   - page: `settings`, or the identifier of the row that opens the page.
    ///   - row: The identifier of a row to scroll to, or `nil`.
    ///   - title: The page's navigation title.
    ///   - extraArguments: More launch arguments.
    /// - Returns: The running app.
    @MainActor
    func launchOnSettingsPage(
        _ scenario: String, page: String, row: String? = nil, title: String, extraArguments: [String] = [],
        file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIApplication {
        let app = launch(scenario, extraArguments: extraArguments + Self.settingsPageArguments(page, row: row))
        XCTAssertTrue(app.navigationBars[title].appears(timeout: 20), "Settings didn't open on \(title)", file: file, line: line)
        return app
    }

    /// Any element whose accessibility label contains the text.
    @MainActor
    func element(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// The words element of a camera banner for a photo not taken or not saved (issue #221,
    /// form 2): its label is "Not done." and the title, its value the sentence.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - title: The banner's title, such as "Photo Not Saved".
    ///   - sentence: The sentence under it, or `nil` for any.
    @MainActor
    func failureBanner(_ app: XCUIApplication, _ title: String, saying sentence: String? = nil) -> XCUIElement {
        let label = "Not done. \(title)"
        let predicate =
            sentence.map { NSPredicate(format: "label == %@ AND value == %@", label, $0) }
            ?? NSPredicate(format: "label == %@", label)
        return app.descendants(matching: .any).matching(predicate).firstMatch
    }

    /// Asserts that each element lies within the window's width: nothing is cut at either edge,
    /// as a notice's lone action with a long label was at the largest text size before it wrapped
    /// (issue #221).
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - elements: The elements, each named for the failure message.
    @MainActor
    func assertInsideWindowWidth(
        _ app: XCUIApplication, _ elements: [(name: String, element: XCUIElement)],
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let window = app.windows.firstMatch.frame
        for (name, element) in elements {
            XCTAssertTrue(element.exists, "\(name) is missing", file: file, line: line)
            let frame = element.frame
            XCTAssertGreaterThanOrEqual(frame.minX, window.minX - 0.5, "\(name) is cut at the leading edge: \(frame)", file: file, line: line)
            XCTAssertLessThanOrEqual(frame.maxX, window.maxX + 0.5, "\(name) is cut at the trailing edge: \(frame)", file: file, line: line)
        }
    }

    /// Runs the accessibility audit at the largest text sizes, where the screen scrolls.
    ///
    /// The screen is first scrolled back to the top. Tapping the shutter scrolls it, and with the
    /// Settings button above the scroll view, a badge scrolled away at the top is clipped inside
    /// the screen, where the audit still measures it.
    ///
    /// A contrast issue is ignored only for an element that runs past the edge of the screen:
    /// the audit then measures the clipped edge. In CI the status text (white on black, see the
    /// failing run's screenshot on PR #32) ran past the bottom of the scrolling screen and failed
    /// this way intermittently. Every other issue, and contrast of any fully visible element,
    /// still fails the test. A contrast issue the audit can't attach to any element is ignored
    /// too, because it can't be placed on screen; the layout with the clean view button puts
    /// more of the screen near the bottom edge.
    ///
    /// Made deterministic for issue #59: the audit runs only once the layout has stopped moving
    /// (``waitUntilStill(_:)``) instead of after a fixed pause, so a slow runner can't audit a
    /// frame in the middle of the scroll; issues are judged after the audit, not inside its
    /// handler, because querying the app from inside the handler can make the audit time out;
    /// and a failing audit is run once more after the layout settles again.
    ///
    /// - Parameters:
    ///   - app: The app, on a scrolling camera.
    ///   - marker: The button whose frame shows whether the layout still moves, or `nil` for the
    ///     shutter. Video has no "Take Photo" button, so it gives another.
    ///   - checksContrast: Whether contrast is checked.
    ///   - file: The file a failure is reported in.
    ///   - line: The line a failure is reported at.
    @MainActor
    func auditScrollingScreen(
        _ app: XCUIApplication, watching marker: XCUIElement? = nil, checksContrast: Bool = true,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let marker = marker ?? app.buttons["Take Photo"]
        scrollToTop(app, watching: marker)
        let ignored = { (issue: XCUIAccessibilityAuditIssue) in
            Self.isClippedContrastIssue(issue, in: app) || Self.isOpenIPadFinding(issue)
                || (!checksContrast && issue.auditType == .contrast)
        }
        // A check whose findings are all ignored isn't run (see ``audit(_:afterScrolling:)``).
        let types = Self.auditTypes(contrast: checksContrast, dynamicType: true)
        var remaining = try reportedIssues(app, types).filter { !ignored($0) }
        if !remaining.isEmpty {
            waitUntilStill(marker)
            remaining = try reportedIssues(app, types).filter { !ignored($0) }
        }
        for issue in remaining {
            XCTFail(issue.failureDescription, file: file, line: line)
        }
    }

    /// Whether an issue is the "Text clipped" finding on the Live Activity row that the audit
    /// reports although the text is whole (issue #153; docs/TESTING.md, "The clipped-text finding
    /// in Settings"). Kept because the cause is the audit's, not the row's: the same row,
    /// unchanged, is reported at one scroll position and not at another, and the recordings show
    /// the texts whole. The Dim After row's texts, which #141 set aside too, are no longer: since
    /// the choice rows of #220 the audit doesn't report them, and they fail like any other.
    ///
    /// Scoped by the finding itself, not by which rows are on screen: a "Text clipped" finding
    /// whose element's text is one of the row's texts (``isLiveActivityRowText(_:)``), while the
    /// Settings page that holds the row is open. A finding of any other type on the row, every
    /// other clipped text, and these words on any other screen still fail.
    @MainActor
    static func isLiveActivityClippedText(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard issue.auditType == .textClipped, let element = issue.currentElement else { return false }
        return isLiveActivityRowText(element.label) && app.navigationBars["Settings"].exists
    }

    /// Whether a label is one of the texts of the Live Activity row that the audit reports as
    /// clipped (issue #153): its title and its explanation. Direction marks iOS may put around a
    /// label (U+200E and the like) are left out first.
    ///
    /// - Parameter label: The element's label.
    /// - Returns: Whether it is one of those texts, whole: "Live Activity" matches only alone, and
    ///   the explanation only from its first words.
    static func isLiveActivityRowText(_ label: String) -> Bool {
        let label = String(label.unicodeScalars.filter { $0.properties.generalCategory != .format })
        return label == "Live Activity"
            || label.hasPrefix("Shows a series' progress on the Lock Screen, and in the Dynamic Island")
    }

    /// Whether an issue is a contrast issue of an element that isn't wholly on screen, or of no
    /// element, which ``auditScrollingScreen(_:file:line:)`` ignores.
    ///
    /// In the 1.0.0 scrolling layout Q and the shutter stay pinned over the bottom of the scroll
    /// view (docs/design/BUILD-SPEC.md, 3.12), so a row partly scrolled under them is measured
    /// against the pinned row, as `CameraShellUITests` judges it; the row is measured whole in
    /// another audit, before or after scrolling.
    @MainActor
    private static func isClippedContrastIssue(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard issue.auditType == .contrast else { return false }
        guard let element = issue.currentElement else { return true }
        // Only a row that runs from above the pinned row into it; the pinned row's own buttons
        // are still checked.
        let quick = app.buttons["Quick Menu"]
        if quick.exists, !quick.isSelected {
            let pinnedTop = quick.frame.minY - 2 * 8
            if element.frame.minY < pinnedTop, element.frame.maxY > pinnedTop { return true }
        }
        return !app.frame.contains(element.frame)
    }

    /// Swipes down until the screen is at the top and has stopped moving.
    @MainActor
    private func scrollToTop(_ app: XCUIApplication, watching marker: XCUIElement) {
        for _ in 0..<4 {
            let before = marker.frame
            app.asHeld.swipeDown()
            waitUntilStill(marker)
            if marker.frame == before { break }
        }
    }

    /// Waits until a button's frame reads the same twice in a row, half a second apart, so
    /// no scroll or animation is still moving the layout (at most 10 seconds).
    @MainActor
    private func waitUntilStill(_ marker: XCUIElement) {
        // The first check only reads the frame, so each comparison is of two reads half a second
        // apart.
        var last: CGRect?
        waitUntil(timeout: .seconds(10), poll: .milliseconds(500)) {
            let current = marker.frame
            defer { last = current }
            return current == last
        }
    }

    @MainActor
    func testPermissionCaptureAndFallbackPassAccessibilityAudits() throws {
        let app = launch("allow", extraArguments: Self.signingOn)
        let allow = app.buttons["Continue"]
        XCTAssertTrue(allow.appears(timeout: 10))

        allow.tap()
        XCTAssertTrue(formatChip(app, says: "single-frame RAW"))
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 5))
        XCTAssertTrue(app.buttons["Wide"].isSelected)
        XCTAssertEqual(app.otherElements["Viewfinder"].value as? String, "Lens: Wide. Format: single-frame RAW with a HEIF copy.")
        try audit(app)

        // No thumbnail until the first photo of the session.
        XCTAssertFalse(app.descendants(matching: .any)["Last Photo"].exists)
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved and signed."))
        try audit(app)

        let telephoto = app.buttons["Telephoto"]
        XCTAssertTrue(telephoto.exists)
        telephoto.tap()
        XCTAssertTrue(formatChip(app, says: "Processed: no RAW on this lens"))
        XCTAssertTrue(telephoto.isSelected)
        try audit(app)
    }

    @MainActor
    func testInterruptionIsExplained() throws {
        let app = launch("interrupted")
        XCTAssertTrue(element(app, containing: "in use by another app or a call").appears(timeout: 10))
        XCTAssertFalse(app.buttons["Take Photo"].isEnabled)
        try audit(app)
    }

    @MainActor
    func testHeatPauseIsExplained() throws {
        let app = launch("hot")
        XCTAssertTrue(element(app, containing: "cool down").appears(timeout: 10))
        XCTAssertFalse(app.buttons["Take Photo"].isEnabled)
        try audit(app)
    }

    @MainActor
    func testCaptureFailureIsExplained() throws {
        let app = launch("captureFails")
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        XCTAssertTrue(failureBanner(app, "No Photo Taken", saying: "Try again.").appears(timeout: 5))
        try audit(app)
    }

    @MainActor
    func testMetadataRejectionSavesNothingAndSaysSo() throws {
        let app = launch("metadataRejected")
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        waitForTheShutter(app)
        shutter.tap()
        XCTAssertTrue(
            failureBanner(
                app, "Photo Not Saved",
                saying: "Photivra Nope Camera couldn't confirm that the photo holds only the details you chose.")
                .appears(timeout: 15))
        XCTAssertTrue(shutter.isEnabled)
        try audit(app)
    }

    @MainActor
    func testPhotosAccessDeniedIsExplained() throws {
        let app = launch("photosDenied")
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        XCTAssertTrue(
            failureBanner(
                app, "Photo Not Saved",
                saying: "Photivra Nope Camera isn't allowed to add photos. You can allow it in the Settings app.")
                .appears(timeout: 5))
        try audit(app)
    }

    /// The banner's Open Settings at the largest text size wraps inside the window, and the
    /// banner's Dismiss is not pushed past the edge (issue #221).
    @MainActor
    func testPhotosAccessDeniedAtTheLargestTextSize() throws {
        let app = launch("photosDenied", extraArguments: Self.largestTextSize)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        let banner = failureBanner(app, "Photo Not Saved")
        XCTAssertTrue(banner.appears(timeout: 5))
        assertInsideWindowWidth(app, [
            ("Open Settings", app.buttons["failureBanner.openSettings"]),
            ("Dismiss", app.buttons["Dismiss"].firstMatch),
        ])
        try auditScrollingScreen(app, checksContrast: !isPad)
    }

    @MainActor
    func testSignedFileThatFailsTheCheckSavesUnsignedAndSaysSo() throws {
        let app = launch("signedFileRejected", extraArguments: Self.signingOn)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved. Not signed: the signed file didn't pass the check."))
        // A missing signature stays visible as an amber chip, with the reason as its value.
        let warning = app.buttons["Warning. Not Signed"]
        XCTAssertTrue(warning.appears(timeout: 5))
        XCTAssertEqual(warning.value as? String, "Saved. Not signed: the signed file didn't pass the check.")
        XCTAssertTrue(shutter.isEnabled)
        try audit(app)
    }

    @MainActor
    func testSigningFailureSavesUnsignedAndSaysSo() throws {
        let app = launch("signingFails", extraArguments: Self.signingOn)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        XCTAssertTrue(
            lastPhoto(app, says: "Saved. Not signed: the signature couldn't be created."))
        // A missing signature stays visible as an amber chip, with the reason as its value.
        let warning = app.buttons["Warning. Not Signed"]
        XCTAssertTrue(warning.appears(timeout: 5))
        XCTAssertEqual(warning.value as? String, "Saved. Not signed: the signature couldn't be created.")
        XCTAssertTrue(shutter.isEnabled)
        try audit(app)
    }

    @MainActor
    func testSaveStatesAtTheLargestTextSize() throws {
        let app = launch(
            "metadataRejected",
            extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        waitForTheShutter(app)
        shutter.tap()
        XCTAssertTrue(failureBanner(app, "Photo Not Saved").appears(timeout: 15))
        try auditScrollingScreen(app)
    }

    @MainActor
    func testBlankPictureExplainsRestartingTheDevice() throws {
        let app = launch("blankPicture")
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        XCTAssertTrue(element(app, containing: "isn't sending a picture").appears(timeout: 10))
        XCTAssertTrue(element(app, containing: "The camera isn't sending a picture").exists)
        XCTAssertTrue(failureBanner(app, "No Photo Taken", saying: "The camera sent a blank picture.").exists)
        XCTAssertFalse(shutter.isEnabled)
        try audit(app)
    }

    @MainActor
    func testDeniedAndNoCameraStates() throws {
        let denied = launch("denied")
        XCTAssertTrue(denied.staticTexts["Camera Access Is Off"].appears(timeout: 10))
        denied.terminate()

        let noCamera = launch("noCamera")
        XCTAssertTrue(noCamera.staticTexts["No Camera Available"].appears(timeout: 10))
    }

    @MainActor
    func testLargestTextSize() throws {
        let app = launch(
            "interrupted",
            extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(element(app, containing: "in use by another app or a call").appears(timeout: 10))
        // iPad: an open contrast finding over the picture and at the largest size (docs/TESTING.md).
        try audit(app, checksContrast: !isPad)
    }

    @MainActor
    func testBlankPictureAtTheLargestTextSize() throws {
        let app = launch(
            "blankPicture",
            extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        XCTAssertTrue(element(app, containing: "isn't sending a picture").appears(timeout: 10))
        // iPad: an open contrast finding over the picture and at the largest size (docs/TESTING.md).
        try auditScrollingScreen(app, checksContrast: !isPad)
    }

    @MainActor
    func testRightToLeftLayout() throws {
        let app = launch(
            "allow", extraArguments: ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"])
        let allow = app.buttons["Continue"]
        XCTAssertTrue(allow.appears(timeout: 10))
        allow.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        try audit(app)
    }

    /// Opens Settings from the camera screen and audits every settings screen: Settings,
    /// Format, HEIF and JPEG Copies, Details in Each File, Accessibility, Honesty, About and the
    /// license text.
    ///
    /// - Parameter ignoringOnScrolledHonesty: The findings to set aside in the audit of the
    ///   scrolled Honesty page only; none by default.
    @MainActor
    func auditSettingsScreens(
        _ app: XCUIApplication, checksDynamicType: Bool = true, checksContrast: Bool = true,
        ignoringOnScrolledHonesty: ((XCUIAccessibilityAuditIssue) -> Bool)? = nil
    ) throws {
        openSettings(app)
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: checksContrast)

        settingsElement(app, "settings.formats").tap()
        XCTAssertTrue(app.navigationBars["Format"].appears(timeout: 5))
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: checksContrast)
        // HEIF is on (the factory formats, from 1.2), so the copies page shows its files.
        goBack(app)

        open(app, row: "HEIF and JPEG Copies")
        XCTAssertTrue(app.navigationBars["HEIF and JPEG Copies"].appears(timeout: 5))
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: checksContrast)
        // The page's end too: the file options are below the fold.
        scrollToTheEndOfTheSettingsPage(app)
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType, checksContrast: checksContrast)
        goBack(app)
        leaveAllPhotoSettings(app, after: "settings.copies")

        open(app, row: "Details in Each File")
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: checksContrast)
        app.asHeld.swipeUp()
        app.asHeld.swipeUp()
        try audit(app, afterScrolling: true, checksDynamicType: checksDynamicType, checksContrast: checksContrast)
        goBack(app)

        open(app, row: "Accessibility")
        XCTAssertTrue(app.navigationBars["Accessibility"].appears(timeout: 5))
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: checksContrast)
        goBack(app)

        open(app, row: "Honesty")
        XCTAssertTrue(app.navigationBars["Honesty"].appears(timeout: 5))
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: checksContrast)
        app.asHeld.swipeUp()
        try audit(
            app, afterScrolling: true, checksDynamicType: checksDynamicType, checksContrast: checksContrast,
            alsoIgnoring: ignoringOnScrolledHonesty ?? { _ in false })
        goBack(app)

        open(app, row: "About and Licenses")
        XCTAssertTrue(app.navigationBars["About and Licenses"].appears(timeout: 5))
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: checksContrast)
        open(app, row: "GNU General Public License")
        XCTAssertTrue(element(app, containing: "GNU GENERAL PUBLIC LICENSE").appears(timeout: 5))
        try audit(app, checksDynamicType: checksDynamicType, checksContrast: checksContrast)
        goBack(app)
        goBack(app)

        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
    }

    /// Waits for navigation and scrolling animations to finish, then runs the accessibility
    /// audit. An audit taken mid-animation measures moving, half-drawn text.
    ///
    /// - Parameter afterScrolling: After a scroll, a `Form` reports stale accessibility frames
    ///   for rows it moved or recycled, and text under the navigation bar is faded by the
    ///   system's scroll edge effect, so the audit's results there describe where text was, not
    ///   where it is. After a scroll the audit therefore skips the contrast check (every row
    ///   style is contrast-checked in the audit before scrolling), issues it can't tie to an
    ///   element, and issues on an element whose frame no longer matches the element found by
    ///   the same label now. Every other issue fails the test.
    /// - Parameter measuredTexts: Texts whose "Text clipped" findings are skipped because the
    ///   test measures them instead (their frames hold whole lines at the text size). Every other
    ///   finding on them still fails.
    /// - Parameter alsoIgnoring: One more finding the calling test sets aside, with its reason
    ///   given there; none by default. It is asked after the audit, not from inside its handler.
    /// - Parameter beforeAnotherRound: Brings the screen back to where the first round saw it, before
    ///   each later round: the audit changes the text size, which moves a scrolled list, and a finding
    ///   counts only when it is reported again. Nothing by default.
    @MainActor
    func audit(
        _ app: XCUIApplication, afterScrolling: Bool = false, checksDynamicType: Bool = true,
        checksContrast: Bool = true, measuredTexts: [String] = [],
        alsoIgnoring: @escaping (XCUIAccessibilityAuditIssue) -> Bool = { _ in false },
        beforeAnotherRound: () -> Void = {}, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        settle()
        // Issues are collected during the audit and judged after it, because querying the app from inside
        // the audit's handler can make the audit time out.
        let sideways = iPhoneSideways
        // The popover, or the list under the navigation bar, or the window: what scrolls.
        let popover = app.popovers.firstMatch
        let scrollFrame = popover.exists ? popover.frame : settingsListFrame(app)
        let ignored = { (issue: XCUIAccessibilityAuditIssue) in
            (!checksDynamicType && issue.auditType == .dynamicType)
                || (!checksContrast && issue.auditType == .contrast)
                || (issue.auditType == .textClipped && measuredTexts.contains(issue.currentElement?.label ?? "\u{0}"))
                || (!checksContrast && issue.auditType == .textClipped && issue.element == nil)
                // iPad Settings in night mode, a sheet: at the largest size the audit reported an
                // element-less Dynamic Type finding on the long Details in Each File list
                // (docs/TESTING.md).
                || (!checksContrast && issue.auditType == .dynamicType && issue.element == nil)
                || Self.isOpenIPadFinding(issue)
                || Self.isCompareBarTextFinding(issue, in: app)
                || Self.isMeasuredCompareHeadingFinding(issue, in: app)
                || self.isApprovedAuditException(issue)
                || Self.isFadingManualControlFinding(issue, in: app)
                || self.isApprovedDuoContrastFinding(issue, in: app)
                || Self.isMeasuredDynamicTypeFinding(issue)
                || Self.isMeasuredShutterSoundRowFinding(issue, in: app)
                || Self.isTextCutByAPopover(issue, in: app)
                || Self.isLiveActivityClippedText(issue, in: app)
                || Self.isEnlargedPastTheLowerEdge(issue, of: scrollFrame)
                || Self.isIgnored(issue, in: app, afterScrolling: afterScrolling)
                || Self.isGuidePictureText(issue, in: app)
                || (sideways && Self.isTurnedTextFinding(issue))
                || alsoIgnoring(issue)
        }
        // A check whose every finding is ignored isn't run: the contrast check after a scroll and
        // where the test skips it, and the Dynamic Type check where the test skips it. The
        // contrast check is the audit's slowest part, and it alone took longer than XCTest's 15
        // seconds on the scrolled compare details (docs/TESTING.md, "Audits that don't finish").
        let types: XCUIAccessibilityAuditType =
            Self.auditTypes(contrast: checksContrast && !afterScrolling, dynamicType: checksDynamicType)
        var remaining = try judged(reportedIssues(app, types), in: app, round: 1, ignored: ignored)
        // An issue fails the test when the audit reports it again in each of two more audits of
        // the same screen. On the iPad CI runner the audit's first pass over a screen reported
        // findings that a second audit three seconds later didn't (build 44149517211: ten
        // findings in five tests, nine of them Dynamic Type, none reported again), on text the
        // screen recordings of build 44124454610 show whole at every size. A real finding is
        // reported every time (docs/TESTING.md).
        //
        // Each finding's label is read before the next audit, while its element is still on
        // screen, and the later audit's finding is the one kept: on iPad the Settings popover can
        // lay its rows out again between audits (issue #177), and a row's element from an earlier
        // audit is then gone although the same row, with the same text, is still there.
        var round = 2
        while !remaining.isEmpty && round <= 3 {
            let earlier = remaining.map { (issue: $0, label: $0.currentElement?.label) }
            beforeAnotherRound()
            settle()
            let again = try judged(reportedIssues(app, types), in: app, round: round, ignored: ignored)
            remaining = again.filter { later in
                earlier.contains { Self.isSameFinding(later, as: $0.issue, labeled: $0.label) }
            }
            round += 1
        }
        // On trial: only writes to the log, and changes no result (docs/TESTING.md).
        measureAfterTheTest(remaining, in: app)
        for issue in remaining {
            XCTFail(issue.failureDescription, file: file, line: line)
        }
    }

    /// Whether a later audit reported the same finding as an earlier one: the same type on an
    /// element with the same label, or the same type and description when either finding has no
    /// element to read a label from.
    ///
    /// - Parameters:
    ///   - later: The later audit's finding.
    ///   - earlier: The earlier audit's finding.
    ///   - label: The label of the earlier finding's element, read before the later audit, or
    ///     `nil` if it was already gone then. A finding whose element was gone before its label
    ///     could be read matches a later finding of the same type and description on any
    ///     element, so that it still fails when the later audits report it again
    ///     (docs/TESTING.md, "Findings on an element that is gone"). A later finding whose element
    ///     is gone matches the same way.
    @MainActor
    private static func isSameFinding(
        _ later: XCUIAccessibilityAuditIssue, as earlier: XCUIAccessibilityAuditIssue, labeled label: String?
    ) -> Bool {
        guard later.auditType == earlier.auditType else { return false }
        // `element` is looked up on each read, and is `nil` while the lookup finds nothing: one finding
        // can have an element in one read and none in the next. So a missing element never makes two
        // findings different; only two labels that were both read do.
        guard let label, let laterLabel = later.currentElement?.label else {
            return later.compactDescription == earlier.compactDescription
        }
        return laterLabel == label
    }

    /// Returns the issues that aren't ignored, and writes one line to the test log for each
    /// Dynamic Type issue and each issue that isn't ignored: its type, the element's label and
    /// frame, the window's frame, and whether it was ignored. On the CI runner the audit reported Dynamic Type findings on the same rows in
    /// runs that passed and runs that failed (build 44124454610), and which rule ignored them
    /// couldn't be told from the log; these lines record it (docs/TESTING.md).
    @MainActor
    private func judged(
        _ issues: [XCUIAccessibilityAuditIssue], in app: XCUIApplication, round: Int,
        ignored: (XCUIAccessibilityAuditIssue) -> Bool
    ) throws -> [XCUIAccessibilityAuditIssue] {
        var remaining: [XCUIAccessibilityAuditIssue] = []
        for issue in issues {
            let isIgnored = ignored(issue)
            if !isIgnored { remaining.append(issue) }
            guard issue.auditType == .dynamicType || issue.auditType == .elementDetection || !isIgnored else { continue }
            // A decision by type alone needs no element; the others are the frame rules'.
            guard let element = issue.currentElement else {
                NSLog(
                    "Audit round %d: %@ (type %lu), %@, ignored: %d", round, issue.compactDescription,
                    UInt(issue.auditType.rawValue), issue.element == nil ? "no element" : "element no longer on screen",
                    isIgnored ? 1 : 0)
                continue
            }
            NSLog(
                "Audit round %d: %@, \"%@\" at %@ in window %@, ignored: %d", round, issue.compactDescription,
                element.label, "\(element.frame)", "\(app.windows.firstMatch.frame)", isIgnored ? 1 : 0)
        }
        return remaining
    }

    /// Every audit type except the ones a test skips, whose findings would all be ignored.
    ///
    /// - Parameters:
    ///   - contrast: Whether the contrast check runs.
    ///   - dynamicType: Whether the Dynamic Type check runs.
    static func auditTypes(contrast: Bool, dynamicType: Bool) -> XCUIAccessibilityAuditType {
        var types = XCUIAccessibilityAuditType.all
        if !contrast { types.subtract(.contrast) }
        if !dynamicType { types.subtract(.dynamicType) }
        return types
    }

    /// Runs the accessibility audit of the given types and returns every issue it found, without
    /// failing the test.
    @MainActor
    private func reportedIssues(
        _ app: XCUIApplication, _ types: XCUIAccessibilityAuditType = .all
    ) throws -> [XCUIAccessibilityAuditIssue] {
        var issues: [XCUIAccessibilityAuditIssue] = []
        try app.performCompleteAccessibilityAudit(for: types) { issue in
            issues.append(issue)
            return true
        }
        return issues
    }

    /// Waits for animations to finish: until two pictures of the screen half a second apart are
    /// the same, for at most three seconds, the fixed wait it replaces (issue #157; docs/TESTING.md,
    /// "Shorter UI test shards"). A screen that keeps moving, such as a live viewfinder, waits the
    /// whole three seconds, as before.
    @MainActor
    func settle() {
        // The first check only takes the picture, so each comparison is of two pictures half a
        // second apart.
        var last: Data?
        waitUntil(timeout: .seconds(3), poll: .milliseconds(500)) {
            let now = XCUIScreen.main.screenshot().pngRepresentation
            defer { last = now }
            return now == last
        }
    }

    /// The Details in Each File texts (Choose Details before 1.0.0) the audit reports as
    /// "Dynamic Type font sizes are partially unsupported" on the iPad runner, measured in night
    /// mode: the master switch's footer and the header after it, "Location" since 1.0.0 ("In Each
    /// Photo" before). `testChooseDetailsTextGrowsAtEveryTextSize` measures both at all nine text
    /// sizes instead.
    static let measuredNightDetailsLabels = [
        "On: each photo and video keeps what it needs to open, plus what the separate switches below add. An entry the app doesn't recognize is kept and marked. Off: choose each item below.", "Location",
    ]

    /// The Details in Each File texts measured in the light setting instead of audited for
    /// Dynamic Type (issue #340; the owner's decision of 2026-12-18): the master switch's title and
    /// the Location switch's explanation. In build run 49976211729 GitHub's iPad runner (Xcode
    /// 27.2) reported both as "Dynamic Type font sizes are partially unsupported" in each of three
    /// audits, while its recording shows both at the largest size, and the audit on a Mac (Xcode
    /// 27.3) reported nothing. In night mode the master switch's title has no element of its own
    /// (`testChooseDetailsTextGrowsAtEveryTextSize`), so these are measured in the light setting,
    /// by `testDetailsSwitchTextsGrowAtEveryTextSize`.
    static let measuredLightDetailsLabels = [
        "Remove All Optional Details", "Latitude, longitude and altitude, while the camera is open. Off: nothing is lost.",
    ]

    /// Every text whose Dynamic Type finding is set aside because a test measures it instead.
    static let measuredDynamicTypeLabels = measuredNightDetailsLabels + measuredLightDetailsLabels

    /// The texts, by identifier, whose Dynamic Type finding is set aside because a test measures
    /// them instead (issue #375; the maintainer's decision of 2026-12-20): the guide's page number.
    /// In build run 50552561171 GitHub's iPad runner (Xcode 27.2) reported it as "Dynamic Type
    /// font sizes are partially unsupported" in the guide's audit, while three runs of the same
    /// test on a Mac (Xcode 27.3) passed. `testGuidePageNumberGrowsAtEveryTextSize` measures it at
    /// all nine text sizes.
    static let measuredDynamicTypeIdentifiers = ["guide.pageNumber"]

    /// The nine text sizes, from the default (L) to the largest, as the content size category
    /// names that `-UIPreferredContentSizeCategoryName` takes after `UICTContentSizeCategory`.
    static let textSizeCategories = [
        "L", "XL", "XXL", "XXXL", "AccessibilityM", "AccessibilityL", "AccessibilityXL", "AccessibilityXXL",
        "AccessibilityXXXL",
    ]

    /// The first text size at which a text wasn't larger than at the size before, or `nil` when it
    /// grew at every step. The size is the text's area: a line that wraps gets narrower and taller.
    ///
    /// - Parameter areas: The text's area at each size, in the order of ``textSizeCategories``.
    /// - Returns: The index of the first size where the area didn't grow, or `nil`.
    static func firstSizeNotLarger(_ areas: [CGFloat]) -> Int? {
        areas.indices.dropFirst().first { areas[$0] <= areas[$0 - 1] }
    }

    /// The texts of Bracket Settings' Type row at the largest text size: its title and its value.
    /// The audit reports them as "Dynamic Type font sizes are partially unsupported" or "Text
    /// clipped" in some runs and not others, on iPhone and iPad, in every form tried (a picker
    /// row, an inline picker, plain rows, a row with the value under the title), while each is
    /// one whole line 63.3 to 63.5 points high, the largest size's line. The row is measured
    /// instead (`testFocusBracketAtTheLargestTextSize`: taller than 110 points).
    static let measuredTypeRowLabels = ["Type", "Exposure", "Focus"]

    /// The identifiers of the Type row's two texts, so the skip applies to that row only and not
    /// to every text that reads "Type", "Exposure" or "Focus" elsewhere in the app.
    static let measuredTypeRowIdentifiers: Set<String> = ["bracketSettings.type.title", "bracketSettings.type.value"]

    /// The texts of the Accessibility page's Shutter Sound row the audit reported: its title and
    /// its value when on. `ShutterSoundTests.theAccessibilityRowsTitleAndValueGrowAtEveryTextSize` (unit
    /// test) measures them at every text size, and
    /// `testShutterSoundAccessibilityRowAtTheLargestTextSizeOnIPad` on iPad at the largest.
    static let measuredShutterSoundRowLabels = ["Shutter Sound", "On"]

    /// Whether an issue is a Dynamic Type finding on a text of the Shutter Sound row
    /// (``measuredShutterSoundRowLabels``) while the Accessibility page shows the row. On the
    /// iPad Air 11-inch (M4) Simulator with iOS 27.2 the audit reported "Dynamic Type font sizes
    /// are partially unsupported" on the row's title and value in each of its three rounds, with
    /// the row scrolled to the middle of the popover too, while both texts are larger at every
    /// text size (docs/TESTING.md; the owner accepted this exception on 2026-12-13). The audit's
    /// frame for a text can be far from the row's (over 300 points apart in one run), so the
    /// finding is matched by its text and the page, not by its place. Only the Dynamic Type check,
    /// on those texts, with that row on screen, is skipped; every other finding still fails.
    @MainActor
    private static func isMeasuredShutterSoundRowFinding(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard issue.auditType == .dynamicType, let element = issue.currentElement,
            element.elementType == .staticText, measuredShutterSoundRowLabels.contains(element.label)
        else { return false }
        return app.navigationBars["Accessibility"].exists && app.buttons["settings.accessibility.shutterSound"].exists
    }

    /// Whether an issue is a Dynamic Type finding on one of ``measuredDynamicTypeLabels`` or
    /// ``measuredDynamicTypeIdentifiers``, or a
    /// Dynamic Type or Text clipped finding on a text of ``measuredTypeRowLabels`` in Bracket
    /// Settings' Type row (``measuredTypeRowIdentifiers``). In
    /// build 44209365138 the iPad runner's audit reported both in three audits in a row in the
    /// night-mode Settings sheet at the largest text size, where they measure 167 and 83.5 points
    /// high and grow at every step from the default size (docs/TESTING.md).
    @MainActor
    private static func isMeasuredDynamicTypeFinding(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard issue.auditType == .dynamicType || issue.auditType == .textClipped, let element = issue.currentElement
        else { return false }
        if issue.auditType == .dynamicType, measuredDynamicTypeLabels.contains(element.label) { return true }
        if issue.auditType == .dynamicType, measuredDynamicTypeIdentifiers.contains(element.identifier) { return true }
        guard element.elementType == .staticText else { return false }
        return measuredTypeRowLabels.contains(element.label) && measuredTypeRowIdentifiers.contains(element.identifier)
    }

    /// Whether an issue is "Text clipped" on an element in the bottom fifth of the list or popover
    /// that scrolls it.
    ///
    /// The finding's full text is "Text of this element may be clipped at larger Dynamic Type
    /// sizes": the audit enlarges the text where it is, and a row at the lower edge is pushed
    /// past it, as for the Dynamic Type check (see ``isIgnored(_:in:afterScrolling:)``). On HEIF
    /// and JPEG Copies scrolled to its end, the audit reported Restore Defaults and the footer
    /// under it in three audits in a row, on iPhone (at 716 and 768 of 874 points) and in the
    /// iPad popover and night-mode sheet, while the screenshots taken with each finding show
    /// both rows whole; rows grow with the text and the list scrolls, which the audits at the
    /// largest text size check. A finding on an element higher up still fails.
    ///
    /// - Parameters:
    ///   - issue: The issue.
    ///   - frame: The frame of the popover, of the list under the navigation bar, or of the
    ///     window, read before the audit.
    @MainActor
    private static func isEnlargedPastTheLowerEdge(_ issue: XCUIAccessibilityAuditIssue, of frame: CGRect) -> Bool {
        guard issue.auditType == .textClipped, let element = issue.currentElement else { return false }
        return element.frame.maxY > frame.maxY - frame.height / 5
    }

    /// Whether an issue is "Potentially inaccessible text" with no element while a popover is
    /// open (Settings and the Photo Format sheet on iPad).
    ///
    /// The audit reads the screen's text and reports text it can't match to an element. Beside a
    /// popover it reads the camera screen's text that the popover's edge cuts: in the failing
    /// runs' recordings, "ff" and "e. in the Settings app." of "Camera Access Is Off" and its
    /// explanation beside the Format page, and "Tint" of the live readout beside Viewfinder
    /// Overlays. The whole text is an element of the screen under the popover, which is modal,
    /// and the Settings list with its search field passed the same check where no text was cut.
    /// Only this check's element-less finding is skipped, and only while a popover shows; every
    /// finding on an element still fails (docs/TESTING.md).
    @MainActor
    static func isTextCutByAPopover(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        issue.auditType == .elementDetection && issue.element == nil && app.popovers.firstMatch.exists
    }

    /// Whether an issue is "Text clipped" or a Dynamic Type finding on an element in the bottom
    /// fifth of the Settings popover (iPad), for the audit helper of `ExposureAidsUITests`: the
    /// rules that `audit(_:afterScrolling:)` applies to the list or popover that scrolls
    /// (`isEnlargedPastTheLowerEdge`, and the Dynamic Type rule of `isIgnored`). The audit
    /// enlarges the text where it is and a row at the lower edge is pushed past it. On the iPad
    /// Air 11-inch (M4) Simulator (iOS 27.2) the audit reported the Live Aids notes as clipped at
    /// the popover's foot in every run, while a screenshot taken just before the audit shows both
    /// notes whole (docs/TESTING.md). A finding higher up still fails, and iPhone, with no
    /// popover, is unchanged.
    ///
    /// - Parameters:
    ///   - issue: The issue.
    ///   - app: The app, for its popover.
    @MainActor
    static func isEnlargedPastThePopoverLowerEdge(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard issue.auditType == .textClipped || issue.auditType == .dynamicType else { return false }
        let popover = app.popovers.firstMatch
        guard popover.exists, let element = issue.currentElement else { return false }
        let edges = popover.frame
        return element.frame.maxY > edges.maxY - edges.height / 5
    }

    /// Whether an issue is one of the audit findings the maintainer set aside, each on one text in
    /// one test (docs/TESTING.md, "UI tests and accessibility audits"). The
    /// recordings show both texts whole; they are checked by hand on an iPad.
    ///
    /// - "Text clipped" on "Pinching to switch lenses is optional. The lens buttons do the
    ///   same." (matched by its text: it has no identifier of its own) in the Settings audits
    ///   that walk every page, in night mode (`testNightModeSettingsScreensPassAccessibilityAudits`
    ///   and its largest text size and right-to-left forms) and in the system appearance
    ///   (`testSettingsScreensPassAccessibilityAudits` and its light form). The iPad Air reports
    ///   it in the first; the iPhone 18 Pro Simulator in all but the largest text size.
    /// - On iPad only, "Text clipped" and "Dynamic Type font sizes are partially unsupported" on the Assistant
    ///   Access switch's explanation ("Lets Siri, Shortcuts…"; the switch's row,
    ///   `settings.assistantAccess.switch`, combines it) in
    ///   `testAssistantAccessPageAtTheLargestTextSize`.
    /// - In the same test, on iPad and iPhone, the Dynamic Type finding alone on the page's first
    ///   line ("Assistant Access is off, so Ask First is not used now."), set aside for 1.2.0 after
    ///   it was measured.
    ///
    /// Every other finding on these screens, and every finding on these texts elsewhere, still
    /// fails.
    @MainActor
    func isApprovedAuditException(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard let element = issue.currentElement else { return false }
        // The Settings audits that walk every page: in night mode (by default, at the largest
        // text size and right to left) and in the system appearance (dark and light).
        if name.contains("testNightModeSettingsScreens") || name.contains("testSettingsScreensPassAccessibilityAudits") {
            return issue.auditType == .textClipped && element.label.hasPrefix("Pinching to switch lenses is optional.")
        }
        if name.contains("testAssistantAccessPageAtTheLargestTextSize") {
            // The page's first line: this one check, measured instead by
            // testAssistantAccessTitleGrowsAtEveryTextSize.
            if issue.auditType == .dynamicType, element.identifier == "settings.assistantAccess.notUsedNow" { return true }
            guard UIDevice.current.userInterfaceIdiom == .pad else { return false }
            return [.textClipped, .dynamicType].contains(issue.auditType)
                && (element.identifier == "settings.assistantAccess.switch" || element.label.contains("Lets Siri, Shortcuts"))
        }
        return false
    }

    /// The first group's heading on Compare's Details page on iPad.
    static let measuredCompareHeading = "Only in iPad Version"

    /// Whether an issue is a Dynamic Type finding on ``measuredCompareHeading`` on Compare's
    /// Details page on iPad. The page starts with what each photo is (issue #290), and the audit
    /// enlarges the text where it is, so that text grows above the heading. On the iPad Air
    /// 11-inch (M4) Simulator (iOS 27.2) the audit reported the heading in each of its three
    /// rounds; on the iPhone 18 Pro Simulator it reported nothing.
    /// `testCompareDetailsHeadingGrowsWithTheTextSize` measures the heading instead. Only this
    /// check, on this text, on this page and on iPad, is skipped.
    @MainActor
    private static func isMeasuredCompareHeadingFinding(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard UIDevice.current.userInterfaceIdiom == .pad, issue.auditType == .dynamicType,
            issue.currentElement?.label == measuredCompareHeading
        else { return false }
        return app.navigationBars["Details"].exists && app.descendants(matching: .any)["Comparison"].exists
    }

    /// Whether an issue is "Dynamic Type font sizes are partially unsupported" on Details in the
    /// Compare bar, the bar's one text button. A navigation bar's text doesn't grow with Dynamic
    /// Type as body text does; the button shows its name in the Large Content Viewer
    /// (AGENTS.md: "The Large Content Viewer covers controls that can't grow"). The audit reports
    /// it with the plain button style at the default and the largest text size (iPhone 18 Pro and
    /// iPad Air 11-inch (M4) Simulators, iOS 27.2), and with the default style at the default
    /// size on the iPhone. It still grows within the bar's limit: 61.7 points wide at the default
    /// size and 72.7 at the largest on the iPhone (the word and its 4-point inset a side; 53.7
    /// and 64.7 without the inset), which `testCompareViewAtTheLargestTextSizeAndRightToLeft`
    /// measures (docs/TESTING.md). Only this finding, on that button in that bar, is skipped; the
    /// frames are compared within half a point, since the audit's and the query's widths
    /// differed in the last digit (72.66666666666666 and 72.66666666666667).
    @MainActor
    private static func isCompareBarTextFinding(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> Bool {
        guard issue.auditType == .dynamicType, let element = issue.currentElement, element.label == "Details" else {
            return false
        }
        let details = app.navigationBars["Compare"].buttons["Details"]
        guard details.exists else { return false }
        let mine = details.frame, reported = element.frame
        NSLog("Compare bar text finding: Details at %@, the audit's element at %@", String(describing: mine), String(describing: reported))
        // The same frame, within half a point: the audit and the query read it separately.
        return abs(mine.minX - reported.minX) < 0.5 && abs(mine.minY - reported.minY) < 0.5
            && abs(mine.width - reported.width) < 0.5 && abs(mine.height - reported.height) < 0.5
    }

    /// Whether an issue is the open iPad finding on the lens buttons' "No RAW" caption: the audit
    /// reports it as "Dynamic Type font sizes are partially unsupported" in the iPad control
    /// column, although it is visibly enlarged at the largest text size (43 × 13.5 points at the
    /// default size, 143.5 × 48 at the largest) and passes on iPhone. Listed in docs/TESTING.md.
    @MainActor
    private static func isOpenIPadFinding(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        UIDevice.current.userInterfaceIdiom == .pad && issue.auditType == .dynamicType
            && issue.currentElement?.label == "No RAW"
    }

    /// Whether an issue is one the audit reports for text drawn turned a quarter turn on an
    /// iPhone held sideways: a clipped-text or contrast finding on a SwiftUI node it can't tie to
    /// an element. The audit measures text in the unturned frame, so turned text reads as
    /// clipped and its contrast can't be sampled; the same views pass every check in portrait,
    /// and the turned layout is on the manual accessibility pass (docs/TESTING.md).
    ///
    /// Also a contrast finding on turned text itself: an element taller than it is wide whose
    /// label is drawn a quarter turn. The format chip turned over the Simulator's dark gray
    /// picture failed the contrast check although its pixels are white text on a 20% gray
    /// capsule (12.6:1); the same chip passed turned over a black and over a white picture, and
    /// unturned over the same gray on iPad. Other findings on real elements still fail.
    @MainActor
    private static func isTurnedTextFinding(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard issue.element != nil else {
            return issue.auditType == .textClipped || issue.auditType == .contrast
        }
        guard issue.auditType == .contrast, let element = issue.currentElement else { return false }
        return element.frame.height > element.frame.width
    }

    /// Whether an audit issue is skipped under the after-scrolling rules of
    /// ``audit(_:afterScrolling:)``.
    @MainActor
    private static func isIgnored(
        _ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication, afterScrolling: Bool
    ) -> Bool {
        // An element cut by the window's edge (a form row below the fold) is measured at its
        // clipped edge, and a contrast issue with no element comes from such a row; both are
        // audited whole after scrolling. Every element fully in the window is checked.
        let window = app.windows.firstMatch.frame
        // The element as it is now, read once; `nil` when the audit named none or it is gone. The
        // frame rules below place only an element that is still on screen.
        let element = issue.currentElement
        if let element, !window.contains(element.frame) { return true }
        // The same for a row cut by the lower or upper edge of a popover (Settings on iPad): in
        // build 44098207588 the Choose Details header "In Each Photo", 27 points past the
        // popover's lower edge, was reported as "Dynamic Type font sizes are partially
        // unsupported" (docs/TESTING.md). Only an element within the popover's sides counts.
        let popover = app.popovers.firstMatch
        if let element, popover.exists {
            let frame = element.frame, edges = popover.frame
            let withinSides = frame.minX >= edges.minX && frame.maxX <= edges.maxX
            if withinSides && edges.intersects(frame) && !edges.contains(frame) { return true }
            // A row of the popover wholly past its edge isn't on screen: the audit measured the
            // camera screen there (build run 52138370497: "Off: the file doesn't name the device.",
            // 90 points below the popover). Only a text of the popover; the camera's still fails.
            if withinSides && !edges.intersects(frame)
                && popover.descendants(matching: .any).matching(NSPredicate(format: "label == %@", element.label))
                    .allElementsBoundByIndex.contains(where: { $0.frame == frame })
            {
                return true
            }
        }
        // A Dynamic Type finding on text in the bottom fifth of the window: the audit enlarges
        // the text, pushes it past the edge and can't measure it. The same text styles are
        // measured higher up on other screens (Format, Choose Details).
        if issue.auditType == .dynamicType, let element, element.frame.maxY > window.maxY - window.height / 5 {
            return true
        }
        // Clipped text with no element: the finding says the text "may be clipped at larger
        // Dynamic Type sizes" and names no element, so it can't be placed or measured. In 1.0.0
        // the audit reported it on the Accessibility page, whose last row is at the lower edge
        // (the screenshot shows every text whole), and on Details in Each File with the location
        // notice at the largest text size. Every page is audited at the largest text size, where
        // a finding on an element fails.
        if issue.element == nil && (issue.auditType == .contrast || issue.auditType == .textClipped) { return true }
        guard afterScrolling else { return false }
        // After scrolling, a finding whose element is gone is skipped as one whose text isn't on
        // screen now: the screen it was found on has moved.
        guard issue.auditType != .contrast, let element else { return true }
        // The row on screen now, read in one snapshot: a row laid out again between queries
        // would fail the test on reading its frame ("Findings on an element that is gone").
        let current = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", element.label))
            .firstMatch
        guard let now = try? current.snapshot() else { return true }
        return now.frame != element.frame || !current.isHittable
    }

    /// Scrolls to a navigation row whose label contains the text, and opens it.
    ///
    /// It drags by three tenths of the Settings list's height, inside the list, without a fling,
    /// first down the list and then, if the row isn't found, back up, so it can't skip past a row
    /// or miss one that is above. At the largest text size Settings is far longer than the screen
    /// (in 0.3.0 the Mirror Front Camera row alone is about 530 points tall in the iPad sheet),
    /// and 8 swipes stopped short of More's Accessibility row on iPhone; on iPad full swipes flung
    /// the sheet past Choose Details. The drags are placed in the list's own frame: on iPad
    /// Settings is a popover at the window's top leading corner, and drags placed by the window's
    /// height landed below it and didn't scroll (File Options and Accessibility weren't found).
    @MainActor
    func open(_ app: XCUIApplication, row text: String) {
        // HEIF and JPEG Copies and Photo Size are rows of All Photo Settings, the last row of the
        // Photos group, opened first unless it is open already.
        let allPhotoSettings = app.navigationBars[Self.allPhotoSettingsTitle]
        if ["HEIF and JPEG Copies", "Photo Size"].contains(text), !allPhotoSettings.exists {
            open(app, row: Self.allPhotoSettingsTitle)
            XCTAssertTrue(allPhotoSettings.appears(timeout: 10), "All Photo Settings didn't open")
        }
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        let frame = settingsListFrame(app)
        let origin = app.asHeld.coordinate(withNormalizedOffset: .zero)
        func point(_ fraction: CGFloat) -> XCUICoordinate {
            origin.withOffset(CGVector(dx: frame.midX, dy: frame.minY + frame.height * fraction))
        }
        // Until the row can be tapped or the list stops moving (``settingsListPosition(_:)``):
        // at the largest text size a fixed 30 drags stopped short of About and Licenses once
        // the guide's row (#117, now Quick Start) and Dim After (#119) made the list longer.
        let list = settingsList(app)
        for towardEnd in [true, false] {
            var steps = 0
            var unmovedDrags = 0
            var position = settingsListPosition(list)
            // The row's middle, where the tap lands, below the navigation bar too: a row can be
            // taller than the list at the largest text size, so the whole row isn't required. The
            // middle is at least 22 points inside, half the least height of a row (44 points), which
            // a row wholly in view always meets: on iPad a row whose middle was on the popover's
            // lower edge was tapped there, which closed Settings (CI, build run 51382692666).
            while !(row.isHittable
                && visibleSettingsFrame(frame, in: app).insetBy(dx: 0, dy: 22)
                    .contains(CGPoint(x: row.frame.midX, y: row.frame.midY)))
                && steps < Self.maximumSettingsDrags
            {
                // After a drag that didn't move the list, from another place (``scrollSettings(_:to:)``).
                let shift = unmovedDrags == 0 ? 0 : 0.15
                point((towardEnd ? 0.7 : 0.4) - shift).press(forDuration: 0.05, thenDragTo: point((towardEnd ? 0.4 : 0.7) - shift))
                steps += 1
                let next = settingsListPosition(list)
                if let next, next == position {
                    // One drag that reads as not moved isn't the list's end (``settingsElement(_:_:)``).
                    unmovedDrags += 1
                    XCTContext.runActivity(named: "Settings list read as not moved, \(unmovedDrags) in a row: \(next)") { _ in }
                    if unmovedDrags == Self.unmovedDragsAtTheEnd { break }
                } else {
                    unmovedDrags = 0
                }
                position = next
            }
        }
        row.tap()
    }

    /// Scrolls the open Settings page to its end and waits until it has stopped: it drags inside
    /// the list, as ``open(_:row:)`` does, until a drag no longer changes the screen.
    ///
    /// A row below the fold of a lazy list isn't laid out yet: the system reports it as existing
    /// and hittable at a placeholder frame inside the list (on iPad, HEIF and JPEG Copies'
    /// Restore Defaults at the popover's lower edge while Color Space was drawn there), and the
    /// audit then measured that frame and reported its text as clipped. Scrolling to the end by
    /// what the screen shows, not by what the row reports, puts the last rows really on screen.
    @MainActor
    func scrollToTheEndOfTheSettingsPage(_ app: XCUIApplication) {
        let frame = settingsListFrame(app)
        let origin = app.asHeld.coordinate(withNormalizedOffset: .zero)
        func point(_ fraction: CGFloat) -> XCUICoordinate {
            origin.withOffset(CGVector(dx: frame.midX, dy: frame.minY + frame.height * fraction))
        }
        var last = XCUIScreen.main.screenshot().pngRepresentation
        for _ in 0..<40 {
            point(0.7).press(forDuration: 0.05, thenDragTo: point(0.3))
            // Until the scroll indicator has faded, so two pictures of the same place are equal.
            // Fixed wait: the pause between two screenshots compared to see the scrolling end; the scroll
            // indicator fades only after it.
            Thread.sleep(forTimeInterval: 1.5)
            let now = XCUIScreen.main.screenshot().pngRepresentation
            if now == last { return }
            last = now
        }
    }

    /// The frame of the list under the open screen's navigation bar (Settings and its pages): the
    /// collection view as wide as the bar and below it, so another list on screen (the camera's
    /// controls list at the largest text size) isn't taken for it. The window's frame when there
    /// is none.
    @MainActor
    func settingsListFrame(_ app: XCUIApplication) -> CGRect {
        settingsList(app)?.frame ?? app.windows.firstMatch.frame
    }

    /// The part of a list's frame below the navigation bar. In the iPad popover the list runs
    /// under the bar, and a row there reads as hittable and inside the list while a tap on it
    /// lands on the bar (a Settings row test, CI on pull request #89). The bar is read in one
    /// snapshot, so a bar that is gone counts as none; the whole frame when nothing is left below
    /// the bar.
    ///
    /// - Parameters:
    ///   - frame: The list's frame.
    ///   - app: The app.
    /// - Returns: The visible part of the list.
    @MainActor
    func visibleSettingsFrame(_ frame: CGRect, in app: XCUIApplication) -> CGRect {
        let barBottom = (try? app.navigationBars.firstMatch.snapshot())?.frame.maxY ?? frame.minY
        let top = max(frame.minY, barBottom, nightSearchBandBottom(app) ?? frame.minY)
        guard top < frame.maxY else { return frame }
        return CGRect(x: frame.minX, y: top, width: frame.width, height: frame.maxY - top)
    }

    /// The lower edge of the red search field's band in Night Mode (`NightSearchable`), or `nil`
    /// where there is none. The list runs up under the band, as it does under the navigation
    /// bar, and a row there reads as hittable while a tap on it lands on the band.
    ///
    /// - Parameter app: The app.
    /// - Returns: The band's lower edge, in points from the top of the screen.
    @MainActor
    func nightSearchBandBottom(_ app: XCUIApplication) -> CGFloat? {
        let band = app.descendants(matching: .any).matching(identifier: "nightSearchBand").firstMatch
        // Asked first: a snapshot of an element that isn't there tries again for about two seconds, and
        // this is read twice for every drag in Settings.
        guard band.exists else { return nil }
        return (try? band.snapshot())?.frame.maxY
    }

    /// Whether an element is in view in a Settings list, below the navigation bar
    /// (``visibleSettingsFrame(_:in:)``): wholly, or, for a row taller than the visible part (at
    /// the largest text size), across its middle, where a tap lands. Its frame is read in one
    /// snapshot.
    ///
    /// - Parameters:
    ///   - element: The element.
    ///   - app: The app.
    ///   - list: The list's frame.
    /// - Returns: `false` when the element is gone, not hittable or not in view.
    @MainActor
    func isInSettingsView(_ element: XCUIElement, in app: XCUIApplication, list: CGRect) -> Bool {
        guard element.exists, let row = (try? element.snapshot())?.frame else { return false }
        let visible = visibleSettingsFrame(list, in: app)
        let isInPlace =
            row.height <= visible.height ? visible.contains(row) : row.minY <= visible.midY && row.maxY >= visible.midY
        // Asked last, and only for a row in place: for one outside the screen of an open iPhone Duo held
        // like a book, XCTest doesn't answer but fails the test ("Failed to determine hittability").
        return isInPlace && element.isHittable
    }

    /// The list under the open screen's navigation bar, as ``settingsListFrame(_:)`` finds it, or
    /// `nil` when there is none.
    ///
    /// Right after a row opens a page, both pages' lists are on screen while the push runs, and
    /// the outgoing one goes away as its frame is read: in CI (run 49976211729, About and
    /// Licenses) the query found two lists, and reading the second one's frame failed the test
    /// because only one was left. So each frame is read from a snapshot, which fails without
    /// failing the test, and the choice waits, up to ``settingsListSettleTimeout``, until the
    /// lists can all be read and at most one sits under the bar (none on a page without a list,
    /// as before). After that it takes the first one under the bar, as before.
    ///
    /// It also waits for every other list to go: the element is found by its index among the
    /// screen's lists, so an outgoing list that is still there (beside the bar, not under it)
    /// shifts the new page's list to index 1 until it is removed, and the index then names no
    /// list. On the Mac (1.2.0 group UM, About and Licenses) a frame read right after the push
    /// failed with "No matches found for Element at index 1". A list that never goes, if a
    /// screen has one, only costs ``settingsListSettleTimeout``, as before.
    @MainActor
    func settingsList(_ app: XCUIApplication) -> XCUIElement? {
        let bar = app.navigationBars.firstMatch
        guard bar.exists else { return nil }
        var candidates: [XCUIElement] = []
        var barIsGone = false
        // Polls with waitUntil (issue #334): no fixed wait of its own.
        waitUntil(timeout: .seconds(Self.settingsListSettleTimeout), poll: .milliseconds(250)) {
            guard let barFrame = (try? bar.snapshot())?.frame else {
                barIsGone = true
                return true
            }
            let lists = app.collectionViews.allElementsBoundByIndex
            let frames = lists.map { (try? $0.snapshot())?.frame }
            candidates = zip(lists, frames).compactMap { list, frame in
                guard let frame, abs(frame.minX - barFrame.minX) < 2, abs(frame.width - barFrame.width) < 2,
                    frame.maxY > barFrame.maxY
                else { return nil }
                return list
            }
            return candidates.count <= 1 && !frames.contains(where: { $0 == nil }) && lists.count == candidates.count
        }
        return barIsGone ? nil : candidates.first
    }

    /// How long ``settingsList(_:)`` waits for a page's push to end, in seconds: a push takes
    /// well under one second, and a slow CI runner is given several times that.
    static let settingsListSettleTimeout: TimeInterval = 5

    /// Goes back one screen in the navigation stack, with the back button: the system's, or in
    /// Night Mode the night one, which has the system's identifier.
    @MainActor
    private func goBack(_ app: XCUIApplication) {
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
    }

    @MainActor
    func testSettingsScreensPassAccessibilityAudits() throws {
        let app = launch("allow")
        let allow = app.buttons["Continue"]
        XCTAssertTrue(allow.appears(timeout: 10))
        allow.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        // The Dynamic Type check runs in testSettingsAtTheLargestTextSize, where every screen
        // passes the full audit at the largest accessibility size. At the default size the
        // iOS 27.2 Simulator reported system form section headers and footers (such as "At least
        // one format is required.") as "partially unsupported";
        // the cause isn't known, and it is on the manual accessibility pass (docs/TESTING.md).
        try auditSettingsScreens(app, checksDynamicType: false)
    }

    @MainActor
    func testSettingsAtTheLargestTextSize() throws {
        let app = launch("denied", extraArguments: Self.largestTextSize)
        XCTAssertTrue(app.staticTexts["Camera Access Is Off"].appears(timeout: 10))
        try audit(app)
        try auditSettingsScreens(app, checksContrast: !isPad)
    }

    @MainActor
    func testSettingsInRightToLeftLayout() throws {
        let app = launch(
            "denied", extraArguments: ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"])
        XCTAssertTrue(app.staticTexts["Camera Access Is Off"].appears(timeout: 10))
        // The Dynamic Type check runs in testSettingsAtTheLargestTextSize, where every screen
        // passes the full audit at the largest accessibility size. At the default size the
        // iOS 27.2 Simulator reported system form section headers and footers (such as "At least
        // one format is required.") as "partially unsupported";
        // the cause isn't known, and it is on the manual accessibility pass (docs/TESTING.md).
        try auditSettingsScreens(app, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testFormatsAndPrivacySwitchesFollowTheRules() throws {
        let app = launch("denied")
        openSettings(app)
        XCTAssertTrue(element(app, containing: "RAW (DNG)").appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Fewest Details").exists)

        // RAW and HEIF by default (from 1.2), and at least one format: with only RAW, RAW can't be
        // turned off. HEIF and JPEG Copies says no copy is saved while no developed format is
        // selected, and shows no value with one (there is no look to name, issue #353).
        // The row is on All Photo Settings, opened for each look at it.
        let copiesRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "HEIF and JPEG Copies")).firstMatch
        func copiesRowLabel() -> String {
            settingsListElement(app, "settings.copies")
            XCTAssertTrue(copiesRow.appears(timeout: 5))
            let label = copiesRow.label
            app.navigationBars[Self.allPhotoSettingsTitle].buttons["BackButton"].tap()
            XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
            return label
        }
        var copiesLabel = copiesRowLabel()
        XCTAssertFalse(copiesLabel.contains("Not Saved"), copiesLabel)
        settingsElement(app, "settings.formats").tap()
        let raw = app.buttons["RAW (DNG)"]
        let heif = app.buttons["HEIF"]
        XCTAssertTrue(raw.appears(timeout: 5))
        XCTAssertTrue(raw.isSelected)
        XCTAssertTrue(heif.isSelected)
        XCTAssertFalse(app.buttons["JPEG"].isSelected)
        XCTAssertTrue(raw.isEnabled)
        for (row, name) in [(raw, "RAW"), (heif, "HEIF"), (app.buttons["JPEG"], "JPEG")] { assertTargetSize(row, "\(name)'s row") }
        nearTargetLowerEdge(app, of: heif.frame).tap()
        XCTAssertFalse(heif.isSelected, "HEIF's row didn't answer a tap 3 points inside its target's lower edge")
        XCTAssertFalse(raw.isEnabled)
        goBack(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        copiesLabel = copiesRowLabel()
        XCTAssertTrue(copiesLabel.contains("Not Saved"), copiesLabel)
        settingsElement(app, "settings.formats").tap()
        XCTAssertTrue(heif.appears(timeout: 5))
        heif.tap()
        XCTAssertTrue(heif.isSelected)
        XCTAssertTrue(raw.isEnabled)
        goBack(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        copiesLabel = copiesRowLabel()
        XCTAssertFalse(copiesLabel.contains("Not Saved"), copiesLabel)

        open(app, row: "HEIF and JPEG Copies")
        XCTAssertTrue(element(app, containing: "Copies have no tone curve").appears(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Flat")).firstMatch.exists)
        goBack(app)
        leaveAllPhotoSettings(app, after: "settings.copies")

        // The master switch is on and signing off by default (issue #80); turning on one detail
        // makes it "Custom". The master switch is on the Details in Each File page.
        let sign = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Sign Each File")).firstMatch
        var swipes = 0
        while !(sign.exists && sign.isHittable) && swipes < 6 {
            app.asHeld.swipeUp()
            swipes += 1
        }
        XCTAssertEqual(sign.value as? String, "0")
        XCTAssertTrue(sign.label.contains("The signature names the app and its version"), sign.label)
        open(app, row: "Details in Each File")
        let detailMaster = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Remove All Optional Details")).firstMatch
        XCTAssertTrue(detailMaster.appears(timeout: 5))
        XCTAssertEqual(detailMaster.value as? String, "1")
        let timeZone = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Time Zone")).firstMatch
        XCTAssertEqual(timeZone.value as? String, "0")
        // Not while the page's navigation still settles, as in the Location tests below.
        settle()
        timeZone.switches.firstMatch.tap()
        XCTAssertEqual(timeZone.value as? String, "1")
        XCTAssertEqual(detailMaster.value as? String, "0")
        let locked = element(app, containing: "Image Size and Layout")
        swipes = 0
        while !locked.exists && swipes < 6 {
            app.asHeld.swipeUp()
            swipes += 1
        }
        XCTAssertEqual(locked.value as? String, "Locked")
        goBack(app)
        XCTAssertTrue(element(app, containing: "Custom").appears(timeout: 5))
    }

    // MARK: - Manual controls

    /// Waits up to 20 seconds (the CI Simulator is slow) for an element's accessibility value
    /// to start with a prefix; intents are applied asynchronously.
    @MainActor
    private func hasValue(_ element: XCUIElement, startingWith prefix: String) -> Bool {
        let predicate = NSPredicate(format: "value BEGINSWITH %@", prefix)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: 20)
            == .completed
    }

    /// The launch arguments that turn the "Manual controls" option on.
    private static let manualOn = ["-NopeSettings.showsManualControls", "YES"]

    @MainActor
    func testManualControlsAreHiddenByDefault() throws {
        let app = launch("manual")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        XCTAssertFalse(app.buttons["manualRowManualTools"].exists)
        XCTAssertFalse(app.buttons["Shutter"].exists)
        XCTAssertEqual(app.buttons["ManualControlsButton"].value as? String, "Off")
        try audit(app)
    }

    @MainActor
    func testControlGridPanelAndAllAuto() throws {
        let app = launch("manual", extraArguments: Self.manualOn)
        let iso = app.buttons["ISO"]
        XCTAssertTrue(iso.appears(timeout: 20))
        for name in ["Exposure Compensation", "Shutter", "Aperture", "Focus", "White Balance"] {
            XCTAssertTrue(app.buttons[name].exists, name)
        }
        XCTAssertTrue(hasValue(iso, startingWith: "Auto"))
        // The Manual Controls button says manual controls are on.
        XCTAssertEqual(app.buttons["ManualControlsButton"].value as? String, "On")

        // The dial opens over the picture; the lens row stays. Auto (selected) fixes the value in
        // use; + steps it.
        iso.tap()
        XCTAssertTrue(element(app, containing: "This lens:").appears(timeout: 20))
        XCTAssertTrue(iso.isSelected)
        XCTAssertTrue(app.buttons["Wide"].exists)
        let auto = app.buttons["Auto"]
        XCTAssertTrue(auto.isSelected)
        auto.tap()
        XCTAssertTrue(hasValue(iso, startingWith: "Manual"))
        app.buttons["Increase"].tap()
        XCTAssertTrue(hasValue(iso, startingWith: "Manual"))
        try audit(app)

        setAllControlsToAuto(app)
        XCTAssertTrue(hasValue(iso, startingWith: "Auto"))
        XCTAssertTrue(app.buttons["Wide"].exists)
        try audit(app)
    }

    @MainActor
    func testExposureModesAndFixedAperture() throws {
        let app = launch("manual", extraArguments: Self.manualOn)
        // ISO and shutter on Manual (mode M), each through its panel's Auto/Manual picker.
        for name in ["Shutter", "ISO"] {
            let slot = app.buttons[name]
            XCTAssertTrue(slot.appears(timeout: 20))
            slot.tap()
            let increase = app.buttons["Increase"]
            XCTAssertTrue(increase.appears(timeout: 20))
            increase.tap()
            XCTAssertTrue(hasValue(slot, startingWith: "Manual"))
        }
        app.buttons["Exposure Compensation"].tap()
        XCTAssertTrue(element(app, containing: "works only while ISO or the shutter is on Auto").appears(timeout: 20))
        try audit(app)

        setAllControlsToAuto(app)
        app.buttons["Ultra Wide"].tap()
        // A fixed aperture is a value with a lock, not a button (issue #442).
        let aperture = app.staticTexts["Aperture"].firstMatch
        XCTAssertTrue(aperture.appears(timeout: 20))
        XCTAssertEqual(aperture.value as? String, "f/2.2, fixed on this lens")
        try audit(app)
    }

    /// Audits the elements inside the window. In a scrolling screen the audit also measures
    /// elements scrolled out of the window, against whatever is drawn there (a blank
    /// screenshot), so issues on an element outside the window, and contrast issues the audit
    /// can't attach to any element, are skipped.
    ///
    /// - Parameter skipDynamicType: Also skips Dynamic Type reports. Manual Tools needs it: the
    ///   audit reports a different `Form` row on each run, which it pushes out of the window
    ///   while enlarging the text; `testManualToolsGrowsWithTheLargestTextSize` measures that
    ///   those rows do grow.
    /// - Parameter alsoIgnoring: One more finding the calling test sets aside, with its reason
    ///   given there; none by default.
    @MainActor
    func auditVisibleElements(
        _ app: XCUIApplication, skipDynamicType: Bool = false,
        alsoIgnoring: ((XCUIAccessibilityAuditIssue) -> Bool)? = nil
    ) throws {
        let window = app.windows.firstMatch.frame
        try app.performCompleteAccessibilityAudit { issue in
            if skipDynamicType, issue.auditType == .dynamicType { return true }
            if Self.isOpenIPadFinding(issue) || alsoIgnoring?(issue) == true { return true }
            // A contrast issue with no element comes from the row cut off at the bottom edge, which
            // the audit can't attach to an element; every whole element is still checked.
            guard issue.element != nil else { return issue.auditType == .contrast }
            guard let element = issue.currentElement else { return false }
            return !window.contains(element.frame)
        }
    }

    /// Whether a finding is "Potentially inaccessible text" that names no element. A test sets it
    /// aside only on a sheet docs/TESTING.md names ("Unplaced text on a sheet"); the same finding
    /// on an element is never matched. Each one set aside is written to the test log.
    static func isTextFindingWithoutAnElement(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard issue.auditType == .elementDetection, issue.element == nil else { return false }
        NSLog("Audit: potentially inaccessible text with no element, set aside on this sheet")
        return true
    }

    /// Checks that each text is on the sheet as an element, in place of the audit's finding a test
    /// sets aside (``isTextFindingWithoutAnElement(_:)``).
    @MainActor
    func assertTextsAreElements(
        _ app: XCUIApplication, _ texts: [String], file: StaticString = #filePath, line: UInt = #line
    ) {
        for text in texts {
            XCTAssertTrue(element(app, containing: text).appears(timeout: 5), "\"\(text)\" isn't an element", file: file, line: line)
        }
    }

    /// Audits Manual Tools (see ``auditVisibleElements(_:skipDynamicType:alsoIgnoring:)``).
    @MainActor
    func auditManualTools(_ app: XCUIApplication) throws {
        try auditVisibleElements(app, skipDynamicType: true)
    }

    /// The height of a Manual Tools row's text, scrolling down to it if needed.
    @MainActor
    private func rowTextHeight(_ app: XCUIApplication, _ label: String) -> CGFloat {
        let text = app.staticTexts[label]
        var swipes = 0
        let window = app.windows.firstMatch.frame
        while !(text.exists && window.contains(text.frame)), swipes < 8 {
            app.asHeld.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(text.exists, label)
        return text.frame.height
    }

    /// Manual Tools has no bracketing control: the drive strip's Bracket is its one home
    /// (docs/design/BRACKETING.md, decision 1). With manual controls on, Bracket on the strip
    /// takes the bracket, each frame saved and signed.
    @MainActor
    func testManualToolsHasNoBracketing() throws {
        let app = launch("manual", extraArguments: Self.signingOn + Self.manualOn)
        openManualTools(app)
        XCTAssertTrue(app.staticTexts["Metering"].appears(timeout: 20))
        XCTAssertFalse(app.switches["Bracketing"].exists)
        XCTAssertFalse(app.staticTexts["Each frame is a separate single-frame photo. Nothing is merged."].exists)
        let form = app.collectionViews.firstMatch
        XCTAssertFalse(form.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "Bracket")).firstMatch.exists)
        try auditManualTools(app)
        closeManualTools(app)

        let bracket = app.buttons.matching(NSPredicate(format: "label == %@", "Bracket")).firstMatch
        XCTAssertTrue(bracket.appears(timeout: 10))
        bracket.tap()
        XCTAssertTrue(app.buttons["Bracket Settings"].appears(timeout: 5))
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "photos saved and signed.", timeout: 20))
        try audit(app)
    }

    @MainActor
    func testIntervalShootingShowsProgressAndStops() throws {
        // With manual controls on, from the drive strip: Manual Tools no longer starts a series
        // (BUILD-SPEC.md, 3.4); the shutter does once Interval is chosen.
        let app = launch("manual", extraArguments: Self.signingOn + Self.manualOn)
        chooseDrive(app, "Interval")
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        // The screen dims during the series (issue #48); a tap anywhere brightens it, and the
        // series continues.
        let brighten = app.buttons["Brighten Screen"]
        XCTAssertTrue(brighten.appears(timeout: 10))
        try audit(app)
        brighten.tap()
        XCTAssertFalse(brighten.appears(timeout: 2))
        XCTAssertTrue(element(app, containing: "photos taken").exists)
        XCTAssertTrue(lastPhoto(app, says: "Saved and signed.", timeout: 20))
        try audit(app)
        app.buttons["Stop"].tap()
        XCTAssertFalse(element(app, containing: "photos taken").appears(timeout: 2))
    }

    /// "Start in clean view" in Settings opens the camera in clean view, and turning it on in
    /// Settings applies it.
    @MainActor
    func testStartInCleanViewSetting() throws {
        let app = launch("manual", extraArguments: ["-NopeSettings.startsInCleanView", "YES"])
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 20))
        XCTAssertTrue(app.buttons["Take Photo"].exists)
        app.terminate()

        let fresh = launch("manual")
        openSettings(fresh)
        let toggle = fresh.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Start in Clean View")).firstMatch
        // The row can be below the fold, in the iPad popover too: drag inside Settings, just
        // below its navigation bar, not in the middle of the screen, which on iPad is outside
        // the popover.
        let bar = fresh.navigationBars["Settings"]
        XCTAssertTrue(bar.appears(timeout: 5))
        let start = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: 400))
        var swipes = 0
        while !(toggle.exists && toggle.isHittable) && swipes < 8 {
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -300)))
            swipes += 1
        }
        XCTAssertEqual(toggle.value as? String, "0")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        fresh.buttons["Done"].tap()
        XCTAssertTrue(fresh.buttons["Show Controls"].appears(timeout: 20))
    }

    @MainActor
    func testCleanViewHidesControlsButKeepsTheShutter() throws {
        let app = launch("manual", extraArguments: Self.manualOn)
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 20))
        XCTAssertTrue(app.buttons["Take Photo"].exists)
        XCTAssertFalse(app.buttons["Wide"].exists)
        XCTAssertFalse(app.buttons["ISO"].exists)
        XCTAssertFalse(app.buttons["Settings"].exists)
        XCTAssertFalse(quickMenuButton(app).exists)
        XCTAssertFalse(app.buttons["Photo Format"].exists)
        try audit(app)
        app.buttons["Show Controls"].tap()
        XCTAssertTrue(app.buttons["Wide"].appears(timeout: 20))
        XCTAssertTrue(app.buttons["ISO"].exists)
    }

    @MainActor
    func testCleanViewKeepsTheNoRAWWarning() throws {
        let app = launch("allow")
        continuePastFirstRun(app)
        let telephoto = app.buttons["Telephoto"]
        XCTAssertTrue(telephoto.appears(timeout: 20))
        telephoto.tap()
        quickControl(app, "Hide Controls")
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 20))
        XCTAssertTrue(formatChip(app, says: "Processed: no RAW on this lens"))
        try audit(app)
    }

    @MainActor
    func testManualControlsListAtTheLargestTextSize() throws {
        let app = launch(
            "manual",
            extraArguments: Self.manualOn + [
                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
            ])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        XCTAssertTrue(app.steppers.firstMatch.appears(timeout: 20))
        try auditVisibleElements(app)
    }

    @MainActor
    func testManualControlsRightToLeft() throws {
        let app = launch(
            "manual",
            extraArguments: Self.manualOn + ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"])
        XCTAssertTrue(app.buttons["ISO"].appears(timeout: 20))
        try audit(app)
    }

    @MainActor
    func testManualToolsGrowsWithTheLargestTextSize() throws {
        // The Interval section left Manual Tools (BUILD-SPEC.md, 3.4); its other rows are measured.
        // In the page's order: rowTextHeight scrolls down only.
        let labels = ["Exposure Mode", "Metering"]
        let regular = launch("manual", extraArguments: Self.manualOn)
        openManualTools(regular)
        XCTAssertTrue(regular.staticTexts["Metering"].appears(timeout: 20))
        let regularHeights = labels.map { rowTextHeight(regular, $0) }
        regular.terminate()

        let large = launch(
            "manual",
            extraArguments: Self.manualOn + [
                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
            ])
        XCTAssertTrue(large.buttons["manualRowManualTools"].appears(timeout: 20))
        // At this text size the button starts at the bottom edge, where a tap lands on the Home
        // indicator; scroll it up first.
        large.swipeUp()
        openManualTools(large)
        XCTAssertTrue(large.staticTexts["Metering"].appears(timeout: 20))
        for (label, regularHeight) in zip(labels, regularHeights) {
            XCTAssertGreaterThan(rowTextHeight(large, label), regularHeight * 2, label)
        }
        // Manual Tools is audited in testManualToolsHasNoBracketing; an audit here, after the scrolling,
        // ran past the audit's time limit on the CI Simulator.
    }

    // MARK: - Clean camera layout (issue #68)

    /// Passes the first-run screen and waits for the camera.
    @MainActor
    func continuePastFirstRun(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let next = app.buttons["Continue"]
        XCTAssertTrue(next.appears(timeout: 10), file: file, line: line)
        next.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10), file: file, line: line)
    }

    /// Asserts the arrangement: on iPhone the shutter is below the picture (the layout stays in
    /// portrait even when the device turns); on iPad it is in the column beside the picture.
    @MainActor
    private func assertArrangement(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let viewfinder = app.otherElements["Viewfinder"].frame
        let shutter = app.buttons["Take Photo"].frame
        let window = app.windows.firstMatch.frame
        if isPad {
            XCTAssertGreaterThanOrEqual(shutter.minX, viewfinder.maxX - 1, "shutter isn't beside the picture", file: file, line: line)
        } else {
            XCTAssertGreaterThan(window.height, window.width, "the iPhone camera layout turned", file: file, line: line)
            XCTAssertGreaterThanOrEqual(shutter.minY, viewfinder.maxY - 1, "shutter isn't below the picture", file: file, line: line)
        }
    }

    @MainActor
    func testFirstRunStatementsThenTheCameraPrompt() throws {
        let app = launch("allow")
        XCTAssertTrue(app.staticTexts[deviceText("Photos with as little processing as this phone allows.", iPad: "Photos with as little processing as this iPad allows.")].appears(timeout: 10))
        XCTAssertTrue(
            element(app, labeled: "You can cryptographically sign each photo and video, so anyone can check that the file hasn't changed since it was signed. Signing is off until you turn it on.").exists)
        XCTAssertTrue(app.staticTexts["Photivra Nope Camera never connects to the internet and collects nothing about you."].exists)
        XCTAssertTrue(element(app, containing: "Photos access is asked the first time you save").exists)
        continuePastFirstRun(app)
        assertArrangement(app)
    }

    @MainActor
    func testFirstRunAtTheLargestTextSizeAndRightToLeft() throws {
        let large = launch("allow", extraArguments: Self.largestTextSize)
        XCTAssertTrue(large.buttons["Continue"].appears(timeout: 10))
        try auditVisibleElements(large)
        large.terminate()
        let mirrored = launch("allow", extraArguments: Self.rightToLeft)
        XCTAssertTrue(mirrored.buttons["Continue"].appears(timeout: 10))
        try audit(mirrored)
    }

    /// Camera access declined: the screen offers Open Settings. The test doesn't press it, so
    /// the app stays in front.
    @MainActor
    func testDeniedOffersOpenSettings() throws {
        let app = launch("denied")
        XCTAssertTrue(app.buttons["Open Settings"].appears(timeout: 10))
    }

    @MainActor
    func testFullAutoShowsOnlyTheDefaultControls() throws {
        let app = launch("allow")
        continuePastFirstRun(app)
        for name in ["Photo Format", "Wide", "Ultra Wide", "Telephoto", "Quick Menu", "Switch Camera", "Take Photo", "Single"] {
            XCTAssertTrue(app.buttons[name].exists, name)
        }
        // Settings is in the column on iPad and in Q on the stacked camera (BUILD-SPEC.md, 3.1).
        XCTAssertEqual(app.buttons["Settings"].exists, isPad)
        // The front camera has its own button, not a lens button; no pills at the defaults.
        XCTAssertFalse(app.buttons["Front"].exists)
        XCTAssertEqual(app.buttons["ManualControlsButton"].value as? String, "Off")
        XCTAssertFalse(app.buttons["Warning. Not Signed"].exists)
        app.buttons["Switch Camera"].tap()
        XCTAssertTrue(
            XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", "Lens: Front"), object: app.otherElements["Viewfinder"])],
                timeout: 10) == .completed)
        app.buttons["Switch Camera"].tap()
        XCTAssertTrue(
            XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", "Lens: Wide"), object: app.otherElements["Viewfinder"])],
                timeout: 10) == .completed)
    }

    @MainActor
    func testFormatChipExplainsTheFormat() throws {
        let app = launch("allow")
        continuePastFirstRun(app)
        let chip = app.buttons["Photo Format"]
        XCTAssertTrue(formatChip(app, says: "single-frame RAW with a HEIF copy, RAW + HEIF"))
        XCTAssertEqual(chip.label, "Photo Format")
        chip.tap()
        XCTAssertTrue(element(app, containing: "one frame from the sensor").appears(timeout: 5))
        XCTAssertTrue(app.buttons["RAW (DNG)"].exists)
        // As for Settings (testSettingsScreensPassAccessibilityAudits): the form's system section
        // headers are reported as "partially unsupported" at the default size; the same form is
        // audited in full at the largest size in testSettingsAtTheLargestTextSize.
        // On iPad the sheet is a popover, whose section headers the audit reports as low
        // contrast against the popover's material (and some rows as clipped, with no element);
        // an open finding in docs/TESTING.md.
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        app.buttons["Done"].tap()
        XCTAssertTrue(chip.appears(timeout: 5))
    }

    /// Q, which replaced the quick-controls tray (BUILD-SPEC.md, 3.6), opens over the picture
    /// and closes with the shutter and with Q itself.
    @MainActor
    func testQuickControlsTrayOpensAndCloses() throws {
        let app = launch("allow")
        continuePastFirstRun(app)
        let quick = quickMenuButton(app)
        quick.tap()
        let hide = app.buttons["Hide Controls"]
        XCTAssertTrue(hide.appears(timeout: 5))
        XCTAssertTrue(quick.isSelected)
        try audit(app)
        // The shutter closes it.
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(hide.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Wide"].exists)
        // Q closes it too.
        quick.tap()
        XCTAssertTrue(hide.appears(timeout: 5))
        quick.tap()
        XCTAssertTrue(hide.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testStatePillsChangeOrReset() throws {
        let app = launch("manual", extraArguments: Self.manualOn)
        let manualButton = app.buttons["ManualControlsButton"]
        XCTAssertTrue(manualButton.appears(timeout: 20))
        // Lock exposure in Manual Tools: a lock pill appears, and pressing it unlocks.
        openManualTools(app)
        let lock = app.switches["Exposure Lock (AE-L)"]
        XCTAssertTrue(lock.appears(timeout: 20))
        lock.switches.firstMatch.tap()
        closeManualTools(app)
        let lockPill = app.buttons["Exposure and Focus Lock"]
        XCTAssertTrue(lockPill.appears(timeout: 20))
        try audit(app)
        lockPill.tap()
        XCTAssertTrue(lockPill.waitForNonExistence(timeout: 5))
        // The Manual Controls button, which replaced the M pill, turns manual controls off.
        manualButton.tap()
        XCTAssertTrue(app.buttons["ISO"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(manualButton.value as? String, "Off")
    }

    @MainActor
    func testSigningOffIsStatedAfterEachPhotoWithoutAWarning() throws {
        // Signing is off by default (issue #80): no warning on the camera, and the message after
        // each photo says it isn't signed.
        let app = launch("allow")
        continuePastFirstRun(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved. Not signed: signing is off in Settings."))
        XCTAssertFalse(app.buttons["Warning. Not Signed"].exists)
        try audit(app)
        // Turned on in Settings, the next photo is signed.
        openSettings(app)
        let sign = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Sign Each File")).firstMatch
        XCTAssertTrue(sign.appears(timeout: 5))
        scrollUntilHittable(app, sign)
        XCTAssertEqual(sign.value as? String, "0")
        sign.switches.firstMatch.tap()
        XCTAssertEqual(sign.value as? String, "1")
        app.buttons["Done"].tap()
        // The shutter is tapped once Settings has gone, not under the closing sheet.
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved and signed."))
        XCTAssertFalse(app.buttons["Warning. Not Signed"].exists)
    }

    @MainActor
    func testFailureBannerOffersOneActionAndCanBeDismissed() throws {
        let app = launch("captureFails")
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        XCTAssertTrue(failureBanner(app, "No Photo Taken", saying: "Try again.").appears(timeout: 5))
        let tryAgain = app.buttons["Try Again"]
        XCTAssertTrue(tryAgain.exists)
        tryAgain.tap()
        XCTAssertTrue(failureBanner(app, "No Photo Taken", saying: "Try again.").appears(timeout: 5))
        app.buttons["Dismiss"].tap()
        XCTAssertFalse(failureBanner(app, "No Photo Taken", saying: "Try again.").appears(timeout: 2))
        app.terminate()

        let denied = launch("photosDenied")
        XCTAssertTrue(denied.buttons["Take Photo"].appears(timeout: 10))
        denied.buttons["Take Photo"].tap()
        XCTAssertTrue(denied.buttons["Open Settings"].appears(timeout: 5))
        XCTAssertFalse(denied.buttons["Try Again"].exists)
    }

    /// Everything over the picture keeps its contrast over the brightest scenes: a pure white
    /// and a pure yellow viewfinder, with a warning, the thumbnail and an open dial.
    @MainActor
    func testControlsOverWhiteAndYellowFrames() throws {
        for color in ["white", "yellow"] {
            let app = launch("manual", extraArguments: Self.signingOn + Self.manualOn + ["-NopeSimulatedViewfinder", color])
            let iso = app.buttons["ISO"]
            XCTAssertTrue(iso.appears(timeout: 20), color)
            app.buttons["Take Photo"].tap()
            XCTAssertTrue(lastPhoto(app, says: "Saved and signed.", timeout: 20), color)
            iso.tap()
            XCTAssertTrue(element(app, containing: "This lens:").appears(timeout: 20), color)
            // iPad: an open contrast finding over the picture and at the largest size (docs/TESTING.md).
            try audit(app, checksContrast: !isPad)
            app.terminate()
        }
    }

    @MainActor
    func testLandscapeKeepsTheLayoutAndTurnsTheIcons() throws {
        let app = launch("allow", extraArguments: Self.signingOn)
        continuePastFirstRun(app)
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            rotate(app, to: orientation)
            assertArrangement(app)
            XCTAssertTrue(app.buttons["Photo Format"].exists)
            try audit(app)
        }
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved and signed."))
        app.buttons["Telephoto"].tap()
        XCTAssertTrue(formatChip(app, says: "Processed: no RAW on this lens"))
        try audit(app)

        // Settings rotates normally, and the camera is back in its layout when it closes.
        openSettings(app)
        let window = app.windows.firstMatch
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { window.frame.width > window.frame.height }, "Settings didn't rotate")
        // The window reports its landscape frame as the turn starts. In CI (run 49976211729,
        // iPhone) the audit began then, and its recording shows the sheet still turning; the
        // audit reported "Potentially inaccessible text" with no element. The audit waits until
        // the screen is still.
        settle()
        // Settings is audited in full in portrait (testSettingsScreensPassAccessibilityAudits);
        // in landscape the Dynamic Type and clipped-text checks ran past the audit's time limit,
        // so this audit runs the others.
        // Contrast is left out too: on iPad Settings is a popover (an open finding, see
        // audit(_:)), and on the 4.7-inch iPhone the audit reported a contrast finding in the
        // rotated sheet whose cause wasn't found. Settings' contrast is checked in portrait.
        // The element-less finding of text cut by the popover is set aside as in audit(_:).
        try app.performCompleteAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting([.dynamicType, .textClipped, .contrast])) {
            issue in Self.isTextCutByAPopover(issue, in: app)
        }
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 5))
        // Back in the camera's layout: on iPhone it stays in portrait, on iPad it turns.
        XCTAssertTrue(
            waitUntil(timeout: .seconds(10)) {
                let frame = window.frame
                return isPad ? frame.width > frame.height : frame.height > frame.width
            }, "the camera didn't return to its layout")
        settle()
        assertArrangement(app)
    }

    @MainActor
    func testLandscapeAtTheLargestTextSize() throws {
        let app = launch("allow", extraArguments: Self.largestTextSize)
        let next = app.buttons["Continue"]
        XCTAssertTrue(next.appears(timeout: 10))
        // At this size Continue is at the end of the scrolling first-run screen.
        var swipes = 0
        while !next.isHittable && swipes < 6 {
            app.asHeld.swipeUp()
            swipes += 1
        }
        next.tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        rotate(app, to: .landscapeLeft)
        // The scrolling camera's audit, run again after the layout settles when it fails, not the
        // single pass of auditVisibleElements.
        try auditScrollingScreen(app)
    }

    /// At the largest text size every manual control can be set in landscape too: on iPad (and
    /// the unfolded iPhone Duo) a wide window used the column, which had room only for All Auto
    /// and Manual Tools. Every window scrolls at these sizes, with the enlarged controls list.
    @MainActor
    func testEveryManualControlIsSettableInLandscapeAtTheLargestTextSize() throws {
        let app = launch("manual", extraArguments: Self.manualOn + Self.largestTextSize)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        rotate(app, to: .landscapeLeft)
        XCTAssertTrue(app.steppers.firstMatch.appears(timeout: 20), "no manual controls list")
        for name in ["ISO", "Shutter"] {
            let stepper = app.steppers.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
            // Drag the row into view, holding at the end so the scroll view doesn't coast past it.
            let scrollView = app.scrollViews.firstMatch
            var drags = 0
            let increment = stepper.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "Increment")).firstMatch
            while !(increment.exists && increment.isHittable) && drags < 12 {
                let visible = scrollView.frame.insetBy(dx: 0, dy: 60)
                let distance = max(-250, min(250, visible.midY - stepper.frame.midY))
                let start = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
                start.press(
                    forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)),
                    withVelocity: .slow, thenHoldForDuration: 0.3)
                drags += 1
            }
            XCTAssertTrue(increment.isHittable, "\(name) can't be set")
            // Setting it makes the control manual and changes its value.
            let before = stepper.value as? String
            increment.tap()
            let changed = NSPredicate { _, _ in stepper.value as? String != before }
            XCTAssertEqual(
                XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: changed, object: nil)], timeout: 5), .completed,
                "\(name) didn't change")
        }
        rotate(app, to: .portrait)
    }

    @MainActor
    func testDeviceWithoutRAWShowsTheFallbackChip() throws {
        let app = launch("noRAW")
        XCTAssertTrue(formatChip(app, says: "Processed: no RAW on this lens, HEIF"))
        XCTAssertEqual(
            app.otherElements["Viewfinder"].value as? String, "Lens: Wide. Format: HEIF with some device processing.")
        try audit(app)
        rotate(app, to: .landscapeLeft)
        assertArrangement(app)
        try audit(app)
    }

    @MainActor
    func testDeviceWithoutRAWAtTheLargestTextSize() throws {
        let app = launch("noRAW", extraArguments: Self.largestTextSize)
        XCTAssertTrue(formatChip(app, says: "Processed: no RAW on this lens"))
        try auditVisibleElements(app)
    }

    @MainActor
    func testMultitaskingPauseIsExplained() throws {
        let app = launch("multitasking")
        XCTAssertTrue(element(app, containing: "only when Photivra Nope Camera fills the screen").appears(timeout: 10))
        XCTAssertFalse(app.buttons["Take Photo"].isEnabled)
        try audit(app)
    }

    @MainActor
    func testSpaceTakesAPhoto() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        waitForTheShutter(app)
        app.typeKey(" ", modifierFlags: [])
        XCTAssertTrue(lastPhoto(app, says: "Saved and signed.", timeout: 15))
    }

    @MainActor
    func testCameraRightToLeftWithAPhotoAndWarnings() throws {
        let app = launch("signingFails", extraArguments: Self.signingOn + Self.rightToLeft)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10))
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Not signed"))
        XCTAssertTrue(app.buttons["Warning. Not Signed"].exists)
        // The bottom row mirrors: the thumbnail is on the trailing (right-to-left: right) side
        // of the shutter on iPhone.
        if !isPad {
            let thumbnail = app.descendants(matching: .any)["Last Photo"].frame
            XCTAssertGreaterThan(thumbnail.minX, shutter.frame.maxX)
        }
        try audit(app)
    }

    // MARK: - Pairing, file options, mirroring and location (issues #50, #57, #45, #43)

    /// Opens a picker (a menu or a pushed list) and chooses an option. The option's name may also
    /// be a row on the screen (the formats are), so the match that wasn't there before is chosen.
    @MainActor
    private func choose(_ app: XCUIApplication, _ option: String, inPickerLabeled label: String) {
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
        // The list creates rows only as they scroll into view (Color Space is below the fold).
        scrollUntilHittable(app, picker)
        XCTAssertTrue(picker.appears(timeout: 5))
        let options = app.buttons.matching(NSPredicate(format: "label == %@", option))
        let rows = Set(options.allElementsBoundByIndex.map(\.frame.debugDescription))
        picker.tap()
        // The menu's item is the match that wasn't on the screen before the tap.
        var item: XCUIElement?
        waitUntil(timeout: .seconds(10), poll: .milliseconds(300)) {
            item = options.allElementsBoundByIndex.first { !rows.contains($0.frame.debugDescription) && $0.isHittable }
            return item != nil
        }
        XCTAssertNotNil(item, "the menu didn't show \(option)")
        item?.tap()
        settle()
    }

    /// Chooses a value in one of the menus on the HEIF and JPEG Copies page, by the row's
    /// identifier: the menu opens from its value, a button inside the row, as
    /// `testCopiesPageWithRAWOnly` opens it.
    @MainActor
    func chooseCopiesOption(_ app: XCUIApplication, _ option: String, inRow identifier: String) {
        let row = settingsElement(app, identifier)
        XCTAssertTrue(row.exists, identifier)
        let menu = row.buttons.firstMatch
        if menu.exists { menu.tap() } else { row.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.85)).tap() }
        let item = app.buttons[option]
        XCTAssertTrue(item.appears(timeout: 5), row.debugDescription)
        item.tap()
        settle()
    }

    /// Whether a Settings row shows a value: in its label or in an element inside it.
    @MainActor
    func row(_ row: XCUIElement, shows value: String) -> Bool {
        row.label.contains(value)
            || row.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", value, value))
                .firstMatch.exists
    }

    /// Selects JPEG as well, so RAW, HEIF and JPEG are all saved.
    @MainActor
    private func openFormatsWithAllThree(_ app: XCUIApplication) {
        openSettings(app)
        settingsElement(app, "settings.formats").tap()
        let jpeg = app.buttons["JPEG"]
        XCTAssertTrue(jpeg.appears(timeout: 5))
        // RAW and HEIF at first (the factory formats, from 1.2).
        jpeg.tap()
        XCTAssertTrue(app.buttons["HEIF"].isSelected)
        XCTAssertTrue(jpeg.isSelected)
    }

    /// Paired with RAW is there with RAW and a copy, lists None and the copies that are on, and
    /// starts at None.
    @MainActor
    func testPairedWithRAWAppearsWithRAWAndACopy() throws {
        let app = launch("denied")
        openSettings(app)
        settingsElement(app, "settings.formats").tap()
        XCTAssertTrue(app.buttons["JPEG"].appears(timeout: 5))
        // RAW and HEIF at first (the factory formats, from 1.2).
        XCTAssertTrue(app.buttons["HEIF"].isSelected)
        XCTAssertEqual(settingsElement(app, "settings.formats.pairedWithRAW").value as? String, "None")
        XCTAssertTrue(element(app, containing: "each file is a separate photo").exists)
        app.buttons["JPEG"].tap()
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        choose(app, "JPEG", inPickerLabeled: "Paired with RAW")
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Paired with RAW")).firstMatch
        XCTAssertTrue(picker.appears(timeout: 5))
        XCTAssertTrue(picker.label.hasSuffix("JPEG") || picker.value as? String == "JPEG", picker.label)
        // Without the paired copy nothing is paired; without RAW the choice doesn't apply.
        app.buttons["JPEG"].tap()
        XCTAssertEqual(settingsElement(app, "settings.formats.pairedWithRAW").value as? String, "None")
        app.buttons["RAW (DNG)"].tap()
        XCTAssertFalse(element(app, containing: "Paired with RAW").appears(timeout: 2))
    }

    @MainActor
    func testPairedWithRAWAtTheLargestTextSize() throws {
        let app = launch("denied", extraArguments: Self.largestTextSize)
        openFormatsWithAllThree(app)
        let picker = element(app, containing: "Paired with RAW")
        var swipes = 0
        while !(picker.exists && picker.isHittable) && swipes < 6 {
            app.asHeld.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(picker.exists)
        try audit(app, afterScrolling: swipes > 0, checksContrast: !isPad)
    }

    @MainActor
    func testFileOptionsChangeAndRestore() throws {
        let app = launch("denied")
        openFormatsWithAllThree(app)
        goBack(app)
        open(app, row: "HEIF and JPEG Copies")
        XCTAssertTrue(app.navigationBars["HEIF and JPEG Copies"].appears(timeout: 5))
        // No compression rows: the copies are always at maximum quality (2026-12-19).
        XCTAssertFalse(element(app, containing: "HEIF Compression").exists)
        XCTAssertFalse(element(app, containing: "JPEG Compression").exists)
        // No bit depth row: a HEIF copy is always 10-bit (2026-12-22).
        XCTAssertFalse(element(app, containing: "HEIF Bit Depth").exists)
        // No size row: a copy always has the RAW's size (2026-12-28).
        XCTAssertFalse(element(app, containing: "Copy Size").exists)
        XCTAssertFalse(app.buttons["Restore Defaults"].exists)
        chooseCopiesOption(app, "sRGB", inRow: "settings.copies.colorSpace")
        let restore = app.buttons["Restore Defaults"]
        // Restore Defaults is the last row, which can be below the fold.
        scrollToTheEndOfTheSettingsPage(app)
        XCTAssertTrue(restore.appears(timeout: 5))
        XCTAssertTrue(restore.isHittable)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        // The choice is kept when the page opens again.
        goBack(app)
        XCTAssertTrue(app.navigationBars[Self.allPhotoSettingsTitle].appears(timeout: 5))
        open(app, row: "HEIF and JPEG Copies")
        let colorSpace = settingsElement(app, "settings.copies.colorSpace")
        XCTAssertTrue(row(colorSpace, shows: "sRGB"), colorSpace.debugDescription)
        scrollToTheEndOfTheSettingsPage(app)
        XCTAssertTrue(restore.appears(timeout: 5))
        restore.tap()
        XCTAssertFalse(restore.appears(timeout: 2))
    }

    @MainActor
    func testMirrorFrontCameraIsOffByDefault() throws {
        let app = launch("denied")
        openSettings(app)
        // The switch is on All Photo Settings, the last row of the Photos group.
        open(app, row: Self.allPhotoSettingsTitle)
        XCTAssertTrue(app.navigationBars[Self.allPhotoSettingsTitle].appears(timeout: 10))
        let mirror = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Mirror Front Camera")).firstMatch
        var swipes = 0
        while !(mirror.exists && mirror.isHittable) && swipes < 6 {
            app.asHeld.swipeUp()
            swipes += 1
        }
        XCTAssertEqual(mirror.value as? String, "0")
        XCTAssertTrue(mirror.label.contains("Saves front camera photos mirrored"), mirror.label)
        mirror.switches.firstMatch.tap()
        XCTAssertEqual(mirror.value as? String, "1")
        try audit(app, afterScrolling: swipes > 0, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testLocationAsksThenShowsAPersistentWarning() throws {
        let app = launch("allow", extraArguments: Self.signingOn)
        continuePastFirstRun(app)
        XCTAssertFalse(app.buttons["Warning. Location On"].exists)
        openSettings(app)
        open(app, row: "Details in Each File")
        let location = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Location")).firstMatch
        XCTAssertTrue(location.appears(timeout: 5))
        XCTAssertEqual(location.value as? String, "0")
        XCTAssertTrue(location.label.contains("Latitude, longitude and altitude"))
        // A tap while the page's navigation still settles can be lost, as in the two tests below
        // (build 52027795351, ui-tests-ipad 5/7: the rows were still, the bar's buttons were
        // fading in, and the switch stayed off). So this compares pictures, not frames.
        settle()
        location.switches.firstMatch.tap()
        XCTAssertTrue(hasValue(location, startingWith: "1"))
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        goBack(app)
        app.buttons["Done"].tap()
        let warning = app.buttons["Warning. Location On"]
        XCTAssertTrue(warning.appears(timeout: 5))
        XCTAssertTrue((warning.value as? String)?.contains("latitude, longitude and altitude") == true)
        try audit(app)
        // A photo still saves with location on.
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved and signed."))
    }

    @MainActor
    func testDeclinedLocationStaysOffAndSaysHowToAllowIt() throws {
        let app = launch("denied", extraArguments: ["-NopeSimulatedLocation", "denied"])
        openSettings(app)
        open(app, row: "Details in Each File")
        let location = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Location")).firstMatch
        XCTAssertTrue(location.appears(timeout: 5))
        // The page's navigation still settles after the switch exists; a tap then can be lost, as
        // in testLocationStatesAtTheLargestTextSize (build 50742325904, ui-tests-ipad 3/7). The
        // tap waits until the page holds still.
        waitForStillLayout(app, timeout: .seconds(5))
        location.switches.firstMatch.tap()
        XCTAssertTrue(element(app, containing: "Location access is off for nope.").appears(timeout: 5))
        XCTAssertEqual(location.value as? String, "0")
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    @MainActor
    func testLocationStatesAtTheLargestTextSize() throws {
        let app = launch("denied", extraArguments: Self.largestTextSize + ["-NopeSimulatedLocation", "denied"])
        openSettings(app)
        open(app, row: "Details in Each File")
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5))
        waitForStillLayout(app, timeout: .seconds(5))
        // At this size the row starts below the window: the explanation above it is longer since the
        // switches outside Remove All Optional Details were added.
        let location = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Location")).firstMatch
        scrollUntilHittable(app, location)
        XCTAssertTrue(location.appears(timeout: 5))
        // In an iPad run (build 50742325904, ui-tests-ipad 3/7) the tap landed on the switch while
        // the navigation bar was still settling, about 1.4 s after the page opened: the switch
        // stayed off and the access note never appeared. The tap now waits until the page holds
        // still.
        waitForStillLayout(app, timeout: .seconds(5))
        location.switches.firstMatch.tap()
        XCTAssertTrue(element(app, containing: "Location access is off for nope.").appears(timeout: 5))
        try audit(app, checksContrast: !isPad)
    }

    @MainActor
    func testLocationWarningInRightToLeftLayout() throws {
        let app = launch("allow", extraArguments: Self.rightToLeft)
        continuePastFirstRun(app)
        openSettings(app)
        open(app, row: "Details in Each File")
        let location = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Location")).firstMatch
        XCTAssertTrue(location.appears(timeout: 5))
        // The switch exists while the page still slides in. In an iPad run (build 50552561171,
        // ui-tests-ipad 2/7) the tap came 0.8 s after the page opened and left the switch off;
        // the tap now waits until the page holds still.
        waitForStillLayout(app, timeout: .seconds(5))
        location.switches.firstMatch.tap()
        XCTAssertTrue(hasValue(location, startingWith: "1"))
        goBack(app)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Warning. Location On"].appears(timeout: 5))
        try audit(app)
    }

    // MARK: - Focus, exposure and close-up aids (issues #35, #41, #51, #56)

    /// The viewfinder of the camera screen.
    @MainActor
    private func viewfinder(_ app: XCUIApplication) -> XCUIElement {
        app.otherElements["Viewfinder"]
    }

    /// Waits until the camera is running (the shutter is enabled), so a tap on the viewfinder
    /// reaches a running camera: on the CI runner the viewfinder was on screen, and tapped, before
    /// the simulated camera had started, and no focus square came.
    @MainActor
    private func waitForTheCamera(_ app: XCUIApplication) {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: app.buttons["Take Photo"])
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 30), .completed, "the camera didn't start")
    }

    @MainActor
    func testTapToFocusLocksWithTheButtonAndUnlocksWithThePill() throws {
        let app = launch("aids")
        XCTAssertTrue(viewfinder(app).appears(timeout: 20))
        waitForTheCamera(app)
        viewfinder(app).tap()
        let lock = app.buttons["Lock Focus and Exposure"]
        // A fast poll, then the press, within the three seconds before Lock fades
        // (docs/design/device-feedback-1.0.md, section 5). Not with assistive technology, which
        // keeps Lock under the square where the press and hold below lands. The tapped state's
        // audit is in testTheFocusSquareStaysWithAssistiveTechnology.
        XCTAssertTrue(waitUntil(timeout: .seconds(5), poll: .milliseconds(50)) { lock.exists }, "Lock didn't show")
        lock.tap()
        let unlock = app.buttons["Unlock Focus and Exposure"]
        XCTAssertTrue(unlock.appears(timeout: 10))
        let pill = app.buttons["Exposure and Focus Lock"]
        XCTAssertTrue(pill.exists)
        try audit(app)
        pill.tap()
        XCTAssertTrue(pill.waitForNonExistence(timeout: 5))
        XCTAssertFalse(unlock.exists)
        // Press and hold locks in one step; the button under the square unlocks, which returns
        // focus to continuous auto at the center (no square). On the iPad Simulator a synthesized
        // press of 1.2 seconds ended as a tap and one of 1.6 seconds or longer locked (issue
        // #146, docs/TESTING.md): the hold's half second starts there only some time after the
        // press begins. The iPad press is 2 seconds; press and hold on an iPad is a device check.
        viewfinder(app).press(forDuration: isPad ? 2 : 1.2)
        XCTAssertTrue(unlock.appears(timeout: 10))
        unlock.tap()
        XCTAssertTrue(unlock.waitForNonExistence(timeout: 5))
        XCTAssertFalse(lock.exists)
    }

    @MainActor
    func testExposureCompensationInFullAuto() throws {
        let app = launch("aids")
        // Q's Exposure tile closes Q and opens the dial.
        quickControl(app, "Exposure")
        let slider = app.sliders["Exposure"]
        XCTAssertTrue(slider.appears(timeout: 10))
        app.buttons["Brighter"].tap()
        XCTAssertTrue(
            XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "+0.3"), object: slider)],
                timeout: 10) == .completed)
        try audit(app)
        app.buttons["Close Exposure"].tap()
        XCTAssertFalse(slider.appears(timeout: 2))
        // The pill shows the compensation and resets it.
        let pill = app.buttons["Exposure"]
        XCTAssertTrue(pill.appears(timeout: 10))
        pill.tap()
        XCTAssertFalse(pill.appears(timeout: 2))
    }

    @MainActor
    func testCloseUpMagnifierAndFastShutterPills() throws {
        // Only the RAW is saved: beside "RAW + HEIF", which new installs save, three pills don't
        // fit on iPhone, and the row folds two of them into its +2 menu (`StatePillRow`).
        let app = launch("aids", extraArguments: Self.rawOnly)
        // Switches stay in the open Q panel; Fast Shutter is a menu of choices.
        quickControl(app, "Close-Up")
        app.buttons["Magnify"].tap()
        app.buttons["Fast Shutter"].tap()
        let freeze = app.buttons["Freeze Motion (1/500 s)"]
        XCTAssertTrue(freeze.appears(timeout: 10))
        freeze.tap()
        quickMenuButton(app).tap()
        XCTAssertTrue(app.buttons["Hide Controls"].waitForNonExistence(timeout: 5))
        for name in ["Close-Up", "Magnify", "Fast Shutter"] {
            XCTAssertTrue(app.buttons[name].appears(timeout: 10), name)
        }
        try audit(app)
        for name in ["Close-Up", "Magnify", "Fast Shutter"] {
            app.buttons[name].tap()
            XCTAssertTrue(app.buttons[name].waitForNonExistence(timeout: 5), name)
        }
    }

    @MainActor
    func testDimLightSaysHoldItSteady() throws {
        let app = launch("dimLight")
        XCTAssertTrue(element(app, containing: "Hold it steady or use a tripod.").appears(timeout: 20))
        try audit(app)
    }

    @MainActor
    func testTooCloseSuggestsTheUltraWideAndNeverSwitchesByItself() throws {
        let app = launch("tooClose")
        let switchLens = app.buttons["Switch to Ultra Wide"]
        XCTAssertTrue(switchLens.appears(timeout: 20))
        XCTAssertTrue(
            XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", "Lens: Wide"), object: viewfinder(app))],
                timeout: 10) == .completed)
        try audit(app)
        switchLens.tap()
        XCTAssertTrue(
            XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", "Lens: Ultra Wide"), object: viewfinder(app))],
                timeout: 10) == .completed)
        XCTAssertFalse(switchLens.exists)
    }

    @MainActor
    func testTooCloseSuggestionCanBeDismissed() throws {
        let app = launch("tooClose")
        let dismiss = app.buttons["Dismiss"]
        XCTAssertTrue(dismiss.appears(timeout: 20))
        dismiss.tap()
        XCTAssertFalse(app.buttons["Switch to Ultra Wide"].appears(timeout: 2))
    }

    @MainActor
    func testFocusAidsAtTheLargestTextSize() throws {
        // Lock held, as with VoiceOver: this test isn't about its fade.
        let app = launch("dimLight", extraArguments: Self.largestTextSize + Self.assistiveTechnologyOn)
        XCTAssertTrue(viewfinder(app).appears(timeout: 20))
        waitForTheCamera(app)
        viewfinder(app).tap()
        XCTAssertTrue(app.buttons["Lock Focus and Exposure"].appears(timeout: 10))
        XCTAssertTrue(element(app, containing: "Hold it steady").exists)
        try auditScrollingScreen(app, checksContrast: !isPad)
    }

    @MainActor
    func testFocusAidsRightToLeft() throws {
        // Lock held, as with VoiceOver: this test isn't about its fade.
        let app = launch("dimLight", extraArguments: Self.rightToLeft + Self.assistiveTechnologyOn)
        XCTAssertTrue(viewfinder(app).appears(timeout: 20))
        waitForTheCamera(app)
        viewfinder(app).tap()
        XCTAssertTrue(app.buttons["Lock Focus and Exposure"].appears(timeout: 10))
        quickControl(app, "Exposure")
        XCTAssertTrue(app.sliders["Exposure"].appears(timeout: 10))
        try audit(app)
    }

    @MainActor
    func testFastShutterSettingPassesAudits() throws {
        for arguments in [[String](), Self.largestTextSize] {
            let app = launch("aids", extraArguments: arguments)
            openSettings(app)
            // Scrolled inside the list: with the row's note (3.16) the row can start below the
            // fold of the iPad popover, where a swipe over the window doesn't reach.
            let row = settingsListElement(app, "settings.fastShutter")
            XCTAssertTrue(row.label.hasPrefix("Fast Shutter"), row.label)
            row.tap()
            let freeze = app.buttons["Freeze Motion (1/500 s)"]
            XCTAssertTrue(freeze.appears(timeout: 10))
            try audit(app, checksDynamicType: !arguments.isEmpty, checksContrast: !isPad)
            freeze.tap()
            XCTAssertTrue(freeze.isSelected)
            app.terminate()
        }
    }

    // MARK: - Drive, warnings (issues #39, #44, #46)

    /// The drive strip's word of that name (docs/design/BUILD-SPEC.md, 3.5): the lowest button
    /// with the label, since the status line may show the selected mode's name too, scrolled
    /// into view at the largest text sizes, and, where the strip's row scrolls sideways (a
    /// 402-point iPhone, with 8 points between the words: issue #169), scrolled wholly into the
    /// row, because a tap goes to the middle of the word's frame.
    @MainActor
    func driveStripWord(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", name))
        XCTAssertTrue(matches.firstMatch.appears(timeout: 20), name)
        var swipes = 0
        while swipes < 6 {
            let lowest = matches.allElementsBoundByIndex.max { $0.frame.minY < $1.frame.minY }
            if let lowest, lowest.isHittable { return scrolledIntoTheStrip(app, lowest) }
            app.asHeld.swipeUp()
            swipes += 1
        }
        return matches.firstMatch
    }

    /// The word, after the strip's sideways row is scrolled until the word is wholly in it; the
    /// word itself when the row doesn't scroll.
    @MainActor
    func scrolledIntoTheStrip(_ app: XCUIApplication, _ word: XCUIElement) -> XCUIElement {
        guard word.appears(timeout: 20) else { return word }
        let row = app.scrollViews["driveStripScroll"]
        guard row.exists else { return word }
        var swipes = 0
        while swipes < 4 {
            let frame = word.frame, visible = row.frame
            if frame.minX >= visible.minX - 1, frame.maxX <= visible.maxX + 1 { break }
            if frame.maxX > visible.maxX { row.swipeLeft() } else { row.swipeRight() }
            swipes += 1
        }
        return word
    }

    /// Chooses a drive mode on the drive strip, which replaced the quick-controls tray's Drive
    /// menu: "Interval Shooting" selects Interval and opens its settings from the selected word;
    /// "Timer: 10s" selects Timer and its 10-second delay; any other name is the strip's word.
    @MainActor
    func chooseDrive(_ app: XCUIApplication, _ option: String) {
        let selected = { (word: String) in
            app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", word)).firstMatch
        }
        switch option {
        case "Interval Shooting":
            driveStripWord(app, "Interval").tap()
            XCTAssertTrue(selected("Interval").appears(timeout: 5))
            driveStripWord(app, "Interval").tap()
        case "Timer: 10s":
            driveStripWord(app, "Timer").tap()
            XCTAssertTrue(selected("Timer").appears(timeout: 5))
            driveStripWord(app, "Timer").tap()
            // The selected Timer opens the Self-Timer sheet (issue #225): choose, then Done.
            let ten = app.buttons["10 seconds"].firstMatch
            XCTAssertTrue(ten.appears(timeout: 5))
            ten.tap()
            let sheet = app.navigationBars["Self-Timer"]
            if sheet.exists {
                sheet.buttons["Done"].tap()
                XCTAssertTrue(sheet.waitForNonExistence(timeout: 5), "the Self-Timer sheet didn't close")
            }
        default:
            driveStripWord(app, option).tap()
            XCTAssertTrue(selected(option).appears(timeout: 5), option)
        }
    }

    /// The Astro switch at the head of Interval Shooting (issue #214, docs/design/release-1.1.md,
    /// section 45), once it exists.
    @MainActor
    func astroSwitch(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let row = app.descendants(matching: .any)["IntervalAstroSwitch"].firstMatch
        XCTAssertTrue(row.appears(timeout: 10), "the Astro switch", file: file, line: line)
        return row
    }

    /// Whether the Astro switch is on.
    @MainActor
    func isOn(_ row: XCUIElement) -> Bool {
        let inner = row.switches.firstMatch
        return ((inner.exists ? inner.value : row.value) as? String) == "1"
    }

    /// Turns the astro helper on from Interval Shooting's Astro switch (issue #214), which
    /// replaced the drive strip's Astro word: selects Interval, opens its sheet, turns the switch
    /// on and, unless `closesSheet` is `false`, closes the sheet with Done. The strip then shows
    /// Interval selected, and the card is Astro's.
    @MainActor
    func turnOnAstro(
        _ app: XCUIApplication, closesSheet: Bool = true, file: StaticString = #filePath, line: UInt = #line
    ) {
        let interval = driveStripWord(app, "Interval")
        if interval.isSelected {
            // Selected already: choosing it again opens its sheet.
            interval.tap()
        } else {
            chooseDrive(app, "Interval Shooting")
        }
        let row = astroSwitch(app, file: file, line: line)
        if !isOn(row) {
            flipSwitch(row)
            // At the accessibility text sizes the switch and its explanation are one element, the
            // switch at its top trailing corner, beside the name's first line: a tap in the
            // element's middle misses it. The tap is placed in points from that corner, 40 in and
            // 36 down, which is on the switch whether the element's frame is the row's or its
            // content's (on iPad the row is wider, so a fraction of its width missed).
            if !waitUntil(timeout: .seconds(2), { self.isOn(row) }) {
                let width = row.frame.width
                row.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: width - 40, dy: 36)).tap()
            }
        }
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { self.isOn(row) }, "the Astro switch is on", file: file, line: line)
        guard closesSheet else { return }
        let done = app.buttons["Done"]
        var swipes = 0
        while !(done.exists && done.isHittable) && swipes < 8 {
            app.asHeld.swipeUp()
            swipes += 1
        }
        done.tap()
        XCTAssertTrue(
            element(app, containing: "Astro frames").appears(timeout: 10), "the Astro card", file: file, line: line)
    }

    /// Interval shooting from the drive strip, in full auto (manual controls off): its sheet, the
    /// Interval card, the shutter starting and stopping the series, and the dimmed screen.
    @MainActor
    func testIntervalShootingFromTheDriveMenuInFullAuto() throws {
        let app = launch("noRAW")
        chooseDrive(app, "Interval Shooting")
        let start = app.buttons["Start"]
        XCTAssertTrue(start.appears(timeout: 10))
        XCTAssertTrue(element(app, containing: "Each photo is taken in full auto").exists)
        // As for the other form screens at the default size, the iOS 27.2 Simulator reports form
        // text as "partially unsupported" Dynamic Type; the form is audited at the largest size
        // in testIntervalSheetAtTheLargestTextSizeAndRightToLeft.
        try audit(app, checksDynamicType: false)
        let done = app.buttons["Done"]
        for _ in 0..<8 where !done.exists || !done.isHittable {
            app.collectionViews.firstMatch.swipeUp()
        }
        done.tap()
        XCTAssertTrue(app.buttons["Interval Settings"].appears(timeout: 5))
        let shutter = app.buttons["Take Photo"]
        XCTAssertEqual(shutter.value as? String, "Interval shooting. Press to start the series.")
        shutter.tap()
        XCTAssertTrue(element(app, containing: "photos taken").appears(timeout: 20))
        let brighten = app.buttons["Brighten Screen"]
        XCTAssertTrue(brighten.appears(timeout: 10))
        brighten.tap()
        XCTAssertFalse(brighten.appears(timeout: 2))
        XCTAssertEqual(shutter.value as? String, "Interval series running. Press to stop.")
        try audit(app)
        shutter.tap()
        XCTAssertFalse(element(app, containing: "photos taken").appears(timeout: 5))
    }

    @MainActor
    func testIntervalSheetAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("noRAW", extraArguments: arguments)
            chooseDrive(app, "Interval Shooting")
            // Start may be below the window at the largest text size (issue #213's rows).
            XCTAssertTrue(app.navigationBars["Interval Shooting"].appears(timeout: 10))
            // Right to left is at the default size, where the Simulator reports form text as
            // "partially unsupported" Dynamic Type (see testIntervalShootingFromTheDriveMenuInFullAuto).
            try audit(app, checksDynamicType: arguments == Self.largestTextSize)
            app.terminate()
        }
    }

    @MainActor
    func testSelfTimerCountsDownAndCanBeCancelled() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        chooseDrive(app, "Timer: 10s")
        let shutter = app.buttons["Take Photo"]
        shutter.tap()
        let cancel = app.buttons["Cancel Timer"]
        XCTAssertTrue(cancel.appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Photo in").exists)
        XCTAssertEqual(shutter.value as? String, "Counting down. Press to cancel.")
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["Last Photo"].exists)
        // Counting down again takes the photo at zero. The audit runs in this countdown: its
        // photo is checked after it, whether the audit outlasts the ten seconds or not.
        shutter.tap()
        XCTAssertTrue(cancel.appears(timeout: 5))
        try audit(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved and signed.", timeout: 20))
        // Single goes back to single photos.
        driveStripWord(app, "Single").tap()
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label == %@ AND selected == YES", "Single")).firstMatch
                .appears(timeout: 5))
        XCTAssertEqual(shutter.value as? String, "")
    }

    @MainActor
    func testSelfTimerAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("noRAW", extraArguments: arguments)
            chooseDrive(app, "Timer: 10s")
            app.buttons["Take Photo"].tap()
            XCTAssertTrue(app.buttons["Cancel Timer"].appears(timeout: 5))
            if arguments == Self.largestTextSize {
                try auditScrollingScreen(app)
            } else {
                try audit(app)
            }
            app.terminate()
        }
    }

    @MainActor
    func testBurstRunsUntilStoppedAndSavesEachFrame() throws {
        // Photos taken at 0.4 seconds each, so the burst runs long enough to see and stop: with
        // saves behind the camera, a burst no longer waits for each save.
        let app = launch("burst", extraArguments: Self.signingOn)
        chooseDrive(app, "Burst")
        let shutter = app.buttons["Take Photo"]
        // Start Burst runs a burst without holding (docs/design/BURST.md); a tap takes one photo.
        app.buttons["Start Burst"].tap()
        let stop = app.buttons["Stop Burst"]
        XCTAssertTrue(stop.appears(timeout: 5))
        XCTAssertTrue(element(app, containing: "Photos taken").exists)
        XCTAssertEqual(shutter.value as? String, "Taking a burst. Press to stop.")
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 10))
        XCTAssertTrue(lastPhoto(app, says: "photos saved and signed.", timeout: 15))
        // Start Burst again, and the shutter stops it.
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.appears(timeout: 15))
        start.tap()
        XCTAssertTrue(stop.appears(timeout: 5))
        shutter.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 10))
        // The running burst is audited in a third, which may end on its own at 50 photos while
        // the audit runs.
        XCTAssertTrue(start.appears(timeout: 15))
        start.tap()
        XCTAssertTrue(stop.appears(timeout: 5))
        try audit(app)
        XCTAssertTrue(stop.waitForNonExistence(timeout: 60), "the burst didn't end at 50 photos")
    }

    @MainActor
    func testStorageAndBatteryWarnings() throws {
        let cases: [(String, String, String)] = [
            ("lowStorage", "Storage Low", "Photos that still fit on this device: about 15."),
            ("fullStorage", "Storage Full", "The next photo won't fit."),
            ("lowBattery", "Battery Low", "Battery at 2%. Charge the device soon"),
            ("lowBatteryLowPower", "Battery Low", "Low Power Mode is on."),
        ]
        for (status, title, explanation) in cases {
            let app = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", status])
            let chip = app.buttons["Warning. \(title)"]
            XCTAssertTrue(chip.appears(timeout: 10), status)
            XCTAssertTrue((chip.value as? String)?.contains(explanation) == true, status)
            try audit(app)
            app.terminate()
        }
    }

    @MainActor
    func testWarningsAtTheLargestTextSizeAndRightToLeft() throws {
        for arguments in [Self.largestTextSize, Self.rightToLeft] {
            let app = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", "lowStorage"] + arguments)
            XCTAssertTrue(app.buttons["Warning. Storage Low"].appears(timeout: 10))
            if arguments == Self.largestTextSize {
                try auditScrollingScreen(app)
            } else {
                try audit(app)
            }
            app.terminate()
        }
    }

    // MARK: - Last photo and its details (issues #36, #53)

    /// Closes the Last Photo viewer with Close and waits until its photo is gone. The camera's
    /// buttons are there under the closing viewer, and a tap on one while it closes found the
    /// viewer as an interrupting alert (issue #157).
    @MainActor
    func closeTheViewer(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let close = app.buttons["Close"]
        XCTAssertTrue(close.appears(timeout: 5), file: file, line: line)
        close.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["ViewerPhoto"].waitForNonExistence(timeout: 10), "the viewer didn't close",
            file: file, line: line)
    }

    /// Takes a photo and opens its details from the Last Photo viewer (docs/design/BUILD-SPEC.md,
    /// 3.14): a tap on the thumbnail opens the viewer, whose Photo Details opens the sheet.
    @MainActor
    func openPhotoDetails(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 10), file: file, line: line)
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved"), file: file, line: line)
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.appears(timeout: 5), file: file, line: line)
        thumbnail.tap()
        let details = app.buttons["Photo Details"]
        XCTAssertTrue(details.appears(timeout: 15), file: file, line: line)
        XCTAssertTrue(app.buttons["Open in Photos"].exists, file: file, line: line)
        details.tap()
        XCTAssertTrue(app.navigationBars["What's in This Photo"].appears(timeout: 5), file: file, line: line)
    }

    /// Swipes up in a list until the element exists, at most eight times.
    @MainActor
    private func scrollUntilExists(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        for _ in 0..<8 where !element.exists { app.asHeld.swipeUp() }
        return element.exists
    }

    @MainActor
    func testLastPhotoDetailsListWhatWasSaved() throws {
        let app = launch("allow", extraArguments: Self.signingOn)
        continuePastFirstRun(app)
        openPhotoDetails(app)
        XCTAssertTrue(element(app, containing: "RAW (DNG)").appears(timeout: 5))
        // The summary's signature row (issue #118) says "Signed"; "Saved and signed." is the
        // camera's message after the photo, which the summary no longer repeats.
        XCTAssertEqual(summaryRow(app, "signature").label, "Signed")
        // The RAW clipping the simulated camera reports (SimulatedCaptureBackend.placeholderClipping).
        XCTAssertTrue(scrollUntilExists(app, element(app, containing: "0.4% of photosites")))
        XCTAssertTrue(scrollUntilExists(app, element(app, containing: "0.1% of photosites")))
        XCTAssertTrue(scrollUntilExists(app, app.staticTexts["Files"]))
        // As for the format sheet (testFormatChipExplainsTheFormat): the list's system section
        // headers are reported as "partially unsupported" at the default size; the same list is
        // audited in full at the largest size in testDetailsLargestText (PhotoDetailsUITests).
        try audit(app, afterScrolling: true, checksDynamicType: false)
        // First launch: every optional detail is left out, each with its reason.
        XCTAssertTrue(scrollUntilExists(app, element(app, containing: "Off in Settings")))
        try audit(app, afterScrolling: true, checksDynamicType: false)
        // Done returns to the viewer, and Close to the camera.
        app.buttons["Done"].tap()
        closeTheViewer(app)
        XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 5))
    }

    /// Each frame of a bracket is its own page of the Last Photo viewer (decision V12), and Photo
    /// Details opens on the frame shown, with the Photo row for the bracket's frames.
    @MainActor
    func testBracketDetailsChooseEachFrame() throws {
        let app = launch("manual", extraArguments: Self.signingOn + Self.manualOn)
        // Bracket on the drive strip (docs/design/BRACKETING.md); Manual Tools no longer has it.
        let bracket = app.buttons.matching(NSPredicate(format: "label == %@", "Bracket")).firstMatch
        XCTAssertTrue(bracket.appears(timeout: 20))
        bracket.tap()
        XCTAssertTrue(app.buttons["Bracket Settings"].appears(timeout: 5))
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "photos saved and signed.", timeout: 30))
        app.buttons["Last Photo"].tap()
        let photo = app.descendants(matching: .any)["ViewerPhoto"]
        XCTAssertTrue(photo.appears(timeout: 10))
        // The label adds the frame's chip (docs/design/BRACKETING.md, section 4).
        XCTAssertTrue(photo.label.hasPrefix("Photo 3 of 3. Exposure bracket, frame 3 of 3"), photo.label)
        photo.swipeRight()
        XCTAssertTrue(XCTWaiter().wait(
            for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "label BEGINSWITH 'Photo 2 of 3.'"), object: photo)],
            timeout: 5) == .completed)
        let details = app.buttons["Photo Details"]
        // As for the last photo's context menu: on the CI runner Photo Details took longer than
        // 5 seconds to appear.
        XCTAssertTrue(details.appears(timeout: 15))
        details.tap()
        XCTAssertTrue(app.navigationBars["What's in This Photo"].appears(timeout: 5))
        // The sheet opens on the frame shown, and its Photo row steps through the bracket's
        // frames (docs/design/BRACKETING.md, section 4, figure `bracket-details`).
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Photo, '")).firstMatch
        XCTAssertTrue(picker.appears(timeout: 5))
        XCTAssertTrue(picker.label.contains("Photo 2 of 3"), picker.label)
        XCTAssertTrue(element(app, containing: "This Frame").exists)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    /// Tapping the thumbnail opens the Last Photo viewer, not another app (BUILD-SPEC.md,
    /// 3.14); the viewer's Open in Photos opens the Photos app (issue #36).
    @MainActor
    func testTappingTheLastPhotoOpensTheViewer() throws {
        let app = launch("allow", extraArguments: Self.signingOn)
        continuePastFirstRun(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved and signed."))
        app.buttons["Last Photo"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["ViewerPhoto"].appears(timeout: 10))
        XCTAssertEqual(app.state, .runningForeground)
        app.buttons["Open in Photos"].tap()
        let photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        XCTAssertTrue(photos.wait(for: .runningForeground, timeout: 15))
        app.activate()
    }
}
