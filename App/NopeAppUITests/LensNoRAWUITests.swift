import CoreGraphics
import XCTest

/// The lens button of a lens without RAW (issue #219; docs/design/release-1.1-final.md,
/// section 2): "5×" over "No RAW" in the two-line lens item, a rounded rectangle with space
/// between the lines and at least 4 points between the text and the outline (issue #266), in a
/// lens group that stays 44 points thick, upright and with the iPhone sideways, where the item
/// says "RAW" struck through instead (docs/design/release-1.2.md, sections 2.1 and 2.2). At the
/// accessibility text sizes the scrolling layout's lens row says "No RAW" instead.
///
/// The simulated backend's telephoto (`slowSaving`) is a 5× lens without Bayer RAW. The item is
/// measured from the screen with the lens selected, so the item is filled white and its text is
/// black: the item's frame is the white fill, and the text is the dark ink inside it. Each launch
/// also runs the accessibility audit, with the clipped-text check, in each orientation.
extension NopeAppUITests {
    /// `NopeSize.minTarget`: the lens group's thickness may not pass it.
    private static let noRAWRowThickness: CGFloat = 44

    /// `NopeSize.lensItem`: the item's width sideways at the default text size. Upright it is
    /// taller since 1.2.0, to keep the inset (issue #266), and is checked only against the row.
    private static let noRAWItemThickness: CGFloat = 36

    /// The least space between the text and the item's edge, in points: 3 points above and
    /// below in the design (8 at the sides), less a point for the letters' own side bearings and
    /// the frames' rounding.
    private static let noRAWInnerSpace: CGFloat = 3

    /// The least space between the struck "RAW" and the item's edge, in points: the 4-point inset
    /// is measured to the word's frame, and the line runs about a point and a half past it (a
    /// point along the line, and half its thickness), less half a point of rounding.
    private static let noRAWStruckInnerSpace: CGFloat = 2

    /// The least space between two lines of text, in points: the design's 2 points
    /// (`NopeSpace.lensLines`) with the fonts' own leading, less half a point of rounding.
    private static let noRAWLineGap: CGFloat = 1.5

    /// The rear lens buttons of the simulated device.
    private static let noRAWLensNames = ["Ultra Wide", "Wide", "Telephoto"]

