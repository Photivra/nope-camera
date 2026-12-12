import XCTest

/// UI tests for Last Photo Opens (issue #263; docs/design/release-1.1-final.md, section 35;
/// docs/plans/1.1.0-final.md, acceptance check 32): what a tap on Last Photo opens on a new
/// install and after an update from 1.0, touch and hold to open the viewer, the Settings row and
/// its effect at once, the Lock Screen camera, and the audits at the largest text size.
///
/// `-NopeSimulatedLastPhotoInstall new` or `update` runs the app's real first-launch decision on
/// the emptied store (`SimulatedCameraLaunch.settingsStore()`); `update` puts 1.0.0's marker in
/// first. `-NopeSimulatedPhotosOpen fail` makes opening Photos fail, so a tap that opens Photos
/// shows "Photos Couldn't Be Opened" and the app stays in front.
extension NopeAppUITests {
    /// A new install: Last Photo Opens is decided as Photos.
    private static let newInstall = ["-NopeSimulatedLastPhotoInstall", "new"]

    /// An update from 1.0: Last Photo Opens is decided as Viewer.
    private static let updateFrom100 = ["-NopeSimulatedLastPhotoInstall", "update"]

    /// Opening Photos fails, every time.
    private static let photosFail = ["-NopeSimulatedPhotosOpen", "fail"]

    /// The start of the row's label with a value: the title, then the value. The explanation
    /// under it also holds the word "Photos", so the value is matched with the title.
    private static func rowValue(_ value: String) -> String {
        "Last Photo Opens, \(value)"
    }

