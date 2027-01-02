import XCTest

/// Polls a condition until it holds or the time runs out, and says whether it held.
///
/// The deadline is on `ContinuousClock`, the monotonic clock, so a change to the simulator's or
/// test device's time can't cut a wait short or stretch it (issue #124). The condition is checked
/// first, then after each pause, and once more when the time is up. The pause is
/// `Thread.sleep`, not an `XCTWaiter` predicate: a predicate that queries the app from inside the
/// waiter stalled the test runner on CI (``NopeAppUITests/rotate(_:to:file:line:)``).
///
/// ```swift
/// let closed = waitUntil(timeout: .seconds(5)) { !card.exists }
/// XCTAssertTrue(closed)
/// ```
///
/// - Parameters:
///   - timeout: The longest wait.
///   - poll: The pause between checks; 0.2 seconds by default.
///   - condition: The condition, checked on the main actor. It may keep state between checks,
///     such as the last frame it read.
/// - Returns: Whether the condition held before the time ran out.
@MainActor
@discardableResult
func waitUntil(timeout: Duration, poll: Duration = .milliseconds(200), _ condition: () -> Bool) -> Bool {
    let deadline = ContinuousClock.now + timeout
    while !condition() {
        guard ContinuousClock.now < deadline else { return false }
        // Fixed wait: the pause between two checks of a condition; this is the wait every condition uses.
        Thread.sleep(forTimeInterval: poll.timeInterval)
    }
    return true
}

/// Waits until a reading holds still: until two readings `interval` apart are equal, or the time
/// runs out. Use it where a test used to sleep for an animation or a layout pass to end (issue
/// #334): it returns as soon as the reading stops changing, and waits no longer than the sleep did
/// when `timeout` is that sleep's length.
///
/// ```swift
/// waitUntilUnchanged(timeout: .seconds(2)) { layoutFrames(app) }
/// ```
///
/// - Parameters:
///   - timeout: The longest wait.
///   - interval: The time between two readings that must be equal; 0.3 seconds by default.
///   - read: Takes the reading, on the main actor: frames, a value or a screenshot.
/// - Returns: Whether the reading held still before the time ran out.
@MainActor
@discardableResult
func waitUntilUnchanged<Reading: Equatable>(
    timeout: Duration, interval: Duration = .milliseconds(300), _ read: () -> Reading
) -> Bool {
    // The first check only takes a reading, so each comparison is of two readings an interval
    // apart.
    var last: Reading?
    return waitUntil(timeout: timeout, poll: interval) {
        let now = read()
        defer { last = now }
        return now == last
    }
}

/// The frames of every element of the app, read in one snapshot, in tree order; `nil` when the
/// snapshot fails. Two equal readings mean nothing moved, appeared or went away between them.
///
/// - Parameter app: The app.
/// - Returns: The frames, or `nil`.
@MainActor
func layoutFrames(_ app: XCUIApplication) -> [CGRect]? {
    guard let snapshot = try? app.snapshot() else { return nil }
    var frames: [CGRect] = []
    func collect(_ element: any XCUIElementSnapshot) {
        frames.append(element.frame)
        element.children.forEach(collect)
    }
    collect(snapshot)
    return frames
}

/// Waits until the app's layout holds still (``waitUntilUnchanged(timeout:interval:_:)`` over
/// ``layoutFrames(_:)``): after a turn of the device, a tap that opens or closes a panel, or
/// before an audit, instead of a fixed sleep (issue #334).
///
/// - Parameters:
///   - app: The app.
///   - timeout: The longest wait: the length of the sleep it replaces.
/// - Returns: Whether the layout held still before the time ran out.
@MainActor
@discardableResult
func waitForStillLayout(_ app: XCUIApplication, timeout: Duration) -> Bool {
    waitUntilUnchanged(timeout: timeout) { layoutFrames(app) }
}

extension Duration {
    /// The duration in seconds, for `Thread.sleep(forTimeInterval:)` and the test log.
    var timeInterval: TimeInterval {
        let parts = components
        // `attoseconds` counts 10^-18 seconds.
        return TimeInterval(parts.seconds) + TimeInterval(parts.attoseconds) / 1e18
    }
}

