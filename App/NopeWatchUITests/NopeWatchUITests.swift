import XCTest

/// UI tests of the Apple Watch app (issue #63) on the watch Simulator, with accessibility audits
/// for every state. The phone is simulated (`-NopeSimulatedPhone <scenario>`, Debug builds only),
/// because a UI test can't drive a paired iPhone.
final class NopeWatchUITests: XCTestCase {
    /// The launch arguments for the largest text size. How a watch test sets a text size, and why
    /// this way, is in docs/TESTING.md, "The watch tests at the largest text size" (issue #198).
    static let largestTextSize = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    /// The text size the app reports, in Debug builds, when the largest size is applied
    /// (`DynamicTypeSize.accessibility5`).
    static let largestTextSizeName = "accessibility5"

    override func setUp() {
        continueAfterFailure = false
    }

    /// Launches the watch app with a simulated phone.
    ///
    /// - Parameters:
    ///   - scenario: The simulated phone's scenario.
    ///   - extraArguments: More launch arguments.
    /// - Returns: The running app.
    @MainActor
    func launch(_ scenario: String, extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeSimulatedPhone", scenario] + extraArguments
        app.launch()
        return app
    }

    /// Launches the watch app at the largest text size, and first proves that the size is
    /// applied (docs/design/release-1.1.md, 26.8): the status line is taller than in a launch at
    /// the default size made just before, measured, and the app reports the largest size. A
    /// launch in which the size wasn't applied fails here, rather than passing quietly.
    ///
    /// - Parameters:
    ///   - scenario: The simulated phone's scenario.
    ///   - status: The status line's words once the phone has answered.
    ///   - extraArguments: More launch arguments.
    /// - Returns: The running app, at the largest text size.
    @MainActor
    func launchAtTheLargestTextSize(_ scenario: String, status words: String, extraArguments: [String] = []) -> XCUIApplication {
        let standard = launch(scenario, extraArguments: extraArguments)
        XCTAssertTrue(status(in: standard).waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(status(in: standard), words), status(in: standard).label)
        let defaultHeight = status(in: standard).frame.height
        standard.terminate()

        let app = launch(scenario, extraArguments: extraArguments + Self.largestTextSize)
        XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(status(in: app), words), status(in: app).label)
        let screen = app.descendants(matching: .any)["WatchScreen"]
        XCTAssertTrue(screen.waitForExistence(timeout: 10))
        XCTAssertEqual(textSize(in: app), Self.largestTextSizeName, "the largest text size was not applied")
        XCTAssertGreaterThan(
            status(in: app).frame.height, defaultHeight,
            "the largest text size was not applied: the status line is \(status(in: app).frame.height) points tall, \(defaultHeight) at the default size")
        return app
    }

    /// The text size the app reports in Debug builds (the first part of the `WatchScreen`
    /// element's value), or `nil`.
    @MainActor
    func textSize(in app: XCUIApplication) -> String? {
        let screen = app.descendants(matching: .any)["WatchScreen"]
        guard screen.waitForExistence(timeout: 10), let value = screen.value as? String else { return nil }
        return value.components(separatedBy: ", ").first
    }

    /// Whether the app reports, in Debug builds, that its column fits the screen without
    /// scrolling (the second part of the `WatchScreen` element's value).
    @MainActor
    func columnFits(in app: XCUIApplication) -> Bool {
        let screen = app.descendants(matching: .any)["WatchScreen"]
        guard screen.waitForExistence(timeout: 10), let value = screen.value as? String else { return false }
        let parts = value.components(separatedBy: ", ")
        if parts.count > 1, parts[1] != "fits" { XCTContext.runActivity(named: "column: \(value)") { _ in } }
        return parts.count > 1 && parts[1] == "fits"
    }

    /// Runs every accessibility audit and fails with each issue's element, so a failure says
    /// what to fix.
    @MainActor
    func audit(_ app: XCUIApplication) throws {
        try app.performAccessibilityAudit { issue in
            XCTFail("\(issue.compactDescription): \(issue.element?.debugDescription ?? "no element")")
            return true
        }
    }

    /// The status line.
    @MainActor
    func status(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["WatchStatus"]
    }

    /// The last result: the chip in the bottom bar, or its row at the largest text sizes.
    @MainActor
    func lastResult(in app: XCUIApplication) -> XCUIElement {
        app.buttons["WatchResult"]
    }

    /// The main button: Take Photo or Start Burst.
    @MainActor
    func shutter(in app: XCUIApplication) -> XCUIElement {
        app.buttons["WatchShutter"]
    }

    /// Waits until an element's label matches, up to 10 seconds: the status and result change
    /// once the phone answers, so a label read once just after the element appears can still be
    /// the one before.
    ///
    /// - Parameters:
    ///   - element: The element.
    ///   - text: The text.
    ///   - format: The predicate on `label`; `label == %@` by default.
    /// - Returns: Whether the label matched in time.
    @MainActor
    func waitForLabel(_ element: XCUIElement, _ text: String, format: String = "label == %@") -> Bool {
        let predicate = NSPredicate(format: format, text)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: 10)
            == .completed
    }

    /// Checks that the last result's chip shows its words whole, not cut short (the owner's
    /// decision of 2026-11-30). Debug builds measure the chip and report "measuring" until each
    /// width is measured for the words shown; this waits up to 10 seconds for the measurement,
    /// then requires "whole" (issue #316).
    ///
    /// - Parameters:
    ///   - app: The running app.
    ///   - context: Words to put before the failure message, such as the scenario.
    @MainActor
    func expectChipWhole(in app: XCUIApplication, _ context: String = "") {
        let chip = lastResult(in: app)
        let measured = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", "measuring"), object: chip)
        XCTAssertEqual(XCTWaiter().wait(for: [measured], timeout: 10), .completed, "\(context)the chip wasn't measured")
        let value = chip.value as? String
        if value != "whole" {
            // What the screen showed when the chip reported a fit other than whole, to tell a
            // chip drawn cut from one drawn whole (CI run 50742325904). Added before the
            // assertion, which ends the test (continueAfterFailure is false).
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "chip-\(value ?? "no value")"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertEqual(value, "whole", "\(context)the chip's words are cut short")
    }

    /// Waits until the last result shows a photo's result under a minute old, and checks its
    /// VoiceOver name: "Last photo, just now, Saved and signed" (strings 252 and 164).
    ///
    /// - Parameters:
    ///   - words: The result's words.
    ///   - app: The running app.
    @MainActor
    func expectLastPhoto(_ words: String, in app: XCUIApplication) {
        XCTAssertTrue(lastResult(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(lastResult(in: app), "Last photo, just now, \(words)"), lastResult(in: app).label)
    }

    @MainActor
    func testTheShutterTakesASignedPhoto() throws {
        let app = launch("ready")
        XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(status(in: app), "Camera ready"), status(in: app).label)
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        XCTAssertEqual(shutter(in: app).label, "Take Photo")
        shutter(in: app).tap()
        expectLastPhoto("Saved and signed", in: app)
        // One status at a time: the result is the chip, never a second status line.
        XCTAssertEqual(status(in: app).label, "Camera ready")
        try audit(app)
    }

    @MainActor
    func testAnUnsignedPhotoIsAWarning() throws {
        let app = launch("notSigned")
        XCTAssertTrue(shutter(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        shutter(in: app).tap()
        expectLastPhoto("Saved, not signed", in: app)
        try audit(app)
    }

    @MainActor
    func testNothingIsTakenWhenThePhonesCameraIsNotAvailable() throws {
        let app = launch("notRunning")
        XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(status(in: app), "Camera not available"), status(in: app).label)
        XCTAssertFalse(shutter(in: app).isEnabled)
    }

    @MainActor
    func testDeclinedCameraAccessIsExplained() throws {
        let app = launch("permissionDenied")
        XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(status(in: app), "Camera access is off"), status(in: app).label)
    }

    @MainActor
    func testAPhoneThatCannotBeReachedIsShown() throws {
        let app = launch("unreachable")
        XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(status(in: app), "Can't reach your phone"), status(in: app).label)
        XCTAssertFalse(shutter(in: app).isEnabled)
    }

    @MainActor
    func testTheCountdownCanBeCancelled() throws {
        let app = launch("countdown")
        XCTAssertTrue(status(in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(status(in: app), "Photo in 10 seconds"), status(in: app).label)
        let cancel = app.buttons["WatchCancelTimer"]
        XCTAssertTrue(cancel.exists)
        cancel.tap()
        expectLastPhoto("Timer canceled. No photo taken.", in: app)
        XCTAssertTrue(shutter(in: app).waitForExistence(timeout: 10))
    }

    @MainActor
    func testTheDelayIsAPushedList() throws {
        let app = launch("ready")
        let delay = app.buttons["WatchDelay"]
        XCTAssertTrue(delay.waitForExistence(timeout: 10))
        XCTAssertEqual(delay.label, "Delay")
        XCTAssertEqual(delay.value as? String, "Off")
        delay.tap()
        let threeSeconds = app.buttons["3 seconds"]
        XCTAssertTrue(threeSeconds.waitForExistence(timeout: 10))
        try audit(app)
        threeSeconds.tap()
        XCTAssertTrue(app.buttons["WatchDelay"].waitForExistence(timeout: 10))
        let chosen = NSPredicate(format: "value == %@", "3 seconds")
        XCTAssertEqual(
            XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: chosen, object: app.buttons["WatchDelay"])], timeout: 10),
            .completed, String(describing: app.buttons["WatchDelay"].value))
    }

    @MainActor
    func testTheLargestTextSizePassesTheAudit() throws {
        let app = launchAtTheLargestTextSize("ready", status: "Camera ready")
        XCTAssertTrue(waitUntilEnabled(shutter(in: app)))
        shutter(in: app).tap()
        XCTAssertTrue(lastResult(in: app).waitForExistence(timeout: 10))
        try audit(app)
    }
}
