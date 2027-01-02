import CoreGraphics
import XCTest

/// UI tests for the Controls button in clean view (issue #231; release-1.1-final.md, section
/// 2C): the round "C" in Last Photo's place, in every layout (the maintainer's decision of
/// 2026-12-30; a capsule that read "Controls" before). With Camera Body Look, which is on for new
/// people (issue #449), it is a button of the theme's selected metal, steel with Standard; in Night
/// Mode, and with Increase Contrast, it is flat: the night red or white with black text. A metal face
/// has no single color, so its median is compared with the metal's range (``MeasuredContrast/isMetal(_:_:)``). Its colors are measured from a screenshot of its
/// frame (the fill against the row, the text against the fill), normal, in every provided theme
/// and in Night Mode, on iPhone and iPad; its frame at four text sizes, sideways and right to
/// left.
///
/// Increase Contrast is a system setting with no launch argument, so its look is measured in the
/// button gallery (`-NopeButtonGallery`), which draws the button's Increase Contrast state next
/// to it; `NopeControlAppearanceTests` covers the rule itself.
extension NopeAppUITests {
    /// The least contrast of the text on the fill: the 7:1 of a selected control's label on its
    /// fill (release-1.1.md, 13.4; docs/design/tokens.md), which the button's filled look uses.
    static let controlsTextMinimumContrast = 7.0

    /// The least contrast of the fill against the row in a theme: WCAG 2.2's 3:1 for the edge of
    /// a control (1.4.11).
    static let controlsFillMinimumContrast = 3.0

    /// The launch arguments that open the camera in clean view.
    static let startsInCleanView = ["-NopeSettings.startsInCleanView", "YES"]

    /// The provided themes other than Standard, by their launch value.
    static let providedThemes = ["hotPink", "green", "red", "blue", "orange", "purpleAndYellow", "white", "gray"]

    /// Camera Body Look's selected metal for white text, steel (`App/NopeUI/Configs/SkinConfig.swift`).
    static let steel: UInt32 = 0xD6D9DD

    /// The selected metal of the themes whose text isn't white: dark steel for black and nearly
    /// black text, brass for yellow.
    static let themeMetals: [String: UInt32] = [
        "hotPink": 0x29292B, "orange": 0x29292B, "white": 0x333336, "purpleAndYellow": 0xEDC233,
    ]

