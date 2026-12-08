import CoreGraphics
import XCTest

/// The one alignment rule of Settings rows (issue #173; docs/design/release-1.1.md, section 28),
/// measured in the pixels of each row's screenshot: the chevron or the menu's mark is centered on
/// the title's first line, not on the row, and every mark ends at the same trailing edge. Checked
/// at the default and the largest text size, in light and dark; the shard runs it on the
/// narrowest iPhone and on iPad.
extension NopeAppUITests {
    /// The rows with a value or a choice that the "denied" scenario shows: page rows with a
    /// chevron, and Dim After, a menu.
    static let alignedSettingsRows = [
        "settings.copies", "settings.details", "settings.whenSharing", "settings.fastShutter", "settings.shootingModes",
        "settings.overlays", "settings.dimAfter",
    ]

    /// A row's ink: the sharp edges of its text and symbols.
    ///
    /// On iPad the Settings sheet is translucent, so the background is not one color: blurred
    /// shapes from the camera behind it show through. Those change slowly from pixel to pixel,
    /// and text does not, so a pixel is ink when it differs clearly from the pixel two to its left
    /// or two above it.
    struct RowInk {
        /// The screenshot's width and height in pixels.
        let width: Int, height: Int
        /// The pixels, 8-bit RGBA.
        let bytes: [UInt8]
        /// How far away, in pixels, the compared pixel is.
        static let step = 2

        init?(_ image: CGImage) {
            let width = image.width, height = image.height
            guard width > 4, height > 4, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
            self.width = width
            self.height = height
            var bytes = [UInt8](repeating: 0, count: width * height * 4)
            let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
                guard let context = CGContext(
                    data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                return true
            }
            guard drawn else { return nil }
            self.bytes = bytes
        }

        /// The color difference of two pixels, summed over red, green and blue.
        func difference(_ a: (x: Int, y: Int), _ b: (x: Int, y: Int)) -> Int {
            let i = (a.y * width + a.x) * 4, j = (b.y * width + b.x) * 4
            return abs(Int(bytes[i]) - Int(bytes[j])) + abs(Int(bytes[i + 1]) - Int(bytes[j + 1]))
                + abs(Int(bytes[i + 2]) - Int(bytes[j + 2]))
        }

        /// Whether a pixel is ink: an edge, clearly unlike a near neighbor.
        ///
        /// - Parameters:
        ///   - x: The pixel's column.
        ///   - y: The pixel's row.
        ///   - acrossOnly: Whether to compare with the pixel to the left only, so a line across
        ///     the whole row (the separator under it) is not ink.
        func isInk(x: Int, y: Int, acrossOnly: Bool = false) -> Bool {
            let step = Self.step
            if x >= step, difference((x, y), (x - step, y)) > 90 { return true }
            if !acrossOnly, y >= step, difference((x, y), (x, y - step)) > 90 { return true }
            return false
        }

        /// The rows of pixels with ink in a range of columns.
        func inkRows(in columns: Range<Int>) -> [Int] {
            (0..<height).filter { y in columns.contains { isInk(x: $0, y: y) } }
        }

        /// The rightmost column with ink across the row (not the separator), or `nil`.
        var rightmostInk: Int? {
            (0..<width).reversed().first { x in (0..<height).contains { isInk(x: x, y: $0, acrossOnly: true) } }
        }

        /// The leftmost column with ink across the row (not the separator), or `nil`: the mark's
        /// outer edge in a right-to-left layout.
        var leftmostInk: Int? {
            (0..<width).first { x in (0..<height).contains { isInk(x: x, y: $0, acrossOnly: true) } }
        }

        /// The first run of ink rows in a range of columns: the title's first line when the
        /// columns are the row's leading part.
        ///
        /// - Parameters:
        ///   - columns: The columns.
        ///   - gap: The most rows without ink inside one run: an "i"'s dot stands a little above
        ///     its letter, and with no gap allowed a first line that starts with dots ("ssion" in
        ///     the leading part of a right-to-left row) was read as the dots alone.
        func firstLine(in columns: Range<Int>, gap: Int = 0) -> ClosedRange<Int>? {
            let rows = inkRows(in: columns)
            guard let first = rows.first else { return nil }
            var last = first
            for row in rows.dropFirst() {
                guard row <= last + 1 + gap else { break }
                last = row
            }
            return first...last
        }
    }