    /// Takes a photo with the shutter and waits until Last Photo shows it.
    ///
    /// - Returns: Last Photo.
    @MainActor
    @discardableResult
    private func takeLastPhoto(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 20), file: file, line: line)
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { shutter.isEnabled }, file: file, line: line)
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 15), file: file, line: line)
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.appears(timeout: 10), file: file, line: line)
        settle()
        return thumbnail
    }

    /// The viewer's photo element.
    @MainActor
    private func lastPhotoViewer(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["ViewerPhoto"]
    }

    /// Closes the viewer and waits for Last Photo.
    @MainActor
    private func closeLastPhotoViewer(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["Close"].tap()
        XCTAssertTrue(lastPhotoViewer(app).waitForNonExistence(timeout: 10), "the viewer didn't close", file: file, line: line)
        XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 10), file: file, line: line)
        settle()
    }

    /// A new install: a tap opens Photos (here it fails, so the camera says so and nothing else
    /// opens); touch and hold opens the viewer, with no menu.
    @MainActor
    func testLastPhotoOpensPhotosOnANewInstall() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.newInstall + Self.photosFail)
        let thumbnail = takeLastPhoto(app)
        thumbnail.tap()
        let message = app.descendants(matching: .any)["photosNotOpened"]
        XCTAssertTrue(message.appears(timeout: 5), "a tap didn't try to open Photos")
        XCTAssertTrue(element(app, containing: "Photos Couldn't Be Opened").exists)
        XCTAssertFalse(lastPhotoViewer(app).exists, "a tap opened the viewer")
        try audit(app)
        app.buttons["Dismiss"].tap()
        XCTAssertTrue(message.waitForNonExistence(timeout: 5))
        // Touch and hold: the viewer, directly.
        thumbnail.press(forDuration: 1)
        XCTAssertTrue(lastPhotoViewer(app).appears(timeout: 10), "touch and hold didn't open the viewer")
        // Had the release also sent the tap, the viewer would say Photos couldn't be opened.
        XCTAssertFalse(message.exists, "the hold also tried to open Photos")
        XCTAssertFalse(element(app, containing: "Photos couldn't be opened").exists, "the hold also tried to open Photos")
        XCTAssertFalse(app.buttons["Open Viewer"].exists, "a menu opened")
        closeLastPhotoViewer(app)
        XCTAssertFalse(message.exists, "the hold also tried to open Photos")
    }

    /// Without a simulated answer, the tap brings the Photos app to the front.
    @MainActor
    func testLastPhotoTapBringsPhotosToTheFront() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.newInstall)
        takeLastPhoto(app).tap()
        let photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        XCTAssertTrue(photos.wait(for: .runningForeground, timeout: 15), "Photos didn't come to the front")
        app.activate()
        XCTAssertFalse(lastPhotoViewer(app).exists, "the viewer opened too")
    }

    /// After an update from 1.0, a tap keeps opening the viewer.
    @MainActor
    func testLastPhotoKeepsTheViewerAfterAnUpdate() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.updateFrom100 + Self.photosFail)
        takeLastPhoto(app).tap()
        XCTAssertTrue(lastPhotoViewer(app).appears(timeout: 10), "a tap didn't open the viewer")
        XCTAssertFalse(app.descendants(matching: .any)["photosNotOpened"].exists, "a tap tried to open Photos")
        closeLastPhotoViewer(app)
    }

    /// The Settings row: in Screen after Start in Clean View, Photos on a new install, with its
    /// explanation; choosing Viewer changes the tap at once, and Photos changes it back.
    @MainActor
    func testLastPhotoOpensRowChangesTheTapAtOnce() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.newInstall + Self.photosFail)
        let thumbnail = takeLastPhoto(app)
        openSettingsScreen(app)
        let clean = settingsElement(app, "settings.startInCleanView")
        let row = settingsElement(app, "settings.lastPhotoOpens")
        XCTAssertTrue(row.exists, "Last Photo Opens is in Settings")
        XCTAssertTrue(self.row(row, shows: "Last Photo Opens"), row.debugDescription)
        XCTAssertTrue(self.row(row, shows: Self.rowValue("Photos")), "Photos on a new install: \(row.debugDescription)")
        XCTAssertTrue(self.row(row, shows: "Photos shows your whole library."), row.debugDescription)
        if clean.exists, clean.isHittable {
            XCTAssertLessThan(clean.frame.minY, row.frame.minY, "Last Photo Opens comes after Start in Clean View")
        }
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        chooseCopiesOption(app, "Viewer", inRow: "settings.lastPhotoOpens")
        XCTAssertTrue(self.row(settingsElement(app, "settings.lastPhotoOpens"), shows: Self.rowValue("Viewer")))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        settle()
        thumbnail.tap()
        XCTAssertTrue(lastPhotoViewer(app).appears(timeout: 10), "Viewer didn't apply at once")
        closeLastPhotoViewer(app)
        // And back.
        openSettingsScreen(app)
        chooseCopiesOption(app, "Photos", inRow: "settings.lastPhotoOpens")
        XCTAssertTrue(self.row(settingsElement(app, "settings.lastPhotoOpens"), shows: Self.rowValue("Photos")))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForNonExistence(timeout: 5))
        settle()
        thumbnail.tap()
        XCTAssertTrue(app.descendants(matching: .any)["photosNotOpened"].appears(timeout: 5), "Photos didn't apply at once")
        XCTAssertFalse(lastPhotoViewer(app).exists)
    }

    /// The row and Last Photo at the largest text size: the audits pass, and the row shows its
    /// value and explanation.
    @MainActor
    func testLastPhotoOpensAtTheLargestTextSize() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.newInstall + Self.photosFail + Self.largestTextSize)
        let thumbnail = takeLastPhoto(app)
        thumbnail.tap()
        XCTAssertTrue(app.descendants(matching: .any)["photosNotOpened"].appears(timeout: 5))
        try audit(app)
        app.buttons["Dismiss"].tap()
        openSettings(app)
        let row = settingsElement(app, "settings.lastPhotoOpens")
        XCTAssertTrue(row.exists && row.isHittable, "Last Photo Opens is in Settings")
        XCTAssertTrue(self.row(row, shows: Self.rowValue("Photos")), row.debugDescription)
        try audit(app, afterScrolling: true)
    }

    /// The Lock Screen camera can't open Photos: no row, and a tap opens the viewer even on a new
    /// install.
    @MainActor
    func testLockScreenLastPhotoOpensTheViewer() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.newInstall + ["-NopeSimulatedLockScreenCamera"])
        takeLastPhoto(app).tap()
        XCTAssertTrue(lastPhotoViewer(app).appears(timeout: 10), "a tap didn't open the viewer")
        closeLastPhotoViewer(app)
        openSettingsScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].exists)
        XCTAssertFalse(settingsElement(app, "settings.lastPhotoOpens").exists, "the row shows in the Lock Screen camera")
    }
}