    /// A screenshot of an element's frame, cut from a screenshot of the app, as 8-bit sRGB
    /// pixels, with the frame as read once (so the element isn't looked up again in between).
    ///
    /// - Parameters:
    ///   - app: The app on screen.
    ///   - element: The element to cut out.
    ///   - frame: The element's frame, read once by the caller.
    ///   - isUpsideDown: Whether to turn the iPhone Duo's picture by 180 degrees first.
    /// - Returns: The cut image, or `nil` when it can't be made.
    @MainActor
    private func cutOut(_ app: XCUIApplication, _ element: XCUIElement, frame: CGRect, isUpsideDown: Bool = false) -> CGImage? {
        let isFoldable = XCUIScreen.screens.count > 1
        // Held like a book, the open iPhone Duo's app frame stays upright; its window's is as it is held.
        let appFrame = isFoldable ? app.windows.firstMatch.frame : app.frame
        guard !frame.isEmpty, appFrame.width > 0,
            let whole = isFoldable ? pictureOfTheDisplay(showing: appFrame.size, isUpsideDown: isUpsideDown) : app.screenshot().image.cgImage
        else { return nil }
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

    /// The picture of the iPhone Duo's display that shows a window of this size, the way it is held.
    ///
    /// `XCUIApplication.screenshot()` gives the outer display there, which is dark while the iPhone is open
    /// (iOS 27.2 Simulator).
    ///
    /// - Parameters:
    ///   - size: The window's size, in points.
    ///   - isUpsideDown: Whether to turn the picture by 180 degrees.
    /// - Returns: The picture, or `nil` when no display has that size.
    @MainActor
    func pictureOfTheDisplay(showing size: CGSize, isUpsideDown: Bool) -> CGImage? {
        for screen in XCUIScreen.screens {
            let picture = screen.screenshot().image, own = picture.size
            guard abs(own.width - size.width) < 2, abs(own.height - size.height) < 2 else { continue }
            let format = UIGraphicsImageRendererFormat()
            format.scale = picture.scale
            return UIGraphicsImageRenderer(size: own, format: format).image { context in
                if isUpsideDown {
                    context.cgContext.translateBy(x: own.width, y: own.height)
                    context.cgContext.rotate(by: .pi)
                }
                picture.draw(at: .zero)
            }.cgImage
        }
        return nil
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

    /// The most common color of the pixels, as red, green and blue: the fill behind the text.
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

    /// The colors and contrasts of a capsule button, from its frame's pixels.
    struct CapsuleMeasure {
        /// The fill: the most common color of the frame, which the capsule covers most of.
        let fill: (red: Int, green: Int, blue: Int)
        /// The row: the most common of the four pixels one point in from each corner, outside the
        /// capsule's round ends.
        let row: (red: Int, green: Int, blue: Int)
        /// The pixel one point inside the capsule's long edge, at its middle: the fill, unless a
        /// ring is drawn.
        let edge: (red: Int, green: Int, blue: Int)
        /// The fill against the row.
        let fillOnRow: Double
        /// The text against the fill, measured in the capsule's straight part, clear of the
        /// round ends (``MeasuredContrast/ratio(ofRGBA:)``).
        let textOnFill: Double
    }

    /// Measures a capsule from its frame's pixels. The capsule may be turned (taller than wide,
    /// as on a sideways iPhone); its round ends are at the ends of the long side.
    ///
    /// - Parameters:
    ///   - bytes: The frame's pixels, four bytes each.
    ///   - width: The frame's width in pixels.
    ///   - height: The frame's height in pixels.
    ///   - scale: Pixels per point.
    /// - Returns: The measure, or `nil` when a part can't be read.
    private func measureCapsule(_ bytes: [UInt8], width: Int, height: Int, scale: CGFloat) -> CapsuleMeasure? {
        guard let fill = mostCommonColor(bytes) else { return nil }
        func pixel(_ x: Int, _ y: Int) -> (red: Int, green: Int, blue: Int) {
            let offset = (y * width + x) * 4
            return (Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2]))
        }
        let inset = max(1, Int(scale.rounded()))
        let corners = [
            pixel(inset, inset), pixel(width - 1 - inset, inset), pixel(inset, height - 1 - inset),
            pixel(width - 1 - inset, height - 1 - inset),
        ]
        var cornerBytes: [UInt8] = []
        for corner in corners { cornerBytes += [UInt8(corner.red), UInt8(corner.green), UInt8(corner.blue), 255] }
        guard let row = mostCommonColor(cornerBytes) else { return nil }
        let isTurned = height > width
        let edge = isTurned ? pixel(inset, height / 2) : pixel(width / 2, inset)
        // The straight part: the long side less half the short side at each end. A round button (the
        // "C") has none: the middle half each way, which holds the letter and lies inside the circle.
        let short = min(width, height)
        let isRound = CGFloat(abs(width - height)) <= scale
        let xRange = isRound ? (short / 4)..<(width - short / 4) : isTurned ? inset..<(width - inset) : (short / 2)..<(width - short / 2)
        let yRange = isRound ? (short / 4)..<(height - short / 4) : isTurned ? (short / 2)..<(height - short / 2) : inset..<(height - inset)
        guard !xRange.isEmpty, !yRange.isEmpty else { return nil }
        var inner: [UInt8] = []
        for y in yRange {
            for x in xRange {
                let offset = (y * width + x) * 4
                inner += bytes[offset..<offset + 4]
            }
        }
        guard let textOnFill = MeasuredContrast.ratio(ofRGBA: inner) else { return nil }
        func luminance(_ color: (red: Int, green: Int, blue: Int)) -> Double {
            MeasuredContrast.relativeLuminance(red: UInt8(color.red), green: UInt8(color.green), blue: UInt8(color.blue))
        }
        return CapsuleMeasure(
            fill: fill, row: row, edge: edge, fillOnRow: MeasuredContrast.ratio(luminance(fill), luminance(row)),
            textOnFill: textOnFill)
    }

