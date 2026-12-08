import CoreGraphics
import XCTest

/// UI tests for the filled Show Controls button in clean view (issue #231; release-1.1-final.md,
/// section 2C): a disc in the selected button's fill with the eye in its symbol color and no
/// ring, measured from a screenshot of the button's frame (disc against the row, eye against the
/// disc), normal, in every provided theme and in Night Mode, on iPhone and iPad.
///
/// Increase Contrast is a system setting with no launch argument, so its look is measured in the
/// button gallery (`-NopeButtonGallery`), which draws the filled button's Increase Contrast state
/// next to it; `NopeControlAppearanceTests` covers the rule itself.
extension NopeAppUITests {
    /// The least contrast of the disc against the row and of the eye against the disc: WCAG
    /// 2.2's 3:1 for a symbol and the edge of a control (1.4.11).
    static let filledMinimumContrast = 3.0

    /// A screenshot of an element's frame, cut from a screenshot of the app, as 8-bit sRGB
    /// pixels, with the frame as read once (so the element isn't looked up again in between).
    ///
    /// - Parameters:
    ///   - app: The app on screen.
    ///   - element: The element to cut out.
    /// - Returns: The cut image, or `nil` when it can't be made.
    @MainActor
    private func cutOut(_ app: XCUIApplication, _ element: XCUIElement) -> CGImage? {
        let frame = element.frame
        let appFrame = app.frame
        guard !frame.isEmpty, appFrame.width > 0, let whole = app.screenshot().image.cgImage else { return nil }
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (frame.minX - appFrame.minX) * scale, y: (frame.minY - appFrame.minY) * scale, width: frame.width * scale,
            height: frame.height * scale
        ).integral
        let image = whole.cropping(to: cut)
        if let image {
            let attachment = XCTAttachment(image: UIImage(cgImage: image))
            attachment.name = "\(element.label) at \(frame)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        return image
    }

    /// An image's pixels as 8-bit sRGB, four bytes each (red, green, blue, alpha).
    ///
    /// - Parameter image: The image.
    /// - Returns: The bytes, or `nil` when the image can't be drawn.
    private func rgba(_ image: CGImage) -> [UInt8]? {
        let width = image.width, height = image.height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? bytes : nil
    }