extension XCUIDevice {
    /// Sets the orientation a test needs again when the device no longer reports it, and says
    /// whether it had changed. A real iPhone reports its own turns while a test runs (picked up
    /// to unlock it, put down on its side), and the camera turns its overlay with them
    /// (`DeviceOrientation`), so a portrait test would audit the sideways layout, whose turned
    /// text the audit measures unturned (docs/TESTING.md, item 52 of the 1.1 bug list). A
    /// Simulator turns only when a test turns it.
    ///
    /// Only a turn to another side counts: a device lying face up or face down, or one whose
    /// orientation is unknown, keeps its layout and is left alone.
    ///
    /// - Parameter wanted: The orientation the test needs.
    /// - Returns: Whether the orientation had changed and was set again.
    @MainActor
    @discardableResult
    func restore(_ wanted: UIDeviceOrientation) -> Bool {
        let found = orientation
        guard found.isLandscape || found.isPortrait, found != wanted else { return false }
        NSLog("Device orientation is %ld, the test needs %ld: setting it again", found.rawValue, wanted.rawValue)
        orientation = wanted
        // The layout turns back: until it holds still, at most the second this used to sleep.
        waitForStillLayout(XCUIApplication(), timeout: .seconds(1))
        return true
    }
}

extension XCUIElement {
    /// Waits until the element exists, and says whether it did: the UI tests' wait in place of
    /// `waitForExistence(timeout:)`, with the same timeout (issue #157; docs/TESTING.md, "Shorter
    /// UI test shards").
    ///
    /// It checks `exists` at once and returns when the element is already there; otherwise it
    /// polls every 0.2 seconds against a deadline on the monotonic clock
    /// (``waitUntil(timeout:poll:_:)``). In the 1.0.0 release run 96% of the 5,861
    /// `waitForExistence(timeout:)` calls found the element at XCTest's first check, about a
    /// second after the wait started; this returns as soon as the element is there. Waits for an
    /// element to go away keep `waitForNonExistence(timeout:)`, and an element that can go away by
    /// itself is tapped with ``XCTestCase/tapIfStillThere(_:)``.
    ///
    /// - Parameter timeout: The longest wait, in seconds.
    /// - Returns: Whether the element exists before the time runs out.
    @MainActor
    @discardableResult
    func appears(timeout: TimeInterval) -> Bool {
        if exists { return true }
        return waitUntil(timeout: .milliseconds(Int((timeout * 1000).rounded()))) { exists }
    }
}

extension XCUIApplication {
    /// The button that goes back from a pushed page, the system's or Night Mode's own.
    ///
    /// It is looked for on the whole screen, not in the navigation bar: on the closed iPhone Duo
    /// iOS draws a page's bar buttons in a strip at the screen's right edge, outside the bar
    /// (docs/TESTING.md).
    @MainActor
    var backButton: XCUIElement { buttons["BackButton"].firstMatch }

    /// What presses and swipes at a place on the screen start from: the app, or on an iPhone Duo its
    /// window. The app's frame stays upright while the open one is held like a book (669 x 951 points
    /// for a window of 951 x 669), so a press measured from the app landed elsewhere and a swipe
    /// scrolled nothing (iOS 27.2 Simulator).
    @MainActor
    var asHeld: XCUIElement { XCUIScreen.screens.count > 1 ? windows.firstMatch : self }

    /// Whether this is an open iPhone Duo held like a book, whose rows are as wide as an iPad's.
    @MainActor
    var isOnTheOpenDuoLikeABook: Bool {
        let size = windows.firstMatch.frame.size
        return XCUIScreen.screens.count > 1 && size.width > size.height
    }
}

/// Helpers shared by the UI test classes for the slower CI runner (docs/TESTING.md, "UI test
/// shards").
extension XCUIApplication {
    /// The domain and code of the error an accessibility audit throws when it can't finish within
    /// XCTest's time limit ("Audit failed to complete in time").
    private static let auditErrorDomain = "com.apple.xcode.xctest.accessibilityAudit"
    private static let auditTimedOutCode = -56

    /// Every audit type XCTest defines, one each, for the audits run one type at a time.
    ///
    /// `XCUIAccessibilityAuditType.all` is every bit set (`~0` in XCUIAccessibilityAuditTypes.h),
    /// not the defined types. When these were taken from its bits, the audits ran for undefined
    /// types too: in CI (run 49976211729, an iPad shard) the audit of bit 4, which names no type,
    /// ran past XCTest's time limit after the four defined types before it had passed, and the
    /// test failed with "Audit failed to complete in time". The list is the header's for iOS
    /// (the action and parent-child types are macOS only).
    static let singleAuditTypes: [XCUIAccessibilityAuditType] = [
        .contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .dynamicType, .textClipped, .trait,
    ]

