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
        let command = helpMenuCommand
        app.typeKey("?", modifierFlags: .command)
        XCTAssertTrue(command.appears(timeout: 5), "Command-? didn't show the Help menu's command")
        command.tap()
        XCTAssertTrue(app.navigationBars["Help"].appears(timeout: 5), "the Help menu's command didn't open Help")
        try audit(app)
        app.navigationBars["Help"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5), "Back from Help didn't return to Settings")
    }

    /// The Lock Screen camera offers no Help, so the Help menu's command, chosen there, opens
    /// nothing.
    @MainActor
    func testTheHelpMenuOpensNothingInTheLockScreenCamera() throws {
        try XCTSkipUnless(isPad, "the menu bar is iPad's")
        let app = launch("manual", extraArguments: ["-NopeSimulatedLockScreenCamera"])
        waitForTheShutter(app)
        app.typeKey("?", modifierFlags: .command)
        let command = helpMenuCommand
        XCTAssertTrue(command.appears(timeout: 5), "Command-? didn't show the Help menu's command")
        command.tap()
        XCTAssertFalse(app.navigationBars["Help"].appears(timeout: 3), "Help opened in the Lock Screen camera")
        XCTAssertFalse(app.navigationBars["Settings"].exists)
    }

    /// The Help menu's command, "Photivra Nope Camera Help". The menu bar's menus are drawn by
    /// SpringBoard, not in the app's own element tree (seen in the iOS 27.2 iPad Simulator).
    @MainActor
    var helpMenuCommand: XCUIElement {
        XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Photivra Nope Camera Help"]
    }
}