    /// The most common color of the pixels, as red, green and blue: the row or fill behind the
    /// symbol.
    private func mostCommonColor(_ bytes: [UInt8]) -> (red: Int, green: Int, blue: Int)? {
        var counts: [UInt32: Int] = [:]
        for offset in stride(from: 0, to: bytes.count, by: 4) {
            counts[UInt32(bytes[offset]) << 16 | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2]), default: 0] += 1
        }
        guard let key = counts.max(by: { $0.value < $1.value })?.key else { return nil }
        return (Int(key >> 16 & 0xFF), Int(key >> 8 & 0xFF), Int(key & 0xFF))
    }

    /// The pixels that aren't black or red, by the rule of `nonRedPixels(_:outside:)`: green or
    /// blue above a quarter of the red, and visible.
    private func nonRedPixelCount(_ bytes: [UInt8]) -> Int {
        var count = 0
        for offset in stride(from: 0, to: bytes.count, by: 4) {
            let red = Int(bytes[offset]), green = Int(bytes[offset + 1]), blue = Int(bytes[offset + 2])
            if max(green, blue) > max(24, red / 4) { count += 1 }
        }
        return count
    }

    /// The colors and contrasts of a filled round button, from its frame's pixels.
    struct FilledMeasure {
        /// The disc's color: the most common color of the frame, which the disc covers most of.
        let disc: (red: Int, green: Int, blue: Int)
        /// The row's color: the most common of the four corners, outside the disc.
        let row: (red: Int, green: Int, blue: Int)
        /// The disc against the row.
        let discOnRow: Double
        /// The eye against the disc, measured in the square around the frame's center, clear of
        /// the corners (``MeasuredContrast/ratio(ofRGBA:)``).
        let eyeOnDisc: Double
    }

    /// Measures a filled round button from its frame's pixels.
    ///
    /// - Parameters:
    ///   - bytes: The frame's pixels, four bytes each.
    ///   - width: The frame's width in pixels.
    ///   - height: The frame's height in pixels.
    ///   - scale: Pixels per point.
    /// - Returns: The measure, or `nil` when a part can't be read.
    private func measureFilled(_ bytes: [UInt8], width: Int, height: Int, scale: CGFloat) -> FilledMeasure? {
        guard let disc = mostCommonColor(bytes) else { return nil }
        func pixel(_ x: Int, _ y: Int) -> (red: Int, green: Int, blue: Int) {
            let offset = (y * width + x) * 4
            return (Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2]))
        }
        // One point in from each corner: about 35 points from the center, outside the 26-point
        // radius of the disc.
        let inset = max(1, Int(scale.rounded()))
        let corners = [
            pixel(inset, inset), pixel(width - 1 - inset, inset), pixel(inset, height - 1 - inset),
            pixel(width - 1 - inset, height - 1 - inset),
        ]
        var cornerBytes: [UInt8] = []
        for corner in corners { cornerBytes += [UInt8(corner.red), UInt8(corner.green), UInt8(corner.blue), 255] }
        guard let row = mostCommonColor(cornerBytes) else { return nil }
        // The eye, at the title 3 size, lies within 14 points of the center.
        let half = Int((14 * scale).rounded())
        let centerX = width / 2, centerY = height / 2
        var inner: [UInt8] = []
        for y in max(0, centerY - half)..<min(height, centerY + half) {
            for x in max(0, centerX - half)..<min(width, centerX + half) {
                let offset = (y * width + x) * 4
                inner += bytes[offset..<offset + 4]
            }
        }
        guard let eyeOnDisc = MeasuredContrast.ratio(ofRGBA: inner) else { return nil }
        func luminance(_ color: (red: Int, green: Int, blue: Int)) -> Double {
            MeasuredContrast.relativeLuminance(red: UInt8(color.red), green: UInt8(color.green), blue: UInt8(color.blue))
        }
        return FilledMeasure(
            disc: disc, row: row, discOnRow: MeasuredContrast.ratio(luminance(disc), luminance(row)), eyeOnDisc: eyeOnDisc)
    }

    /// Cuts out an element and measures it as a filled round button.
    @MainActor
    private func measureFilled(_ app: XCUIApplication, _ element: XCUIElement) throws -> (FilledMeasure, [UInt8]) {
        let image = try XCTUnwrap(cutOut(app, element))
        let bytes = try XCTUnwrap(rgba(image))
        let measure = try XCTUnwrap(
            measureFilled(bytes, width: image.width, height: image.height, scale: CGFloat(image.width) / element.frame.width))
        return (measure, bytes)
    }

    /// Opens clean view from Q and returns Show Controls, checked for its label, size and target.
    @MainActor
    private func showControlsInCleanView(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        quickControl(app, "Hide Controls")
        let show = app.buttons["Show Controls"]
        XCTAssertTrue(show.appears(timeout: 20), file: file, line: line)
        settle()
        XCTAssertEqual(show.label, "Show Controls", file: file, line: line)
        // 52 points across, as before (NopeSize.thumbnail), and a target of at least 44.
        XCTAssertEqual(show.frame.width, 52, accuracy: 0.5, file: file, line: line)
        XCTAssertEqual(show.frame.height, 52, accuracy: 0.5, file: file, line: line)
        XCTAssertGreaterThanOrEqual(min(show.frame.width, show.frame.height), 44, file: file, line: line)
        XCTAssertTrue(show.isHittable, file: file, line: line)
        return show
    }

    /// Clean view's Show Controls is filled: a white disc on the black row with a black eye
    /// (21:1 each by calculation), measured far above 3:1; not selected for VoiceOver. The audit
    /// of clean view still passes, and the button still brings the controls back.
    @MainActor
    func testShowControlsIsFilledInCleanView() throws {
        let app = launch("manual")
        let show = showControlsInCleanView(app)
        XCTAssertFalse(show.isSelected, "a button, not a switch that is on")
        let (measure, _) = try measureFilled(app, show)
        NSLog("Show Controls, filled: disc on row %.2f:1, eye on disc %.2f:1", measure.discOnRow, measure.eyeOnDisc)
        XCTAssertTrue(min(measure.disc.red, measure.disc.green, measure.disc.blue) >= 250, "a white disc, not \(measure.disc)")
        XCTAssertTrue(max(measure.row.red, measure.row.green, measure.row.blue) <= 2, "the black row, not \(measure.row)")
        XCTAssertGreaterThanOrEqual(measure.discOnRow, 7, "the white disc on black (21:1)")
        XCTAssertGreaterThanOrEqual(measure.eyeOnDisc, 7, "the black eye on white (21:1)")
        try audit(app)
        show.tap()
        XCTAssertTrue(quickMenuButton(app).appears(timeout: 10))
    }

    /// In every provided theme, light ones included, the filled Show Controls takes the theme's
    /// selected colors: the disc measured at 3:1 or more against the row behind it, and the eye
    /// at 3:1 or more against the disc (issue #138; release-1.1-final.md, 2C).
    @MainActor
    func testShowControlsIsReadableInEveryTheme() throws {
        for theme in ["hotPink", "green", "red", "blue", "orange", "purpleAndYellow", "white", "gray"] {
            let app = launch("manual", extraArguments: ["-NopeSettings.appearance", theme])
            let show = showControlsInCleanView(app)
            let (measure, _) = try measureFilled(app, show)
            NSLog(
                "Show Controls in %@: disc %@ on row %@ %.2f:1, eye on disc %.2f:1", theme, "\(measure.disc)", "\(measure.row)",
                measure.discOnRow, measure.eyeOnDisc)
            XCTAssertGreaterThanOrEqual(measure.discOnRow, Self.filledMinimumContrast, "the disc on the row in \(theme)")
            XCTAssertGreaterThanOrEqual(measure.eyeOnDisc, Self.filledMinimumContrast, "the eye on the disc in \(theme)")
            app.terminate()
        }
    }

    /// In Night Mode the disc is the night red with a black eye (decision 118): disc against the
    /// black row and eye against the disc measured at 4.5:1 or more (5.25:1 by calculation), and
    /// no pixel in its frame that isn't red or black.
    @MainActor
    func testShowControlsIsFilledRedInNightMode() throws {
        let app = launch("manual", extraArguments: Self.nightModeOn)
        let show = showControlsInCleanView(app)
        let (measure, bytes) = try measureFilled(app, show)
        XCTAssertEqual(nonRedPixelCount(bytes), 0, "only red and black in the button's frame")
        NSLog("Show Controls, filled in Night Mode: disc on row %.2f:1, eye on disc %.2f:1", measure.discOnRow, measure.eyeOnDisc)
        XCTAssertTrue(measure.disc.red >= 200, "a red disc, not \(measure.disc)")
        XCTAssertTrue(max(measure.row.red, measure.row.green, measure.row.blue) <= 2, "the black row, not \(measure.row)")
        XCTAssertGreaterThanOrEqual(measure.discOnRow, 4.5, "the night red on black (5.25:1)")
        XCTAssertGreaterThanOrEqual(measure.eyeOnDisc, 4.5, "the black eye on the night red (5.25:1)")
        try audit(app)
        show.tap()
        XCTAssertTrue(quickMenuButton(app).appears(timeout: 10))
    }

    /// The filled button with Increase Contrast, in the button gallery: the same disc and eye as
    /// without it, with no ring added; in Night Mode only red and black.
    @MainActor
    func testShowControlsWithIncreaseContrastIsUnchanged() throws {
        for isNight in [false, true] {
            let app = XCUIApplication()
            app.launchArguments = ["-NopeButtonGallery"] + (isNight ? ["-NopeButtonGallery.night", "YES"] : [])
            app.launchAfterThePreviousRunExits()
            let filled = app.buttons["Show Controls"]
            let increased = app.buttons["Show Controls, Increase Contrast"]
            XCTAssertTrue(increased.appears(timeout: 15))
            var swipes = 0
            while !(increased.isHittable && app.windows.firstMatch.frame.contains(increased.frame)) && swipes < 8 {
                app.swipeUp()
                swipes += 1
            }
            settle()
            let window = app.windows.firstMatch.frame
            XCTAssertTrue(window.contains(increased.frame), "the Increase Contrast sample is wholly on screen")
            XCTAssertTrue(window.contains(filled.frame), "the filled sample is wholly on screen")
            XCTAssertEqual(increased.frame.width, 52, accuracy: 0.5)
            XCTAssertFalse(filled.isSelected)

            let (normal, _) = try measureFilled(app, filled)
            let (measure, bytes) = try measureFilled(app, increased)
            NSLog(
                "Show Controls, Increase Contrast%@: disc on row %.2f:1, eye on disc %.2f:1 (normal %.2f:1, %.2f:1)",
                isNight ? ", night" : "", measure.discOnRow, measure.eyeOnDisc, normal.discOnRow, normal.eyeOnDisc)
            for (a, b) in [(measure.disc.red, normal.disc.red), (measure.disc.green, normal.disc.green), (measure.disc.blue, normal.disc.blue)] {
                XCTAssertEqual(a, b, accuracy: 2, "the same disc with Increase Contrast")
            }
            XCTAssertEqual(measure.eyeOnDisc, normal.eyeOnDisc, accuracy: 0.5, "the same eye with Increase Contrast")
            XCTAssertGreaterThanOrEqual(measure.discOnRow, isNight ? 4.5 : 7)
            XCTAssertGreaterThanOrEqual(measure.eyeOnDisc, isNight ? 4.5 : 7)
            if isNight {
                XCTAssertEqual(nonRedPixelCount(bytes), 0, "only red and black")
            }
            app.terminate()
        }
    }
}
