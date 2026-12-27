import XCTest

/// UI tests for the DNG's preview for file browsers in What's in This Photo (issue #131;
/// docs/design/release-1.1.md, section 19): the row "Preview for file browsers" under the RAW
/// file, its value read as "pixels", the RAW file's size with the preview's share, and the
/// explanation under the files; for a RAW, a RAW pair and a HEIF (no row), with audits at the
/// largest text size, in Night Mode and right to left.
///
/// The simulated developer gives every simulated DNG its preview, as the app's developer does
/// (`SimulatedDeveloper`, `DNGPreviewing`): a 1024-pixel JPEG of 150,000 bytes.
extension NopeAppUITests {
    /// The preview's row.
    @MainActor
    func previewRow(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["details.preview"]
    }

    /// The explanation under the files.
    static let previewExplanation =
        "The preview is a small processed picture that Photivra Nope Camera makes from the same RAW data, so Finder and Files can show a thumbnail. The RAW data is not changed by it."

    /// Opens the details and scrolls to the preview's row; checks the row, the RAW file's size
    /// line and the explanation.
    @MainActor
    func checkPreviewRow(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        openPhotoDetails(app, file: file, line: line)
        let row = previewRow(app)
        XCTAssertTrue(scrollDetails(app, to: row), file: file, line: line)
        // One element: the title, then the value with "px" read as "pixels".
        XCTAssertTrue(row.label.contains("Preview for file browsers"), row.label, file: file, line: line)
        XCTAssertTrue(row.label.contains("JPEG, 1024 pixels"), row.label, file: file, line: line)
        XCTAssertFalse(row.label.contains("px"), row.label, file: file, line: line)
        // The RAW file's size names the preview's share, in the system's byte-count format.
        let size = element(app, containing: "of which preview")
        XCTAssertTrue(size.exists, file: file, line: line)
        XCTAssertTrue(size.label.contains("RAW"), size.label, file: file, line: line)
        XCTAssertTrue(scrollDetails(app, to: element(app, containing: Self.previewExplanation)), file: file, line: line)
    }

    @MainActor
    func testPreviewRowForARAW() throws {
        let app = launch("manual", extraArguments: Self.detailsSettings(formats: ["raw"], items: [], signs: false))
        checkPreviewRow(app)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    /// A RAW pair: the row and the size line belong to the RAW file only.
    @MainActor
    func testPreviewRowForARAWPairBelongsToTheRAW() throws {
        let app = launch("manual", extraArguments: Self.detailsKept)
        checkPreviewRow(app)
        // One size line: every element that reads it (the row, and the text inside it) is on
        // the RAW file's row.
        let sizes = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "of which preview"))
        let frames = sizes.allElementsBoundByIndex.map(\.frame)
        XCTAssertFalse(frames.isEmpty)
        XCTAssertTrue(frames.allSatisfy { $0.intersects(frames[0]) }, "\(frames)")
        let heif = element(app, containing: "HEIF, ")
        XCTAssertTrue(heif.exists)
        XCTAssertFalse(heif.label.contains("preview"), heif.label)
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "details.preview").count, 1)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    /// `-NopeSimulatedRAWMegapixels 12` (issue #284) pads the simulated DNG to 24,000,000 bytes
    /// before its 150,000-byte preview, so the RAW file's size reads as a real file's would.
    @MainActor
    func testARealisticSimulatedRAWSize() throws {
        let app = launch(
            "manual",
            extraArguments: Self.detailsSettings(formats: ["raw"], items: [], signs: false)
                + ["-NopeSimulatedRAWMegapixels", "12"])
        openPhotoDetails(app)
        let size = element(app, containing: "of which preview")
        XCTAssertTrue(scrollDetails(app, to: size))
        // 24,150,021 bytes in the system's file size format (decimal units).
        XCTAssertTrue(size.label.contains("24.2 MB"), size.label)
    }

    /// A HEIF photo has no preview row, no size line and no explanation.
    @MainActor
    func testNoPreviewRowForAHEIF() throws {
        let app = launch("manual", extraArguments: Self.detailsSettings(formats: ["heif"], items: [], signs: false))
        openPhotoDetails(app)
        let files = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Files")).firstMatch
        XCTAssertTrue(scrollDetails(app, to: files))
        XCTAssertTrue(scrollDetails(app, to: element(app, containing: "Processing")))
        XCTAssertFalse(previewRow(app).exists)
        XCTAssertFalse(element(app, containing: "of which preview").exists)
        XCTAssertFalse(element(app, containing: Self.previewExplanation).exists)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }

    /// At the largest text size the value goes under the title, and nothing is cut (the audit).
    @MainActor
    func testPreviewRowAtTheLargestTextSize() throws {
        let app = launch(
            "manual",
            extraArguments: Self.largestTextSize + Self.detailsSettings(formats: ["raw"], items: [], signs: false))
        checkPreviewRow(app)
        let row = previewRow(app)
        XCTAssertTrue(scrollDetails(app, to: row))
        try audit(app, afterScrolling: true)
    }

    @MainActor
    func testPreviewRowInNightModeIsAllRed() throws {
        let app = launch(
            "manual", extraArguments: Self.nightModeOn + Self.detailsSettings(formats: ["raw"], items: [], signs: false))
        checkPreviewRow(app)
        XCTAssertTrue(scrollDetails(app, to: previewRow(app)))
        settle()
        XCTAssertEqual(nonRedPixels(app, outside: .zero), 0, "white, blue or other colors remain around the preview row")
        try audit(app, afterScrolling: true, checksDynamicType: false)
    }

    @MainActor
    func testPreviewRowRightToLeft() throws {
        let app = launch(
            "manual", extraArguments: Self.rightToLeft + Self.detailsSettings(formats: ["raw"], items: [], signs: false))
        checkPreviewRow(app)
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
    }
}
