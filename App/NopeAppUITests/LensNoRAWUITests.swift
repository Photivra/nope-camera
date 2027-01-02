import CoreGraphics
import XCTest

/// The lens button of a lens without RAW: it looks as the others do, one line in a capsule of 44 by
/// 36 points in a lens group 44 points thick, upright and with the iPhone sideways, and nothing on it says
/// "RAW" (the maintainer's decision of 2026-12-31; before, it said "No RAW"). The format status says
/// "Processed" while the lens is in use. A UI test can't read a hint: that VoiceOver reads the reason as
/// the button's hint is checked by `LensNoRAWHintTests` and on the manual accessibility pass.
///
/// The simulated backend's telephoto (`slowSaving`) is a 5× lens without Bayer RAW. The item is
/// measured from the screen with the lens selected, so the item is selected steel (Camera Body Look,
/// issue #449) and its text is black: the item's frame is the steel, and the text is the dark ink
/// inside it. A lens that isn't selected has no steel, so it can't be measured. Each launch
/// also runs the accessibility audit, with the clipped-text check, in each orientation.
extension NopeAppUITests {
    /// `NopeSize.minTarget`: the lens group's thickness may not pass it.
    private static let noRAWRowThickness: CGFloat = 44

    /// `NopeSize.lensItem`: the item's size across the lens group.
    private static let noRAWItemThickness: CGFloat = 36

    /// The least space between the text and the item's edge, in points: 4 points at the sides in the
    /// design, less a point for the letters' own side bearings and the frames' rounding.
    private static let noRAWInnerSpace: CGFloat = 3

    /// The space that separates two lines of text, in points.
    private static let noRAWLineGap: CGFloat = 1.5

    /// The rear lens buttons of the simulated device.
    private static let noRAWLensNames = ["Ultra Wide", "Wide", "Telephoto"]