    /// Runs the accessibility audit of the given types and judges each issue it reports: an
    /// issue the handler doesn't ignore fails the test, as with `performAccessibilityAudit(for:_:)`.
    ///
    /// XCTest gives an audit a fixed time and offers no way to set it. On the CI runner a full
    /// audit of a long screen at the largest text size sometimes didn't finish in that time, and
    /// an unfinished audit reports nothing. Then the same checks run again as one smaller audit per
    /// type, each within the limit, so every check still runs; any other error is thrown.
    ///
    /// Issues are judged after the audit, not inside its handler, because querying the app from
    /// inside the handler can make the audit time out. Before the handler sees a contrast issue,
    /// the element's contrast is measured from a screenshot, and the issue is set aside when the
    /// measured ratio is 7:1 or more, or 4.5:1 or more in Night Mode's red
    /// (``isSetAsideByMeasuredContrast(_:)``; docs/TESTING.md, "Contrast findings set aside by
    /// measurement"). Every other issue reaches the handler.
    ///
    /// When an issue's element is gone by the time the audit ends, the screen is audited once
    /// more after it settles, and the second audit's issues are judged instead.
    ///
    /// - Parameters:
    ///   - types: The audit types.
    ///   - file: The file a failure is reported in.
    ///   - line: The line a failure is reported at.
    ///   - reported: Given every issue of the audit that is judged, before any is set aside by
    ///     measurement, for a test that keeps evidence of what the audit reported.
    ///   - handler: Returns `true` to ignore an issue, as for `performAccessibilityAudit`.
    @MainActor
    func performCompleteAccessibilityAudit(
        for types: XCUIAccessibilityAuditType = .all, file: StaticString = #filePath, line: UInt = #line,
        reported reportedIssues: (([XCUIAccessibilityAuditIssue]) -> Void)? = nil,
        _ handler: @escaping (XCUIAccessibilityAuditIssue) throws -> Bool
    ) throws {
        // One complete audit: every issue it reports, without judging them.
        func audited() throws -> [XCUIAccessibilityAuditIssue] {
            var reported: [XCUIAccessibilityAuditIssue] = []
            let collect = { (issue: XCUIAccessibilityAuditIssue) -> Bool in
                reported.append(issue)
                return true
            }
            // Timed on the monotonic clock, as every wait in the UI tests is (issue #124).
            let clock = ContinuousClock()
            let started = clock.now
            do {
                try performAccessibilityAudit(for: types, collect)
            } catch let error as NSError
                where error.domain == Self.auditErrorDomain && error.code == Self.auditTimedOutCode {
                // The test log says which check was slow: XCTest's error doesn't.
                NSLog("Audit of types %llu didn't finish in %.1f s; running one audit per type", types.rawValue, (clock.now - started).timeInterval)
                // The audits per type report every issue again.
                reported.removeAll()
                for type in Self.singleAuditTypes where types.contains(type) {
                    let typeStarted = clock.now
                    do {
                        try performAccessibilityAudit(for: type, collect)
                    } catch {
                        NSLog("Audit of type %llu alone failed after %.1f s", type.rawValue, (clock.now - typeStarted).timeInterval)
                        throw error
                    }
                    NSLog("Audit of type %llu alone took %.1f s", type.rawValue, (clock.now - typeStarted).timeInterval)
                }
            }
            return reported
        }
        var reported = try audited()
        // An issue whose element is already gone: the screen changed during the audit (on iPad
        // the Settings popover lays its rows out again after a scroll, issue #177), so its
        // findings can't be placed or named. The screen settles, up to three seconds, and is audited
        // once more, and that audit's issues are judged. An issue whose element is gone again is
        // judged as the rules judge such an element (``XCUIAccessibilityAuditIssue/currentElement``;
        // docs/TESTING.md, "Findings on an element that is gone").
        if reported.contains(where: { $0.element != nil && $0.currentElement == nil }) {
            NSLog("Audit: an issue's element is no longer on screen; auditing again after the screen settles")
            waitForStillLayout(self, timeout: .seconds(3))
            reported = try audited()
        }
        reportedIssues?(reported)
        for issue in reported {
            if isSetAsideByMeasuredContrast(issue) { continue }
            if try handler(issue) { continue }
            XCTFail(issue.failureDescription, file: file, line: line)
        }
    }

    /// Launches a new run of the app once the previous one has exited. On the CI runner,
    /// launching right after `terminate()` sometimes waited the whole minute XCTest allows for a
    /// process ID while the previous process was still going away.
    @MainActor
    func launchAfterThePreviousRunExits() {
        let previous = XCUIApplication()
        if previous.state != .notRunning {
            previous.terminate()
            _ = previous.wait(for: .notRunning, timeout: 30)
        }
        launch()
    }
}

