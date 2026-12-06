import CoreGraphics
import XCTest

/// UI tests for the quiet Show Controls button in clean view (issue #120; release-1.1.md,
/// section 1): no fill, a ring and the eye in a dim color, measured from a screenshot of the
/// button's frame with ``MeasuredContrast``, normal and in Night Mode, on iPhone and iPad.
///
/// Increase Contrast is a system setting with no launch argument, so its look is measured in the
/// button gallery (`-NopeButtonGallery`), which draws the quiet button's Increase Contrast state
/// next to it; `NopeControlAppearanceTests` covers the rule itself.
extension NopeAppUITests {
    /// The least contrast of the eye and its ring against the row: WCAG 2.2's 3:1 for a symbol
    /// and the outline of a control (1.4.11).
    static let quietMinimumContrast = 3.0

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

    /// The least contrast against the background at four points of the ring (0, 90, 180 and 270
    /// degrees), each the strongest pixel within half the ring's width of its center line, 26 pt
    /// less half of 1.5 pt from the frame's center. The strongest-pixel measurement alone can be
    /// met by the eye, so this checks that the ring itself reaches the contrast too.
    ///
    /// - Parameters:
    ///   - bytes: The frame's pixels, four bytes each.
    ///   - width: The frame's width in pixels.
    ///   - height: The frame's height in pixels.
    ///   - scale: Pixels per point.
    ///   - background: The background's color.
    /// - Returns: The least of the four points' contrasts.
    private func ringContrast(
        _ bytes: [UInt8], width: Int, height: Int, scale: CGFloat, background: (red: Int, green: Int, blue: Int)
    ) -> Double {
        func luminance(_ red: Int, _ green: Int, _ blue: Int) -> Double {
            MeasuredContrast.relativeLuminance(red: UInt8(red), green: UInt8(green), blue: UInt8(blue))
        }
        let backgroundLuminance = luminance(background.red, background.green, background.blue)
        let center = CGPoint(x: CGFloat(width) / 2, y: CGFloat(height) / 2)
        let radius = (26 - 0.75) * scale
        let halfWidth = 0.75 * scale
        var least = Double.infinity
        for (dx, dy) in [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)] {
            var strongest = 1.0
            for step in stride(from: -halfWidth, through: halfWidth, by: 1) {
                let x = Int((center.x + dx * (radius + step)).rounded(.down))
                let y = Int((center.y + dy * (radius + step)).rounded(.down))
                guard x >= 0, x < width, y >= 0, y < height else { continue }
                let offset = (y * width + x) * 4
                let ratio = MeasuredContrast.ratio(
                    luminance(Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2])), backgroundLuminance)
                strongest = max(strongest, ratio)
            }
            least = min(least, strongest)
        }
        return least
    }

    /// Opens clean view from Q and returns Show Controls, checked for its label, size and target.
    @MainActor
    private func showControlsInCleanView(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        quickControl(app, "Hide Controls")
        let show = app.buttons["Show Controls"]
        XCTAssertTrue(show.waitForExistence(timeout: 20), file: file, line: line)
        settle()
        XCTAssertEqual(show.label, "Show Controls", file: file, line: line)
        // 52 points across, as before (NopeSize.thumbnail), and a target of at least 44.
        XCTAssertEqual(show.frame.width, 52, accuracy: 0.5, file: file, line: line)
        XCTAssertEqual(show.frame.height, 52, accuracy: 0.5, file: file, line: line)
        XCTAssertGreaterThanOrEqual(min(show.frame.width, show.frame.height), 44, file: file, line: line)
        XCTAssertTrue(show.isHittable, file: file, line: line)
        return show
    }

    /// Clean view's Show Controls is the quiet look: no fill on the black row, and the eye and
    /// its ring measured at 3:1 or more against it, but well below the standard look's white
    /// symbol (21:1 on black; 12.6:1 on its old fill). The audit of clean view still passes, and
    /// the button still brings the controls back.
    @MainActor
    func testShowControlsIsQuietAndReadableInCleanView() throws {
        let app = launch("manual")
        let show = showControlsInCleanView(app)
        let image = try XCTUnwrap(cutOut(app, show))
        let bytes = try XCTUnwrap(rgba(image))
        let background = try XCTUnwrap(mostCommonColor(bytes))
        XCTAssertTrue(
            max(background.red, background.green, background.blue) <= 2, "no fill: the row's black shows, not \(background)")
        let measured = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes))
        let ring = ringContrast(
            bytes, width: image.width, height: image.height, scale: CGFloat(image.width) / show.frame.width, background: background)
        NSLog("Show Controls, quiet: measured %.2f:1, ring %.2f:1", measured, ring)
        XCTAssertGreaterThanOrEqual(measured, Self.quietMinimumContrast)
        XCTAssertGreaterThanOrEqual(ring, Self.quietMinimumContrast, "the ring at 0, 90, 180 and 270 degrees")
        XCTAssertLessThan(measured, 7, "the quiet gray (4.62:1), not the standard white symbol")
        try audit(app)
        show.tap()
        XCTAssertTrue(quickMenuButton(app).waitForExistence(timeout: 10))
    }

    /// In every provided theme the quiet Show Controls is measured at 3:1 or more against the
    /// row behind it, the eye and its ring alike (issue #138; docs/plans/notes-1.1/B.md).
    @MainActor
    func testShowControlsIsReadableInEveryTheme() throws {
        for theme in ["hotPink", "green", "red", "blue", "orange", "purpleAndYellow", "white", "gray"] {
            let app = launch("manual", extraArguments: ["-NopeSettings.appearance", theme])
            let show = showControlsInCleanView(app)
            let image = try XCTUnwrap(cutOut(app, show))
            let bytes = try XCTUnwrap(rgba(image))
            let background = try XCTUnwrap(mostCommonColor(bytes))
            let measured = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes))
            let ring = ringContrast(
                bytes, width: image.width, height: image.height, scale: CGFloat(image.width) / show.frame.width,
                background: background)
            NSLog("Show Controls in %@: measured %.2f:1, ring %.2f:1", theme, measured, ring)
            XCTAssertGreaterThanOrEqual(measured, Self.quietMinimumContrast, theme)
            XCTAssertGreaterThanOrEqual(ring, Self.quietMinimumContrast, "the ring in \(theme)")
            app.terminate()
        }
    }

    /// In Night Mode the quiet button drops its fill and draws the eye and its ring in the night
    /// outline's red (#CC0000, 3.57:1): measured at 3:1 or more, below the full red of the
    /// standard look, and with no pixel in its frame that isn't red or black.
    @MainActor
    func testShowControlsIsQuietAndRedInNightMode() throws {
        let app = launch("manual", extraArguments: Self.nightModeOn)
        let show = showControlsInCleanView(app)
        let image = try XCTUnwrap(cutOut(app, show))
        let bytes = try XCTUnwrap(rgba(image))
        XCTAssertEqual(nonRedPixelCount(bytes), 0, "only red and black in the button's frame")
        let background = try XCTUnwrap(mostCommonColor(bytes))
        XCTAssertTrue(
            max(background.red, background.green, background.blue) <= 2, "no fill: black shows, not \(background)")
        let measured = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes))
        let ring = ringContrast(
            bytes, width: image.width, height: image.height, scale: CGFloat(image.width) / show.frame.width, background: background)
        NSLog("Show Controls, quiet in Night Mode: measured %.2f:1, ring %.2f:1", measured, ring)
        XCTAssertGreaterThanOrEqual(measured, Self.quietMinimumContrast)
        XCTAssertGreaterThanOrEqual(ring, Self.quietMinimumContrast, "the ring at 0, 90, 180 and 270 degrees")
        XCTAssertLessThan(measured, 4.5, "the outline's red (3.57:1), not the full night red (5.25:1)")
        try audit(app)
        show.tap()
        XCTAssertTrue(quickMenuButton(app).waitForExistence(timeout: 10))
    }

    /// The quiet button with Increase Contrast, in the button gallery: the standard look, the
    /// control fill with the white eye and its outline, at full strength; and in Night Mode the
    /// full night red with no fill. The quiet sample beside it measures as on the camera.
    @MainActor
    func testShowControlsWithIncreaseContrastIsFullStrength() throws {
        for isNight in [false, true] {
            let app = XCUIApplication()
            app.launchArguments = ["-NopeButtonGallery"] + (isNight ? ["-NopeButtonGallery.night", "YES"] : [])
            app.launchAfterThePreviousRunExits()
            let quiet = app.buttons["Show Controls"]
            let increased = app.buttons["Show Controls, Increase Contrast"]
            XCTAssertTrue(increased.waitForExistence(timeout: 15))
            var swipes = 0
            while !(increased.isHittable && app.windows.firstMatch.frame.contains(increased.frame)) && swipes < 8 {
                app.swipeUp()
                swipes += 1
            }
            settle()
            let window = app.windows.firstMatch.frame
            XCTAssertTrue(window.contains(increased.frame), "the Increase Contrast sample is wholly on screen")
            XCTAssertTrue(window.contains(quiet.frame), "the quiet sample is wholly on screen")
            XCTAssertEqual(increased.frame.width, 52, accuracy: 0.5)

            let quietImage = try XCTUnwrap(cutOut(app, quiet))
            let quietMeasured = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: try XCTUnwrap(rgba(quietImage))))
            XCTAssertGreaterThanOrEqual(quietMeasured, Self.quietMinimumContrast)

            let image = try XCTUnwrap(cutOut(app, increased))
            let bytes = try XCTUnwrap(rgba(image))
            let measured = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes))
            NSLog("Show Controls, Increase Contrast%@: measured %.2f:1 (quiet %.2f:1)", isNight ? ", night" : "", measured, quietMeasured)
            XCTAssertGreaterThan(measured, quietMeasured, "stronger than the quiet look")
            if isNight {
                XCTAssertEqual(nonRedPixelCount(bytes), 0, "only red and black")
                XCTAssertGreaterThanOrEqual(measured, 4.5, "the full night red (5.25:1)")
            } else {
                // The standard look: the control fill (#333333) is the frame's most common color,
                // and the white eye on it is far above 3:1 (12.6:1).
                let fill = try XCTUnwrap(mostCommonColor(bytes))
                XCTAssertEqual(fill.red, 0x33, accuracy: 2)
                XCTAssertEqual(fill.green, 0x33, accuracy: 2)
                XCTAssertEqual(fill.blue, 0x33, accuracy: 2)
                XCTAssertGreaterThanOrEqual(measured, 7)
            }
            app.terminate()
        }
    }
}