    /// Measures one row: where the title's first line is, and where the mark is.
    ///
    /// - Parameters:
    ///   - row: The row.
    ///   - mirrored: Whether the layout is right to left: the title is then at the right edge and
    ///     the mark at the left.
    /// - Returns: The title's first line and the mark's rows, in pixels of the row's screenshot,
    ///   and the mark's trailing edge in points on screen.
    @MainActor
    func measureRow(
        _ row: XCUIElement, mirrored: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) -> (title: ClosedRange<Int>, mark: ClosedRange<Int>, trailing: CGFloat)? {
        let screenshot = row.screenshot()
        // Kept with a failed test only, to show what was measured.
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = row.identifier
        add(attachment)
        guard let image = screenshot.image.cgImage, let ink = RowInk(image) else {
            XCTFail("no screenshot of \(row.identifier)", file: file, line: line)
            return nil
        }
        let scale = CGFloat(ink.width) / max(row.frame.width, 1)
        // The title starts at the leading edge: its first line is the first run of ink there.
        let quarter = max(1, ink.width / 4)
        let leading = mirrored ? (ink.width - quarter)..<ink.width : 0..<quarter
        // The mark is the last thing at the trailing edge, about 6 points wide.
        // A dot's gap above its letter is about 1 point at the default size and 3 at the largest;
        // the gap between lines is wider.
        let dotGap = Int(3 * scale)
        guard let title = ink.firstLine(in: leading, gap: dotGap), let right = ink.rightmostInk, let left = ink.leftmostInk else {
            XCTFail("no ink in \(row.identifier)", file: file, line: line)
            return nil
        }
        if mirrored {
            let markColumns = left..<min(ink.width, left + Int(6 * scale) + 1)
            guard let mark = ink.firstLine(in: markColumns) else { return nil }
            return (title, mark, row.frame.minX + CGFloat(left) / scale)
        }
        // Its first run of ink: at the largest text sizes the explanation under the title runs
        // to the same edge, below the mark.
        let markColumns = max(0, right - Int(6 * scale))..<(right + 1)
        guard let mark = ink.firstLine(in: markColumns) else { return nil }
        return (title, mark, row.frame.minX + CGFloat(right + 1) / scale)
    }

    /// Checks aligned rows on the open Settings screen.
    ///
    /// - Parameters:
    ///   - app: The app, with Settings open.
    ///   - rows: The rows' identifiers; Fast Shutter's chevron is the edge the others are held to.
    ///   - mirrored: Whether the layout is right to left.
    @MainActor
    func assertSettingsRowsAligned(
        _ app: XCUIApplication, rows: [String] = NopeAppUITests.alignedSettingsRows, mirrored: Bool = false,
        reference: String = "settings.fastShutter", marksOnFirstLine: Bool = true, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        var trailingEdges: [String: CGFloat] = [:]
        for identifier in rows {
            let row = settingsElement(app, identifier)
            XCTAssertTrue(row.exists && row.isHittable, "\(identifier) is on screen", file: file, line: line)
            guard let measured = measureRow(row, mirrored: mirrored, file: file, line: line) else { continue }
            let center = (measured.mark.lowerBound + measured.mark.upperBound) / 2
            XCTAssertTrue(
                !marksOnFirstLine || measured.title.contains(center),
                "\(identifier): the mark (rows \(measured.mark)) is centered on the title's first line (rows \(measured.title))",
                file: file, line: line)
            XCTAssertLessThan(
                measured.mark.count, measured.title.count * 2, "\(identifier): the mark is one line's size", file: file, line: line)
            trailingEdges[identifier] = measured.trailing
        }
        // Every mark ends at the same trailing edge: the menu's mark at the chevrons' edge. The
        // menu row's frame ends where the chevrons' rows end, and its mark's ink ends a little
        // inside it, more at larger text: about 2 points at the default size and 3.5 at the
        // largest (iPhone and iPad Simulator, iOS 27.2). That is the menu symbol's own side
        // bearing, wider than the chevron's, so ink within 4 points counts as one edge; a frame
        // that stops short of the row's edge (6 points on iPad before the menu row filled it)
        // fails.
        guard let reference = trailingEdges[reference] else { return }
        for (identifier, edge) in trailingEdges {
            XCTAssertEqual(edge, reference, accuracy: 4, "\(identifier) ends at the chevrons' edge", file: file, line: line)
        }
    }