    /// Cuts out an element and measures it as a capsule.
    @MainActor
    private func measureCapsule(_ app: XCUIApplication, _ element: XCUIElement) throws -> (CapsuleMeasure, [UInt8]) {
        let frame = element.frame
        // XCTest gives the open iPhone Duo's picture upside down in one of the two ways to turn it upright
        // (iOS 27.2 Simulator), so there the button is looked for both ways.
        for isUpsideDown in XCUIScreen.screens.count > 1 ? [false, true] : [false] {
            let image = try XCTUnwrap(cutOut(app, element, frame: frame, isUpsideDown: isUpsideDown))
            let bytes = try XCTUnwrap(rgba(image))
            if let measure = measureCapsule(
                bytes, width: image.width, height: image.height, scale: CGFloat(image.width) / frame.width) {
                return (measure, bytes)
            }
        }
        return try XCTUnwrap(nil, "no filled button in the picture at \(frame)")
    }

    /// The colors and contrasts of a round metal button, from its frame's pixels.
    struct MetalMeasure {
        /// The face: the median color of the circle without the letter and the rim.
        let face: (red: Int, green: Int, blue: Int)
        /// The letter: the most common color of the frame's middle, which the letter alone has evenly.
        let letter: (red: Int, green: Int, blue: Int)
        /// The row: the median of the four pixels one point in from each corner.
        let row: (red: Int, green: Int, blue: Int)
        /// The face against the row.
        let faceOnRow: Double
        /// The letter against the face's single nearest pixel, whichever line of the brushing it is on
        /// (``MeasuredContrast/lowestRatio(ofRGBA:against:)``).
        let letterOnFace: Double
    }

    /// Cuts out a round metal button and measures it.
    ///
    /// - Parameters:
    ///   - app: The app on screen.
    ///   - element: The button.
    ///   - metal: The metal it should be, as `0xRRGGBB`: the way the open iPhone Duo's picture is
    ///     turned is the one that shows it (``measureCapsule(_:_:)``).
    @MainActor
    private func measureMetal(_ app: XCUIApplication, _ element: XCUIElement, metal: UInt32) throws -> MetalMeasure {
        let frame = element.frame
        var measure: MetalMeasure?
        for isUpsideDown in XCUIScreen.screens.count > 1 ? [false, true] : [false] {
            let image = try XCTUnwrap(cutOut(app, element, frame: frame, isUpsideDown: isUpsideDown))
            measure = measureMetal(
                try XCTUnwrap(rgba(image)), width: image.width, height: image.height, scale: CGFloat(image.width) / frame.width)
            if let measure, MeasuredContrast.isMetal(measure.face, metal) { return measure }
        }
        return try XCTUnwrap(measure, "no button in the picture at \(frame)")
    }

