import XCTest

/// UI tests for the Last Photo spot when the camera returns no preview (issue #129, design 3.4):
/// a single photo then shows the neutral Saving tile while it saves, not a picture.
/// `-NopeSimulatedNoPreview` makes the simulated camera return its photos without one.
extension NopeAppUITests {
    @MainActor
    func testASinglePhotoWithoutAPreviewShowsTheNeutralTile() throws {
        let app = launch("slowSaving", extraArguments: Self.heldSave + ["-NopeSimulatedNoPreview"])
        waitForTheShutter(app)
        app.buttons["Take Photo"].tap()
        let saving = spot(app, "Last photo, saving")
        XCTAssertTrue(saving.waitForExistence(timeout: 10))
        XCTAssertFalse(spotShowsThePreview(app, saving), "the neutral tile, as no preview came")
        XCTAssertEqual(savedTexts(app).count, 0, "nothing says Saved while the photo saves")
        try audit(app)
        XCTAssertTrue(lastPhoto(app, says: "Saved", timeout: 30))
    }
}
