import AppIntentsTesting
import XCTest

/// Open Help and Open Quick Start run the way Siri and Shortcuts run them (issue #195): out of
/// process, through the system's App Intents runner, against the installed app, as
/// ``TakePhotoIntentUITests`` runs Take Photo. A UI test, because only the running app can show
/// that each action opens its screen. Neither is gated, so each runs with Assistant Access off.
/// Skipped in an unsigned build, which the runner refuses.
@available(iOS 27.0, *)
final class OpenHelpIntentsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Runs an action that returns nothing, retrying while the system hasn't indexed the
    /// just-installed app yet, and skipping the test when the runner refused an unsigned build.
    ///
    /// - Parameter name: The intent's type name.
    @MainActor
    static func run(_ name: String) async throws {
        let intent = TakePhotoIntentUITests.definitions.intents[name]
        var last: (any Error)?
        for _ in 0..<TakePhotoIntentUITests.attempts {
            do {
                _ = try await intent.makeIntent().run()
                return
            } catch let error as NSError where error.domain == "AppIntentsServicesMetadataErrorDomain" && error.code == 400 {
                last = error
                // Fixed wait: the pause before asking App Intents again after its metadata error; the error
                // is the only state, and it has no event to wait on.
                try? await Task.sleep(for: .seconds(2))
            } catch let error as NSError where error.domain == "AppIntentsServicesSecurityErrorDomain" && error.code == 803 {
                throw XCTSkip("The App Intents runner needs a signed build: \(error.localizedDescription)")
            }
        }
        throw last ?? CancellationError()
    }

    /// Opens the app on the camera screen with a simulated camera and Assistant Access off.
    ///
    /// - Returns: The app.
    @MainActor
    static func openCamera() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeSimulatedCamera", "noRAW", "-NopeSettings.assistantAccess", "NO"]
        if app.state != .notRunning {
            app.terminate()
            _ = app.wait(for: .notRunning, timeout: 30)
        }
        app.launch()
        XCTAssertTrue(app.buttons["Take Photo"].waitForExistence(timeout: 30))
        return app
    }

    @MainActor
    func testOpenHelpOpensHelpsHomePage() async throws {
        let app = Self.openCamera()
        try await Self.run("OpenHelpIntent")
        XCTAssertTrue(app.navigationBars["Help"].waitForExistence(timeout: 10), "Open Help didn't open Help")
    }

    @MainActor
    func testOpenQuickStartOpensTheGuide() async throws {
        let app = Self.openCamera()
        try await Self.run("OpenQuickStartIntent")
        XCTAssertTrue(app.descendants(matching: .any)["guide"].waitForExistence(timeout: 10), "Open Quick Start didn't open the guide")
    }

    /// Opens the camera and closes the app again, so the system starts it for the next action. The
    /// launch arguments don't reach that launch, so the stored settings and the Simulator's own
    /// state (no camera) apply.
    ///
    /// - Returns: The app, not running.
    @MainActor
    private static func closedApp() -> XCUIApplication {
        let app = openCamera()
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 30))
        return app
    }

    /// The system starts the app for the action, and Help opens on whichever camera screen shows.
    /// The request can arrive before or after that screen first appears; on the Simulator it
    /// arrived after, so this doesn't show the earlier order.
    @MainActor
    func testOpenHelpOpensHelpsHomePageWhenItStartsTheApp() async throws {
        let app = Self.closedApp()
        try await Self.run("OpenHelpIntent")
        XCTAssertTrue(app.navigationBars["Help"].waitForExistence(timeout: 30), "Open Help started the app without opening Help")
    }

    /// As ``testOpenHelpOpensHelpsHomePageWhenItStartsTheApp()``, for Quick Start.
    @MainActor
    func testOpenQuickStartOpensTheGuideWhenItStartsTheApp() async throws {
        let app = Self.closedApp()
        try await Self.run("OpenQuickStartIntent")
        XCTAssertTrue(
            app.descendants(matching: .any)["guide"].waitForExistence(timeout: 30), "Open Quick Start started the app without opening the guide")
    }
}