    /// Measures a round metal button from its frame's pixels.
    private func measureMetal(_ bytes: [UInt8], width: Int, height: Int, scale: CGFloat) -> MetalMeasure? {
        let radius = CGFloat(min(width, height)) / 2 - 2 * scale
        var face: [UInt8] = [], middle: [UInt8] = [], corners: [UInt8] = []
        let inset = max(1, Int(scale.rounded()))
        for y in 0..<height {
            for x in 0..<width {
                let offset = (y * width + x) * 4, pixel = bytes[offset..<offset + 4]
                if (width / 4..<width - width / 4).contains(x), (height / 4..<height - height / 4).contains(y) {
                    middle += pixel
                } else if hypot(CGFloat(x) + 0.5 - CGFloat(width) / 2, CGFloat(y) + 0.5 - CGFloat(height) / 2) < radius {
                    face += pixel
                } else if [inset, width - 1 - inset].contains(x), [inset, height - 1 - inset].contains(y) {
                    corners += pixel
                }
            }
        }
        guard let color = MeasuredContrast.medianColor(ofRGBA: face), let letter = mostCommonColor(middle),
            let row = MeasuredContrast.medianColor(ofRGBA: corners),
            let letterOnFace = MeasuredContrast.lowestRatio(ofRGBA: face, against: letter)
        else { return nil }
        func luminance(_ color: (red: Int, green: Int, blue: Int)) -> Double {
            MeasuredContrast.relativeLuminance(red: UInt8(color.red), green: UInt8(color.green), blue: UInt8(color.blue))
        }
        return MetalMeasure(
            face: color, letter: letter, row: row, faceOnRow: MeasuredContrast.ratio(luminance(color), luminance(row)),
            letterOnFace: letterOnFace)
    }

    /// Whether two colors are within `tolerance` of each other in each component.
    private func isNear(_ color: (red: Int, green: Int, blue: Int), _ other: (red: Int, green: Int, blue: Int), _ tolerance: Int = 2) -> Bool {
        abs(color.red - other.red) <= tolerance && abs(color.green - other.green) <= tolerance
            && abs(color.blue - other.blue) <= tolerance
    }

    /// Launches the camera in clean view and returns the app and the Controls button, checked
    /// for its label, height, target and trait.
    @MainActor
    private func launchInCleanView(
        _ arguments: [String] = [], file: StaticString = #filePath, line: UInt = #line
    ) -> (XCUIApplication, XCUIElement) {
        let app = launch("manual", extraArguments: Self.startsInCleanView + arguments)
        let show = app.buttons["Show Controls"]
        XCTAssertTrue(show.appears(timeout: 20), file: file, line: line)
        settle()
        checkControlsButton(show, file: file, line: line)
        return (app, show)
    }

    /// Checks the Controls button's label, size, target and trait: VoiceOver reads Show Controls, the
    /// button is the round "C" everywhere (the maintainer's decision of 2026-12-30), as large as Last
    /// Photo, whose place it takes (52 points, ``NopeSize/thumbnail``), and it is a button, not a
    /// switch that is on.
    @MainActor
    private func checkControlsButton(_ show: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(show.label, "Show Controls", file: file, line: line)
        XCTAssertTrue(isRoundButton(show), "the round C, not a word: \(show.frame)", file: file, line: line)
        XCTAssertEqual(show.frame.height, 52, accuracy: 0.5, "the button's height, \(show.frame)", file: file, line: line)
        XCTAssertTrue(show.isHittable, file: file, line: line)
        XCTAssertFalse(show.isSelected, "a button, not a switch that is on", file: file, line: line)
    }

    /// Whether Show Controls is the round "C" and not a word: as wide as high.
    @MainActor
    private func isRoundButton(_ show: XCUIElement) -> Bool {
        abs(show.frame.width - show.frame.height) <= 0.5
    }