    /// The launch arguments for the largest text size that still shows the lens buttons
    /// (Extra Extra Extra Large; the accessibility sizes show the scrolling layout).
    private static let noRAWLargestButtonTextSize = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]

    /// What the screen shows of the selected item, in points from the top left of the button's
    /// frame.
    struct NoRAWItem {
        /// The steel: the item's visible frame.
        var fill: CGRect

        /// The median color of the steel between its edges, without the text.
        var color: (red: Int, green: Int, blue: Int)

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

    /// Measures the selected lens item from a screenshot of its button: the steel, the dark
    /// text inside it (only between the steel's first and last light pixel of each pixel row, so a
    /// rounded corner's background isn't taken for text), and the lines of text along `axis`.
    ///
    /// - Parameters:
    ///   - frame: The button's frame.
    ///   - linesAlongX: Whether the lines are stacked along x (the item turned a quarter turn,
    ///     with the iPhone sideways) rather than along y.
    @MainActor
    func noRAWItem(_ app: XCUIApplication, in frame: CGRect, linesAlongX: Bool, _ name: String) -> NoRAWItem? {
        let appFrame = app.asHeld.frame
        guard !frame.isEmpty, appFrame.width > 0, let whole = picture(of: app, appFrame) else { return nil }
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
        // As light as the darkest brushing of selected steel, `#D6D9DD` less 16%; the metal of a lens
        // that isn't selected is a dark gray.
        func isSteel(_ x: Int, _ y: Int) -> Bool {
            let offset = (y * width + x) * 4
            return min(bytes[offset], bytes[offset + 1], bytes[offset + 2]) >= 179
        }
        func isInk(_ x: Int, _ y: Int) -> Bool {
            let offset = (y * width + x) * 4
            return max(bytes[offset], bytes[offset + 1], bytes[offset + 2]) < 110
        }
        var fill = CGRect.null, ink = CGRect.null
        var steel: [UInt8] = []
        var inkAlong = [Bool](repeating: false, count: linesAlongX ? width : height)
        for y in 0..<height {
            let light = (0..<width).filter { isSteel($0, y) }
            guard let first = light.first, let last = light.last else { continue }
            fill = fill.union(CGRect(x: first, y: y, width: last - first + 1, height: 1))
            for x in first...last {
                guard isInk(x, y) else {
                    steel += bytes[(y * width + x) * 4..<(y * width + x + 1) * 4]
                    continue
                }
                ink = ink.union(CGRect(x: x, y: y, width: 1, height: 1))
                inkAlong[linesAlongX ? x : y] = true
            }
        }
        guard !fill.isNull, !ink.isNull, let color = MeasuredContrast.medianColor(ofRGBA: steel) else { return nil }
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
        return NoRAWItem(fill: points(fill), color: color, ink: points(ink), lines: lines)
    }

    /// The app's picture as it is held. On an iPhone Duo `XCUIApplication.screenshot()` gives the outer
    /// display, which is dark while the iPhone is open, so the display that shows the window is read there.
    @MainActor
    private func picture(of app: XCUIApplication, _ frame: CGRect) -> CGImage? {
        XCUIScreen.screens.count > 1
            ? pictureOfTheDisplay(showing: frame.size, isUpsideDown: false) : app.screenshot().image.cgImage
    }

    /// Checks the selected lens without RAW: in a lens group at most 44 points thick, a row at every
    /// text size and a column at the default one; its button as large as the others'; its item 44 by 36 points with one line of text inside
    /// it; nothing that says "RAW"; and "Processed" in the format status.
    ///
    /// - Parameters:
    ///   - sideways: Whether the iPhone is on its side (the item is turned a quarter turn).
    ///   - itemLength: The item's length along the lens group, or `nil` for larger text, which may be wider.
    @MainActor
    private func assertPlainLensItem(
        _ app: XCUIApplication, _ context: String, sideways: Bool, itemLength: CGFloat?, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        settle()
        let telephoto = noRAWLens(app, "Telephoto")
        XCTAssertTrue(telephoto.exists, "\(context): no Telephoto button", file: file, line: line)
        let frames = Self.noRAWLensNames.map { noRAWLens(app, $0) }.filter(\.exists).map(\.frame)
        let group = frames.reduce(CGRect.null) { $0.union($1) }
        // A column has room beside it and grows with larger text, on an iPad to 50 points at Extra Extra
        // Extra Large.
        if itemLength != nil || !lensesAreAColumn(app) {
            XCTAssertLessThanOrEqual(
                min(group.width, group.height), Self.noRAWRowThickness + 1, "\(context): the lens group is \(group)", file: file, line: line)
        }
        XCTAssertEqual(telephoto.value as? String, "5×", "\(context): the button's value", file: file, line: line)
        XCTAssertFalse(
            telephoto.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "RAW")).firstMatch.exists,
            "\(context): the button says something about RAW", file: file, line: line)
        XCTAssertTrue(
            (app.buttons["Photo Format"].value as? String ?? "").contains("Processed"), "\(context): the format status doesn't say Processed",
            file: file, line: line)
        guard let item = noRAWItem(app, in: telephoto.frame, linesAlongX: sideways, context) else {
            return XCTFail("\(context): the selected item couldn't be measured", file: file, line: line)
        }
        NSLog("%@: item %@ %@, text %@, %d lines", context, "\(item.fill)", "\(item.color)", "\(item.ink)", item.lines)
        XCTAssertTrue(
            MeasuredContrast.isMetal(item.color, Self.steel), "\(context): selected steel, not \(item.color)", file: file, line: line)
        // The iPhone's lens row runs along x upright and sideways, and its items are turned; a column's
        // items aren't. Either way the item is 36 points high on screen.
        XCTAssertEqual(
            item.fill.height, Self.noRAWItemThickness, accuracy: 1, "\(context): the item is \(item.fill.height) points high", file: file,
            line: line)
        if let itemLength {
            XCTAssertEqual(item.fill.width, itemLength, accuracy: 1, "\(context): the item is \(item.fill.width) points wide", file: file, line: line)
        }
        let inner = item.fill.insetBy(dx: Self.noRAWInnerSpace, dy: Self.noRAWInnerSpace)
        XCTAssertTrue(inner.contains(item.ink), "\(context): the text \(item.ink) isn't inside the item \(item.fill)", file: file, line: line)
        XCTAssertEqual(item.lines, 1, "\(context): the button has \(item.lines) lines", file: file, line: line)
    }

    /// Whether the lenses are a column here: on an iPad and on the iPhone Duo, whose buttons don't turn.
    @MainActor
    private func lensesAreAColumn(_ app: XCUIApplication) -> Bool {
        noRAWLens(app, "Wide").frame.midY != noRAWLens(app, "Telephoto").frame.midY
    }

    /// The default text size: upright, then on the iPhone sideways; each with the audit.
    @MainActor
    func testLensWithoutRAWUprightAndSideways() throws {
        let app = launchWithTheNoRAWLensSelected()
        assertPlainLensItem(app, "upright", sideways: false, itemLength: Self.noRAWRowThickness)
        try audit(app)
        guard !isPad, !lensesAreAColumn(app) else { return }
        try turnSideways(app)
        assertPlainLensItem(app, "sideways", sideways: true, itemLength: Self.noRAWRowThickness)
        try audit(app)
    }

    /// The largest text size with lens buttons (Extra Extra Extra Large), upright and on the
    /// iPhone sideways: the text stays inside the item and the group 44 points thick; each with the audit.
    @MainActor
    func testLensWithoutRAWAtTheLargestButtonTextSize() throws {
        let app = launchWithTheNoRAWLensSelected(Self.noRAWLargestButtonTextSize)
        assertPlainLensItem(app, "upright, XXXL", sideways: false, itemLength: nil)
        try audit(app)
        guard !isPad, !lensesAreAColumn(app) else { return }
        try turnSideways(app)
        assertPlainLensItem(app, "sideways, XXXL", sideways: true, itemLength: nil)
        try audit(app)
    }

    /// The largest text size: the scrolling layout's lens row has the lens's name and "5×", as the other
    /// rows, says nothing about RAW, and passes the audit.
    @MainActor
    func testLensWithoutRAWAtTheLargestTextSize() throws {
        let app = launchWithTheNoRAWLensSelected(Self.largestTextSize)
        settle()
        let telephoto = noRAWLens(app, "Telephoto")
        XCTAssertEqual(telephoto.value as? String, "5×")
        XCTAssertFalse(
            telephoto.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "RAW")).firstMatch.exists, "the row says something about RAW")
        XCTAssertEqual(
            telephoto.frame.height, noRAWLens(app, "Wide").frame.height, accuracy: 1, "the row isn't as high as the Wide lens's")
        guard let row = noRAWItem(app, in: telephoto.frame, linesAlongX: false, "largest") else {
            return XCTFail("the selected lens row couldn't be measured")
        }
        XCTAssertTrue(MeasuredContrast.isMetal(row.color, Self.steel), "selected steel, not \(row.color)")
        let inner = row.fill.insetBy(dx: Self.noRAWInnerSpace, dy: Self.noRAWInnerSpace)
        XCTAssertTrue(inner.contains(row.ink), "the text \(row.ink) isn't inside the row \(row.fill)")
        XCTAssertEqual(row.lines, 2, "the row has more than its name and magnification")
        try auditScrollingScreen(app, checksContrast: !isPad)
    }
}
