import XCTest

/// UI tests for "Photos couldn't be opened." inside Photo Details (issue #148;
/// docs/design/release-1.1.md, section 21, string 148): when Open in Photos in Photo Details
/// fails, the sheet says so in one line above the button, and the line goes by the viewer's
/// rules. On iPhone and iPad, in Night Mode, at the largest text size and right to left.
/// `-NopeSimulatedPhotosOpen` gives iOS's answers in order (Debug only).
extension NopeAppUITests {
    /// Photo Details' own line.
    @MainActor
    private func detailsPhotosLine(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["PhotoDetails.photosNotOpened"]
    }

    /// Photo Details' Open in Photos, scrolled into view.
    @MainActor
    private func detailsOpenInPhotos(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let button = app.buttons["PhotoDetails.openInPhotos"]
        XCTAssertTrue(scrollDetails(app, to: button), "no Open in Photos in Photo Details", file: file, line: line)
        return button
    }

    /// Waits until a predicate about the element holds.
    @MainActor
    private func waitFor(_ element: XCUIElement, _ format: String, timeout: TimeInterval = 10) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Taps Open in Photos in Photo Details with iOS answering that Photos did not open, and
    /// checks the one line above the button.
    @MainActor
    private func failOpenInDetails(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let open = detailsOpenInPhotos(app, file: file, line: line)
        open.tap()
        let message = detailsPhotosLine(app)
        XCTAssertTrue(message.appears(timeout: 5), "no message in Photo Details", file: file, line: line)
        XCTAssertEqual(message.label, "Photos couldn't be opened.", file: file, line: line)
        XCTAssertEqual(
            app.descendants(matching: .any).matching(identifier: "PhotoDetails.photosNotOpened").count, 1,
            "more than one line", file: file, line: line)
        // The list keeps the button in view below the line, also when the line takes several lines.
        settle()
        XCTAssertTrue(open.exists && open.isHittable, "Open in Photos left the screen", file: file, line: line)
        XCTAssertLessThanOrEqual(message.frame.maxY, open.frame.minY + 1, "the line isn't above Open in Photos", file: file, line: line)
        return message
    }

    /// Opens Photo Details again from the open viewer.
    @MainActor
    private func reopenDetails(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let details = app.buttons["Photo Details"]
        XCTAssertTrue(details.appears(timeout: 10), file: file, line: line)
        details.tap()
        XCTAssertTrue(app.navigationBars["What's in This Photo"].appears(timeout: 5), file: file, line: line)
    }

    /// Closes Photo Details with Done.
    @MainActor
    private func closeDetails(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        app.navigationBars["What's in This Photo"].buttons["Done"].tap()
        XCTAssertTrue(
            waitFor(app.navigationBars["What's in This Photo"], "exists == false"), "Photo Details didn't close", file: file, line: line)
        // The sheet's dismissal first: a tap on the viewer during it found the sheet's leftovers.
        settle()
    }

    /// The line shows inside Photo Details, stays without a timer, shows in the viewer after Done,
    /// and goes when the viewer closes and when Photos opens.
    @MainActor
    func testPhotosCouldNotBeOpenedInsidePhotoDetails() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + ["-NopeSimulatedPhotosOpen", "fail,fail,open"])
        openPhotoDetails(app)
        XCTAssertFalse(detailsPhotosLine(app).exists, "a message before any answer")
        let message = failOpenInDetails(app)
        // Nothing leaves on a timer.
        Thread.sleep(forTimeInterval: 5)
        XCTAssertTrue(message.exists, "the line left on a timer")
        try audit(app, afterScrolling: true, checksDynamicType: false, checksContrast: !isPad)
        // After Done the viewer says it, as before.
        closeDetails(app)
        XCTAssertTrue(app.descendants(matching: .any)["photosNotOpened"].appears(timeout: 5), "no message in the viewer")
        // Open again while the viewer's message holds: the sheet says it too.
        reopenDetails(app)
        _ = detailsOpenInPhotos(app)
        XCTAssertTrue(detailsPhotosLine(app).appears(timeout: 5), "the line isn't there while the viewer's message is")
        closeDetails(app)
        // Closing the viewer takes it away.
        app.buttons["Close"].tap()
        let thumbnail = app.buttons["Last Photo"]
        XCTAssertTrue(thumbnail.appears(timeout: 10))
        thumbnail.tap()
        reopenDetails(app)
        _ = detailsOpenInPhotos(app)
        XCTAssertFalse(detailsPhotosLine(app).exists, "the line stayed after the viewer closed")
        // A second failure, then Photos opens: the line goes.
        _ = failOpenInDetails(app)
        detailsOpenInPhotos(app).tap()
        XCTAssertTrue(waitFor(detailsPhotosLine(app), "exists == false"), "the line stayed after Photos opened")
    }

    /// At the largest text size and right to left the line wraps without being cut, starts at
    /// the right, and passes the audit.
    @MainActor
    func testPhotosCouldNotBeOpenedInsidePhotoDetailsAtTheLargestTextSizeRightToLeft() throws {
        let app = launch(
            "noRAW", extraArguments: Self.signingOn + Self.largestTextSize + Self.rightToLeft + ["-NopeSimulatedPhotosOpen", "fail"])
        openPhotoDetails(app)
        let message = failOpenInDetails(app)
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(message.frame.maxX, window.midX, "the line doesn't start at the right")
        XCTAssertTrue(window.contains(message.frame), "the line runs out of the window")
        try audit(app, afterScrolling: true)
    }

    /// Night Mode: the line is red on black, with its symbol.
    @MainActor
    func testPhotosCouldNotBeOpenedInsidePhotoDetailsInNightModeIsRed() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.nightModeOn + ["-NopeSimulatedPhotosOpen", "fail"])
        openPhotoDetails(app)
        let message = failOpenInDetails(app)
        settle()
        XCTAssertEqual(nonRedPixels(app, inside: message.frame), 0, "the line isn't red")
        XCTAssertGreaterThan(redPixels(app, inside: message.frame), 0, "the line isn't drawn")
        try audit(app, afterScrolling: true, checksDynamicType: false)
    }

    /// Outside Standard the line's symbol is a filled mark (design 13.11): black on an amber
    /// square, so it reads on White, where an amber triangle alone would not.
    @MainActor
    func testPhotosCouldNotBeOpenedInsidePhotoDetailsInAThemeIsAFilledMark() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.theme("white") + ["-NopeSimulatedPhotosOpen", "fail"])
        openPhotoDetails(app)
        let message = failOpenInDetails(app)
        settle()
        // The symbol's square is at the row's leading edge, level with the middle of the row; an
        // amber triangle alone would cover a third as much of this part.
        let row = message.frame
        let mark = CGRect(x: row.minX, y: row.midY - 16, width: 50, height: 32)
        XCTAssertGreaterThan(share(app, of: Self.warningFill, in: mark), 0.2, "the symbol has no amber square")
        XCTAssertGreaterThan(share(app, of: (0, 0, 0), in: mark), 0.01, "the symbol isn't black on its square")
        try audit(app, afterScrolling: true, checksDynamicType: false)
    }
}