    /// The launch arguments for the largest text size that still shows the lens buttons
    /// (Extra Extra Extra Large; the accessibility sizes show the scrolling layout).
    private static let noRAWLargestButtonTextSize = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]

    /// What the screen shows of the two-line item, in points from the top left of the button's
    /// frame.
    struct NoRAWItem {
        /// The white fill: the item's visible frame.
        var fill: CGRect

        /// The text's ink inside the fill.
        var ink: CGRect

        /// The number of lines of text along the item's height, each separated from the next by
        /// at least ``noRAWLineGap``.
        var lines: Int
    }

    /// Launches with the telephoto, the lens without RAW, selected, and waits for the camera.
    @MainActor
    private func launchWithTheNoRAWLensSelected(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = launch("slowSaving", extraArguments: extraArguments)
        let shutter = app.buttons["Take Photo"]
        XCTAssertTrue(shutter.appears(timeout: 30))
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: shutter)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 30), .completed, "the camera didn't start")
        let telephoto = noRAWLens(app, "Telephoto")
        scrollUntilHittable(app, telephoto)
        XCTAssertTrue(telephoto.appears(timeout: 10))
        telephoto.tap()
        let selected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == YES"), object: telephoto)
        XCTAssertEqual(XCTWaiter().wait(for: [selected], timeout: 10), .completed, "the telephoto wasn't selected")
        return app
    }

    /// The lens control of that name: a lens button, or a lens row at the accessibility sizes.
    @MainActor
    private func noRAWLens(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
    }

    /// Measures the selected lens item from a screenshot of its button: the white fill, the dark
    /// text inside it (only between the fill's first and last white pixel of each pixel row, so a
    /// rounded corner's background isn't taken for text), and the lines of text along `axis`.
    ///
    /// - Parameters:
    ///   - frame: The button's frame.
    ///   - linesAlongX: Whether the lines are stacked along x (the item turned a quarter turn,
    ///     with the iPhone sideways) rather than along y.
    @MainActor
    func noRAWItem(_ app: XCUIApplication, in frame: CGRect, linesAlongX: Bool, _ name: String) -> NoRAWItem? {
        let appFrame = app.frame
        guard !frame.isEmpty, appFrame.width > 0, let whole = app.screenshot().image.cgImage else { return nil }
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (frame.minX - appFrame.minX) * scale, y: (frame.minY - appFrame.minY) * scale, width: frame.width * scale,
            height: frame.height * scale
        ).integral
        guard let image = whole.cropping(to: cut), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let attachment = XCTAttachment(image: UIImage(cgImage: image))
        attachment.name = "\(name) at \(frame)"
        attachment.lifetime = .keepAlways
        add(attachment)
        let width = image.width, height = image.height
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
        func isWhite(_ x: Int, _ y: Int) -> Bool {
            let offset = (y * width + x) * 4
            return bytes[offset] > 235 && bytes[offset + 1] > 235 && bytes[offset + 2] > 235
        }
        func isInk(_ x: Int, _ y: Int) -> Bool {
            let offset = (y * width + x) * 4
            return max(bytes[offset], bytes[offset + 1], bytes[offset + 2]) < 110
        }
        var fill = CGRect.null, ink = CGRect.null
        var inkAlong = [Bool](repeating: false, count: linesAlongX ? width : height)
        for y in 0..<height {
            let whites = (0..<width).filter { isWhite($0, y) }
            guard let first = whites.first, let last = whites.last else { continue }
            fill = fill.union(CGRect(x: first, y: y, width: last - first + 1, height: 1))
            for x in first...last where isInk(x, y) {
                ink = ink.union(CGRect(x: x, y: y, width: 1, height: 1))
                inkAlong[linesAlongX ? x : y] = true
            }
        }
        guard !fill.isNull, !ink.isNull else { return nil }
        // Lines: runs of ink separated by at least the line gap of empty pixels.
        let gap = Int((Self.noRAWLineGap * scale).rounded(.up))
        var lines = 0, empty = Int.max
        for hasInk in inkAlong {
            if hasInk {
                if empty >= gap { lines += 1 }
                empty = 0
            } else if empty != Int.max {
                empty += 1
            }
        }
        let points = { (rect: CGRect) in
            CGRect(x: rect.minX / scale, y: rect.minY / scale, width: rect.width / scale, height: rect.height / scale)
        }
        return NoRAWItem(fill: points(fill), ink: points(ink), lines: lines)
    }

    /// Checks the selected two-line item and its group: the lens group at most 44 points thick
    /// (iPhone, where the lenses are a row); the item's height on screen; the text inside
    /// the item with space on every side; and two lines or more with space between them.
    ///
    /// - Parameters:
    ///   - sideways: Whether the iPhone is on its side (the item is turned a quarter turn).
    ///   - itemThickness: The item's expected height on screen, or `nil` to check only that it is
    ///     at most the row's on the iPhone.
    @MainActor
    private func assertNoRAWItem(
        _ app: XCUIApplication, _ context: String, sideways: Bool, itemThickness: CGFloat?, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        settle()
        let telephoto = noRAWLens(app, "Telephoto")
        XCTAssertTrue(telephoto.exists, "\(context): no Telephoto button", file: file, line: line)
        if !isPad {
            let group = Self.noRAWLensNames
                .map { noRAWLens(app, $0) }
                .filter(\.exists)
                .map(\.frame)
                .reduce(CGRect.null) { $0.union($1) }
            XCTAssertLessThanOrEqual(
                group.height, Self.noRAWRowThickness + 1, "\(context): the lens group is \(group.height) points thick",
                file: file, line: line)
        }
        guard let item = noRAWItem(app, in: telephoto.frame, linesAlongX: sideways, context) else {
            return XCTFail("\(context): the selected item couldn't be measured", file: file, line: line)
        }
        NSLog("%@: item %@, text %@, %d lines", context, "\(item.fill)", "\(item.ink)", item.lines)
        // The item's height on screen: across the iPhone's lens row, which runs along x upright
        // and sideways (the item is turned, so its width is drawn along y); on the iPad, whose
        // column runs along y and isn't turned, the item's own height.
        let thickness = item.fill.height
        if let itemThickness {
            XCTAssertEqual(thickness, itemThickness, accuracy: 1, "\(context): the item is \(thickness) points thick", file: file, line: line)
        }
        if !isPad {
            XCTAssertLessThanOrEqual(thickness, Self.noRAWRowThickness, "\(context): the item is \(thickness) points thick", file: file, line: line)
        }
        let space = sideways ? Self.noRAWStruckInnerSpace : Self.noRAWInnerSpace
        let inner = item.fill.insetBy(dx: space, dy: space)
        XCTAssertTrue(
            inner.contains(item.ink),
            "\(context): the text \(item.ink) isn't \(space) points inside the item \(item.fill)", file: file, line: line)
        // Two lines each way: "5×" over "No RAW" upright, "5×" beside the struck "RAW" sideways
        // (before 1.2.0, "No" over "RAW" made three).
        XCTAssertGreaterThanOrEqual(item.lines, 2, "\(context): the lines run together", file: file, line: line)
    }

    /// The default text size: upright, then on the iPhone sideways, where the item says "RAW"
    /// struck through and stays 36 points thick; each with the audit.
    @MainActor
    func testLensWithoutRAWUprightAndSideways() throws {
        let app = launchWithTheNoRAWLensSelected()
        assertNoRAWItem(app, "upright", sideways: false, itemThickness: nil)
        try audit(app)
        guard !isPad else { return }
        try turnSideways(app)
        assertNoRAWItem(app, "sideways", sideways: true, itemThickness: Self.noRAWItemThickness)
        try audit(app)
    }

    /// The largest text size with lens buttons (Extra Extra Extra Large), upright and on the
    /// iPhone sideways: the text stays inside the item, the lines apart, and the group 44 points
    /// thick; each with the audit.
    @MainActor
    func testLensWithoutRAWAtTheLargestButtonTextSize() throws {
        let app = launchWithTheNoRAWLensSelected(Self.noRAWLargestButtonTextSize)
        assertNoRAWItem(app, "upright, XXXL", sideways: false, itemThickness: nil)
        try audit(app)
        guard !isPad else { return }
        try turnSideways(app)
        assertNoRAWItem(app, "sideways, XXXL", sideways: true, itemThickness: nil)
        try audit(app)
    }

    /// The largest text size: the scrolling layout's lens row says "No RAW" inside the row, and
    /// passes the audit.
    @MainActor
    func testLensWithoutRAWAtTheLargestTextSize() throws {
        let app = launchWithTheNoRAWLensSelected(Self.largestTextSize)
        settle()
        let telephoto = noRAWLens(app, "Telephoto")
        guard let row = noRAWItem(app, in: telephoto.frame, linesAlongX: false, "largest") else {
            return XCTFail("the selected lens row couldn't be measured")
        }
        let inner = row.fill.insetBy(dx: Self.noRAWInnerSpace, dy: Self.noRAWInnerSpace)
        XCTAssertTrue(inner.contains(row.ink), "the text \(row.ink) isn't inside the row \(row.fill)")
        XCTAssertGreaterThanOrEqual(row.lines, 2, "the row's lines run together")
        try auditScrollingScreen(app, checksContrast: !isPad)
    }

    /// Show No RAW on Lens Buttons (issue #267; docs/design/release-1.2.md, section 2.3): on by
    /// default on All Photo Settings; turned off, the lens without RAW is drawn on one line as the
    /// others are, upright and sideways, its spoken value is unchanged, and the format status still
    /// says the photo is processed. The audit runs on the switch and on the camera.
    @MainActor
    func testNoRAWSwitchDrawsTheLensOnOneLine() throws {
        let app = launchWithTheNoRAWLensSelected()
        openSettings(app)
        openAllPhotoSettings(app)
        let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Show No RAW on Lens Buttons")).firstMatch
        scrollSettings(app, to: toggle)
        XCTAssertTrue(toggle.exists, "Show No RAW on Lens Buttons isn't in Settings")
        XCTAssertEqual(toggle.value as? String, "1")
        // After a scroll, contrast isn't checked, as in every audit of a scrolled list: build run
        // 52073323885 reported the secondary gray "Off" of Viewfinder Overlays, measured at 5.71:1.
        try audit(app, afterScrolling: true, checksDynamicType: false)
        // The audit's text size changes can scroll the list: scroll to the switch again before
        // the tap (docs/TESTING.md, "UI test repairs from the 1.1.0 Mac proof").
        scrollSettings(app, to: toggle)
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        leaveAllPhotoSettings(app)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 10))
        settle()
        let telephoto = noRAWLens(app, "Telephoto")
        XCTAssertEqual(telephoto.value as? String, "5×")
        XCTAssertTrue((app.buttons["Photo Format"].value as? String ?? "").contains("Processed"), "the format status no longer says Processed")
        guard let upright = noRAWItem(app, in: telephoto.frame, linesAlongX: false, "switch off, upright") else {
            return XCTFail("the selected item couldn't be measured upright")
        }
        XCTAssertEqual(upright.lines, 1, "upright, the lens without RAW still has \(upright.lines) lines")
        try audit(app)
        guard !isPad else { return }
        try turnSideways(app)
        settle()
        guard let sideways = noRAWItem(app, in: noRAWLens(app, "Telephoto").frame, linesAlongX: true, "switch off, sideways") else {
            return XCTFail("the selected item couldn't be measured sideways")
        }
        XCTAssertEqual(sideways.lines, 1, "sideways, the lens without RAW still has \(sideways.lines) lines")
        try audit(app)
    }
}
