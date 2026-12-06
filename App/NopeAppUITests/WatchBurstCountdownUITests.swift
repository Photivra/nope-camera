import XCTest
import notify

/// UI tests for the phone's card during the delay before a burst the Apple Watch started
/// (issue #181): it says "Burst in 10s", not the self-timer's "Photo in 10s", with Cancel Timer.
/// `-NopeSimulatedWatchBurst <seconds>` sends the watch's Start Burst each time the test posts
/// the notification below (Debug only, `SimulatedWatchBurst`).
extension NopeAppUITests {
    /// The notification that sends the watch's Start Burst (`SimulatedWatchBurst`).
    private static let simulatedWatchBurst = "com.photivra.nope.debug.simulatedWatchBurst"

    /// The countdown's words on the card, while they show.
    @MainActor
    private func burstCountdownText(_ app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Burst in ")).firstMatch
    }

    /// Sends the watch's Start Burst once the camera is in Burst and waits for the countdown.
    @MainActor
    private func startWatchBurst(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons["Start Burst"].waitForExistence(timeout: 20), "not in Burst", file: file, line: line)
        notify_post(Self.simulatedWatchBurst)
        XCTAssertTrue(app.buttons["Cancel Timer"].waitForExistence(timeout: 5), "no countdown", file: file, line: line)
    }

    @MainActor
    func testAWatchBurstsDelayNamesTheBurstOnThePhone() throws {
        let app = launch("burst", extraArguments: ["-NopeSimulatedWatchBurst", "10"])
        chooseDrive(app, "Burst")
        startWatchBurst(app)
        let countdown = burstCountdownText(app)
        XCTAssertTrue(countdown.waitForExistence(timeout: 3))
        // VoiceOver reads the card's words: "Burst in", then the seconds left.
        XCTAssertNotNil(countdown.label.range(of: "^Burst in [0-9]+s$", options: .regularExpression), countdown.label)
        XCTAssertFalse(element(app, containing: "Photo in").exists, "the card names a photo")
        // Cancel Timer ends it before any photo, and the card is Burst's again.
        app.buttons["Cancel Timer"].tap()
        XCTAssertTrue(countdown.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Start Burst"].waitForExistence(timeout: 5))
        XCTAssertFalse(element(app, containing: "Photos taken").exists, "a burst started")
        // The audit runs in a second countdown; it can outlast the delay, so whatever runs after
        // it is stopped.
        startWatchBurst(app)
        try audit(app, checksDynamicType: false)
        if app.buttons["Cancel Timer"].exists {
            app.buttons["Cancel Timer"].tap()
        } else if app.buttons["Stop Burst"].exists {
            app.buttons["Stop Burst"].tap()
        }
    }
}
