import XCTest

/// The menu rows of Settings while their menu is open (issue #220, section 1 and section 5;
/// docs/design/release-1.1-final.md, section 4): the row stays drawn, its title on screen, and
/// the menu opens in the row's trailing half, from the value. Before, the whole row was the
/// menu's label, which the system moves into the open menu, so the row went blank and the menu
/// opened over its middle.
///
/// Each menu is also read for its order (issue #241, design section 18): the highest quality
/// first.
extension NopeAppUITests {
    /// Opens a menu row's menu, checks the row and the menu, and closes the menu again.
    ///
    /// - Parameters:
    ///   - app: The app, on the page that holds the row.
    ///   - identifier: The row's identifier.
    ///   - choices: The menu's choices, in the order the menu must list them.
    @MainActor
    func assertMenuRowStaysDrawnWhileOpen(
        _ app: XCUIApplication, _ identifier: String, choices: [String], file: StaticString = #filePath, line: UInt = #line
    ) {
        let row = settingsElement(app, identifier)
        XCTAssertTrue(row.exists && row.isHittable, "\(identifier) is on screen", file: file, line: line)
        let rowFrame = row.frame
        let menuButton = row.buttons.firstMatch
        XCTAssertTrue(menuButton.exists, "\(identifier) has its menu: \(row.debugDescription)", file: file, line: line)
        menuButton.tap()
        let items = choices.map { app.buttons[$0].firstMatch }
        guard let first = items.first, first.appears(timeout: 5) else {
            XCTFail("\(identifier): the menu didn't open", file: file, line: line)
            return
        }
        settle()
        // The menu's choices, in order, top to bottom.
        let tops = items.map(\.frame.minY)
        XCTAssertEqual(tops, tops.sorted(), "\(identifier) lists \(choices) in this order", file: file, line: line)
        // The menu opens from the value: its trailing edge at the row's trailing edge and its
        // middle in the row's trailing half. (A system menu is at least about 250 points wide, so
        // on an iPhone it can't fit wholly in half a 330-point row; the system's own menu picker
        // row aligns it the same way.) Right to left, mirrored.
        let menuFrame = items.map(\.frame).reduce(items[0].frame) { $0.union($1) }
        let mirrored = isRightToLeft(app)
        if mirrored {
            XCTAssertEqual(menuFrame.minX, rowFrame.minX, accuracy: 12, "\(identifier): the menu \(menuFrame) starts at the row's trailing edge \(rowFrame)", file: file, line: line)
            XCTAssertLessThanOrEqual(menuFrame.midX, rowFrame.midX, "\(identifier): the menu \(menuFrame) is on the row's trailing side \(rowFrame)", file: file, line: line)
        } else {
            XCTAssertEqual(menuFrame.maxX, rowFrame.maxX, accuracy: 12, "\(identifier): the menu \(menuFrame) ends at the row's trailing edge \(rowFrame)", file: file, line: line)
            XCTAssertGreaterThanOrEqual(menuFrame.midX, rowFrame.midX, "\(identifier): the menu \(menuFrame) is on the row's trailing side \(rowFrame)", file: file, line: line)
        }
        // The row is still drawn: the title's ink is on screen in the row's leading quarter, which
        // the menu doesn't cover.
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(identifier) open"
        add(attachment)
        if let image = screenshot.image.cgImage, let ink = RowInk(image) {
            let scale = CGFloat(ink.width) / max(app.windows.firstMatch.frame.width, 1)
            let leadingQuarter = mirrored
                ? Int((rowFrame.maxX - rowFrame.width / 4) * scale)..<Int(rowFrame.maxX * scale)
                : Int(rowFrame.minX * scale)..<Int((rowFrame.minX + rowFrame.width / 4) * scale)
            let rows = Int(rowFrame.minY * scale)..<Int(min(rowFrame.maxY, rowFrame.minY + 44) * scale)
            let drawn = rows.contains { y in leadingQuarter.contains { x in ink.isInk(x: x, y: y) } }
            XCTAssertTrue(drawn, "\(identifier): the row's title is drawn while its menu is open", file: file, line: line)
        } else {
            XCTFail("no screenshot", file: file, line: line)
        }
        // Closed with a tap outside the menu, on the row's leading part, which stays where it was.
        let leadingPoint = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: mirrored ? rowFrame.maxX - 20 : rowFrame.minX + 20, dy: rowFrame.minY + 12))
        leadingPoint.tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 5), "\(identifier): the menu closed", file: file, line: line)
        settle()
        // The whole row is the target: a tap on its leading part, on the title, opens the same
        // menu at the same place.
        leadingPoint.tap()
        XCTAssertTrue(first.appears(timeout: 5), "\(identifier): a tap on the title opens the menu", file: file, line: line)
        settle()
        let again = items.map(\.frame).reduce(items[0].frame) { $0.union($1) }
        XCTAssertEqual(again.minX, menuFrame.minX, accuracy: 1, "\(identifier): the menu opens at the same place", file: file, line: line)
        leadingPoint.tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 5), "\(identifier): the menu closed", file: file, line: line)
        settle()
    }

    /// Whether the app is laid out right to left: the navigation bar's back button or the
    /// Settings title is on the right, read from the open page's first row of text.
    @MainActor
    func isRightToLeft(_ app: XCUIApplication) -> Bool {
        app.launchArguments.contains("-NSForceRightToLeftWritingDirection")
    }

    @MainActor
    func testDimAfterRowStaysDrawnWhileItsMenuIsOpen() throws {
        let app = launch("denied", extraArguments: Self.dimAfterRowAtLaunch)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 20))
        assertMenuRowStaysDrawnWhileOpen(app, "settings.dimAfter", choices: [
            "1 Minute", "2 Minutes", "5 Minutes", "15 Minutes", "30 Minutes", "45 Minutes", "1 Hour", "Never",
        ])
    }

    @MainActor
    func testPinchRowStaysDrawnWhileItsMenuIsOpen() throws {
        let app = launch("slowSaving")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        openSettingsScreen(app)
        assertMenuRowStaysDrawnWhileOpen(app, "settings.pinch", choices: ["Switch Lenses", "Off"])
    }

    /// The Files row of HEIF and JPEG Copies, in one launch, upright; then right to left.
    /// The compression rows were removed on 2026-12-19: the copies are always at maximum quality.
    /// The HEIF bit depth row was removed on 2026-12-22: a HEIF copy is always 10-bit.
    /// The size row was removed on 2026-12-28: a copy always has the RAW's size.
    @MainActor
    func testFilesRowsStayDrawnWhileTheirMenusAreOpen() throws {
        for arguments in [[], Self.rightToLeft] {
            let app = launchOnSettingsPage(
                "denied", page: "settings.copies", title: "HEIF and JPEG Copies", extraArguments: arguments)
            assertMenuRowStaysDrawnWhileOpen(app, "settings.copies.colorSpace", choices: ["Display P3", "sRGB"])
            app.terminate()
        }
    }

    /// The defaults are what they were (issue #241): Color Space on Display P3. A choice made by
    /// name takes. No compression (2026-12-19), HEIF bit depth (2026-12-22) or size (2026-12-28) row is shown.
    ///
    /// Each menu row's accessibility element is the system button that opens the menu
    /// (`SettingsMenuButton`): the row holds that one button, and its label is the title, the
    /// value and the explanation, in that order. A UI test can't read the hint
    /// ("Opens the choices.", string 421) or activate the element as VoiceOver does; both are in
    /// the device check.
    @MainActor
    func testFilesMenusKeepTheirDefaultsAndChooseByName() throws {
        let app = launchOnSettingsPage("denied", page: "settings.copies", title: "HEIF and JPEG Copies")
        XCTAssertFalse(app.descendants(matching: .any)["settings.copies.heifCompression"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["settings.copies.jpegCompression"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["settings.copies.heifBitDepth"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["settings.copies.copySize"].exists)
        let spaceRow = settingsElement(app, "settings.copies.colorSpace")
        XCTAssertTrue(row(spaceRow, shows: "Display P3"))
        let menu = spaceRow.buttons.firstMatch
        XCTAssertTrue(menu.label.hasPrefix("Color Space, Display P3, Display P3 keeps the camera's colors"), menu.label)
        // One button, the menu's. The UI test's tree also lists elements hidden from VoiceOver
        // (the mark, hidden since 1.0, is listed), so the drawn row's texts are listed too, and
        // that VoiceOver skips them is in the device check.
        XCTAssertEqual(spaceRow.buttons.count, 1, "one button, the menu's: \(spaceRow.debugDescription)")
        XCTAssertTrue(menu.isEnabled)
        chooseCopiesOption(app, "sRGB", inRow: "settings.copies.colorSpace")
        XCTAssertTrue(row(settingsElement(app, "settings.copies.colorSpace"), shows: "sRGB"))
    }
}
