import XCTest

/// UI tests for capture feedback and save status (issue #129, steps 1 and 2;
/// docs/design/release-1.1.md, section 3): the Last Photo spot while a photo saves, once it is
/// saved and after a failed save, and that nothing on the screen says "Saved" before the save is
/// confirmed. `-NopeSimulatedSaveSeconds` holds each save open long enough to look and audit.
/// The simulated camera's preview is warm orange, the neutral tile gray, so a sample of the spot
/// tells them apart.
extension NopeAppUITests {
    /// The launch arguments that hold each save open for 15 seconds.
    static let heldSave = ["-NopeSimulatedSaveSeconds", "15"]

    /// The Last Photo spot in one of its states, by its VoiceOver name.
    @MainActor
    func spot(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    /// The elements whose name or value says "Saved".
    @MainActor
    func savedTexts(_ app: XCUIApplication) -> XCUIElementQuery {
        // "Photo Not Saved", the failure banner's title (issue #221), isn't a claim of a save.
        app.descendants(matching: .any).matching(
            NSPredicate(
                format: "(label CONTAINS 'Saved' AND NOT label CONTAINS 'Not Saved') OR (value CONTAINS 'Saved' AND NOT value CONTAINS 'Not Saved')"))
    }

    /// Whether the spot shows the camera's warm preview (`true`) or the gray neutral tile
    /// (`false`): a sample a quarter of the way in from the spot's top leading corner, away from
    /// the ring or mark in its middle.
    @MainActor
    func spotShowsThePreview(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        let frame = element.frame
        let image = XCUIScreen.main.screenshot().image
        guard let cgImage = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return false }
        let x = Int((frame.minX + frame.width / 4) * image.scale)
        let y = Int((frame.minY + frame.height / 4) * image.scale)
        // Draw the image so that the sampled pixel lands on the one-pixel bitmap.
        context.draw(cgImage, in: CGRect(x: -x, y: y - cgImage.height + 1, width: cgImage.width, height: cgImage.height))
        guard let data = context.data?.assumingMemoryBound(to: UInt8.self) else { return false }
        return Int(data[0]) - Int(data[2]) > 30
    }