    /// Clean view's Controls button with Standard: selected steel on the dark body with black text,
    /// measured at 7:1 or more each way. The flat gray, a button that isn't selected and its metal
    /// aren't in steel's range. The audit of clean view still passes, and the button still brings the
    /// controls back.
    @MainActor
    func testShowControlsIsFilledInCleanView() throws {
        let app = launch("manual")
        quickControl(app, "Hide Controls")
        let show = app.buttons["Show Controls"]
        XCTAssertTrue(show.appears(timeout: 20))
        settle()
        checkControlsButton(show)
        let measure = try measureMetal(app, show, metal: Self.steel)
        NSLog(
            "Controls: face %@ on row %@ %.2f:1, letter %@ on face %.2f:1", "\(measure.face)", "\(measure.row)", measure.faceOnRow,
            "\(measure.letter)", measure.letterOnFace)
        XCTAssertTrue(MeasuredContrast.isMetal(measure.face, Self.steel), "selected steel, not \(measure.face)")
        XCTAssertTrue(isNear(measure.letter, (0, 0, 0)), "a black letter, not \(measure.letter)")
        // The body is #0B0B0B with its grain and light, darker than a button that isn't selected.
        XCTAssertTrue(max(measure.row.red, measure.row.green, measure.row.blue) <= 32, "the dark body, not \(measure.row)")
        XCTAssertGreaterThanOrEqual(measure.faceOnRow, Self.controlsTextMinimumContrast, "the steel on the dark body")
        XCTAssertGreaterThanOrEqual(measure.letterOnFace, Self.controlsTextMinimumContrast, "the black letter on the steel")
        try audit(app)
        show.tap()
        XCTAssertTrue(quickMenuButton(app).appears(timeout: 10))
    }

    /// In every provided theme, light ones included, the Controls button is the theme's selected
    /// metal: measured at 3:1 or more against the body behind it, and the letter at 7:1 or more
    /// against the metal (release-1.1-final.md, 2C).
    @MainActor
    func testShowControlsIsReadableInEveryTheme() throws {
        for theme in Self.providedThemes {
            let (app, show) = launchInCleanView(["-NopeSettings.appearance", theme])
            let metal = Self.themeMetals[theme] ?? Self.steel
            let measure = try measureMetal(app, show, metal: metal)
            NSLog(
                "Controls in %@: face %@ on row %@ %.2f:1, letter %@ on face %.2f:1", theme, "\(measure.face)", "\(measure.row)",
                measure.faceOnRow, "\(measure.letter)", measure.letterOnFace)
            XCTAssertTrue(MeasuredContrast.isMetal(measure.face, metal), "the selected metal in \(theme), not \(measure.face)")
            XCTAssertGreaterThanOrEqual(measure.faceOnRow, Self.controlsFillMinimumContrast, "the metal on the body in \(theme)")
            XCTAssertGreaterThanOrEqual(measure.letterOnFace, Self.controlsTextMinimumContrast, "the letter on the metal in \(theme)")
            app.terminate()
        }
    }

    /// In Night Mode the button is the night red with black text (decision 118): the fill
    /// against the black row and the text against the fill measured at 4.5:1 or more (5.25:1 by
    /// calculation), and no pixel in its frame that isn't red or black.
    @MainActor
    func testShowControlsIsFilledRedInNightMode() throws {
        let (app, show) = launchInCleanView(Self.nightModeOn)
        let (measure, bytes) = try measureCapsule(app, show)
        XCTAssertEqual(nonRedPixelCount(bytes), 0, "only red and black in the button's frame")
        NSLog("Controls in Night Mode: fill on row %.2f:1, text on fill %.2f:1", measure.fillOnRow, measure.textOnFill)
        XCTAssertTrue(measure.fill.red >= 200, "a red fill, not \(measure.fill)")
        XCTAssertTrue(max(measure.row.red, measure.row.green, measure.row.blue) <= 2, "the black row, not \(measure.row)")
        XCTAssertGreaterThanOrEqual(measure.fillOnRow, 4.5, "the night red on black (5.25:1)")
        XCTAssertGreaterThanOrEqual(measure.textOnFill, 4.5, "the black text on the night red (5.25:1)")
        try audit(app)
        show.tap()
        XCTAssertTrue(quickMenuButton(app).appears(timeout: 10))
    }

