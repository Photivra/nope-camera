import XCTest

/// The names the viewer's layout tests find buttons by.
@MainActor
private enum ViewerLayoutNames {
    /// A button by its English name, or that name twice in the double-length pseudo-language.
    static func button(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ OR label == %@", name, name + " " + name)).firstMatch
    }

    /// Whether a label is an English name, once or twice.
    static func isNamed(_ label: String, _ name: String) -> Bool {
        label == name || label == name + " " + name
    }
}

/// UI tests of the Last Photo viewer's one layout system (issues #222 and #217;
/// docs/design/release-1.1-final.md, section 6): the photo area, the facts block and the actions in
/// each arrangement, with a photo and in the released-preview state, on iPhone and iPad, upright
/// and sideways or in landscape, at the default and the largest text sizes, each with the audit
/// for clipped text, contrast and hit regions.
///
/// What they check: nothing is drawn above the photo; the facts block is one element named Photo
/// Details; Share… and Open in Photos are one row of cells of one width on iPhone upright; the
/// column holds the facts, the actions and Close as one group, 20 points apart; Close has Last
/// Photo's frame; no action covers another or leaves the window; the released-preview note is
/// in the photo area, 280 to 480 points wide on iPad, never in the column; and VoiceOver reads the
/// photo, the facts, Share…, Open in Photos, then Close.
extension NopeAppUITests {
    /// The largest text size that keeps the row of actions (extra extra extra large).
    private static let largestRowTextSize = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]

    /// The narrowest cell of the action bar, in points (design 6.2, "Row").
    private static let rowCellMinimumWidth: CGFloat = 96

    /// The space between the column's facts, actions and Close, in points (design 6.2,
    /// "Column").
    private static let columnSpacing: CGFloat = 20

    /// Apple's double-length pseudo-language: every localized string is shown twice ("Close
    /// Close"), which stands in for a long translation (design 6.2: the actions and the facts at
    /// the largest row size and with double-length text).
    private static let doubleLength = ["-NSDoubleLocalizedStrings", "YES"]

    /// The viewer's parts, found by the names and identifiers VoiceOver and Voice Control use.
    @MainActor
    private struct ViewerParts {
        let photo: XCUIElement
        let facts: XCUIElement
        let share: XCUIElement
        let openInPhotos: XCUIElement
        let close: XCUIElement

        init(_ app: XCUIApplication) {
            photo = app.descendants(matching: .any)["ViewerPhoto"]
            facts = app.buttons["viewer.facts"]
            share = app.buttons["viewer.share"]
            openInPhotos = ViewerLayoutNames.button(app, "Open in Photos")
            close = ViewerLayoutNames.button(app, "Close")
        }
    }

    /// Takes a photo with the shutter and waits until Last Photo says it was saved.
    @MainActor
    private func layoutTakePhoto(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let shutter = ViewerLayoutNames.button(app, "Take Photo")
        XCTAssertTrue(shutter.appears(timeout: 15), file: file, line: line)
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { shutter.isEnabled }, file: file, line: line)
        shutter.tap()
        // By name once or twice, so the double-length pseudo-language finds it too.
        let thumbnail = ViewerLayoutNames.button(app, "Last Photo")
        let saved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS %@", "Saved"), object: thumbnail)
        XCTAssertEqual(XCTWaiter().wait(for: [saved], timeout: 15), .completed, "Last Photo didn't say Saved", file: file, line: line)
        XCTAssertTrue(thumbnail.appears(timeout: 10), file: file, line: line)
    }

    /// Opens the viewer from Last Photo, after any transition, and returns Last Photo's frame on
    /// the camera.
    @MainActor
    @discardableResult
    private func layoutOpenViewer(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> CGRect {
        let thumbnail = ViewerLayoutNames.button(app, "Last Photo")
        XCTAssertTrue(thumbnail.appears(timeout: 10), file: file, line: line)
        settle()
        let frame = thumbnail.frame
        thumbnail.tap()
        XCTAssertTrue(ViewerParts(app).photo.appears(timeout: 10), "the viewer didn't open", file: file, line: line)
        settle()
        return frame
    }

    /// Closes the viewer with Close and waits for the camera.
    @MainActor
    private func layoutCloseViewer(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let parts = ViewerParts(app)
        parts.close.tap()
        XCTAssertTrue(waitUntil(timeout: .seconds(10)) { !parts.photo.exists }, "the viewer didn't close", file: file, line: line)
        XCTAssertTrue(ViewerLayoutNames.button(app, "Last Photo").appears(timeout: 10), file: file, line: line)
    }

    /// Sends the app to the background and back, which releases the previews and the held files
    /// (decision V7, decision 36): the viewer then shows the fallback, and Share… is dimmed with
    /// its note.
    @MainActor
    private func releasePreviews(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(
            app.wait(for: .runningBackgroundSuspended, timeout: 10) || app.state == .runningBackground, file: file, line: line)
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), file: file, line: line)
    }

    /// Asserts that a frame is Last Photo's, within half a point (issue #143, decision 93 (a)).
    private func assertSameFrame(
        _ close: CGRect, _ lastPhoto: CGRect, _ context: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(close.minX, lastPhoto.minX, accuracy: 0.5, "\(context): Close's x", file: file, line: line)
        XCTAssertEqual(close.minY, lastPhoto.minY, accuracy: 0.5, "\(context): Close's y", file: file, line: line)
        XCTAssertEqual(close.width, lastPhoto.width, accuracy: 0.5, "\(context): Close's width", file: file, line: line)
        XCTAssertEqual(close.height, lastPhoto.height, accuracy: 0.5, "\(context): Close's height", file: file, line: line)
    }

    /// Asserts that no two of the frames overlap and each is inside the window.
    @MainActor
    private func assertApart(
        _ app: XCUIApplication, _ elements: [XCUIElement], _ context: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let window = app.windows.firstMatch.frame
        let frames = elements.map(\.frame)
        for (index, frame) in frames.enumerated() {
            XCTAssertTrue(window.insetBy(dx: -0.5, dy: -0.5).contains(frame), "\(context): \(elements[index]) leaves the window: \(frame)", file: file, line: line)
            for other in frames[(index + 1)...] {
                XCTAssertFalse(frame.insetBy(dx: 0.5, dy: 0.5).intersects(other), "\(context): \(frame) covers \(other)", file: file, line: line)
            }
        }
    }

    /// The order in which the accessibility tree lists the viewer's parts, which is the order
    /// VoiceOver reads them: the indices of the photo, the facts, Share…, Open in Photos and
    /// Close in a depth-first walk of the app's snapshot, or `nil` for a part not found.
    @MainActor
    private func readingOrder(_ app: XCUIApplication) throws -> [Int?] {
        var order = [XCUIElementSnapshot]()
        func walk(_ snapshot: XCUIElementSnapshot) {
            order.append(snapshot)
            snapshot.children.forEach(walk)
        }
        walk(try app.snapshot())
        // The camera's own elements are listed under the full-screen cover too; the viewer's are
        // the last ones with these names.
        let matches: [(XCUIElementSnapshot) -> Bool] = [
            { $0.identifier == "ViewerPhoto" },
            { $0.elementType == .button && $0.identifier == "viewer.facts" },
            { $0.elementType == .button && $0.identifier == "viewer.share" },
            { $0.elementType == .button && ViewerLayoutNames.isNamed($0.label, "Open in Photos") },
            { $0.elementType == .button && ViewerLayoutNames.isNamed($0.label, "Close") },
        ]
        return matches.map { match in order.lastIndex(where: match) }
    }

    /// Asserts the VoiceOver order: photo, facts, Share…, Open in Photos, Close (design 6.4).
    @MainActor
    private func assertReadingOrder(_ app: XCUIApplication, _ context: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let order = try readingOrder(app)
        XCTAssertFalse(order.contains(nil), "\(context): a part is missing: \(order)", file: file, line: line)
        let found = order.compactMap { $0 }
        if found != found.sorted() {
            // What the tree lists from the photo on, for the report.
            var all = [XCUIElementSnapshot]()
            func walk(_ snapshot: XCUIElementSnapshot) {
                all.append(snapshot)
                snapshot.children.forEach(walk)
            }
            walk(try app.snapshot())
            let listed = all.enumerated().filter { $0.offset >= (found.min() ?? 0) }
                .map { "\($0.offset) \($0.element.elementType.rawValue) \($0.element.identifier) \($0.element.label)" }
            XCTFail("\(context): not photo, facts, Share…, Open in Photos, Close: \(order)\n\(listed.joined(separator: "\n"))", file: file, line: line)
        }
    }

    // MARK: - The row (iPhone upright)

    /// iPhone upright at the default size: nothing above the photo; the facts block one
    /// full-width row at least 44 points high under it; the action bar under the facts with Close
    /// at Last Photo's frame and Share… and Open in Photos in one row of cells of one width, at
    /// least 96 points; the reading order; the audit. Then at extra extra extra large, the largest
    /// size that keeps the row: still one row, Close in place, nothing clipped or covered. Both
    /// again in the double-length pseudo-language, where "Details" and the action names wrap
    /// inside the row and its cells.
    @MainActor
    func testViewerRowLayoutOnIPhone() throws {
        try XCTSkipIf(isPad, "iPhone only: the iPad uses the column in every orientation")
        let cases: [(String, [String])] = [
            ("default", []), ("extra extra extra large", Self.largestRowTextSize), ("double length", Self.doubleLength),
            ("double length, extra extra extra large", Self.doubleLength + Self.largestRowTextSize),
        ]
        for (context, arguments) in cases {
            let app = launch("noRAW", extraArguments: Self.signingOn + arguments)
            layoutTakePhoto(app)
            let lastPhoto = layoutOpenViewer(app)
            let parts = ViewerParts(app)
            let window = app.windows.firstMatch.frame
            XCTAssertTrue(parts.facts.exists, "\(context): no facts block")
            XCTAssertTrue(ViewerLayoutNames.isNamed(parts.facts.label, "Photo Details"), "\(context): \(parts.facts.label)")
            // Nothing above the photo: the status row is gone (design 6.2, "Row").
            let topElements = app.staticTexts.allElementsBoundByIndex.filter { $0.frame.maxY <= parts.photo.frame.minY + 0.5 && $0.frame.minY > 60 }
            XCTAssertTrue(topElements.isEmpty, "\(context): text above the photo: \(topElements.map(\.label))")
            // The facts row: full width, at least 44 high, under the photo.
            XCTAssertGreaterThanOrEqual(parts.facts.frame.minY, parts.photo.frame.maxY - 0.5, context)
            XCTAssertGreaterThanOrEqual(parts.facts.frame.height, 44, context)
            XCTAssertGreaterThan(parts.facts.frame.width, window.width * 0.9, "\(context): the facts aren't a full-width row")
            // The bar: under the facts; one row; cells of one width.
            for action in [parts.share, parts.openInPhotos, parts.close] {
                XCTAssertGreaterThanOrEqual(action.frame.minY, parts.facts.frame.maxY - 0.5, "\(context): \(action) isn't under the facts")
            }
            XCTAssertEqual(parts.share.frame.minY, parts.openInPhotos.frame.minY, accuracy: 0.5, "\(context): the actions aren't one row")
            XCTAssertEqual(parts.share.frame.width, parts.openInPhotos.frame.width, accuracy: 0.5, "\(context): the cells differ")
            XCTAssertGreaterThanOrEqual(parts.share.frame.width, Self.rowCellMinimumWidth - 0.5, context)
            XCTAssertLessThan(parts.close.frame.maxX, parts.share.frame.minX, "\(context): Close isn't leading")
            assertSameFrame(parts.close.frame, lastPhoto, context)
            assertApart(app, [parts.facts, parts.share, parts.openInPhotos, parts.close], context)
            try assertReadingOrder(app, context)
            try audit(app)
            app.terminate()
        }
    }

    // MARK: - The column (iPad, iPhone sideways)

    /// The column, on iPad in landscape and portrait (and on iPhone sideways): the facts, Share…
    /// and Open in Photos above Close as one group in the trailing column, 20 points apart,
    /// nothing above it; on iPad Close has Last Photo's frame; the reading order; the audit.
    /// Again in the double-length pseudo-language, where "Details" and the action names wrap
    /// inside the column, and on iPhone sideways at extra large and extra extra extra large, where
    /// even the compact group is taller than the space above Close and scrolls there (design 6.2:
    /// "the facts and actions scroll and Close stays").
    @MainActor
    func testViewerColumnLayout() throws {
        var cases: [(String, [String])] = [("", []), ("double length, ", Self.doubleLength)]
        if !isPad {
            cases += [("extra large, ", Self.extraLargeTextSize), ("extra extra extra large, ", Self.largestRowTextSize)]
        }
        for (language, arguments) in cases {
            try viewerColumnLayout(language, arguments)
        }
    }

    /// Extra large, a step above the default text size, where the iPhone's sideways column
    /// already scrolls (its compact group fits at the default size with 2 points to spare).
    private static let extraLargeTextSize = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"]

    /// The space between the column's scroll view and Close, in points (``compactColumnSpacing``
    /// in the viewer).
    private static let compactColumnSpacing: CGFloat = 12

    /// ``testViewerColumnLayout()`` in one language or at one text size.
    ///
    /// - Parameters:
    ///   - language: The language's or the size's words for the failure messages, or empty.
    ///   - arguments: The launch arguments that set the language or the size.
    @MainActor
    private func viewerColumnLayout(_ language: String, _ arguments: [String]) throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + arguments)
        layoutTakePhoto(app)
        let orientations: [UIDeviceOrientation] = isPad ? [.landscapeLeft, .portrait] : [.landscapeLeft]
        for orientation in orientations {
            let context = language + (orientation.isLandscape ? "landscape" : "portrait")
            if isPad { rotate(app, to: orientation) }
            let lastPhoto = layoutOpenViewer(app)
            if !isPad {
                rotate(app, to: orientation)
                let window = app.windows.firstMatch
                XCTAssertTrue(waitUntil(timeout: .seconds(10)) { window.frame.width > window.frame.height }, "the viewer didn't turn")
                settle()
            }
            let parts = ViewerParts(app)
            let photo = parts.photo.frame
            let group = [parts.facts, parts.share, parts.openInPhotos, parts.close]
            let windowFrame = app.windows.firstMatch.frame
            for part in group {
                XCTAssertGreaterThanOrEqual(part.frame.minX, photo.maxX - 0.5, "\(context): \(part) isn't in the trailing column")
                XCTAssertLessThanOrEqual(part.frame.maxX, windowFrame.maxX + 0.5, "\(context): \(part) runs past the column")
            }
            // The column scrolls when even the compact group is taller than the space above
            // Close: at a large text size or in a long translation on an iPhone sideways.
            let scroll = app.scrollViews["viewer.column.scroll"]
            if scroll.exists {
                XCTAssertFalse(isPad, "\(context): the iPad column scrolls")
                try assertScrollingColumn(app, scroll, context)
            } else {
                XCTAssertFalse(
                    language.hasPrefix("extra extra extra large"), "\(context): the iPhone's sideways column doesn't scroll")
                // Top to bottom, 20 points apart (a point of slack for the frames' rounding). On
                // an iPhone sideways the column is short, and the group is compact: the facts and
                // the actions 8 points apart, Close 12 below them.
                let frames = group.map(\.frame)
                let gaps = zip(frames, frames.dropFirst()).map { $1.minY - $0.maxY }
                let isFull = gaps.allSatisfy { abs($0 - Self.columnSpacing) <= 1 }
                let isCompact = !isPad && abs(gaps[0] - 8) <= 1 && abs(gaps[1] - 8) <= 1
                    && abs(gaps[2] - Self.compactColumnSpacing) <= 1
                XCTAssertTrue(isFull || isCompact, "\(context): gaps \(gaps), facts \(parts.facts.frame)")
                if isPad { XCTAssertTrue(isFull, "\(context): the iPad column isn't 20 points apart: \(gaps)") }
                assertApart(app, group, context)
            }
            if isPad { assertSameFrame(parts.close.frame, lastPhoto, context) }
            try assertReadingOrder(app, context)
            try audit(app)
            if !isPad { rotate(app, to: .portrait) }
            layoutCloseViewer(app)
        }
        app.terminate()
    }

    /// Asserts the scrolling column (design 6.2, decision 93 (a)): it opens at its top with the
    /// facts' first line (the Processed mark, the formats, the signing status) in view; Close is
    /// below the scroll view, 12 points apart, never under it, and hittable; dragging the group up
    /// and down leaves Close's frame as it was and Close hittable; the facts, Share… and Open in
    /// Photos can each be scrolled fully into view, 8 points apart. It ends back at the top.
    @MainActor
    private func assertScrollingColumn(
        _ app: XCUIApplication, _ scroll: XCUIElement, _ context: String, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let parts = ViewerParts(app)
        let window = app.windows.firstMatch.frame
        let area = scroll.frame
        let close = parts.close.frame
        // Opened at the top: the facts' top in the scroll view and in the window.
        XCTAssertGreaterThanOrEqual(parts.facts.frame.minY, area.minY - 0.5, "\(context): the facts open scrolled off: \(parts.facts.frame), \(area)", file: file, line: line)
        XCTAssertGreaterThanOrEqual(parts.facts.frame.minY, window.minY - 0.5, "\(context): the facts' top is above the window", file: file, line: line)
        // Close below the scroll view, never under it, and hittable.
        XCTAssertEqual(close.minY - area.maxY, Self.compactColumnSpacing, accuracy: 1, "\(context): Close \(close), scroll view \(area)", file: file, line: line)
        XCTAssertTrue(parts.close.isHittable, "\(context): Close isn't hittable", file: file, line: line)
        assertApart(app, [scroll, parts.close], context, file: file, line: line)
        // The compact group's lines, 8 points apart wherever they are scrolled.
        let frames = [parts.facts, parts.share, parts.openInPhotos].map(\.frame)
        for (upper, lower) in zip(frames, frames.dropFirst()) {
            XCTAssertEqual(lower.minY - upper.maxY, 8, accuracy: 1, "\(context): the compact group's gaps: \(frames)", file: file, line: line)
        }
        // Drag the group up to its end and back down to its top, noting each part seen whole.
        let names = ["facts", "Share…", "Open in Photos"]
        var whole = Set<String>()
        func note() {
            for (name, part) in zip(names, [parts.facts, parts.share, parts.openInPhotos])
            where area.insetBy(dx: -0.5, dy: -0.5).contains(part.frame) {
                whole.insert(name)
            }
            XCTAssertEqual(parts.close.frame, close, "\(context): Close moved as the column scrolled", file: file, line: line)
            XCTAssertTrue(parts.close.isHittable, "\(context): Close isn't hittable after a scroll", file: file, line: line)
        }
        // Short, slow drags inside the scroll view, well away from the window's edges: a swipe
        // that starts near the top edge pulls down the system's Notification Center instead.
        func drag(from start: CGFloat, to end: CGFloat) {
            let origin = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start))
            origin.press(
                forDuration: 0.05, thenDragTo: scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: end)),
                withVelocity: .slow, thenHoldForDuration: 0.2)
            settle()
            note()
        }
        note()
        for _ in 0..<4 { drag(from: 0.75, to: 0.35) }
        for _ in 0..<4 { drag(from: 0.35, to: 0.75) }
        XCTAssertEqual(whole, Set(names), "\(context): not every part of the column could be scrolled into view", file: file, line: line)
        XCTAssertGreaterThanOrEqual(parts.facts.frame.minY, area.minY - 0.5, "\(context): the column didn't scroll back to the facts", file: file, line: line)
    }

    // MARK: - The released preview (issue #217)

    /// The released-preview state in every arrangement of the device: the fallback and the note
    /// in the photo area, the note 280 to 480 points wide (iPad) and never in the column or the
    /// action bar, Share… dimmed in place, the audit; on iPad in landscape and portrait, on iPhone
    /// upright and sideways.
    @MainActor
    func testViewerReleasedPreviewLayout() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn)
        layoutTakePhoto(app)
        releasePreviews(app)
        let orientations: [UIDeviceOrientation] = [.portrait, .landscapeLeft]
        for orientation in orientations {
            let context = orientation.isLandscape ? "landscape" : "portrait"
            if isPad { rotate(app, to: orientation) }
            layoutOpenViewer(app)
            if !isPad, orientation.isLandscape {
                rotate(app, to: orientation)
                let window = app.windows.firstMatch
                XCTAssertTrue(waitUntil(timeout: .seconds(10)) { window.frame.width > window.frame.height }, "the viewer didn't turn")
            }
            let parts = ViewerParts(app)
            XCTAssertTrue(
                waitUntil(timeout: .seconds(10)) { (parts.photo.value as? String ?? "").contains("Preview Not Kept.") },
                "\(context): no fallback")
            XCTAssertTrue(parts.share.exists, "\(context): Share… isn't in place")
            XCTAssertFalse(parts.share.isEnabled, "\(context): Share… isn't dimmed")
            let note = app.descendants(matching: .any)["viewer.share.unavailable"]
            XCTAssertTrue(note.appears(timeout: 5), "\(context): no note")
            XCTAssertTrue(note.label.contains("Share it from Photos; When Sharing does not apply there."), note.label)
            // In the photo area, never among the actions.
            XCTAssertTrue(parts.photo.frame.insetBy(dx: -0.5, dy: -0.5).contains(note.frame), "\(context): the note isn't in the photo area: \(note.frame)")
            XCTAssertLessThanOrEqual(note.frame.width, 480.5, "\(context): the note is wider than 480 points")
            if isPad || orientation == .portrait {
                XCTAssertGreaterThanOrEqual(note.frame.width, 280, "\(context): the note is narrower than 280 points")
            }
            // Under the fallback's words, in the middle of the photo area, not at an edge.
            XCTAssertGreaterThan(note.frame.minY, parts.photo.frame.midY - 0.5, "\(context): the note is above the fallback")
            XCTAssertLessThan(note.frame.maxY, parts.photo.frame.maxY - 8, "\(context): the note is at the photo's edge")
            assertApart(app, [note, parts.facts, parts.share, parts.openInPhotos, parts.close], context)
            try audit(app)
            if !isPad, orientation.isLandscape { rotate(app, to: .portrait) }
            layoutCloseViewer(app)
        }
        if isPad { rotate(app, to: .portrait) }
    }

    // MARK: - The largest text sizes

    /// At accessibility text sizes: the photo at least 280 points high, then the facts as a
    /// full-width Photo Details row, then one full-width button for Share…, Open in Photos and
    /// Close, in that order, with the audit; and the released-preview state with its note.
    @MainActor
    func testViewerScrollingLayoutAtTheLargestTextSize() throws {
        let app = launch("noRAW", extraArguments: Self.signingOn + Self.largestTextSize)
        layoutTakePhoto(app)
        layoutOpenViewer(app)
        let parts = ViewerParts(app)
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(parts.photo.frame.height, 279)
        XCTAssertGreaterThanOrEqual(parts.facts.frame.minY, parts.photo.frame.maxY - 0.5, "the facts aren't under the photo")
        XCTAssertGreaterThan(parts.facts.frame.width, window.width * 0.8, "the facts aren't a full-width row")
        // Each row below the one before, Close last; scrolled into view as a person would.
        let rows = [parts.facts, parts.share, parts.openInPhotos, parts.close]
        for (upper, lower) in zip(rows, rows.dropFirst()) {
            XCTAssertGreaterThanOrEqual(lower.frame.minY, upper.frame.maxY - 0.5, "\(lower) isn't under \(upper)")
        }
        for row in rows {
            XCTAssertGreaterThan(row.frame.width, window.width * 0.8, "\(row) isn't full width")
        }
        try assertReadingOrder(app, "largest")
        try audit(app)
        layoutCloseViewer(app)
        releasePreviews(app)
        layoutOpenViewer(app)
        let note = app.descendants(matching: .any)["viewer.share.unavailable"]
        XCTAssertTrue(note.appears(timeout: 5), "no note at the largest size")
        // The photo area grows to hold the fallback and its note; the rows follow it.
        XCTAssertTrue(parts.photo.frame.insetBy(dx: -0.5, dy: -0.5).contains(note.frame), "the note isn't in the photo area: \(note.frame), \(parts.photo.frame)")
        XCTAssertLessThanOrEqual(note.frame.maxY, parts.facts.frame.minY + 0.5, "the note isn't above the facts")
        try audit(app)
    }
}