    /// From the press to saved: the photo's own preview, dimmed and not openable, read as
    /// "Last photo, saving", and nothing that says "Saved" until the save is confirmed; then the
    /// thumbnail, a button, with the saved sentence once.
    @MainActor
    func testTheSpotSaysSavedOnlyAfterTheSave() throws {
        let app = launch("slowSaving", extraArguments: Self.heldSave)
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        let saving = spot(app, "Last photo, saving")
        XCTAssertTrue(saving.appears(timeout: 10))
        XCTAssertFalse(app.buttons["Last photo, saving"].exists, "a photo that is saving isn't a button")
        XCTAssertFalse(app.buttons["Last Photo"].exists, "nothing can be opened yet")
        XCTAssertTrue(spotShowsThePreview(app, saving), "the photo's own preview, not the neutral tile")
        XCTAssertEqual(savedTexts(app).count, 0, "nothing says Saved while the photo saves")
        XCTAssertTrue(
            waitUntilEnabled(app.buttons["Take Photo"]), "the next photo can be taken while this one saves (step 3)")
        try audit(app)
        XCTAssertTrue(saving.exists, "still saving after the audit")
        XCTAssertEqual(savedTexts(app).count, 0)

        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 30))
        XCTAssertTrue(app.buttons["Last Photo"].isHittable)
        XCTAssertFalse(saving.exists)
        XCTAssertEqual(savedTexts(app).count, 1, "the saved sentence, once")
        try audit(app)
    }

    /// A burst asks the camera for no previews: the spot is the neutral tile while it runs and
    /// saves, with the same words.
    @MainActor
    func testABurstShowsTheNeutralTile() throws {
        let app = launch("burst")
        let words = app.buttons.matching(NSPredicate(format: "label == %@", "Burst"))
        XCTAssertTrue(words.firstMatch.appears(timeout: 20))
        let lowest = words.allElementsBoundByIndex.max { $0.frame.minY < $1.frame.minY }
        try XCTUnwrap(lowest).tap()
        let start = app.buttons["Start Burst"]
        XCTAssertTrue(start.appears(timeout: 5))
        start.tap()
        let saving = spot(app, "Last photo, saving")
        XCTAssertTrue(saving.appears(timeout: 10))
        XCTAssertFalse(spotShowsThePreview(app, saving), "no preview during a burst")
        XCTAssertFalse(app.buttons["Last Photo"].exists)
        let stop = app.buttons["Stop Burst"]
        XCTAssertTrue(stop.appears(timeout: 5))
        stop.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 60))
        XCTAssertFalse(saving.exists)
    }

    /// A save that fails after the preview showed: the preview stays dimmed with the warning
    /// mark, read as "Last photo, not saved" and not openable, for as long as the message shows;
    /// Dismiss brings back the last saved photo.
    @MainActor
    func testAFailedSaveIsMarkedUntilTheMessageIsDismissed() throws {
        let app = launch("firstSaveOnly")
        waitForTheShutter(app)
        let shutter = app.buttons["Take Photo"]
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 20))
        waitForTheShutter(app)
        shutter.tap()
        XCTAssertTrue(
            failureBanner(app, "Photo Not Saved", saying: "The photo library couldn't add it. Try again.").appears(timeout: 15))
        let notSaved = spot(app, "Last photo, not saved")
        XCTAssertTrue(notSaved.appears(timeout: 5))
        XCTAssertFalse(app.buttons["Last photo, not saved"].exists, "a photo that wasn't saved isn't a button")
        XCTAssertFalse(app.buttons["Last Photo"].exists, "no thumbnail that looks saved")
        XCTAssertTrue(spotShowsThePreview(app, notSaved), "the failed photo's preview, marked")
        try audit(app)
        XCTAssertTrue(notSaved.exists, "it lasts as long as the message, not on a timer")

        app.buttons["Dismiss"].tap()
        XCTAssertTrue(app.buttons["Last Photo"].appears(timeout: 5))
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 5), "the last saved photo is back")
        XCTAssertFalse(notSaved.exists)
    }

    /// A photo whose files fail the metadata check keeps no preview: the mark is on the neutral
    /// tile, and with no photo saved before, Dismiss brings back Open Photos.
    @MainActor
    func testAMetadataFailureKeepsNoPreview() throws {
        let app = launch("metadataRejected")
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        XCTAssertTrue(
            failureBanner(
                app, "Photo Not Saved",
                saying: "Photivra Nope Camera couldn't confirm that the photo holds only the details you chose."
            ).appears(timeout: 15))
        let notSaved = spot(app, "Last photo, not saved")
        XCTAssertTrue(notSaved.appears(timeout: 5))
        XCTAssertFalse(spotShowsThePreview(app, notSaved), "the preview is dropped")
        XCTAssertEqual(savedTexts(app).count, 0)
        try audit(app)
        app.buttons["Dismiss"].tap()
        XCTAssertTrue(app.buttons["openPhotos"].appears(timeout: 5))
        XCTAssertFalse(notSaved.exists)
    }

    /// The mark on the neutral tile in the themes where amber on the tile's fill measured 1.25 to
    /// 1.36:1: the theme's warning look (black on the warning fill) keeps the symbol at least
    /// 3:1, measured in the middle of the tile, where the mark is drawn.
    @MainActor
    func testTheNotSavedMarkOnTheNeutralTileKeepsItsContrastInEachTheme() throws {
        for theme in ["hotPink", "orange", "white"] {
            let app = launch("metadataRejected", extraArguments: Self.theme(theme))
            waitForTheShutter(app)
            app.buttons["Take Photo"].tap()
            let notSaved = spot(app, "Last photo, not saved")
            XCTAssertTrue(notSaved.appears(timeout: 15), theme)
            settle()
            let frame = notSaved.frame
            let middle = CGRect(x: frame.midX - 6, y: frame.midY - 6, width: 12, height: 12)
            let measured = themePixels(app, in: middle).flatMap { MeasuredContrast.ratio(ofRGBA: $0.bytes) }
            NSLog("Not-saved mark in %@: %.2f:1", theme, measured ?? 0)
            XCTAssertGreaterThanOrEqual(measured ?? 0, 3, "the not-saved mark in \(theme)")
            app.terminate()
        }
    }

    /// Night Mode: the not-saved spot, its preview and mark, and the message are red on black.
    @MainActor
    func testTheNotSavedSpotInNightModeIsAllRed() throws {
        let app = launch("firstSaveOnly", extraArguments: Self.nightModeOn)
        waitForTheShutter(app)
        let shutter = app.buttons["Take Photo"]
        shutter.tap()
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 20))
        waitForTheShutter(app)
        shutter.tap()
        let notSaved = spot(app, "Last photo, not saved")
        XCTAssertTrue(notSaved.appears(timeout: 15))
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
    }

    /// Right to left: the saving spot reads and audits the same.
    @MainActor
    func testTheSavingSpotRightToLeft() throws {
        let app = launch("slowSaving", extraArguments: Self.heldSave + Self.rightToLeft)
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        let saving = spot(app, "Last photo, saving")
        XCTAssertTrue(saving.appears(timeout: 10))
        XCTAssertTrue(spotShowsThePreview(app, saving))
        try audit(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 30))
    }

    /// Night Mode: the saving spot, its preview and ring are red on black like everything else.
    @MainActor
    func testTheSavingSpotInNightModeIsAllRed() throws {
        let app = launch("slowSaving", extraArguments: Self.heldSave + Self.nightModeOn)
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        let saving = spot(app, "Last photo, saving")
        XCTAssertTrue(saving.appears(timeout: 10))
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
        try audit(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 30))
        XCTAssertEqual(nonRedPixels(app, outside: app.otherElements["Viewfinder"].frame), 0)
    }

    /// The largest text size: the spot keeps its size and words in the scrolling layout.
    @MainActor
    func testTheSavingSpotAtTheLargestTextSize() throws {
        let app = launch("slowSaving", extraArguments: Self.heldSave + Self.largestTextSize)
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        let saving = spot(app, "Last photo, saving")
        XCTAssertTrue(saving.appears(timeout: 10))
        XCTAssertLessThan(saving.frame.width, 76, "the spot stays smaller than the shutter")
        try auditScrollingScreen(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 30))
    }
}
