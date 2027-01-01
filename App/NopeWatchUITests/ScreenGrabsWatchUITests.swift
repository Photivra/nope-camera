import XCTest

/// Pictures of the watch app's states without the layout checks. Only on a throwaway branch.
extension NopeWatchUITests {
    @MainActor
    func testGrabStates() {
        continueAfterFailure = true
        for state in Self.statesAtLaunch {
            let app = launch(state.scenario)
            XCTAssertTrue(waitForLabel(status(in: app), state.status), state.scenario)
            Thread.sleep(forTimeInterval: 1)
            attachScreenshot(of: app, named: state.figure)
            app.terminate()
        }
    }
}
