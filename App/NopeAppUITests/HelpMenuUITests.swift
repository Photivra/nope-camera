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
        try skipTheMenuBarOnARealIPad()
        try skipTheMenuBarBeforeIPadOS27()
        let app = launch("manual")
        waitForTheShutter(app)
        let command = try XCTUnwrap(openHelpMenu(app), "Command-? didn't show the Help menu's command")
        tapHelpMenuCommand(command)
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
        try skipTheMenuBarOnARealIPad()
        try skipTheMenuBarBeforeIPadOS27()
        let app = launch("manual", extraArguments: ["-NopeSimulatedLockScreenCamera"])
        waitForTheShutter(app)
        let command = try XCTUnwrap(openHelpMenu(app), "Command-? didn't show the Help menu's command")
        tapHelpMenuCommand(command)
        XCTAssertFalse(app.navigationBars["Help"].appears(timeout: 3), "Help opened in the Lock Screen camera")
        XCTAssertFalse(app.navigationBars["Settings"].exists)
    }

    /// Skips a Help menu test on a real iPad, with or without a hardware keyboard. There, after
    /// the simulated Command-?, the Help menu's command never showed (iPad Air (5th generation),
    /// 2026-12-12; item 46 of the 1.1 bug list): whether the menu didn't open or couldn't be read
    /// isn't known. The Simulator still runs the tests.
    @MainActor
    private func skipTheMenuBarOnARealIPad() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip(
            "Skipped on a real iPad: after a simulated Command-? the Help menu's command never showed (item 46 of the 1.1 bug list; docs/TESTING.md, Menu bar tests)")
        #endif
    }

    /// Skips a Help menu test before iPadOS 27 (issue #301). In the iPadOS 26.5 iPad Air 11-inch
    /// (M4) Simulator, the simulated Command-? opened the Help menu, with this app's command in
    /// it, in 5 of 6 fresh boots when a menu test was the boot's first test, and in none of 3
    /// when another test had run before it in the same boot, as in the shards (2026-12-14). Waits
    /// of 10 and 20 seconds before the key, a second Command-?, the key sent to SpringBoard and a
    /// tap on the camera first changed nothing. When the menu did open, choosing the command
    /// opened Help, as the test asks. An assumption, not shown: the menu is SpringBoard's, and the
    /// state that keeps it closed is the Simulator's, not the app's; an app-side cause on iPadOS
    /// 26 isn't ruled out. The iPadOS 27.2 Simulator runs both tests. By the owner's decision of
    /// 2026-12-14, Command-? is not checked otherwise on iPadOS 26 for 1.1.0.
    @MainActor
    private func skipTheMenuBarBeforeIPadOS27() throws {
        if ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27 {
            throw XCTSkip(
                "Skipped before iPadOS 27: the simulated Command-? opens SpringBoard's Help menu only now and then in the iPadOS 26.5 Simulator (issue #301; docs/TESTING.md, The iOS 26.5 run of 1.1.0)")
        }
    }

    /// How many times the Help menu's command is looked for after Command-?, half a second
    /// apart. The command was there at the third query, 1.6 seconds after the key (iPad Air
    /// 11-inch (M4) Simulator, iOS 27.2). The kAXErrorServerNotFound lines logged meanwhile name
    /// `pointeruid`, not the menu, and show in passing runs too (item 46 of the 1.1 bug list).
    static let helpMenuQueries = 20

    /// Seconds without any query or tap after the Escape key. SpringBoard registers its key
    /// commands (Command-? among them) only once the first key of a boot arrives, and then
    /// starts its keyboard service, 0.6 to 1.7 seconds later in the Simulator's log. A tap
    /// that waited for SpringBoard to be idle while that service started got no reply, and every
    /// later idle wait in that boot timed out at 60 seconds. No element shows either step, so
    /// the wait is a margin over what the log showed.
    static let firstKeySettle: TimeInterval = 3

    /// Seconds from Command-? before the command is returned: the menu's search field shows the
    /// keyboard's shortcut bar 1.2 to 1.3 seconds after the key, animated for 0.4 seconds, and a
    /// tap during it is avoided.
    static let menuSettle: TimeInterval = 2.5

    /// Presses Command-? and waits for the Help menu's command, which is the only element that
    /// shows the menu is open: SpringBoard's tree holds no menu or search field for it.
    ///
    /// Escape goes first, a key the camera ignores while the Quick menu is closed. In a newly
    /// started Simulator SpringBoard registers Command-? only after the boot's first key, so a
    /// Command-? sent first went to the app and opened nothing, and the same key in the next
    /// test opened the menu (iPad Air 11-inch (M4) Simulator, iOS 27.2, 2026-12-12; item 46 of
    /// the 1.1 bug list). Command-? is pressed once: whether a second one closes an open menu
    /// isn't known. When the command doesn't show, the screen is attached and Escape is pressed,
    /// so no menu is left open.
    ///
    /// - Parameter app: The app.
    /// - Returns: The command, or `nil` when it didn't show.
    @MainActor
    func openHelpMenu(_ app: XCUIApplication) -> XCUIElement? {
        let command = helpMenuCommand
        app.typeKey(XCUIKeyboardKey.escape.rawValue, modifierFlags: [])
        // Fixed wait: the first key after a launch is lost without this pause, and the app exposes no state
        // for it (see firstKeySettle).
        Thread.sleep(forTimeInterval: Self.firstKeySettle)
        let pressed = Date()
        app.typeKey("?", modifierFlags: .command)
        for query in 1...Self.helpMenuQueries {
            if command.exists {
                let left = Self.menuSettle - Date().timeIntervalSince(pressed)
                // Fixed wait: the menu is held open until menuSettle has passed since the key, as measured
                // for firstKeySettle.
                if left > 0 { Thread.sleep(forTimeInterval: left) }
                return command
            }
            // Fixed wait: the pause between two checks of a condition (the command showing).
            if query < Self.helpMenuQueries { Thread.sleep(forTimeInterval: 0.5) }
        }
        let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screen.name = "No Help menu after Command-?"
        screen.lifetime = .keepAlways
        add(screen)
        app.typeKey(XCUIKeyboardKey.escape.rawValue, modifierFlags: [])
        return nil
    }

    /// Taps the Help menu's command and fails when the tap takes longer than 30 seconds: it
    /// takes about 1.3 seconds, and a tap that waited 60 seconds for SpringBoard to be idle meant
    /// every later idle wait in the run would too.
    @MainActor
    func tapHelpMenuCommand(_ command: XCUIElement) {
        let start = Date()
        command.tap()
        let took = Date().timeIntervalSince(start)
        XCTAssertLessThan(took, 30, "the tap on the Help menu's command took \(Int(took)) seconds")
    }

    /// The Help menu's command, "Photivra Nope Camera Help". The menu bar's menus are drawn by
    /// SpringBoard, not in the app's own element tree (seen in the iOS 27.2 iPad Simulator).
    @MainActor
    var helpMenuCommand: XCUIElement {
        XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Photivra Nope Camera Help"]
    }
}
