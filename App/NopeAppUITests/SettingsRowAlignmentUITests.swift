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
        func firstLine(in columns: Range<Int>) -> ClosedRange<Int>? {
            let rows = inkRows(in: columns)
            guard let first = rows.first else { return nil }
            var last = first
            for row in rows.dropFirst() {
                guard row <= last + 1 else { break }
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
        guard let title = ink.firstLine(in: leading), let right = ink.rightmostInk, let left = ink.leftmostInk else {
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
        file: StaticString = #filePath, line: UInt = #line
    ) {
        var trailingEdges: [String: CGFloat] = [:]
        for identifier in rows {
            let row = settingsElement(app, identifier)
            XCTAssertTrue(row.exists && row.isHittable, "\(identifier) is on screen", file: file, line: line)
            guard let measured = measureRow(row, mirrored: mirrored, file: file, line: line) else { continue }
            let center = (measured.mark.lowerBound + measured.mark.upperBound) / 2
            XCTAssertTrue(
                measured.title.contains(center),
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
        guard let reference = trailingEdges["settings.fastShutter"] else { return }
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
}
