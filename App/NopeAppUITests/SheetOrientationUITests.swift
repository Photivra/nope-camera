import XCTest

/// Everything the iPhone camera opens as a page of its own (Settings, the sheets of the modes and
/// tiles, the viewer, Compare, a Help topic) opens the way the person holds the iPhone, and the
/// camera is in portrait again when it closes. The camera's window stays in portrait, so each page
/// has to turn it. UI tests, because only the running app has a window that turns. The menus and
/// explanations drawn on the camera itself are in `UprightMenuUITests`.
extension NopeAppUITests {
    /// A page the camera opens: how a test gets to it and leaves it.
    @MainActor
    private struct CameraPage {
        /// What a failure calls it.
        let name: String

        /// The page's own element, there while it is open.
        let page: XCUIElement

        /// Opens it from the camera.
        let open: () -> Void

        /// Closes it, back to the camera.
        let close: () -> Void
    }

    /// Opens and closes each page, and returns what turned the wrong way, one line each.
    ///
    /// - Parameters:
    ///   - app: The app, on the camera.
    ///   - pages: The pages.
    ///   - isSideways: Whether the person holds the iPhone sideways, so a page is wider than tall.
    @MainActor
    private func wrongTurns(_ app: XCUIApplication, _ pages: [CameraPage], isSideways: Bool) -> [String] {
        let window = app.windows.firstMatch
        var wrong: [String] = []
        for item in pages {
            item.open()
            XCTAssertTrue(item.page.appears(timeout: 10), "\(item.name) didn't open")
            if !waitUntil(timeout: .seconds(4), { (window.frame.width > window.frame.height) == isSideways }) {
                wrong.append("\(item.name) opened in \(window.frame.size)")
            }
            settle()
            if (window.frame.width > window.frame.height) != isSideways {
                wrong.append("\(item.name) didn't stay as it opened: \(window.frame.size)")
            }
            item.close()
            XCTAssertTrue(item.page.waitForNonExistence(timeout: 10), "\(item.name) didn't close")
            if !waitUntil(timeout: .seconds(4), { window.frame.height > window.frame.width }) {
                wrong.append("the camera stayed in \(window.frame.size) after \(item.name)")
            }
            settle()
        }
        return wrong
    }

    /// A page with a title and Done in its bar.
    @MainActor
    private func titledPage(_ app: XCUIApplication, _ title: String, open: @escaping () -> Void) -> CameraPage {
        let bar = app.navigationBars[title].firstMatch
        return CameraPage(name: title, page: bar, open: open) { bar.buttons["Done"].firstMatch.tap() }
    }

    /// The pages opened in Photo, from Q, the format status, the modes' cards, the manual controls and
    /// Last Photo.
    @MainActor
    private func photoPages(_ app: XCUIApplication) -> [CameraPage] {
        /// Chooses a mode and opens its settings from its card.
        func openCard(_ word: String, _ card: XCUIElement) {
            bracketWord(app, word).tap()
            XCTAssertTrue(card.appears(timeout: 5), "no card for \(word)")
            card.tap()
        }
        let photo = app.descendants(matching: .any)["ViewerPhoto"].firstMatch
        return [
            titledPage(app, "Settings") { self.openSettings(app) },
            titledPage(app, "Format") { app.buttons["Photo Format"].tap() },
            titledPage(app, "Presets") { self.quickControl(app, "Presets") },
            titledPage(app, "Appearance") { self.quickControl(app, "Appearance") },
            titledPage(app, "Light Meter") { self.quickControl(app, "Light Meter") },
            titledPage(app, "Manual Tools") { self.manualToolsButton(app).tap() },
            titledPage(app, "Self-Timer") { openCard("Timer", app.buttons["Timer Settings"]) },
            titledPage(app, "Burst") {
                openCard("Burst", app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fast burst")).firstMatch)
            },
            titledPage(app, "Interval Shooting") { openCard("Interval", app.buttons["Interval Settings"]) },
            titledPage(app, "Bracket Settings") { openCard("Bracket", app.buttons["Bracket Settings"]) },
            CameraPage(name: "Last Photo", page: photo) {
                self.bracketWord(app, "Single").tap()
                app.buttons["Take Photo"].tap()
                XCTAssertTrue(self.lastPhoto(app, says: "Saved", timeout: 20))
                app.buttons["Last Photo"].tap()
            } close: {
                app.buttons["Close"].tap()
            },
        ]
    }

    /// Launches the camera with everything the pages need, in Photo.
    @MainActor
    private func launchForPages() -> XCUIApplication {
        let app = launch("manual", extraArguments: ["-NopeSettings.showsManualControls", "YES"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        return app
    }

    /// Upright, every page is upright.
    @MainActor
    func testPagesOpenUprightOnAnIPhoneHeldUpright() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real, and its pages with it.") }
        let app = launchForPages()
        XCTAssertEqual(wrongTurns(app, photoPages(app), isSideways: false), [])
    }

    /// Sideways, every page is sideways.
    @MainActor
    func testPagesOpenSidewaysOnAnIPhoneHeldSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real, and its pages with it.") }
        let app = launchForPages()
        try turnSideways(app)
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertEqual(wrongTurns(app, photoPages(app), isSideways: true), [])
    }

    /// Held sideways and then tipped flat, as over a table, the camera's controls stay sideways, and so
    /// do the pages opened from them: the system has no way up of its own to go by then.
    @MainActor
    func testPagesOpenSidewaysOnAnIPhoneTippedFlat() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real, and its pages with it.") }
        let app = launchForPages()
        for (side, flat) in [(UIDeviceOrientation.landscapeRight, UIDeviceOrientation.faceDown), (.landscapeLeft, .faceUp)] {
            try turnSideways(app, to: side)
            XCUIDevice.shared.orientation = flat
            settle()
            XCTAssertEqual(wrongTurns(app, Array(photoPages(app).prefix(3)), isSideways: true), [], "\(side.rawValue)")
            XCUIDevice.shared.orientation = .portrait
            settle()
        }
    }

