import XCTest

/// UI tests for Help in the iPad menu bar: "Photivra Nope Camera Help" in the system's Help
/// menu, which Command-? opens (`docs/design/manual-1.1.md`, 6.1 row 7, decision M9, string R30;
/// docs/plans/1.1.0-final.md, 3.31, item 5). The command opens Help's home page in Settings from
/// the camera, and does nothing in the Lock Screen camera, which has no Help. iPhone has no menu
/// bar, so the tests run on iPad.
///
/// iPadOS keeps Command-? for its Help menu: in the iOS 27.2 iPad Simulator it opens the menu with
/// its search field, and a Command-? of the app's own was never given to the app's command.
extension NopeAppUITests {
    /// Command-? opens the Help menu with the app's Help command; choosing it opens Help's home
    /// page, and Back returns to the Settings list.
    @MainActor
    func testCommandQuestionMarkOpensHelp() throws {
        try XCTSkipUnless(isPad, "the menu bar is iPad's")
        let app = launch("manual")
        waitForTheShutter(app)
        let command = try XCTUnwrap(openHelpMenu(app), "Command-? didn't show the Help menu's command")
        command.tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5), "the Help menu's command didn't open Help")
        try audit(app)
        app.navigationBars["Help"].buttons["BackButton"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5), "Back from Help didn't return to Settings")
    }

    /// The Lock Screen camera offers no Help, so the Help menu's command, chosen there, opens
    /// nothing.
    @MainActor
    func testTheHelpMenuOpensNothingInTheLockScreenCamera() throws {
        try XCTSkipUnless(isPad, "the menu bar is iPad's")
        let app = launch("manual", extraArguments: ["-NopeSimulatedLockScreenCamera"])
        waitForTheShutter(app)
        let command = try XCTUnwrap(openHelpMenu(app), "Command-? didn't show the Help menu's command")
        command.tap()
        XCTAssertFalse(app.navigationBars["Help"].appears(timeout: 3), "Help opened in the Lock Screen camera")
        XCTAssertFalse(app.navigationBars["Settings"].exists)
    }

    /// How many times the Help menu's command is looked for after Command-?. The menu is drawn by
    /// another process than SpringBoard (a remote element in SpringBoard's tree), and a query for
    /// it can block for seconds on kAXErrorServerNotFound before answering, so the wait is counted
    /// in queries, not in seconds: a slow query doesn't use up the wait (item 46 of the 1.1 bug
    /// list). The command was there at the third query, 1.6 seconds after the key (iPad Air
    /// 11-inch (M4) Simulator, iOS 27.2).
    static let helpMenuQueries = 20

    /// Presses Command-? and waits for the Help menu's command, which is the only element that
    /// shows the menu is open: SpringBoard's tree holds no menu or search field for it. The key
    /// is pressed once; whether a second Command-? closes an open menu isn't known.
    ///
    /// - Parameter app: The app.
    /// - Returns: The command, or `nil` when it didn't show.
    @MainActor
    func openHelpMenu(_ app: XCUIApplication) -> XCUIElement? {
        let command = helpMenuCommand
        app.typeKey("?", modifierFlags: .command)
        for query in 1...Self.helpMenuQueries {
            if command.exists { return command }
            if query < Self.helpMenuQueries { Thread.sleep(forTimeInterval: 0.5) }
        }
        return nil
    }

    /// The Help menu's command, "Photivra Nope Camera Help". The menu bar's menus are drawn by
    /// SpringBoard, not in the app's own element tree (seen in the iOS 27.2 iPad Simulator).
    @MainActor
    var helpMenuCommand: XCUIElement {
        XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Photivra Nope Camera Help"]
    }
}
