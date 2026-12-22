import XCTest

/// UI tests for zebras and false color (issue #207; docs/design/release-1.1-final.md, section
/// 12) against the simulated backend, whose frame is a left-to-right ramp with clipped columns
/// that steps through every band (`SimulatedCaptureBackend.placeholderFrame`, 30 columns):
/// zebras at each level, false color, both on, clean view, Night Mode, right to left, the
/// largest text size (the legend under the picture) and the Settings rows, each with an
/// accessibility audit.
///
/// The drawn aids add nothing to the accessibility tree, so they are found in screenshots of
/// the viewfinder: the simulated viewfinder is black, and the aids are drawn over it.
final class ExposureAidsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait }
    }

    /// The launch arguments for the largest accessibility text size.
    private static let largestTextSize = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    /// The launch arguments for right-to-left layout.
    private static let rightToLeft = ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"]

    /// Zebras on.
    private static let zebrasOn = ["-NopeSettings.overlays.showsZebras", "YES"]

    /// False color on.
    private static let falseColorOn = ["-NopeSettings.overlays.showsFalseColor", "YES"]

    /// The legend's spoken value for the simulated frame: of its 30 columns, 4 are clipped white,
    /// 1 near clipping, 4 bright, 3 around middle gray, 2 deep shadows and 1 clipped black.
    private static let simulatedLegendValue =
        "Highlights clipped, 13%. Near clipping, 3%. Bright, 13%. Middle gray, 10%. Deep shadows, 7%. Shadows clipped, 3%."

    /// Launches the app with the simulated camera.
    @MainActor
    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-NopeSimulatedCamera", "manual"] + arguments
        app.launchAfterThePreviousRunExits()
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        return app
    }

    /// Runs the accessibility audit; a finding on an element not wholly in the window, or under
    /// the pinned shutter row of the scrolling layout, is skipped, as in `OverlayUITests`.
    ///
    /// On iPad the format status sits on the picture, and its 44-point frame takes in strips of
    /// the picture above and below its capsule. A contrast finding on it is measured on the
    /// capsule alone instead (``assertFormatStatusContrast(_:at:file:line:)``): measured on the
    /// whole frame, the false color under it counted as its background (5.63:1 over the red of
    /// Highlights clipped, right to left), and Night Mode's red on black, at most about 5.25:1,
    /// can't reach the 7:1 at which a finding is set aside.
    @MainActor
    private func audit(
        _ app: XCUIApplication, checksDynamicType: Bool = true, checksContrast: Bool = true, visibleBottom: CGFloat? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        XCUIDevice.shared.restore(.portrait)
        // Animations finish: until the layout holds still, at most two seconds (issue #334).
        waitForStillLayout(app, timeout: .seconds(2))
        var belowTheFold: Set<String> = []
        var issues: [XCUIAccessibilityAuditIssue] = []
        // A real iPhone turned by hand during the audit: its findings are of the sideways layout,
        // so portrait is set again and the screen is audited again; a third turn fails the test.
        for attempt in 1...3 {
            // The text below the fold before the audit: the audit scrolls such text into view
            // itself and measures it while the scroll view moves, as `OverlayUITests` found.
            let windowBeforeAudit = app.windows.firstMatch.frame
            belowTheFold = Set(
                app.staticTexts.allElementsBoundByIndex.filter { !windowBeforeAudit.contains($0.frame) }.map(\.label))
            issues = []
            try app.performCompleteAccessibilityAudit { issue in
                issues.append(issue)
                return true
            }
            guard XCUIDevice.shared.restore(.portrait) else { break }
            if attempt == 3 {
                XCTFail("The device was turned during each of three audits; keep it still, in portrait or lying flat", file: file, line: line)
                return
            }
        }
        let window = app.windows.firstMatch.frame
        let navigationBar = app.navigationBars.firstMatch
        let barBottom = navigationBar.exists ? navigationBar.frame.maxY : 0
        for issue in issues {
            if !checksDynamicType && issue.auditType == .dynamicType { continue }
            if !checksContrast && issue.auditType == .contrast { continue }
            if issue.element == nil && [.contrast, .textClipped, .dynamicType].contains(issue.auditType) { continue }
            if NopeAppUITests.isTextCutByAPopover(issue, in: app) { continue }
            if NopeAppUITests.isEnlargedPastThePopoverLowerEdge(issue, in: app) { continue }
            let element = issue.currentElement
            if let element, !window.contains(element.frame) { continue }
            if let element, belowTheFold.contains(element.label) { continue }
            if issue.auditType == .contrast, let element, element.frame.minY < barBottom { continue }
            if let visibleBottom, let element, element.frame.maxY > visibleBottom { continue }
            if issue.auditType == .contrast, let element, Self.isPad, isFormatStatus(element.frame, in: app) {
                assertFormatStatusContrast(app, at: element.frame, file: file, line: line)
                continue
            }
            XCTFail(issue.failureDescription, file: file, line: line)
        }
    }

    /// Whether the tests run on an iPad.
    private static var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// Whether a frame is the format status's ("FormatStatus.raw" and the other presentations):
    /// the audit reports its text, whose frame is the button's. `false` when the format status
    /// isn't shown, as in the clean view.
    @MainActor
    private func isFormatStatus(_ frame: CGRect, in app: XCUIApplication) -> Bool {
        let status = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "FormatStatus.")).firstMatch
        return status.exists && status.frame == frame
    }

    /// Measures the format status's text on its capsule, cut from a screenshot without the
    /// picture around it, at the frame the audit judged. The capsule is at least `NopeSize.pill`
    /// (28 points) tall, in the middle of the button's frame (44 points at the default text
    /// size), with round ends; the cut is a band 24 points tall at its middle, inside the round
    /// ends. At least 7:1, as a finding set aside (``MeasuredContrast/setAsideMinimum``), or in
    /// Night Mode 4.5:1, the floor for text: its red on black reaches about 5.25:1.
    @MainActor
    private func assertFormatStatusContrast(_ app: XCUIApplication, at frame: CGRect, file: StaticString, line: UInt) {
        /// The capsule's least height, `NopeSize.pill`.
        let capsuleHeight: CGFloat = 28
        /// Kept clear of the capsule's top and bottom edges, which antialiasing blends with the picture.
        let edgeMargin: CGFloat = 2
        /// Kept clear of each round end: a 14-point radius reaches about 7 points in at 12 points
        /// from the middle line.
        let endInset: CGFloat = 8
        let isNight = app.launchArguments.contains("-NopeSettings.isNightModeOn")
        let minimum = isNight ? 4.5 : 7
        let capsule = frame.insetBy(dx: endInset, dy: (frame.height - capsuleHeight) / 2 + edgeMargin)
        let appFrame = app.frame
        guard !capsule.isEmpty, let whole = app.screenshot().image.cgImage, appFrame.width > 0 else {
            return XCTFail("The format status couldn't be measured: \(frame)", file: file, line: line)
        }
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (capsule.minX - appFrame.minX) * scale, y: (capsule.minY - appFrame.minY) * scale,
            width: capsule.width * scale, height: capsule.height * scale
        ).integral
        guard let image = whole.cropping(to: cut), let measured = MeasuredContrast.ratio(of: image) else {
            return XCTFail("The format status couldn't be measured: \(frame)", file: file, line: line)
        }
        let attachment = XCTAttachment(image: UIImage(cgImage: image))
        attachment.name = String(format: "Format status on its capsule, %.2f to 1", measured)
        attachment.lifetime = .keepAlways
        add(attachment)
        NSLog("Measured the format status on its capsule: %.2f:1 (at least %.1f)", measured, minimum)
        XCTAssertGreaterThanOrEqual(measured, minimum, "the format status's text on its capsule", file: file, line: line)
    }

    // MARK: Pixels

    /// The screenshot's pixels of the viewfinder, as 8-bit sRGB, four bytes a pixel; attached
    /// to the test.
    @MainActor
    private func viewfinderPixels(_ app: XCUIApplication, _ name: String) throws -> Pixels {
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(viewfinder.appears(timeout: 5))
        let frame = viewfinder.frame
        let appFrame = app.frame
        let whole = try XCTUnwrap(app.screenshot().image.cgImage)
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (frame.minX - appFrame.minX) * scale, y: (frame.minY - appFrame.minY) * scale, width: frame.width * scale,
            height: frame.height * scale
        ).integral
        let image = try XCTUnwrap(whole.cropping(to: cut))
        let attachment = XCTAttachment(image: UIImage(cgImage: image))
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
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
        XCTAssertTrue(drawn)
        return Pixels(bytes: bytes, width: width, height: height)
    }

    /// A screenshot's pixels.
    struct Pixels {
        /// Four bytes a pixel: red, green, blue, alpha.
        let bytes: [UInt8]
        /// The width in pixels.
        let width: Int
        /// The height in pixels.
        let height: Int

        /// The pixels of one of the simulated frame's 30 columns, from the middle half of the
        /// picture's height (clear of the panels in its corners and the controls over its
        /// bottom), and a pixel in from the column's edges, where the smoothed map blends.
        ///
        /// - Parameter column: The column, 0 (left) to 29.
        func column(_ column: Int) -> [(red: Int, green: Int, blue: Int)] {
            let columnWidth = Double(width) / 30
            let left = Int(Double(column) * columnWidth + columnWidth * 0.3)
            let right = Int(Double(column + 1) * columnWidth - columnWidth * 0.3)
            var pixels: [(red: Int, green: Int, blue: Int)] = []
            for y in stride(from: height / 4, to: height * 3 / 4, by: 2) {
                for x in left...max(left, right) {
                    let offset = (y * width + x) * 4
                    pixels.append((Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2])))
                }
            }
            return pixels
        }

        /// The most common color of a column.
        ///
        /// - Parameter column: The column.
        func mostCommonColor(_ column: Int) -> (red: Int, green: Int, blue: Int) {
            var counts: [Int: Int] = [:]
            for pixel in self.column(column) { counts[pixel.red << 16 | pixel.green << 8 | pixel.blue, default: 0] += 1 }
            let key = counts.max { $0.value < $1.value }?.key ?? 0
            return (key >> 16 & 0xFF, key >> 8 & 0xFF, key & 0xFF)
        }

        /// The share of a column's pixels that are light: every channel above 200, the zebras'
        /// light stripe over the black simulated viewfinder.
        ///
        /// - Parameter column: The column.
        func lightShare(_ column: Int) -> Double {
            let pixels = self.column(column)
            return Double(pixels.count { min($0.red, $0.green, $0.blue) > 200 }) / Double(max(pixels.count, 1))
        }

        /// The number of pixels that aren't black or red: green or blue above a quarter of the
        /// red, and visible (the rule of `CleanViewContrastUITests`).
        var nonRedCount: Int {
            var count = 0
            for offset in stride(from: 0, to: bytes.count, by: 4) {
                let red = Int(bytes[offset]), green = Int(bytes[offset + 1]), blue = Int(bytes[offset + 2])
                if max(green, blue) > max(24, red / 4) { count += 1 }
            }
            return count
        }
    }

    // MARK: Zebras

    /// Zebras at Clipping, the default: stripes over the clipped columns only, the panel's line
    /// "Zebras: Clipping", and clean view keeps the stripes but hides the line.
    @MainActor
    func testZebrasAtClipping() throws {
        let app = launch(Self.zebrasOn)
        let line = app.descendants(matching: .any)["zebraLine"]
        XCTAssertTrue(line.appears(timeout: 10))
        XCTAssertEqual(line.label, "Zebras: Clipping")
        let pixels = try viewfinderPixels(app, "Zebras at Clipping")
        // Columns 26 to 29 are clipped (255): striped, light and dark.
        XCTAssertGreaterThan(pixels.lightShare(28), 0.2, "light stripes over a clipped column")
        XCTAssertLessThan(pixels.lightShare(28), 0.8, "dark stripes between them")
        // Column 25 (245) is near clipping, not clipped; column 15 is a midtone.
        XCTAssertEqual(pixels.lightShare(24), 0)
        XCTAssertEqual(pixels.lightShare(15), 0)
        try audit(app)

        quickMenuButton(app).tap()
        app.buttons["Hide Controls"].tap()
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 5))
        XCTAssertFalse(line.appears(timeout: 2), "clean view hides the line")
        let cleanView = try viewfinderPixels(app, "Zebras in clean view")
        XCTAssertGreaterThan(cleanView.lightShare(28), 0.2, "the stripes stay in clean view, as focus peaking does")
    }

    /// Each lower level stripes more columns, and the line says the level; VoiceOver reads the
    /// level and the share of the picture (string 464).
    @MainActor
    func testEachZebraLevel() throws {
        // (level, its line, the first striped column, the spoken line): the frame's column c is
        // c × 255 / 26, so 70% (179) begins at column 19 (186), 80% (204) at 21 (205), 90%
        // (230) at 23 (225 is below; 235 at 24), 95% (242) at 25 (245).
        let levels: [(raw: String, line: String, firstColumn: Int, spoken: String)] = [
            ("percent95", "Zebras: 95%", 25, "Zebras at 95%: 17% of the picture."),
            ("percent90", "Zebras: 90%", 24, "Zebras at 90%: 20% of the picture."),
            ("percent80", "Zebras: 80%", 21, "Zebras at 80%: 30% of the picture."),
            ("percent70", "Zebras: 70%", 19, "Zebras at 70%: 37% of the picture."),
        ]
        for level in levels {
            let app = launch(Self.zebrasOn + ["-NopeSettings.overlays.zebraLevel", level.raw])
            let line = app.descendants(matching: .any)["zebraLine"]
            XCTAssertTrue(line.appears(timeout: 10), level.raw)
            XCTAssertEqual(line.label, level.spoken, level.raw)
            let pixels = try viewfinderPixels(app, "Zebras at \(level.raw)")
            XCTAssertGreaterThan(pixels.lightShare(level.firstColumn), 0.2, "\(level.raw): column \(level.firstColumn) striped")
            XCTAssertEqual(pixels.lightShare(level.firstColumn - 1), 0, "\(level.raw): column \(level.firstColumn - 1) not striped")
            if level.raw == "percent70" { try audit(app) }
            app.terminate()
        }
    }

    // MARK: False color

    /// False color: the map covers the picture, red over the clipped columns, violet over the
    /// clipped black one, gray outside the bands; the legend says each band's share.
    @MainActor
    func testFalseColor() throws {
        let app = launch(Self.falseColorOn)
        let legend = app.descendants(matching: .any)["falseColorLegend"]
        XCTAssertTrue(legend.appears(timeout: 10))
        XCTAssertEqual(legend.label, "False color")
        XCTAssertEqual(legend.value as? String, Self.simulatedLegendValue)
        XCTAssertTrue(app.staticTexts["Preview · other areas in gray"].exists)
        let pixels = try viewfinderPixels(app, "False color")
        let clipped = pixels.mostCommonColor(28)
        XCTAssertGreaterThan(clipped.red, 200, "Highlights clipped is red")
        XCTAssertLessThan(clipped.green, 120)
        let black = pixels.mostCommonColor(0)
        XCTAssertGreaterThan(black.blue, 150, "Shadows clipped is violet")
        XCTAssertGreaterThan(black.red, 120)
        let middleGray = pixels.mostCommonColor(12)
        XCTAssertGreaterThan(middleGray.green, max(middleGray.red, middleGray.blue) + 60, "Middle gray is green")
        // Column 16 (156) is in no band: gray at its brightness.
        let gray = pixels.mostCommonColor(16)
        XCTAssertLessThan(abs(gray.red - gray.green) + abs(gray.green - gray.blue), 12, "outside the bands is gray")
        XCTAssertGreaterThan(gray.red, 100)
        XCTAssertFalse(app.descendants(matching: .any)["zebraLine"].exists)
        try audit(app)

        quickMenuButton(app).tap()
        app.buttons["Hide Controls"].tap()
        XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 5))
        XCTAssertFalse(legend.appears(timeout: 2), "clean view hides the legend")
    }

    /// Both switches on: false color is drawn, zebras are not (design 12.5).
    @MainActor
    func testBothOnDrawFalseColorOnly() throws {
        let app = launch(Self.zebrasOn + Self.falseColorOn)
        XCTAssertTrue(app.descendants(matching: .any)["falseColorLegend"].appears(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["zebraLine"].exists)
        let pixels = try viewfinderPixels(app, "Both on")
        XCTAssertGreaterThan(pixels.mostCommonColor(28).red, 200)
        XCTAssertLessThan(pixels.lightShare(28), 0.05, "no light zebra stripes over the map")
        try audit(app)
    }

    /// Night Mode: only red is drawn, the bands are told apart by their patterns, and the
    /// legend's last line says the other areas are plain.
    @MainActor
    func testFalseColorAndZebrasInNightMode() throws {
        let app = launch(Self.falseColorOn + ["-NopeSettings.isNightModeOn", "YES"])
        XCTAssertTrue(app.descendants(matching: .any)["falseColorLegend"].appears(timeout: 10))
        XCTAssertTrue(app.staticTexts["Preview · other areas plain"].exists)
        XCTAssertFalse(app.staticTexts["Preview · other areas in gray"].exists)
        let pixels = try viewfinderPixels(app, "False color in Night Mode")
        XCTAssertEqual(pixels.nonRedCount, 0, "nothing but red in Night Mode")
        // The patterns differ: the clipped column is solid, near clipping is striped.
        let solid = pixels.column(28).map(\.red)
        let striped = pixels.column(25).map(\.red)
        XCTAssertGreaterThan(Double(solid.count { $0 > 150 }) / Double(solid.count), 0.9, "Highlights clipped is solid")
        let stripedBright = Double(striped.count { $0 > 150 }) / Double(striped.count)
        XCTAssertGreaterThan(stripedBright, 0.1, "Near clipping has a pattern")
        XCTAssertLessThan(stripedBright, 0.9, "Near clipping's pattern has gaps")
        try audit(app)
        app.terminate()

        let zebras = launch(Self.zebrasOn + ["-NopeSettings.isNightModeOn", "YES"])
        XCTAssertTrue(zebras.descendants(matching: .any)["zebraLine"].appears(timeout: 10))
        let zebraPixels = try viewfinderPixels(zebras, "Zebras in Night Mode")
        // The stripes only: the live picture itself keeps its colors unless Red Viewfinder is on.
        for column in 26...29 {
            let pixels = zebraPixels.column(column)
            XCTAssertEqual(pixels.count { max($0.green, $0.blue) > max(24, $0.red / 4) }, 0, "column \(column): stripes in red only")
            XCTAssertGreaterThan(pixels.count { $0.red > 150 }, pixels.count / 5, "column \(column): the light stripe shows as red")
        }
        try audit(zebras)
    }

    /// Right to left: the legend and the histogram swap sides.
    @MainActor
    func testLegendOppositeTheHistogramRightToLeft() throws {
        let arguments = Self.falseColorOn + ["-NopeSettings.showsManualControls", "YES", "-NopeSettings.overlays.showsHistogram", "YES"]
        let app = launch(arguments)
        let legend = app.descendants(matching: .any)["falseColorLegend"]
        let histogram = app.otherElements["Histogram"]
        XCTAssertTrue(legend.appears(timeout: 10))
        XCTAssertTrue(histogram.appears(timeout: 5))
        XCTAssertLessThan(legend.frame.midX, histogram.frame.midX, "left to right: the legend is on the left")
        try audit(app)
        app.terminate()

        let mirrored = launch(arguments + Self.rightToLeft)
        XCTAssertTrue(mirrored.descendants(matching: .any)["falseColorLegend"].appears(timeout: 10))
        XCTAssertTrue(mirrored.otherElements["Histogram"].appears(timeout: 5))
        XCTAssertGreaterThan(
            mirrored.descendants(matching: .any)["falseColorLegend"].frame.midX, mirrored.otherElements["Histogram"].frame.midX,
            "right to left: the legend is on the right")
        try audit(mirrored)
    }

    /// The largest text size: the legend is a full-width block under the picture, readable at
    /// every size, with the zebra line beside the other panels there too.
    @MainActor
    func testLegendUnderThePictureAtTheLargestTextSize() throws {
        let app = launch(Self.falseColorOn + Self.largestTextSize)
        let legend = app.descendants(matching: .any)["falseColorLegend"]
        XCTAssertTrue(legend.appears(timeout: 10))
        let viewfinder = app.otherElements["Viewfinder"].frame
        XCTAssertGreaterThanOrEqual(legend.frame.minY, viewfinder.maxY - 1, "under the picture")
        XCTAssertGreaterThan(legend.frame.width, viewfinder.width * 0.8, "full width")
        XCTAssertEqual(legend.value as? String, Self.simulatedLegendValue)
        try audit(app, visibleBottom: app.scrollViews.firstMatch.frame.maxY)
        app.terminate()

        let zebras = launch(Self.zebrasOn + Self.largestTextSize)
        let line = zebras.descendants(matching: .any)["zebraLine"]
        XCTAssertTrue(line.appears(timeout: 10))
        XCTAssertGreaterThanOrEqual(line.frame.minY, zebras.otherElements["Viewfinder"].frame.maxY - 1)
        try audit(zebras, visibleBottom: zebras.scrollViews.firstMatch.frame.maxY)
    }

    // MARK: Settings

    /// Settings › Viewfinder Overlays: Zebras, Zebra Level (shown while zebras are on, on its own
    /// page), False Color, the Honesty note; the same rows in Manual Tools.
    @MainActor
    func testSettingsRowsAndManualTools() throws {
        let app = launch(["-NopeSettings.showsManualControls", "YES"])
        openOverlaySettings(app)
        let zebras = app.switches["settings.overlays.zebras"]
        scrollTo(zebras, in: app)
        XCTAssertEqual(zebras.value as? String, "0")
        XCTAssertFalse(app.buttons["settings.overlays.zebraLevel"].exists, "the level shows while zebras are on")
        zebras.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(zebras.value as? String, "1")
        let level = app.buttons["settings.overlays.zebraLevel"]
        scrollTo(level, in: app)
        XCTAssertEqual(level.label, "Zebra Level")
        XCTAssertEqual(level.value as? String, "Clipping")
        level.tap()
        XCTAssertTrue(app.navigationBars["Zebra Level"].appears(timeout: 5))
        for name in ["Clipping", "95%", "90%", "80%", "70%"] {
            XCTAssertTrue(app.buttons[name].exists, name)
        }
        try audit(app, checksDynamicType: false, checksContrast: UIDevice.current.userInterfaceIdiom != .pad)
        // A choice closes the page.
        app.buttons["90%"].tap()
        XCTAssertTrue(app.navigationBars["Viewfinder Overlays"].appears(timeout: 5))
        XCTAssertEqual(level.value as? String, "90%")
        // Audited before the notes under the switches scroll into view: with either note near the
        // bottom of the form, the audit reported it as clipped text although the screenshot
        // (attached below) shows it whole (iPhone 18 Pro Simulator, iOS 27.2).
        try audit(app, checksDynamicType: false, checksContrast: UIDevice.current.userInterfaceIdiom != .pad)

        let falseColor = app.switches["settings.overlays.falseColor"]
        scrollTo(falseColor, in: app)
        falseColor.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(falseColor.value as? String, "1")
        let note = app.staticTexts["Live aids measure the preview on the screen, not the RAW file. They change nothing in a saved photo."]
        scrollTo(note, in: app)
        XCTAssertTrue(note.exists)
        let notes = XCTAttachment(screenshot: app.screenshot())
        notes.name = "The Live Aids notes"
        notes.lifetime = .keepAlways
        add(notes)

        // Manual Tools shows the same rows (LiveAidToggles).
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        app.buttons["Done"].firstMatch.tap()
        app.buttons["manualRowManualTools"].tap()
        XCTAssertTrue(app.navigationBars["Manual Tools"].waitForExistence(timeout: 10))
        for identifier in ["settings.overlays.zebras", "settings.overlays.falseColor"] {
            let toggle = app.switches[identifier]
            scrollTo(toggle, in: app)
            XCTAssertEqual(toggle.value as? String, "1", identifier)
        }
        let toolsLevel = app.buttons["settings.overlays.zebraLevel"]
        scrollTo(toolsLevel, in: app)
        XCTAssertEqual(toolsLevel.value as? String, "90%")
    }

    /// The Zebras and False Color settings and their level at the largest text size.
    @MainActor
    func testSettingsRowsAtTheLargestTextSize() throws {
        let app = launch(Self.zebrasOn + Self.largestTextSize)
        openOverlaySettings(app)
        let level = app.buttons["settings.overlays.zebraLevel"]
        scrollTo(level, in: app)
        XCTAssertTrue(level.exists)
        try audit(app, checksContrast: UIDevice.current.userInterfaceIdiom != .pad)
    }

    // MARK: Navigation

    /// Q, the quick menu.
    @MainActor
    private func quickMenuButton(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'quickMenuButton' OR label == 'Quick Menu'")).firstMatch
    }

    /// Opens Settings › Viewfinder Overlays: from the Settings button in the iPad's column,
    /// otherwise from Q.
    @MainActor
    private func openOverlaySettings(_ app: XCUIApplication) {
        let settings = app.buttons["Settings"]
        if !settings.exists {
            quickMenuButton(app).tap()
            var swipes = 0
            while !(settings.exists && settings.isHittable) && swipes < 8 {
                app.swipeUp()
                swipes += 1
            }
        }
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].appears(timeout: 5))
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Viewfinder Overlays'")).firstMatch
        scrollTo(row, in: app)
        row.tap()
        XCTAssertTrue(app.navigationBars["Viewfinder Overlays"].appears(timeout: 5))
    }

    /// Scrolls the form (or the iPad's popover) up in short drags until an element is hittable
    /// inside it: a full swipe can fling a lazy list past the row.
    @MainActor
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        let popover = app.popovers.firstMatch
        let page: XCUIElement = popover.exists ? popover : app
        var drags = 0
        while !(element.exists && element.isHittable && page.frame.contains(element.frame)) && drags < 40 {
            let start = page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            start.press(forDuration: 0.05, thenDragTo: page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
            drags += 1
        }
        XCTAssertTrue(element.exists, element.description)
    }
}
