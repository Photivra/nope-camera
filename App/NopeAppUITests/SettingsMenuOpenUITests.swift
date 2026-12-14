import XCTest

/// The menu rows of Settings while their menu is open (issue #220, section 1 and section 5;
/// docs/design/release-1.1-final.md, section 4): the row stays drawn, its title on screen, and
/// the menu opens in the row's trailing half, from the value. Before, the whole row was the
/// menu's label, which the system moves into the open menu, so the row went blank and the menu
/// opened over its middle.
///
/// Each menu is also read for its order (issue #241, design section 18): the highest quality
/// first, and System Default last.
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

    /// The compression menus' choices in their order (issue #241, decision 127).
    static let compressionMenuChoices = ["Maximum Quality", "High Quality", "Medium Quality", "System Default"]

    @MainActor
    func testDimAfterRowStaysDrawnWhileItsMenuIsOpen() throws {
        let app = launch("denied", extraArguments: Self.dimAfterRowAtLaunch)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 20))
        assertMenuRowStaysDrawnWhileOpen(app, "settings.dimAfter", choices: ["1 Minute", "2 Minutes", "5 Minutes", "Never"])
    }

    @MainActor
    func testPinchRowStaysDrawnWhileItsMenuIsOpen() throws {
        let app = launch("slowSaving")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        openSettingsScreen(app)
        assertMenuRowStaysDrawnWhileOpen(app, "settings.pinch", choices: ["Switch Lenses", "Off"])
    }

    /// The five Files rows of HEIF and JPEG Copies, in one launch, upright; then right to left.
    @MainActor
    func testFilesRowsStayDrawnWhileTheirMenusAreOpen() throws {
        for arguments in [[], Self.rightToLeft] {
            let app = launchOnSettingsPage(
                "denied", page: "settings.copies", title: "HEIF and JPEG Copies", extraArguments: arguments)
            assertMenuRowStaysDrawnWhileOpen(app, "settings.copies.heifCompression", choices: Self.compressionMenuChoices)
            assertMenuRowStaysDrawnWhileOpen(app, "settings.copies.heifBitDepth", choices: ["10-bit", "8-bit"])
            assertMenuRowStaysDrawnWhileOpen(app, "settings.copies.jpegCompression", choices: Self.compressionMenuChoices)
            assertMenuRowStaysDrawnWhileOpen(app, "settings.copies.colorSpace", choices: ["Display P3", "sRGB"])
            assertMenuRowStaysDrawnWhileOpen(app, "settings.copies.copySize", choices: ["Full Size", "Half Size", "Quarter Size"])
            app.terminate()
        }
    }

    /// The defaults are what they were (issue #241): HEIF Compression on System Default, the
    /// last item; JPEG Compression on Maximum Quality; HEIF Bit Depth on 10-bit. A choice made by
    /// name takes.
    ///
    /// Each menu row's accessibility element is the system button that opens the menu
    /// (`SettingsMenuButton`): the row holds that one button, and its label is the title, the
    /// value and the explanation, in that order. A UI test can't read the hint
    /// ("Opens the choices.", string 421) or activate the element as VoiceOver does; both are in
    /// the device check.
    @MainActor
    func testFilesMenusKeepTheirDefaultsAndChooseByName() throws {
        let app = launchOnSettingsPage("denied", page: "settings.copies", title: "HEIF and JPEG Copies")
        XCTAssertTrue(row(settingsElement(app, "settings.copies.heifCompression"), shows: "System Default"))
        XCTAssertTrue(row(settingsElement(app, "settings.copies.jpegCompression"), shows: "Maximum Quality"))
        XCTAssertTrue(row(settingsElement(app, "settings.copies.heifBitDepth"), shows: "10-bit"))
        let heifRow = settingsElement(app, "settings.copies.heifCompression")
        let menu = heifRow.buttons.firstMatch
        XCTAssertTrue(menu.label.hasPrefix("HEIF Compression, System Default, Lower quality makes smaller files"), menu.label)
        // One button, the menu's. The UI test's tree also lists elements hidden from VoiceOver
        // (the mark, hidden since 1.0, is listed), so the drawn row's texts are listed too, and
        // that VoiceOver skips them is in the device check.
        XCTAssertEqual(heifRow.buttons.count, 1, "one button, the menu's: \(heifRow.debugDescription)")
        XCTAssertTrue(menu.isEnabled)
        chooseCopiesOption(app, "8-bit", inRow: "settings.copies.heifBitDepth")
        XCTAssertTrue(row(settingsElement(app, "settings.copies.heifBitDepth"), shows: "8-bit"))
        chooseCopiesOption(app, "Medium Quality", inRow: "settings.copies.heifCompression")
        XCTAssertTrue(row(settingsElement(app, "settings.copies.heifCompression"), shows: "Medium Quality"))
    }
}