extension XCUIAccessibilityAuditIssue {
    /// The issue's element as it is now, read in one query, or `nil` when the audit named no
    /// element or the element is no longer on screen.
    ///
    /// The audit's elements are bound to the accessibility element it found, and the screen can
    /// change before the issue is judged: on iPad the Settings popover lays its rows out again
    /// after a scroll (issue #177), and the row the audit named is replaced by a new one with
    /// the same text. Reading `label`, `frame`, `identifier` or `elementType` of such an element
    /// records a test failure ("Failed to get matching snapshot: No matches found for Descendant
    /// with identity binding to AX element"), even after `exists` answered true a moment earlier;
    /// `snapshot()` throws instead, and every attribute comes from the same reading. Every rule
    /// that judges an audit finding reads the element through this (docs/TESTING.md, "Findings on
    /// an element that is gone").
    @MainActor
    var currentElement: XCUIElementSnapshot? {
        guard let element, element.exists else { return nil }
        return try? element.snapshot()
    }

    /// The text a test failure gives for the issue: its description and the element's label,
    /// identifier and frame, or that the audit named no element, or that the element is no
    /// longer on screen. Safe to build for an element that is gone (``currentElement``).
    @MainActor
    var failureDescription: String {
        guard element != nil else { return "\(compactDescription): no element" }
        guard let current = currentElement else { return "\(compactDescription): an element no longer on screen" }
        return "\(compactDescription): \"\(current.label)\" (identifier \"\(current.identifier)\") at \(current.frame)"
    }
}

extension XCTestCase {
    /// Taps an element that can go away by itself, such as Cancel Timer when the countdown ends
    /// or Stop Burst when the burst reaches its last photo: the tap happens only while the
    /// element is still there and hittable, and its going away first is not a failure.
    ///
    /// `if element.exists { element.tap() }` leaves a gap between the two queries: `tap()` waits
    /// for the app to be idle and then looks the element up again, and when it has gone by then
    /// XCTest records "Failed to get matching snapshot: No matches found" (CI on pull request
    /// #89, `testTheCloseUpSwitchIsDisabledDuringTheCountdown`). Here only that failure, an
    /// element no longer found, is expected (`XCTExpectFailure`, not strict); any other failure
    /// in the tap is recorded as usual and fails the test. `continueAfterFailure` is true for the
    /// tap alone, so an expected failure doesn't stop the test, and is put back afterwards.
    ///
    /// Use it only where the element goes away on its own; a control that stays until it is
    /// tapped is tapped directly, so a missing one fails the test. The test checks the outcome
    /// it needs afterwards (the countdown or burst has ended either way).
    ///
    /// - Parameter element: The element to tap.
    @MainActor
    func tapIfStillThere(_ element: XCUIElement) {
        guard element.exists else { return }
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        options.issueMatcher = { issue in isElementGoneIssue(issue) }
        let continued = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = continued }
        XCTExpectFailure("The element went away by itself before the tap.", options: options) {
            guard element.isHittable else { return }
            element.tap()
        }
    }
}

/// Whether a recorded failure is XCTest not finding an element any more: the only failure
/// ``XCTestCase/tapIfStillThere(_:)`` expects.
///
/// - Parameter issue: The recorded failure.
/// - Returns: `true` for "Failed to get matching snapshot" and "No matches found".
func isElementGoneIssue(_ issue: XCTIssue) -> Bool {
    let text = issue.compactDescription
    return text.contains("Failed to get matching snapshot") || text.contains("No matches found")
}

/// Whether a change of the light or dark setting took as long as XCTest waits for one.
///
/// A healthy Simulator changes the setting in well under a tenth of a second. One that has
/// stopped passing the setting to running apps takes XCTest's two seconds each time, and a
/// screen that follows the system then keeps the old setting (docs/TESTING.md, "UI tests and
/// accessibility audits"). Booting the Simulator again ends it; `scripts/run-ui-test-shard.sh`
/// does that for a Simulator that was already booted.
@MainActor
enum StuckAppearance {
    /// The time from which a change counts as having run into XCTest's limit.
    static let limit = Duration.milliseconds(1900)

    /// Whether a change in this test run took that long.
    static var wasSeen = false

    /// A note for a failed appearance assertion, or nothing.
    static var note: String {
        wasSeen
            ? " (a change of the light or dark setting took 2 seconds, XCTest's limit: this Simulator may no longer pass"
                + " the setting to running apps; boot it again)"
            : ""
    }
}