    @MainActor
    func testSettingsRowsAlignTheirMarksWithTheTitlesFirstLine() throws {
        // Light, then dark in the same run on iPhone (``inLightAndDark(navigationBar:_:_:)``).
        inLightAndDark(navigationBar: "Settings", {
            let app = launch("denied")
            openSettingsScreen(app)
            return app
        }) { app in
            assertSettingsRowsAligned(app)
        }
    }

    /// Pinch, the other menu row, where the device has two rear lenses or more: its mark is on
    /// the title's first line and ends at Fast Shutter's chevron's edge.
    @MainActor
    func testPinchRowAlignsWithTheChevrons() throws {
        let app = launch("slowSaving")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        openSettingsScreen(app)
        assertSettingsRowsAligned(app, rows: ["settings.fastShutter", "settings.pinch", "settings.dimAfter"])
    }

    /// Right to left the rows mirror: the titles at the right edge, and every mark on the title's
    /// first line at one edge on the left.
    @MainActor
    func testSettingsRowsAlignRightToLeft() throws {
        let app = launch("denied", extraArguments: Self.rightToLeft)
        openSettingsScreen(app)
        assertSettingsRowsAligned(app, mirrored: true)
    }

    /// At the largest text size the value moves under the title and the mark stays on the
    /// title's first line.
    @MainActor
    func testSettingsRowsAlignAtTheLargestTextSize() throws {
        let app = launch("denied", extraArguments: Self.largestTextSize)
        openSettingsScreen(app)
        assertSettingsRowsAligned(app)
        let overlays = settingsElement(app, "settings.overlays")
        XCTAssertTrue(row(overlays, shows: "Viewfinder Overlays"), overlays.debugDescription)
        try audit(app, afterScrolling: true, checksContrast: !isPad)
    }

    // Issue #220, section 5: the HEIF and JPEG Copies, Formats and Photo Size pages.

    /// The five Files rows of HEIF and JPEG Copies, each a menu.
    static let copiesFilesRows = [
        "settings.copies.heifCompression", "settings.copies.heifBitDepth", "settings.copies.jpegCompression",
        "settings.copies.colorSpace", "settings.copies.copySize",
    ]

    /// The leading edge of each line of ink in a row's leading part, in pixels: where each line of
    /// the title and, when stacked, of the value starts.
    ///
    /// - Parameters:
    ///   - row: The row.
    ///   - mirrored: Whether the layout is right to left; the edges are then the lines' right ends.
    /// - Returns: One edge per line, top to bottom, and the pixels per point.
    @MainActor
    func lineLeadingEdges(_ row: XCUIElement, mirrored: Bool = false, within visible: CGRect? = nil) -> (edges: [Int], scale: CGFloat)? {
        guard let image = row.screenshot().image.cgImage, let ink = RowInk(image) else { return nil }
        let scale = CGFloat(ink.width) / max(row.frame.width, 1)
        let half = ink.width / 2
        let columns = mirrored ? half..<ink.width : 0..<half
        // Only the part of the row that is on screen: a row taller than the iPad popover's list,
        // or cut by its foot, takes in what is drawn outside the popover.
        var rows = 0..<ink.height
        if let visible {
            let shown = visible.intersection(row.frame)
            let top = max(0, min(ink.height, Int((shown.minY - row.frame.minY) * scale)))
            let bottom = max(top, min(ink.height, Int((shown.maxY - row.frame.minY) * scale)))
            rows = top..<bottom
        }
        var runs: [(edge: Int, height: Int)] = []
        var lineStart: Int?
        var current: Int?
        for y in rows {
            let inkColumns = columns.filter { ink.isInk(x: $0, y: y, acrossOnly: true) }
            if let edge = mirrored ? inkColumns.max() : inkColumns.min() {
                if lineStart == nil { lineStart = y }
                current = current.map { mirrored ? max($0, edge) : min($0, edge) } ?? edge
            } else if let start = lineStart, let found = current {
                runs.append((found, y - start))
                lineStart = nil
                current = nil
            }
        }
        if let start = lineStart, let found = current { runs.append((found, rows.upperBound - start)) }
        // A run much shorter than a line is a descender left on its own ("p" of "keeps" on iPad
        // at the largest size, alone in the leading half), not a line of text.
        let tallest = runs.map(\.height).max() ?? 0
        let edges = runs.filter { $0.height * 5 >= tallest * 2 }.map(\.edge)
        return (edges, scale)
    }

