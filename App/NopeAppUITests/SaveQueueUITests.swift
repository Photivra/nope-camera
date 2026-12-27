import XCTest

/// UI tests for shooting during a save (issue #129, step 3; docs/design/release-1.1.md, 3.4):
/// the shutter is ready again as soon as the camera has returned a photo, the Last Photo spot
/// counts the photos still saving, the shutter is unavailable at the limit of two, nothing says
/// "Saved" before each photo's own save, and a failure of several photos is reported once.
/// `-NopeSimulatedSaveSeconds` holds each save open long enough to look and audit.
extension NopeAppUITests {
    /// The launch arguments that hold each save open for 8 seconds: long enough to take a second
    /// photo and audit, short enough to wait for both results.
    static let shortHeldSave = ["-NopeSimulatedSaveSeconds", "8"]

    /// The launch argument that holds each save open for longer than an audit takes, for a launch
    /// that only audits photos that are still saving and doesn't wait for them.
    static let saveHeldPastAnAudit = ["-NopeSimulatedSaveSeconds", "120"]

    /// Waits up to 10 seconds for an element to be enabled.
    @MainActor
    func waitUntilEnabled(_ element: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: 10) == .completed
    }

    /// Takes two photos, the second while the first saves, and returns the spot once it counts
    /// them.
    @MainActor
    func takeTwoPhotos(_ app: XCUIApplication) -> XCUIElement {
        waitForTheShutter(app)
        let shutter = app.buttons["Take Photo"]
        shutter.tap()
        XCTAssertTrue(spot(app, "Last photo, saving").appears(timeout: 10))
        XCTAssertTrue(waitUntilEnabled(shutter), "the next photo can be taken while the last one saves")
        shutter.tap()
        let counted = spot(app, "Saving 2 photos")
        XCTAssertTrue(counted.appears(timeout: 10))
        return counted
    }

    /// Two photos waiting: the spot reads "Saving 2 photos" and is not a button, the shutter is
    /// unavailable at the limit, and nothing says "Saved"; then each photo is reported saved
    /// after its own save, the first while the second still saves.
    ///
    /// The two saving photos are audited in a launch of their own: the audit took 17 seconds on a
    /// CI runner, so both 8-second saves had ended before the first photo's result was looked for
    /// (build 51038575635).
    @MainActor
    func testTheNextPhotoIsTakenWhileTheLastSaves() throws {
        let app = launch("slowSaving", extraArguments: Self.shortHeldSave)
        let counted = takeTwoPhotos(app)
        XCTAssertFalse(app.buttons["Saving 2 photos"].exists, "photos that are saving aren't a button")
        XCTAssertFalse(app.buttons["Last Photo"].exists, "nothing can be opened yet")
        XCTAssertTrue(spotShowsThePreview(app, counted), "the newest photo's own preview")
        XCTAssertFalse(app.buttons["Take Photo"].isEnabled, "the shutter is unavailable at the limit, as during a 1.0.0 save")
        XCTAssertEqual(savedTexts(app).count, 0, "nothing says Saved while both photos save")

        // The first is saved; the second still saves.
        XCTAssertTrue(spot(app, "Last photo, saving").appears(timeout: 20))
        XCTAssertTrue(waitUntilEnabled(app.buttons["Take Photo"]), "room for another photo")
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 30))
        XCTAssertFalse(counted.exists)
        try audit(app)
        app.terminate()

        // The counted spot, audited while both photos still save.
        let saving = launch("slowSaving", extraArguments: Self.saveHeldPastAnAudit)
        let stillCounted = takeTwoPhotos(saving)
        try audit(saving)
        XCTAssertTrue(stillCounted.exists, "both photos were still saving during the audit")
    }

    /// Two photos that fail while both wait: one banner, "2 of 2 Photos Not Saved", with the first
    /// failure's reason under it (issue #221, design string 403); the spot is marked not saved and isn't a button; Dismiss
    /// brings back Open Photos, since none was saved.
    @MainActor
    func testSeveralPhotosNotSavedAreReportedOnce() throws {
        let app = launch("photosDenied", extraArguments: Self.shortHeldSave)
        _ = takeTwoPhotos(app)
        let message = failureBanner(
            app, "2 of 2 Photos Not Saved",
            saying: "Photivra Nope Camera isn't allowed to add photos. You can allow it in the Settings app.")
        XCTAssertTrue(message.appears(timeout: 30))
        let notSaved = spot(app, "Last photo, not saved")
        XCTAssertTrue(notSaved.appears(timeout: 5))
        XCTAssertFalse(app.buttons["Last photo, not saved"].exists)
        XCTAssertEqual(savedTexts(app).count, 0)
        try audit(app)
        app.buttons["Dismiss"].tap()
        XCTAssertTrue(app.buttons["openPhotos"].appears(timeout: 5))
        XCTAssertFalse(notSaved.exists)
    }

    /// Right to left: the counted spot reads and audits the same.
    @MainActor
    func testTheCountedSpotRightToLeft() throws {
        let app = launch("slowSaving", extraArguments: Self.shortHeldSave + Self.rightToLeft)
        _ = takeTwoPhotos(app)
        try audit(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 30))
    }

    /// Night Mode: the counted spot, its preview, ring and numeral are red on black.
    @MainActor
    func testTheCountedSpotInNightModeIsAllRed() throws {
        let app = launch("slowSaving", extraArguments: Self.shortHeldSave + Self.nightModeOn)
        _ = takeTwoPhotos(app)
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 30))
    }

    /// The largest text size: the counted spot keeps its size, smaller than the shutter.
    @MainActor
    func testTheCountedSpotAtTheLargestTextSize() throws {
        let app = launch("slowSaving", extraArguments: Self.shortHeldSave + Self.largestTextSize)
        let counted = takeTwoPhotos(app)
        XCTAssertLessThan(counted.frame.width, 76, "the spot stays smaller than the shutter")
        try auditScrollingScreen(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 30))
    }
}