    /// The button with Increase Contrast, in the button gallery: white with black text, measured
    /// at 7:1 or more, with no ring; in Night Mode only red and black, at 4.5:1 or more.
    @MainActor
    func testShowControlsWithIncreaseContrastIsWhite() throws {
        for isNight in [false, true] {
            let app = XCUIApplication()
            app.launchArguments = ["-NopeButtonGallery"] + (isNight ? ["-NopeButtonGallery.night", "YES"] : [])
            app.launchAfterThePreviousRunExits()
            let normal = app.buttons["Show Controls"]
            let increased = app.buttons["Show Controls, Increase Contrast"]
            XCTAssertTrue(increased.appears(timeout: 15))
            var swipes = 0
            while !(increased.isHittable && app.windows.firstMatch.frame.contains(increased.frame)) && swipes < 8 {
                app.asHeld.swipeUp()
                swipes += 1
            }
            settle()
            let window = app.windows.firstMatch.frame
            XCTAssertTrue(window.contains(increased.frame), "the Increase Contrast sample is wholly on screen")
            XCTAssertTrue(window.contains(normal.frame), "the normal sample is wholly on screen")
            for sample in [increased, normal] {
                XCTAssertEqual(sample.frame.height, 52, accuracy: 0.5, "the round C")
                XCTAssertTrue(isRoundButton(sample), "the round C, not a word: \(sample.frame)")
            }
            XCTAssertFalse(normal.isSelected)

            let (plain, _) = try measureCapsule(app, normal)
            let (measure, bytes) = try measureCapsule(app, increased)
            NSLog(
                "Controls, Increase Contrast%@: fill %@ on row %.2f:1, text on fill %.2f:1 (normal fill %@, %.2f:1)",
                isNight ? ", night" : "", "\(measure.fill)", measure.fillOnRow, measure.textOnFill, "\(plain.fill)",
                plain.textOnFill)
            XCTAssertTrue(isNear(measure.edge, measure.fill), "no ring with Increase Contrast, edge \(measure.edge)")
            if isNight {
                XCTAssertEqual(nonRedPixelCount(bytes), 0, "only red and black")
                XCTAssertTrue(measure.fill.red >= 200, "a red fill, not \(measure.fill)")
                XCTAssertGreaterThanOrEqual(measure.textOnFill, 4.5)
            } else {
                XCTAssertTrue(min(measure.fill.red, measure.fill.green, measure.fill.blue) >= 250, "a white fill, not \(measure.fill)")
                XCTAssertGreaterThanOrEqual(measure.textOnFill, Self.controlsTextMinimumContrast)
                XCTAssertTrue(isNear(plain.fill, (149, 149, 149)), "the normal sample is the #959595 gray, not \(plain.fill)")
                XCTAssertGreaterThanOrEqual(plain.textOnFill, Self.controlsTextMinimumContrast)
            }
            app.terminate()
        }
    }

    /// Pause in Video before a recording: dimmed in its place, soon after the shutter in VoiceOver's
    /// order, with controls shown and hidden. Its symbol is at least 3:1 against its disc,
    /// in Night Mode too, and 4.5:1 with Increase Contrast outside Night Mode (AGENTS.md, "Vision
    /// settings"). Increase Contrast is the Simulator's own setting (`xcrun simctl ui`), which the
    /// test reads. An audit doesn't measure a disabled control.
    @MainActor
    func testDimmedPauseIsReadable() throws {
        for (name, arguments) in [("Standard", []), ("Night Mode", Self.nightModeOn)] {
            let app = launch("manual", extraArguments: ["-NopeSimulatedVideo"] + arguments)
            let mode = app.buttons["cameraModeButton"]
            XCTAssertTrue(mode.appears(timeout: 20), name)
            mode.tap()
            let pause = app.buttons["pauseRecording"]
            XCTAssertTrue(pause.appears(timeout: 10), name)
            settle()
            let place = try checkDimmedPause(app, pause, isNight: !arguments.isEmpty, "\(name), controls shown")
            let order = app.buttons.allElementsBoundByIndex.map { $0.identifier.isEmpty ? $0.label : $0.identifier }
            let pauseIndex = try XCTUnwrap(order.firstIndex(of: "pauseRecording"), name)
            let recordIndex = try XCTUnwrap(order.firstIndex { $0 == "Record" || $0 == "shutter" }, "\(name): \(order)")
            // The shutter comes first, then what is beside it: on an iPhone Last Photo and then Pause.
            XCTAssertTrue((1...2).contains(pauseIndex - recordIndex), "Pause follows the shutter in VoiceOver's order, \(name): \(order)")
            openQuickMenu(app)
            app.buttons["Hide Controls"].firstMatch.tap()
            XCTAssertTrue(app.buttons["Show Controls"].appears(timeout: 5), name)
            settle()
            let placeInCleanView = try checkDimmedPause(app, pause, isNight: !arguments.isEmpty, "\(name), controls hidden")
            XCTAssertEqual(placeInCleanView.midX, place.midX, accuracy: 1, "Pause moved when the controls were hidden, \(name)")
            XCTAssertEqual(placeInCleanView.midY, place.midY, accuracy: 1, "Pause moved when the controls were hidden, \(name)")
            app.terminate()
        }
    }