    /// Checks that no line of a row is indented from its title: a value stacked under the title
    /// starts at the title's leading edge (issue #220, section 4). A line may start up to 4
    /// points in, for a letter's own side bearing: "J" starts about 2.7 points in from "M" at the
    /// largest size. The indent the issue reported was about 12 points.
    @MainActor
    func assertNoLineIndented(_ app: XCUIApplication, _ identifier: String, mirrored: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        let row = settingsElement(app, identifier)
        // Wholly inside the list first: a row the iPad popover cuts off at its foot takes in, in
        // its screenshot, what is drawn under the popover.
        // The list under the navigation bar, cut to the popover on iPad, whose list runs on
        // under its rounded foot.
        let list = settingsList(app) ?? app.collectionViews.firstMatch
        let popover = app.popovers.firstMatch
        func visible() -> CGRect {
            let barBottom = app.navigationBars.firstMatch.frame.maxY
            var frame = popover.exists ? list.frame.intersection(popover.frame) : list.frame
            if barBottom > frame.minY { frame = CGRect(x: frame.minX, y: barBottom, width: frame.width, height: max(0, frame.maxY - barBottom)) }
            return frame
        }
        // Until the row's top is on screen with room under it; a row taller than the list can't
        // be wholly shown, and only its part on screen is measured.
        func topShown() -> Bool {
            let area = visible()
            return row.frame.minY >= area.minY && row.frame.minY <= area.maxY - min(160, area.height / 2)
        }
        for _ in 0..<8 where list.exists && !visible().contains(row.frame) && !topShown() {
            // Up when the row runs past the list's foot, down when past its top.
            let up = row.frame.minY > visible().minY
            let area = visible()
            let origin = app.coordinate(withNormalizedOffset: .zero)
            func point(_ fraction: CGFloat) -> XCUICoordinate {
                origin.withOffset(CGVector(dx: area.midX, dy: area.minY + area.height * fraction))
            }
            point(up ? 0.7 : 0.3).press(forDuration: 0.05, thenDragTo: point(up ? 0.4 : 0.6))
            settle()
        }
        guard let measured = lineLeadingEdges(row, mirrored: mirrored, within: list.exists ? visible() : nil),
            let first = measured.edges.first
        else {
            XCTFail("no lines in \(identifier)", file: file, line: line)
            return
        }
        for edge in measured.edges.dropFirst() {
            let indent = CGFloat(mirrored ? first - edge : edge - first) / measured.scale
            XCTAssertLessThanOrEqual(indent, 4, "\(identifier): a line starts \(indent) points in from the title", file: file, line: line)
        }
    }