    /// The pages that need a camera of their own: the row of the format sheet that closes it and opens
    /// Settings, the Format page from Video's format line, a warning's Help topic and Compare.
    @MainActor
    func testOtherPagesOpenSidewaysOnAnIPhoneHeldSideways() throws {
        guard !isPad else { throw XCTSkip("An iPad window rotates for real, and its pages with it.") }
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"])
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        try turnSideways(app)
        // The row closes the format sheet and opens Settings at the Photos group.
        let throughFormat = titledPage(app, "Settings") {
            app.buttons["Photo Format"].tap()
            let row = app.buttons[Self.allPhotoSettingsTitle].firstMatch
            XCTAssertTrue(app.navigationBars["Format"].appears(timeout: 5))
            self.scrollUntilHittable(app, row)
            row.tap()
        }
        XCTAssertEqual(wrongTurns(app, [throughFormat], isSideways: true), [])
        app.buttons["cameraModeButton"].tap()
        let line = app.buttons["videoFormatLine"].firstMatch
        let format = CameraPage(name: "Video's Format", page: app.navigationBars["Format"]) {
            XCTAssertTrue(line.appears(timeout: 10))
            line.tap()
        } close: {
            app.navigationBars["Format"].buttons["BackButton"].tap()
            app.navigationBars["Settings"].buttons["Done"].tap()
        }
        XCTAssertEqual(wrongTurns(app, [format], isSideways: true), [])
        XCUIDevice.shared.orientation = .portrait

        let warning = launch("noRAW", extraArguments: ["-NopeSimulatedDeviceStatus", "lowStorage"])
        let chip = warning.buttons["Warning. Storage Low"]
        XCTAssertTrue(chip.appears(timeout: 20))
        try turnSideways(warning)
        let topic = titledPage(warning, "What a warning means") {
            chip.tap()
            let link = self.helpControl(warning, "learnMore", "screen.warning")
            XCTAssertTrue(link.appears(timeout: 5))
            link.tap()
        }
        XCTAssertEqual(wrongTurns(warning, [topic], isSideways: true), [])
        XCUIDevice.shared.orientation = .portrait

        let comparison = launch("manual")
        XCTAssertTrue(comparison.buttons["Take Photo"].appears(timeout: 20))
        try turnSideways(comparison)
        let compare = CameraPage(name: "Compare", page: comparison.descendants(matching: .any)["Comparison"].firstMatch) {
            self.quickControl(comparison, "Compare")
            self.closeTray(comparison)
            comparison.buttons["Take Photo"].tap()
        } close: {
            comparison.navigationBars.buttons["Done"].firstMatch.tap()
        }
        XCTAssertEqual(wrongTurns(comparison, [compare], isSideways: true), [])
    }
}