    /// Checks that Pause is disabled, its target at least 44 points and its symbol readable, and returns
    /// its frame.
    @MainActor
    private func checkDimmedPause(_ app: XCUIApplication, _ pause: XCUIElement, isNight: Bool, _ context: String) throws -> CGRect {
        XCTAssertFalse(pause.isEnabled, "nothing to pause, \(context)")
        let frame = pause.frame
        // A frame between whole pixels reads as 43.99… points (iPhone 402 points wide).
        XCTAssertGreaterThanOrEqual(min(frame.width, frame.height), 43.99, context)
        // The middle of the disc: the symbol on its fill, without the disc's own edge.
        let middle = frame.insetBy(dx: frame.width / 4, dy: frame.height / 4)
        let bytes = try XCTUnwrap(rgba(try XCTUnwrap(cutOut(app, pause, frame: middle))))
        let ratio = try XCTUnwrap(MeasuredContrast.ratio(ofRGBA: bytes))
        let isIncreased = UIAccessibility.isDarkerSystemColorsEnabled
        NSLog("Dimmed Pause, %@%@: %.2f:1", context, isIncreased ? ", Increase Contrast" : "", ratio)
        XCTAssertGreaterThanOrEqual(ratio, isIncreased && !isNight ? 4.5 : 3, context)
        return frame
    }

    /// The round "C" keeps its size at every text size (the Large Content Viewer shows its name
    /// larger): at XS, the default, XXXL and the largest accessibility size the button stays inside
    /// the window, off the shutter and 52 points wide and high, and its letter stands out by 7:1.
    /// The audit passes at the largest size.
    @MainActor
    func testShowControlsFitsAtEveryTextSize() throws {
        for (name, arguments) in [
            ("XS", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXS"]), ("default", []),
            ("XXXL", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]), ("largest", Self.largestTextSize),
        ] {
            let (app, show) = launchInCleanView(arguments)
            let frame = show.frame
            let shutter = app.buttons["Take Photo"].frame
            let window = app.windows.firstMatch.frame
            NSLog("Controls at %@: %@, shutter %@, window %@", name, "\(frame)", "\(shutter)", "\(window)")
            XCTAssertTrue(window.contains(frame), "inside the window at \(name): \(frame)")
            XCTAssertFalse(frame.intersects(shutter), "off the shutter at \(name): \(frame), \(shutter)")
            let (measure, _) = try measureCapsule(app, show)
            XCTAssertGreaterThanOrEqual(measure.textOnFill, Self.controlsTextMinimumContrast, "the letter at \(name)")
            if name == "largest" {
                try audit(app)
            }
            app.terminate()
        }
    }