    /// HEIF and JPEG Copies: every Files row's mark on its title's first line, at one trailing
    /// edge, at the default size; at the largest size the values stack under their titles at the
    /// same leading edge, with no indent.
    @MainActor
    func testCopiesRowsAlignTheirMarks() throws {
        let app = launchOnSettingsPage("denied", page: "settings.copies", title: "HEIF and JPEG Copies")
        assertSettingsRowsAligned(app, rows: Self.copiesFilesRows, reference: "settings.copies.heifCompression")
        app.terminate()
        let largest = launchOnSettingsPage(
            "denied", page: "settings.copies", title: "HEIF and JPEG Copies", extraArguments: Self.largestTextSize)
        // At the largest size on an iPhone "Compression" doesn't fit beside the mark, so the
        // title takes the row's width and the mark moves to the value's line (design section 4):
        // every mark still ends at one trailing edge.
        assertSettingsRowsAligned(
            largest, rows: Self.copiesFilesRows, reference: "settings.copies.heifCompression", marksOnFirstLine: false)
        for identifier in Self.copiesFilesRows {
            assertNoLineIndented(largest, identifier)
        }
    }

    /// Right to left, the Copies rows mirror.
    @MainActor
    func testCopiesRowsAlignRightToLeft() throws {
        let app = launchOnSettingsPage("denied", page: "settings.copies", title: "HEIF and JPEG Copies", extraArguments: Self.rightToLeft)
        assertSettingsRowsAligned(app, rows: Self.copiesFilesRows, mirrored: true, reference: "settings.copies.heifCompression")
    }

    /// Formats: Paired with RAW, a row that pushes its page, has its chevron on the title's first
    /// line, not centered on the row as the system's pushed picker had it; its page lists HEIF and
    /// JPEG with a checkmark, and choosing one goes back to the row with the new value.
    @MainActor
    func testPairedWithRAWRowAlignsAndOpensItsPage() throws {
        let app = launchOnSettingsPage("denied", page: "settings.formats", title: "Formats")
        // RAW only by default (issue #80): HEIF and JPEG too, so the row is offered.
        app.buttons["HEIF"].tap()
        app.buttons["JPEG"].tap()
        let identifier = "settings.formats.pairedWithRAW"
        XCTAssertTrue(app.descendants(matching: .any)[identifier].appears(timeout: 5))
        assertSettingsRowsAligned(app, rows: [identifier], reference: identifier)
        let row = settingsElement(app, identifier)
        XCTAssertTrue(row.label.hasPrefix("Paired with RAW"), row.label)
        // The value is read as the row's value, as the system's pushed picker had it.
        XCTAssertEqual(row.value as? String, "HEIF")
        row.tap()
        XCTAssertTrue(app.navigationBars["Paired with RAW"].appears(timeout: 5))
        // Only the choices: no first row that repeats the title (issue #220, finding 3.1).
        XCTAssertFalse(app.cells.staticTexts["Paired with RAW"].exists)
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        app.buttons["JPEG"].tap()
        XCTAssertTrue(app.navigationBars["Formats"].appears(timeout: 5), "choosing went back to Formats")
        XCTAssertEqual(settingsElement(app, identifier).value as? String, "JPEG")
    }

    /// Photo Size: one row per lens without RAW, each with its chevron on the title's first line
    /// at one trailing edge; its page lists the largest size first (issue #241).
    @MainActor
    func testPhotoSizeRowsAlignAndListTheLargestFirst() throws {
        let app = launch("noRAW")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        openSettingsScreen(app)
        settingsElement(app, "settings.photoSize").tap()
        XCTAssertTrue(app.navigationBars["Photo Size"].appears(timeout: 10))
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "settings.photoSize."))
            .allElementsBoundByIndex.map(\.identifier)
        XCTAssertFalse(rows.isEmpty, "a row per lens")
        assertSettingsRowsAligned(app, rows: rows, reference: rows[0])
        let first = settingsElement(app, rows[0])
        first.tap()
        XCTAssertTrue(app.navigationBars.element(boundBy: 0).appears(timeout: 5))
        let sizes = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", " MP (")).allElementsBoundByIndex.compactMap {
            Int($0.label.split(separator: " ").first ?? "")
        }
        XCTAssertGreaterThan(sizes.count, 1, "the lens offers sizes")
        XCTAssertEqual(sizes, sizes.sorted(by: >), "the largest size first: \(sizes)")
        // The default is unchanged: the smallest size, the last item, has the checkmark.
        let smallest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(sizes.last ?? 0) MP")).firstMatch
        XCTAssertTrue(smallest.isSelected, smallest.debugDescription)
    }
}
