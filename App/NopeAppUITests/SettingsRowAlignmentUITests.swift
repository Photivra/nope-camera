import CoreGraphics
import XCTest
import notify

/// The one alignment rule of Settings rows (issue #173; docs/design/release-1.1.md, section 28),
/// measured in the pixels of each row's screenshot: the chevron or the menu's mark is centered on
/// the title's first line, not on the row, and every mark ends at the same trailing edge. Checked
/// at the default and the largest text size, in light and dark, on iPhone and iPad. The shards
/// use the iPhone 18 Pro; a run on a 375-point iPhone is handed to integration. Also the
/// disabled look of a row (design section 4), measured on Interval's Start Delay, and the switch
/// rows (issue #261; design section 33): each switch centered on its title's first line, at one
/// trailing edge, at the default and the largest standard text size.
extension NopeAppUITests {
    /// The rows with a value or a choice that the "denied" scenario shows: page rows with a
    /// chevron, and Dim After, a menu.
    static let alignedSettingsRows = [
        "settings.allPhotoSettings", "settings.details", "settings.whenSharing",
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

        /// Whether a column has ink across the row that is more than one pixel high. The end of the separator
        /// under the row is one pixel high, and in dark, where it is clearer than in light, it was read as the
        /// mark's edge, 2.5 points past the chevron (iPad Air 11-inch Simulator, iOS 27.2).
        private func hasMarkInk(column x: Int) -> Bool {
            (1..<height).contains { isInk(x: x, y: $0, acrossOnly: true) && isInk(x: x, y: $0 - 1, acrossOnly: true) }
        }

        /// The rightmost column with ink across the row (not the separator), or `nil`.
        var rightmostInk: Int? {
            (0..<width).reversed().first { hasMarkInk(column: $0) }
        }

        /// The leftmost column with ink across the row (not the separator), or `nil`: the mark's
        /// outer edge in a right-to-left layout.
        var leftmostInk: Int? {
            (0..<width).first { hasMarkInk(column: $0) }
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
    ///   - rows: The rows' identifiers; by default Viewfinder Overlays' chevron is the edge the
    ///     others are held to (Fast Shutter's, then Shooting Modes', before those rows moved to All
    ///     Photo Settings in 1.3.0).
    ///   - mirrored: Whether the layout is right to left.
    @MainActor
    func assertSettingsRowsAligned(
        _ app: XCUIApplication, rows: [String] = NopeAppUITests.alignedSettingsRows, mirrored: Bool = false,
        reference: String = "settings.overlays", marksOnFirstLine: Bool = true, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        var trailingEdges: [String: CGFloat] = [:]
        for identifier in rows {
            let row = settingsElement(app, identifier)
            XCTAssertTrue(row.exists && row.isHittable, "\(identifier) is on screen", file: file, line: line)
            // Off the iPad sheet's rounded foot, whose corner would be read as the mark.
            liftOffTheFoot(app, row)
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

    // MARK: - Switches (issue #261; docs/design/release-1.1-final.md, section 33)

    /// The switch rows of Settings' root that the "denied" scenario shows, with their titles:
    /// the switch is centered on the title's first line. Live Activity, on All Photo Settings since
    /// 1.3.0, is checked there where it is offered (``alignedPhotoSwitches``).
    static let alignedRootSwitches: KeyValuePairs<String, String> = [
        "settings.signEachPhoto": "Sign Each File",
        "settings.startInCleanView": "Start in Clean View",
    ]

    /// The switch rows of All Photo Settings that were on Settings' root, with their titles.
    static let alignedPhotoSwitches: KeyValuePairs<String, String> = [
        "settings.showSteadyHint": "Show Steady Hint", "settings.liveActivity": "Live Activity",
    ]

    /// The switch rows of the Privacy page, Details in Each File, with their titles.
    static let alignedPrivacySwitches: KeyValuePairs<String, String> = [
        "settings.details.removeAll": "Remove All Optional Details", "settings.details.location": "Location",
    ]

    /// The largest text size below the accessibility sizes, where a switch row is not stacked.
    static let largestStandardTextSize = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]

    /// How far a switch's center may be from the center of its title's first line, in points
    /// (plan 3.33).
    static let switchCenterTolerance: CGFloat = 2

    /// A switch row measured in the pixels of its screenshot.
    struct MeasuredSwitchRow {
        /// How far the switch's center is below the center of the title's first line, in points.
        let offset: CGFloat
        /// The switch's trailing edge on screen, in points: its right edge, or its left edge
        /// right to left.
        let trailing: CGFloat
        /// The switch's height, in points.
        let switchHeight: CGFloat
    }

    /// Measures one switch row: where the switch is against the title's first line.
    ///
    /// The row's background is its most common color, and a pixel that differs from it by more
    /// than a little is drawn (the switch's off track is a light gray on the light row), except
    /// the section's rounded corners at the row's outer edge. The
    /// switch is the drawing at the row's trailing edge; the title's first line is the first run
    /// of ink at the leading edge (``RowInk``), and its center is the center of its first letter,
    /// a capital, from the letter's top to the baseline: a descender lower in the line ("g" of
    /// "Sign") would move the center of the whole line's ink by about 2 points.
    ///
    /// - Parameters:
    ///   - row: The switch's element, the whole row.
    ///   - mirrored: Whether the layout is right to left: the switch is then at the left edge.
    /// - Returns: The measurement, or `nil` with a failure when the row can't be measured.
    @MainActor
    func measureSwitchRow(
        _ row: XCUIElement, mirrored: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) -> MeasuredSwitchRow? {
        let screenshot = row.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = row.identifier
        add(attachment)
        guard let image = screenshot.image.cgImage, let ink = RowInk(image) else {
            XCTFail("no screenshot of \(row.identifier)", file: file, line: line)
            return nil
        }
        let width = ink.width, height = ink.height
        let scale = CGFloat(width) / max(row.frame.width, 1)
        // The background: the most common color.
        var counts: [UInt32: Int] = [:]
        for index in stride(from: 0, to: ink.bytes.count, by: 4 * 3) {
            let key = UInt32(ink.bytes[index]) << 16 | UInt32(ink.bytes[index + 1]) << 8 | UInt32(ink.bytes[index + 2])
            counts[key, default: 0] += 1
        }
        guard let background = counts.max(by: { $0.value < $1.value })?.key else {
            XCTFail("\(row.identifier): no background", file: file, line: line)
            return nil
        }
        let backgroundRGB = [Int(background >> 16 & 0xFF), Int(background >> 8 & 0xFF), Int(background & 0xFF)]
        func distance(_ x: Int, _ y: Int) -> Int {
            let i = (y * width + x) * 4
            return (0..<3).reduce(0) { $0 + abs(Int(ink.bytes[i + $1]) - backgroundRGB[$1]) }
        }
        // A row of pixels drawn across most of the row is a separator, not the switch.
        let separatorRows = Set((0..<height).filter { y in (0..<width).filter { distance($0, y) > 30 }.count > width * 4 / 5 })
        // The section's rounded corners, where a row is first or last in its section: the page
        // shows from the row's outer edge inward, joined to that edge. The switch stands clear of
        // the edge by the row's inset.
        let outerColumns = mirrored ? Array(0..<width) : Array((0..<width).reversed())
        let corner = (0..<height).map { y in outerColumns.prefix { distance($0, y) > 30 }.count }
        func isCorner(_ x: Int, _ y: Int) -> Bool { mirrored ? x < corner[y] : x >= width - corner[y] }
        func isDrawn(_ x: Int, _ y: Int) -> Bool { !separatorRows.contains(y) && !isCorner(x, y) && distance(x, y) > 30 }
        // The switch's outer edge: the drawing nearest the trailing edge.
        let columns = mirrored ? Array(0..<width) : Array((0..<width).reversed())
        guard let edge = columns.first(where: { x in (0..<height).contains { isDrawn(x, $0) } }) else {
            XCTFail("\(row.identifier): nothing drawn", file: file, line: line)
            return nil
        }
        // Its rows, in the 40 points nearest that edge: no switch is narrower, and the label
        // keeps a gap before it.
        let span = Int(40 * scale)
        let switchColumns = mirrored ? edge..<min(width, edge + span) : max(0, edge - span)..<(edge + 1)
        let switchRows = (0..<height).filter { y in switchColumns.contains { isDrawn($0, y) } }
        guard let switchTop = switchRows.first, let switchBottom = switchRows.last else {
            XCTFail("\(row.identifier): no switch", file: file, line: line)
            return nil
        }
        // The switch's inner edge: from the outer edge inward, the last drawn column before a
        // gap of 6 points (the label keeps 12 from the switch). A column is drawn when any of
        // the switch's rows is, so the knob's white inside, framed by the track, is no gap.
        let inward = mirrored ? Array(edge..<width) : Array((0...edge).reversed())
        var inner = edge, gap = 0
        for x in inward {
            if (switchTop...switchBottom).contains(where: { isDrawn(x, $0) }) {
                inner = x
                gap = 0
            } else {
                gap += 1
                if gap > Int(6 * scale) { break }
            }
        }
        // The label: everything beyond that gap.
        let labelColumns = mirrored ? min(width, inner + Int(6 * scale))..<width : 0..<max(0, inner - Int(6 * scale))
        let quarter = max(1, width / 4)
        let leading = mirrored ? max(labelColumns.lowerBound, width - quarter)..<width : 0..<min(quarter, labelColumns.upperBound)
        guard let titleLine = ink.firstLine(in: leading, gap: Int(3 * scale)) else {
            XCTFail("\(row.identifier): no title", file: file, line: line)
            return nil
        }
        // The first letter: the leftmost drawing of the first line (English reads left to
        // right in both layouts), 4 points wide.
        let lineRows = titleLine.lowerBound...titleLine.upperBound
        guard let letterStart = labelColumns.first(where: { x in lineRows.contains { distance(x, $0) > 150 } }) else {
            XCTFail("\(row.identifier): no first letter", file: file, line: line)
            return nil
        }
        let letterColumns = letterStart..<min(labelColumns.upperBound, letterStart + Int(4 * scale))
        let letterRows = lineRows.filter { y in letterColumns.contains { distance($0, y) > 150 } }
        guard let letterTop = letterRows.first, let letterBottom = letterRows.last else {
            XCTFail("\(row.identifier): no first letter", file: file, line: line)
            return nil
        }
        let switchCenter = CGFloat(switchTop + switchBottom + 1) / 2
        let lineCenter = CGFloat(letterTop + letterBottom + 1) / 2
        let trailing = row.frame.minX + CGFloat(mirrored ? edge : edge + 1) / scale
        let measured = MeasuredSwitchRow(
            offset: (switchCenter - lineCenter) / scale, trailing: trailing,
            switchHeight: CGFloat(switchBottom - switchTop + 1) / scale)
        NSLog(
            "Switch row %@: switch center %.1f points from the title's first line, trailing edge %.1f, switch %.1f high",
            row.identifier, measured.offset, measured.trailing, measured.switchHeight)
        return measured
    }

    /// The least room, in points, between a measured switch row and the foot of Settings' list.
    ///
    /// The iPad sheet's foot is rounded, with a thin light rim. A row that stopped exactly on it
    /// had the corner, the rim and the black behind them in its screenshot, and they were read as
    /// part of the switch: 112 points high and 42.5 points off the title, for a switch that the
    /// same picture showed level with it (Live Activity, dark, iPad Air 11-inch Simulator).
    static let roomUnderASwitchRow: CGFloat = 20

    /// Scrolls Settings' list on until a row in view has ``roomUnderASwitchRow`` under it. A row
    /// at the list's end, which can't go higher, is left where it is, and so is one whose top would
    /// go under the bar.
    ///
    /// - Parameters:
    ///   - app: The app, with the row's page open.
    ///   - row: The row, in view.
    @MainActor
    func liftOffTheFoot(_ app: XCUIApplication, _ row: XCUIElement) {
        guard row.exists, let list = settingsList(app) else { return }
        for _ in 0..<3 {
            var visible = visibleSettingsFrame(list.frame, in: app)
            // On iPad the list can run on under the popover's rounded foot.
            let popover = app.popovers.firstMatch
            if popover.exists, popover.frame.intersects(visible) { visible = visible.intersection(popover.frame) }
            let missing = row.frame.maxY + Self.roomUnderASwitchRow - visible.maxY
            // The row's top, where the title and the mark are, stays clear of the bar: a row nearly as
            // tall as the list (Dim After at the largest text size) was dragged under it, and the
            // bar's edge was read as the title.
            let distance = min(max(60, missing + 20), row.frame.minY - visible.minY - Self.roomUnderASwitchRow)
            guard missing > 0, distance >= 20 else { return }
            // A slow drag that ends held, so the list doesn't coast; far enough to count as a drag.
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: visible.midX, dy: visible.midY))
            start.press(
                forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -distance)), withVelocity: .slow,
                thenHoldForDuration: 0.3)
            settle()
        }
    }

    /// Checks the switch rows of the open Settings page: each is the same switch for VoiceOver
    /// and Voice Control (a switch named by its title), its switch is centered on the title's
    /// first line within 2 points, and every switch ends at one trailing edge.
    ///
    /// - Parameters:
    ///   - app: The app, with the page open.
    ///   - rows: The rows' identifiers and titles.
    ///   - optional: Rows checked only when the page shows them.
    ///   - mirrored: Whether the layout is right to left.
    @MainActor
    func assertSwitchesOnTheTitlesFirstLine(
        _ app: XCUIApplication, rows: KeyValuePairs<String, String>, optional: Set<String> = [], mirrored: Bool = false,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        var edges: [String: CGFloat] = [:]
        for (identifier, title) in rows {
            let row = settingsElement(app, identifier)
            if optional.contains(identifier), !row.exists { continue }
            liftOffTheFoot(app, row)
            XCTAssertTrue(row.exists && row.isHittable, "\(identifier) is on screen", file: file, line: line)
            // One element, the system's switch, named by its title, as before (design 33).
            XCTAssertEqual(row.elementType, .switch, "\(identifier) is a switch", file: file, line: line)
            XCTAssertTrue(row.label.hasPrefix(title), "\(identifier) is named \(title): \(row.label)", file: file, line: line)
            guard let measured = measureSwitchRow(row, mirrored: mirrored, file: file, line: line) else { continue }
            XCTAssertLessThanOrEqual(
                abs(measured.offset), Self.switchCenterTolerance,
                "\(identifier): the switch is \(measured.offset) points from the center of the title's first line", file: file,
                line: line)
            // One switch, not a switch with its label drawn again beside it: the system's
            // switch is 28 points high (iPhone 18 Pro Max Simulator, iOS 27.2), the drawn one 31.
            XCTAssertLessThanOrEqual(
                measured.switchHeight, 36, "\(identifier): the switch is \(measured.switchHeight) points high", file: file, line: line)
            edges[identifier] = measured.trailing
        }
        // A switch that is on ends 2 points farther out than one that is off: its knob's shadow
        // passes the track's end (Show Steady Hint, on by default, against the others, off;
        // iPhone 18 Pro Max Simulator, iOS 27.2). A switch out of line by its own width or the
        // row's inset is far more.
        guard let reference = edges.values.min() else { return }
        for (identifier, edge) in edges {
            XCTAssertEqual(edge, reference, accuracy: 3, "\(identifier): every switch ends at one edge (\(edges))", file: file, line: line)
        }
    }

    /// Checks the switches of Settings' root, then of All Photo Settings and of the Privacy page,
    /// and goes back to the root.
    ///
    /// - Parameters:
    ///   - app: The app, with Settings open on its root.
    ///   - mirrored: Whether the layout is right to left.
    @MainActor
    func assertSettingsSwitchesOnTheTitlesFirstLine(
        _ app: XCUIApplication, mirrored: Bool = false, file: StaticString = #filePath, line: UInt = #line
    ) {
        assertSwitchesOnTheTitlesFirstLine(app, rows: Self.alignedRootSwitches, mirrored: mirrored, file: file, line: line)
        openAllPhotoSettings(app, file: file, line: line)
        assertSwitchesOnTheTitlesFirstLine(
            app, rows: Self.alignedPhotoSwitches, optional: ["settings.liveActivity"], mirrored: mirrored, file: file, line: line)
        leaveAllPhotoSettings(app, file: file, line: line)
        settingsElement(app, "settings.details").tap()
        XCTAssertTrue(app.navigationBars["Details in Each File"].appears(timeout: 5), file: file, line: line)
        assertSwitchesOnTheTitlesFirstLine(app, rows: Self.alignedPrivacySwitches, mirrored: mirrored, file: file, line: line)
        backOneScreen(app)
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5), file: file, line: line)
    }

    @MainActor
    func testSettingsRowsAlignTheirMarksWithTheTitlesFirstLine() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        assertSettingsRowsAligned(app)
        assertSettingsSwitchesOnTheTitlesFirstLine(app)
    }

    /// At the largest standard text size, below the accessibility sizes, every switch is still on
    /// its title's first line, on Settings' root and the Privacy page (issue #261).
    @MainActor
    func testSettingsSwitchesAlignAtTheLargestStandardTextSize() throws {
        let app = launch("denied", extraArguments: Self.largestStandardTextSize)
        openSettingsScreen(app)
        assertSettingsSwitchesOnTheTitlesFirstLine(app)
    }

    /// In Night Mode, where the app draws the switch (NightModeSwitch), every switch is on its
    /// title's first line too, drawn once, and a tap on the row's title turns it: the whole row
    /// is the switch's target (design section 33). The switch is turned back.
    @MainActor
    func testSettingsSwitchesAlignInNightMode() throws {
        let app = launch("denied", extraArguments: Self.nightModeOn)
        openSettingsScreen(app)
        assertSettingsSwitchesOnTheTitlesFirstLine(app)
        assertATapOnTheTitleTurnsTheSwitch(app, "settings.startInCleanView")
    }

    /// A tap on a switch row's title, away from the switch, turns the switch, and a second tap
    /// turns it back (design section 33, "Touch target: the whole row").
    ///
    /// - Parameters:
    ///   - app: The app, with the row's page open.
    ///   - identifier: The switch row.
    @MainActor
    func assertATapOnTheTitleTurnsTheSwitch(
        _ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let row = settingsElement(app, identifier)
        guard let before = try? XCTUnwrap(row.value as? String, "\(identifier) has no value", file: file, line: line) else {
            return
        }
        // On the title, a fifth of the way across from the leading edge, on its first line.
        let frame = row.frame
        let across: CGFloat = isRightToLeft(app) ? 0.8 : 0.2
        let title = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.minX + frame.width * across, dy: frame.minY + 20))
        for expected in [before == "1" ? "0" : "1", before] {
            title.tap()
            let turned = XCTWaiter().wait(
                for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: row)], timeout: 5)
            XCTAssertEqual(turned, .completed, "\(identifier): a tap on the title didn't turn the switch to \(expected)", file: file, line: line)
        }
    }

    /// Taps on a disabled switch row, on its title and on its switch, leave the switch as it was
    /// (design section 33: the disabled look and behavior stay the system's).
    ///
    /// - Parameters:
    ///   - app: The app, with the row's page open.
    ///   - row: The disabled switch row.
    @MainActor
    func assertTapsLeaveADisabledSwitch(
        _ app: XCUIApplication, _ row: XCUIElement, file: StaticString = #filePath, line: UInt = #line
    ) {
        let frame = row.frame
        let before = row.value as? String
        let across: CGFloat = isRightToLeft(app) ? 0.8 : 0.2
        for x in [frame.minX + frame.width * across, frame.minX + frame.width * (1 - across)] {
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: frame.minY + 20)).tap()
            XCTAssertEqual(row.value as? String, before, "a tap turned the disabled switch", file: file, line: line)
        }
        XCTAssertFalse(row.isEnabled, "the switch row stays disabled", file: file, line: line)
    }

    /// Pinch, the other menu row, where the device has two rear lenses or more: its mark is on
    /// the title's first line and ends at Viewfinder Overlays' chevron's edge.
    @MainActor
    func testPinchRowAlignsWithTheChevrons() throws {
        let app = launch("slowSaving")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        openSettingsScreen(app)
        assertSettingsRowsAligned(app, rows: ["settings.pinch", "settings.overlays", "settings.dimAfter"])
    }

    /// Right to left the rows mirror: the titles at the right edge, and every mark on the title's
    /// first line at one edge on the left.
    @MainActor
    func testSettingsRowsAlignRightToLeft() throws {
        let app = launch("denied", extraArguments: Self.rightToLeft)
        openSettingsScreen(app)
        assertSettingsRowsAligned(app, mirrored: true)
        assertSettingsSwitchesOnTheTitlesFirstLine(app, mirrored: true)
        assertATapOnTheTitleTurnsTheSwitch(app, "settings.startInCleanView")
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

    // Issue #220, section 5: the HEIF and JPEG Copies, Format and Photo Size pages.

    /// The Files row of HEIF and JPEG Copies, a menu (the compression rows were
    /// removed on 2026-12-19, the HEIF bit depth row on 2026-12-22, the size row on 2026-12-28).
    static let copiesFilesRows = [
        "settings.copies.colorSpace",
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
        guard let taken = row.screenshot().image.cgImage else { return nil }
        // The open iPhone Duo held like a book gives a row's picture turned a quarter to the left.
        let isTurned = XCUIScreen.screens.count > 1 && (row.frame.width > row.frame.height) != (taken.width > taken.height)
        guard let image = isTurned ? turnedToTheRight(taken) : taken, let ink = RowInk(image) else { return nil }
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

    /// A picture turned a quarter to the right.
    private func turnedToTheRight(_ image: CGImage) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: image.height, height: image.width, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.translateBy(x: 0, y: CGFloat(image.width))
        context.rotate(by: -.pi / 2)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage()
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
        assertSettingsRowsAligned(app, rows: Self.copiesFilesRows, reference: "settings.copies.colorSpace")
        app.terminate()
        let largest = launchOnSettingsPage(
            "denied", page: "settings.copies", title: "HEIF and JPEG Copies", extraArguments: Self.largestTextSize)
        // At the largest size on an iPhone a long title may not fit beside the mark, so the title
        // takes the row's width and the mark moves to the value's line (design section 4): every
        // mark still ends at one trailing edge.
        assertSettingsRowsAligned(
            largest, rows: Self.copiesFilesRows, reference: "settings.copies.colorSpace", marksOnFirstLine: false)
        for identifier in Self.copiesFilesRows {
            assertNoLineIndented(largest, identifier)
        }
    }

    /// Right to left, the Copies rows mirror.
    @MainActor
    func testCopiesRowsAlignRightToLeft() throws {
        let app = launchOnSettingsPage("denied", page: "settings.copies", title: "HEIF and JPEG Copies", extraArguments: Self.rightToLeft)
        assertSettingsRowsAligned(app, rows: Self.copiesFilesRows, mirrored: true, reference: "settings.copies.colorSpace")
    }

    /// Format: Paired with RAW, a row that pushes its page, has its chevron on the title's first
    /// line, not centered on the row as the system's pushed picker had it; its page lists None, HEIF
    /// and JPEG with a checkmark, and choosing one goes back to the row with the new value.
    @MainActor
    func testPairedWithRAWRowAlignsAndOpensItsPage() throws {
        let app = launchOnSettingsPage("denied", page: "settings.formats", title: "Format")
        // RAW and HEIF at first (the factory formats, from 1.2): JPEG too, so its page lists all three choices.
        app.buttons["JPEG"].tap()
        let identifier = "settings.formats.pairedWithRAW"
        XCTAssertTrue(app.descendants(matching: .any)[identifier].appears(timeout: 5))
        assertSettingsRowsAligned(app, rows: [identifier], reference: identifier)
        let row = settingsElement(app, identifier)
        XCTAssertTrue(row.label.hasPrefix("Paired with RAW"), row.label)
        // The value is read as the row's value, as the system's pushed picker had it.
        XCTAssertEqual(row.value as? String, "None")
        row.tap()
        XCTAssertTrue(app.navigationBars["Paired with RAW"].appears(timeout: 5))
        // Only the choices: no first row that repeats the title (issue #220, finding 3.1). The
        // Format page's own row, which has the same words, stays in the tree while the page
        // slides away: in an iPhone run (build 50869889390, ui-tests 1/9) it was still there 0.3
        // seconds after the new page's title appeared. So the check waits for it to go; a first
        // row that repeats the title would never go, and still fails.
        XCTAssertTrue(app.cells.staticTexts["Paired with RAW"].waitForNonExistence(timeout: 5))
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
        app.buttons["JPEG"].tap()
        XCTAssertTrue(app.navigationBars["Format"].appears(timeout: 5), "choosing went back to Format")
        XCTAssertEqual(settingsElement(app, identifier).value as? String, "JPEG")
    }

    /// Photo Size: one row per lens without RAW, each with its chevron on the title's first line
    /// at one trailing edge; its page lists the largest size first (issue #241).
    @MainActor
    func testPhotoSizeRowsAlignAndListTheLargestFirst() throws {
        let app = launch("noRAW")
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        openSettingsScreen(app)
        settingsListElement(app, "settings.photoSize").tap()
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

    // MARK: - Disabled (design section 4; issue #142)

    /// The pixels of a part of a screenshot, 8-bit sRGB RGBA, attached to the result.
    ///
    /// - Parameters:
    ///   - image: The screenshot.
    ///   - rect: The part, in pixels.
    ///   - name: The attachment's name.
    /// - Returns: The pixels, or `nil` when the part can't be cut.
    @MainActor
    private func disabledRowPixels(_ image: CGImage, _ rect: CGRect, name: String) -> [UInt8]? {
        guard let cut = image.cropping(to: rect.integral), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let attachment = XCTAttachment(image: UIImage(cgImage: cut))
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        var bytes = [UInt8](repeating: 0, count: cut.width * cut.height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: cut.width, height: cut.height, bitsPerComponent: 8, bytesPerRow: cut.width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(cut, in: CGRect(x: 0, y: 0, width: cut.width, height: cut.height))
            return true
        }
        return drawn ? bytes : nil
    }

    /// The pixel rows of a row's first line of text, the title's line with the value and the
    /// mark: the first band of rows with ink (``RowInk``) from the top of the row, so the
    /// explanation under it, in the secondary color, is left out.
    ///
    /// - Parameters:
    ///   - ink: The screenshot's ink.
    ///   - rect: The row, in pixels.
    /// - Returns: The band's pixel rows, or `nil` when the row has no ink.
    private func firstInkLine(_ ink: RowInk, in rect: CGRect) -> Range<Int>? {
        let columns = max(Int(rect.minX), RowInk.step)..<min(Int(rect.maxX), ink.width)
        let rows = max(Int(rect.minY), RowInk.step)..<min(Int(rect.maxY), ink.height)
        var start: Int?
        var end = 0
        for y in rows {
            let hasInk = stride(from: columns.lowerBound, to: columns.upperBound, by: 1).contains {
                ink.isInk(x: $0, y: y, acrossOnly: true)
            }
            if hasInk {
                if start == nil { start = y }
                end = y + 1
            } else if let start, y - end > 2, end > start {
                return start..<end
            }
        }
        return start.map { $0..<end }
    }

    /// Interval's Start Delay while a series runs (design section 4, "disabled"; issue #142):
    /// the row is not enabled, and its title, and its value with the chevron, each measure 3:1 or
    /// more on the row with ``MeasuredContrast``, in normal colors and in Night Mode, where the row
    /// shows only red and black. The title is also dimmer than an enabled title, so the disabled
    /// color is drawn and not the form's own. On iPhone the series is started from the shutter in
    /// the Interval drive mode, and Interval Shooting opened again from the selected Interval
    /// word. On iPad the drive strip is drawn over the picture and is set aside while a series
    /// runs, with the running card in its place (decision 107 (a)), so no word opens the sheet
    /// then: there the series is started by a hardware shutter press, simulated
    /// (`-NopeSimulatedHardwareButton`), while Interval Shooting is open, which is how the row is
    /// reached on an iPad.
    @MainActor
    func testStartDelayRowMeetsTheDisabledFloorWhileASeriesRuns() throws {
        for (arguments, isNight) in [([String](), false), (Self.nightModeOn, true)] {
            let app = launch("noRAW", extraArguments: arguments + (isPad ? ["-NopeSimulatedHardwareButton"] : []))
            // The cover of the dimmed screen, where a tap reaches it: on iPad it lies under the
            // open sheet, where a tap at its place would land on the sheet's rows instead.
            let brighten = app.buttons["Brighten Screen"]
            let brightens = { brighten.exists && brighten.isHittable }
            chooseDrive(app, "Interval Shooting")
            XCTAssertTrue(app.buttons["Start"].appears(timeout: 10))
            if isPad {
                // The sheet stays open; the press starts the series under it, and the sheet's
                // Start becomes Stop.
                notify_post("com.photivra.nope.debug.simulatedHardwareButton")
                XCTAssertTrue(app.buttons["Start"].waitForNonExistence(timeout: 20), "the series runs")
                XCTAssertTrue(app.navigationBars["Interval Shooting"].exists, "Interval Shooting stays open")
                // The sheet's Stop, and the running card's under it.
                XCTAssertTrue(app.buttons["Stop"].firstMatch.appears(timeout: 20), "the series runs")
            } else {
                closeIntervalOptions(app)
                app.buttons["Take Photo"].tap()
                if brighten.appears(timeout: 3) { brighten.tap() }
                XCTAssertTrue(app.buttons["Stop"].appears(timeout: 20), "the series runs")
                if brightens() { brighten.tap() }
                driveStripWord(app, "Interval").tap()
            }
            let row = app.descendants(matching: .any)["IntervalStartDelay"].firstMatch
            for _ in 0..<12 where !row.exists || !row.isHittable {
                if brightens() { brighten.tap() }
                app.collectionViews.firstMatch.swipeUp()
            }
            XCTAssertTrue(row.appears(timeout: 10), "Start Delay in Interval Shooting while the series runs")
            XCTAssertFalse(row.isEnabled, "Start Delay is disabled while the series runs")
            settle()
            if brightens() { brighten.tap(); settle() }
            let shot = app.screenshot()
            let attachment = XCTAttachment(screenshot: shot)
            attachment.name = "Start Delay disabled\(isNight ? ", night" : "")"
            attachment.lifetime = .keepAlways
            add(attachment)
            let image = try XCTUnwrap(shot.image.cgImage)
            let ink = try XCTUnwrap(RowInk(image))
            let scale = CGFloat(image.width) / max(app.frame.width, 1)
            let frame = row.frame
            let rowRect = CGRect(x: frame.minX * scale, y: frame.minY * scale, width: frame.width * scale, height: frame.height * scale)
            let line = try XCTUnwrap(firstInkLine(ink, in: rowRect), "the row's first line has ink")
            // A little above and below the line, for the whole of its letters.
            let top = CGFloat(max(line.lowerBound - 2, 0)), height = CGFloat(line.count + 4)
            let mirrored = isRightToLeft(app)
            let half = rowRect.width / 2
            let titleRect = CGRect(x: mirrored ? rowRect.midX : rowRect.minX, y: top, width: half, height: height)
            let valueRect = CGRect(x: mirrored ? rowRect.minX : rowRect.midX, y: top, width: half, height: height)
            for (part, rect) in [("title", titleRect), ("value and chevron", valueRect)] {
                let bytes = try XCTUnwrap(disabledRowPixels(image, rect, name: "Start Delay \(part)"))
                let measured = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes), "the \(part) has a foreground")
                NSLog("Disabled Start Delay %@%@: measured %.2f:1", part, isNight ? ", night" : "", measured)
                XCTAssertGreaterThanOrEqual(measured, 3.0, "Start Delay's \(part), disabled\(isNight ? ", night" : "")")
                if part == "title" {
                    // An enabled title is about 18:1 (black or white), or 5.25:1 in the night red.
                    XCTAssertLessThan(measured, isNight ? 5.0 : 7.0, "the disabled title is dimmer than an enabled one")
                }
                if isNight {
                    var others = 0
                    for offset in stride(from: 0, to: bytes.count, by: 4) {
                        let red = Int(bytes[offset]), green = Int(bytes[offset + 1]), blue = Int(bytes[offset + 2])
                        if max(green, blue) > max(24, red / 4) { others += 1 }
                    }
                    XCTAssertEqual(others, 0, "Start Delay's \(part): only red and black in Night Mode")
                }
            }
            app.terminate()
        }
    }
}