    /// On a sideways iPhone the button is the round "C", inside the 88-point row, and the shutter is
    /// where it is upright, at the default size and at XXXL (the text size is capped at Large while sideways).
    @MainActor
    func testShowControlsTurnsSidewaysOnIPhone() throws {
        try XCTSkipIf(isPad, "the iPad's window turns; its column is measured in testShowControlsSitsUnderTheShutterOnIPad")
        defer { XCUIDevice.shared.orientation = .portrait }
        for arguments in [[], ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]] {
            XCUIDevice.shared.orientation = .portrait
            let (app, show) = launchInCleanView(arguments)
            let upright = app.buttons["Take Photo"].frame
            rotate(app, to: .landscapeLeft)
            settle()
            let frame = show.frame
            let shutter = app.buttons["Take Photo"].frame
            NSLog("Controls sideways %@: %@, shutter %@ (upright %@)", "\(arguments)", "\(frame)", "\(shutter)", "\(upright)")
            checkControlsButton(show)
            // Held sideways the button is the round "C", as large as Last Photo.
            XCTAssertEqual(frame.width, 52, accuracy: 0.5, "turned: the round C, 52 wide")
            XCTAssertLessThanOrEqual(frame.height, 88, "inside the 88-point row")
            XCTAssertEqual(shutter, upright, "the shutter doesn't move")
            XCTAssertFalse(frame.intersects(shutter))
            let measure = try measureMetal(app, show, metal: Self.steel)
            XCTAssertTrue(MeasuredContrast.isMetal(measure.face, Self.steel), "selected steel, not \(measure.face)")
            XCTAssertGreaterThanOrEqual(measure.letterOnFace, Self.controlsTextMinimumContrast)
            rotate(app, to: .portrait)
            app.terminate()
        }
    }

    /// Right to left, the button is on the other side of the shutter, the same size.
    @MainActor
    func testShowControlsMirrorsRightToLeft() throws {
        var frames: [CGRect] = []
        var sides: [CGFloat] = []
        for arguments in [[], Self.rightToLeft] {
            let (app, show) = launchInCleanView(arguments)
            let frame = show.frame
            let window = app.windows.firstMatch.frame
            NSLog("Controls %@: %@ in %@", arguments.isEmpty ? "left to right" : "right to left", "\(frame)", "\(window)")
            frames.append(frame)
            sides.append(frame.midX - window.midX)
            app.terminate()
        }
        XCTAssertEqual(frames[0].size.width, frames[1].size.width, accuracy: 0.5)
        XCTAssertEqual(frames[0].size.height, frames[1].size.height, accuracy: 0.5)
        XCTAssertTrue(sides[0] * sides[1] < 0, "the other side: \(frames[0]) and \(frames[1])")
    }

    /// On iPad (the column layout) the button is the round "C" under the shutter in the column,
    /// and the picture is where it is with the controls shown, at the default size.
    @MainActor
    func testShowControlsSitsUnderTheShutterOnIPad() throws {
        try XCTSkipUnless(isPad, "the column layout is the iPad's")
        let app = launch("manual")
        let viewfinder = app.otherElements["Viewfinder"]
        XCTAssertTrue(app.buttons["Quick Menu"].appears(timeout: 20))
        settle()
        let picture = viewfinder.frame
        let shutterBefore = app.buttons["Take Photo"].frame
        quickControl(app, "Hide Controls")
        let show = app.buttons["Show Controls"]
        XCTAssertTrue(show.appears(timeout: 20))
        settle()
        checkControlsButton(show)
        XCTAssertTrue(isRoundButton(show), "the round C, not the word: \(show.frame)")
        let frame = show.frame
        let shutter = app.buttons["Take Photo"].frame
        NSLog("Controls on iPad: %@, shutter %@ (before %@), picture %@ (before %@)", "\(frame)", "\(shutter)", "\(shutterBefore)", "\(viewfinder.frame)", "\(picture)")
        XCTAssertGreaterThanOrEqual(frame.minY, shutter.maxY, "under the shutter")
        XCTAssertEqual(frame.midX, shutter.midX, accuracy: 1, "in the shutter's column")
        XCTAssertEqual(viewfinder.frame, picture, "the picture doesn't move")
        XCTAssertEqual(shutter, shutterBefore, "the shutter doesn't move")
    }
}
