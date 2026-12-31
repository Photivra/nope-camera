import CoreGraphics
import XCTest

/// UI tests for the backgrounds over the live picture (issue #250; docs/design/release-1.1-final.md,
/// section 25) and Q's solid panel (issue #264, section 36), measured through the transparency.
///
/// The simulated camera shows a uniform white or black scene (`-NopeSimulatedViewfinder white`
/// or `black`): every real scene lies between the two, so they are the worst cases for a dark
/// panel (white) and a light one (black). Each overlay's frame is cut from a screenshot; its most
/// common color is its background as drawn, the material and the scene behind it included. The
/// text colors drawn on that background (listed per theme below; this target can't import
/// NopeCore, and `OverlayContrastTests` checks the list against the palettes) must keep 4.5:1,
/// disabled text 3:1, against the measured background. The strongest contrast in the frame
/// (``MeasuredContrast/ratio(ofRGBA:)``) is logged only: it is the text color or, over the white
/// scene, the scene in the frame's rounded corners, so it says nothing about the weakest text.
///
/// Reduce Transparency is simulated (`-NopeSimulatedReduceTransparency YES`); Increase Contrast
/// has no launch argument and takes the same solid branch (`OverlayContrastTests`).
extension NopeAppUITests {
    /// A text color drawn over the picture and the contrast it must keep.
    struct OverlayText {
        /// The token's name, for the message.
        let name: String
        /// The color, 8-bit sRGB.
        let color: (red: Int, green: Int, blue: Int)
        /// The least contrast: 4.5:1 for text, 3:1 for disabled text (WCAG 2.2, 1.4.3; decision 51).
        let minimum: Double
    }

    /// Standard's text colors over the picture: white, the 69% secondary gray, the tile names'
    /// 83% gray and the disabled color over the picture, `#878787`.
    static let standardOverlayText = [
        OverlayText(name: "label", color: (255, 255, 255), minimum: 4.5),
        OverlayText(name: "labelSecondary", color: (176, 176, 176), minimum: 4.5),
        OverlayText(name: "stripIdle", color: (212, 212, 212), minimum: 4.5),
        OverlayText(name: "disabledLabelHighContrast", color: (135, 135, 135), minimum: 3),
    ]

    /// Purple and Yellow's, the dark-panel theme with the least room (`OverlayContrastTests`).
    static let purpleAndYellowOverlayText = [
        OverlayText(name: "label", color: (0xFF, 0xD6, 0x0A), minimum: 4.5),
        OverlayText(name: "labelSecondary", color: (0xCF, 0xA9, 0x26), minimum: 4.5),
        OverlayText(name: "stripIdle", color: (0xDE, 0xB8, 0x1D), minimum: 4.5),
        OverlayText(name: "disabledLabelHighContrast", color: (0xC2, 0x9D, 0x2D), minimum: 3),
    ]

    /// Hot Pink's, a light-panel theme, whose worst case is the black scene.
    static let hotPinkOverlayText = [
        OverlayText(name: "label", color: (0, 0, 0), minimum: 4.5),
        OverlayText(name: "labelSecondary", color: (0x4F, 0x21, 0x38), minimum: 4.5),
        OverlayText(name: "stripIdle", color: (0x2B, 0x12, 0x1F), minimum: 4.5),
        OverlayText(name: "disabledLabelHighContrast", color: (0x54, 0x23, 0x3B), minimum: 3),
    ]

    /// Blue's, a dark-panel theme at 88%.
    static let blueOverlayText = [
        OverlayText(name: "label", color: (0xFF, 0xFF, 0xFF), minimum: 4.5),
        OverlayText(name: "labelSecondary", color: (0xB3, 0xC3, 0xDB), minimum: 4.5),
        OverlayText(name: "stripIdle", color: (0xD6, 0xDE, 0xEB), minimum: 4.5),
        OverlayText(name: "disabledLabelHighContrast", color: (0x9D, 0xB1, 0xD1), minimum: 3),
    ]

    /// White's, a light-panel theme at 88%.
    static let whiteOverlayText = [
        OverlayText(name: "label", color: (0x1C, 0x1C, 0x1E), minimum: 4.5),
        OverlayText(name: "labelSecondary", color: (0x59, 0x59, 0x5B), minimum: 4.5),
        OverlayText(name: "stripIdle", color: (0x43, 0x43, 0x44), minimum: 4.5),
        OverlayText(name: "disabledLabelHighContrast", color: (0x65, 0x65, 0x66), minimum: 3),
    ]

    /// The arguments for a uniform scene.
    static func scene(_ color: String) -> [String] { ["-NopeSimulatedViewfinder", color] }

    /// An overlay's background as drawn, and the contrast of the brightest text in its frame.
    struct OverlayMeasure {
        /// The most common color of the frame.
        let background: (red: Int, green: Int, blue: Int)
        /// The measured contrast of the frame's text against it, or `nil` without text pixels.
        let textContrast: Double?
    }

    /// Cuts an element's frame from a screenshot and measures it. The frame is read once.
    ///
    /// - Parameters:
    ///   - app: The app on screen.
    ///   - element: The overlay.
    ///   - name: Its name, for the attachment.
    /// - Returns: The measure.
    @MainActor
    func measureOverlay(_ app: XCUIApplication, _ element: XCUIElement, _ name: String) throws -> OverlayMeasure {
        let frame = element.frame
        // The open iPhone Duo's window, not its app's upright frame, and the display that is lit.
        let isFoldable = XCUIScreen.screens.count > 1
        let appFrame = isFoldable ? app.windows.firstMatch.frame : app.frame
        XCTAssertFalse(frame.isEmpty, "\(name) has no frame")
        let whole = try XCTUnwrap(
            isFoldable ? pictureOfTheDisplay(showing: appFrame.size, isUpsideDown: false) : app.screenshot().image.cgImage)
        let scale = CGFloat(whole.width) / appFrame.width
        let cut = CGRect(
            x: (frame.minX - appFrame.minX) * scale, y: (frame.minY - appFrame.minY) * scale, width: frame.width * scale,
            height: frame.height * scale
        ).integral
        let image = try XCTUnwrap(whole.cropping(to: cut), "\(name) at \(frame)")
        let attachment = XCTAttachment(image: UIImage(cgImage: image))
        attachment.name = "\(name) at \(frame)"
        attachment.lifetime = .keepAlways
        add(attachment)
        let width = image.width, height = image.height
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        XCTAssertTrue(drawn, name)
        var counts: [UInt32: Int] = [:]
        for offset in stride(from: 0, to: bytes.count, by: 4) {
            counts[UInt32(bytes[offset]) << 16 | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2]), default: 0] += 1
        }
        let key = try XCTUnwrap(counts.max(by: { $0.value < $1.value })?.key)
        return OverlayMeasure(
            background: (Int(key >> 16 & 0xFF), Int(key >> 8 & 0xFF), Int(key & 0xFF)),
            textContrast: MeasuredContrast.ratio(ofRGBA: bytes))
    }

    /// The contrast of two 8-bit sRGB colors (WCAG 2.2).
    static func contrast(_ first: (red: Int, green: Int, blue: Int), _ second: (red: Int, green: Int, blue: Int)) -> Double {
        func luminance(_ color: (red: Int, green: Int, blue: Int)) -> Double {
            MeasuredContrast.relativeLuminance(red: UInt8(color.red), green: UInt8(color.green), blue: UInt8(color.blue))
        }
        return MeasuredContrast.ratio(luminance(first), luminance(second))
    }

    /// Measures an overlay and checks every text color against its background. Logs the
    /// background and the ratios, for the record in docs/TESTING.md ("Backgrounds over the live
    /// picture").
    ///
    /// - Parameters:
    ///   - app: The app on screen.
    ///   - element: The overlay.
    ///   - name: Its name and the case, for the log.
    ///   - text: The text colors drawn on it.
    /// - Returns: The measure.
    @discardableResult @MainActor
    func checkOverlay(
        _ app: XCUIApplication, _ element: XCUIElement, _ name: String, text: [OverlayText],
        file: StaticString = #filePath, line: UInt = #line
    ) throws -> OverlayMeasure {
        XCTAssertTrue(element.appears(timeout: 10), "\(name) isn't shown", file: file, line: line)
        let measure = try measureOverlay(app, element, name)
        let ratios = text.map { (name: $0.name, ratio: Self.contrast($0.color, measure.background), minimum: $0.minimum) }
        NSLog(
            "Overlay %@: background %@, %@; text in the frame %@", name, "\(measure.background)",
            ratios.map { String(format: "%@ %.2f:1", $0.name, $0.ratio) }.joined(separator: ", "),
            measure.textContrast.map { String(format: "%.2f:1", $0) } ?? "none")
        for ratio in ratios {
            XCTAssertGreaterThanOrEqual(
                ratio.ratio, ratio.minimum, "\(name): \(ratio.name) on \(measure.background)", file: file, line: line)
        }
        return measure
    }

    /// What the manual controls' overlays and the mode cards must keep: 7:1 for their text, all of it in the text color,
    /// at which the audit's findings are set aside (``MeasuredContrast/setAsideMinimum``), and 3:1
    /// for the meter scale's ticks and the cards' chevrons, in the secondary color (WCAG 2.2, 1.4.11).
    ///
    /// - Parameter text: The theme's colors with the minimums of text.
    static func manualControlColors(_ text: [OverlayText]) -> [OverlayText] {
        text.compactMap { color in
            switch color.name {
            case "label": OverlayText(name: color.name, color: color.color, minimum: MeasuredContrast.setAsideMinimum)
            case "labelSecondary": OverlayText(name: "\(color.name) (symbols)", color: color.color, minimum: 3)
            case "disabledLabelHighContrast": color
            default: nil
            }
        }
    }

    /// The overlays of the manual controls: the ISO readout tile, the meter scale under the
    /// readouts (ISO set by hand), and the shutter's dial. Leaves the dial open.
    @MainActor
    func checkManualOverlays(
        _ app: XCUIApplication, _ context: String, text: [OverlayText], file: StaticString = #filePath, line: UInt = #line
    ) throws -> [OverlayMeasure] {
        let iso = app.buttons["ISO"].firstMatch
        XCTAssertTrue(iso.appears(timeout: 20), file: file, line: line)
        settle()
        // The readout tile sits straight on the picture: its letter and value are in the text color.
        let text = Self.manualControlColors(text)
        let tileText = text.filter { $0.name == "label" }
        let tile = try checkOverlay(app, iso, "ISO readout, \(context)", text: tileText, file: file, line: line)
        // ISO by hand brings the meter scale.
        iso.tap()
        let increase = app.buttons["Increase"]
        XCTAssertTrue(increase.appears(timeout: 5), file: file, line: line)
        increase.tap()
        iso.tap()
        let scale = app.descendants(matching: .any)["meterScale"]
        XCTAssertTrue(scale.appears(timeout: 10), "no meter scale", file: file, line: line)
        settle()
        let meter = try checkOverlay(app, scale, "meter scale, \(context)", text: text, file: file, line: line)
        app.buttons["Shutter"].firstMatch.tap()
        let dial = app.descendants(matching: .any)["controlDial"]
        XCTAssertTrue(dial.appears(timeout: 10), "no dial", file: file, line: line)
        settle()
        let dialMeasure = try checkOverlay(app, dial, "shutter dial, \(context)", text: text, file: file, line: line)
        return [tile, meter, dialMeasure]
    }

    /// The idle Timer card over the picture.
    @discardableResult @MainActor
    func checkModeCard(
        _ app: XCUIApplication, _ context: String, text: [OverlayText], file: StaticString = #filePath, line: UInt = #line
    ) throws -> OverlayMeasure {
        driveStripWord(app, "Timer").tap()
        let card = app.descendants(matching: .any).matching(identifier: "ModeCard").firstMatch
        XCTAssertTrue(card.appears(timeout: 10), "no Timer card", file: file, line: line)
        settle()
        return try checkOverlay(app, card, "Timer card, \(context)", text: Self.manualControlColors(text), file: file, line: line)
    }

    /// The most common color of a band along the top of Q's panel, inside its 16-point padding
    /// and clear of its rounded corners: the panel itself, which the tiles cover elsewhere.
    @MainActor
    func quickPanelColor(_ app: XCUIApplication, _ name: String) throws -> (red: Int, green: Int, blue: Int) {
        let panel = app.descendants(matching: .any)["quickMenu"]
        XCTAssertTrue(panel.appears(timeout: 10), "Q isn't open")
        settle()
        let frame = panel.frame
        // The open iPhone Duo's window, not its app's upright frame, and the display that is lit.
        let isFoldable = XCUIScreen.screens.count > 1
        let appFrame = isFoldable ? app.windows.firstMatch.frame : app.frame
        let whole = try XCTUnwrap(
            isFoldable ? pictureOfTheDisplay(showing: appFrame.size, isUpsideDown: false) : app.screenshot().image.cgImage)
        let scale = CGFloat(whole.width) / appFrame.width
        let band = CGRect(x: frame.minX + 24, y: frame.minY + 4, width: frame.width - 48, height: 8)
        let cut = CGRect(
            x: (band.minX - appFrame.minX) * scale, y: (band.minY - appFrame.minY) * scale, width: band.width * scale,
            height: band.height * scale
        ).integral
        let image = try XCTUnwrap(whole.cropping(to: cut), name)
        let attachment = XCTAttachment(image: UIImage(cgImage: image))
        attachment.name = "\(name), the band at \(band)"
        attachment.lifetime = .keepAlways
        add(attachment)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        _ = bytes.withUnsafeMutableBytes { buffer in
            CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        var counts: [UInt32: Int] = [:]
        for offset in stride(from: 0, to: bytes.count, by: 4) {
            counts[UInt32(bytes[offset]) << 16 | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2]), default: 0] += 1
        }
        let key = try XCTUnwrap(counts.max(by: { $0.value < $1.value })?.key)
        let color = (red: Int(key >> 16 & 0xFF), green: Int(key >> 8 & 0xFF), blue: Int(key & 0xFF))
        NSLog("Overlay %@: Q's panel %@", name, "\(color)")
        return color
    }

    /// Whether a color is within two levels of black in each component.
    static func isBlack(_ color: (red: Int, green: Int, blue: Int)) -> Bool {
        max(color.red, color.green, color.blue) <= 2
    }

    /// Standard over the white scene, the worst case for its black panel: every text color keeps
    /// its minimum on the readout tile, the meter scale, the dial and the Timer card, measured
    /// through the transparency, and the scene shows through (the background is lighter than the
    /// black panel). Q's panel is solid black over the same scene (issue #264). The audit passes
    /// with the dial open.
    @MainActor
    func testOverlaysOverAWhiteScene() throws {
        let app = launch("lightMeter", extraArguments: ["-NopeSettings.showsManualControls", "YES"] + Self.scene("white"))
        let measures = try checkManualOverlays(app, "Standard, white", text: Self.standardOverlayText)
        for measure in measures {
            XCTAssertGreaterThan(
                max(measure.background.red, measure.background.green, measure.background.blue), 10,
                "the white scene shows through: \(measure.background)")
        }
        try audit(app)
        app.buttons["Shutter"].firstMatch.tap()
        let card = try checkModeCard(app, "Standard, white", text: Self.standardOverlayText)
        XCTAssertFalse(Self.isBlack(card.background), "the card is translucent: \(card.background)")
        try audit(app)
        quickMenuButton(app).tap()
        let panel = try quickPanelColor(app, "Q, Standard, white")
        XCTAssertTrue(Self.isBlack(panel), "Q's panel is solid black over the white scene: \(panel)")
    }

    /// Standard over the black scene: the same overlays keep their contrast (the best case for a
    /// black panel, measured so a light material can't hide a fault), and the audit passes.
    @MainActor
    func testOverlaysOverABlackScene() throws {
        let app = launch("lightMeter", extraArguments: ["-NopeSettings.showsManualControls", "YES"] + Self.scene("black"))
        _ = try checkManualOverlays(app, "Standard, black", text: Self.standardOverlayText)
        try audit(app)
        app.buttons["Shutter"].firstMatch.tap()
        try checkModeCard(app, "Standard, black", text: Self.standardOverlayText)
        try audit(app)
    }

    /// Every text and symbol of the White Balance dial is readable over the white and the black scene, each
    /// measured from the picture: 4.5:1, and 3:1 for a symbol. Apple's contrast audit gives no answer while
    /// this dial is open on an iPhone Duo open like a book: it doesn't finish in its 15 seconds there,
    /// three times out of three (iOS 27.2 Simulator, 2026-12-31).
    @MainActor
    func testTheWhiteBalanceDialKeepsItsContrast() throws {
        for scene in ["white", "black"] {
            let app = launch("manual", extraArguments: ["-NopeSettings.showsManualControls", "YES"] + Self.scene(scene))
            let button = app.buttons["White Balance"].firstMatch
            XCTAssertTrue(button.appears(timeout: 20))
            button.tap()
            let dial = app.descendants(matching: .any)["controlDial"].firstMatch
            XCTAssertTrue(dial.appears(timeout: 10))
            settle()
            try checkOverlay(app, dial, "White Balance dial, \(scene)", text: Self.manualControlColors(Self.standardOverlayText))
            var measured = 0
            for element in dial.staticTexts.allElementsBoundByIndex + dial.buttons.allElementsBoundByIndex
            where element.exists && !element.frame.isEmpty {
                let name = "\(element.label), White Balance dial, \(scene)"
                let contrast = try XCTUnwrap(measureOverlay(app, element, name).textContrast, "no text in \(name)")
                let isSymbol = ["Decrease", "Increase"].contains(element.label)
                NSLog("Overlay %@: %.2f:1", name, contrast)
                XCTAssertGreaterThanOrEqual(contrast, isSymbol ? 3 : 4.5, name)
                measured += 1
            }
            XCTAssertGreaterThanOrEqual(measured, 4, "the dial's texts and buttons were measured")
            app.terminate()
        }
    }

    /// In Night Mode every background over the picture is solid black (decision 140), over the
    /// white scene, and the audit passes; Q's panel too.
    @MainActor
    func testOverlaysAreSolidInNightMode() throws {
        let app = launch(
            "lightMeter",
            extraArguments: ["-NopeSettings.showsManualControls", "YES", "-NopeSettings.isNightModeOn", "YES"] + Self.scene("white"))
        let iso = app.buttons["ISO"].firstMatch
        XCTAssertTrue(iso.appears(timeout: 20))
        iso.tap()
        let increase = app.buttons["Increase"]
        XCTAssertTrue(increase.appears(timeout: 5))
        increase.tap()
        iso.tap()
        app.buttons["Shutter"].firstMatch.tap()
        let dial = app.descendants(matching: .any)["controlDial"]
        XCTAssertTrue(dial.appears(timeout: 10))
        settle()
        for (name, element) in [("meter scale", app.descendants(matching: .any)["meterScale"]), ("dial", dial)] {
            let measure = try measureOverlay(app, element, "\(name), Night Mode, white")
            NSLog("Overlay %@ in Night Mode over white: background %@", name, "\(measure.background)")
            XCTAssertTrue(Self.isBlack(measure.background), "\(name) is solid black in Night Mode: \(measure.background)")
        }
        try audit(app)
        app.buttons["Shutter"].firstMatch.tap()
        driveStripWord(app, "Timer").tap()
        let card = app.descendants(matching: .any).matching(identifier: "ModeCard").firstMatch
        XCTAssertTrue(card.appears(timeout: 10))
        settle()
        let measure = try measureOverlay(app, card, "Timer card, Night Mode, white")
        XCTAssertTrue(Self.isBlack(measure.background), "the card is solid black in Night Mode: \(measure.background)")
        quickMenuButton(app).tap()
        let quick = try quickPanelColor(app, "Q, Night Mode, white")
        XCTAssertTrue(Self.isBlack(quick), "Q is solid black in Night Mode: \(quick)")
    }

    /// With Reduce Transparency (simulated) the backgrounds are the solid black panel over the
    /// white scene, and keep every text color's contrast.
    @MainActor
    func testOverlaysAreSolidWithReduceTransparency() throws {
        let app = launch(
            "lightMeter",
            extraArguments: ["-NopeSettings.showsManualControls", "YES", "-NopeSimulatedReduceTransparency", "YES"]
                + Self.scene("white"))
        let measures = try checkManualOverlays(app, "Reduce Transparency, white", text: Self.standardOverlayText)
        // The meter scale and the dial are the solid panel; the readout tile is its gray on it.
        for measure in measures.dropFirst() {
            XCTAssertTrue(Self.isBlack(measure.background), "solid with Reduce Transparency: \(measure.background)")
        }
        app.buttons["Shutter"].firstMatch.tap()
        let card = try checkModeCard(app, "Reduce Transparency, white", text: Self.standardOverlayText)
        XCTAssertTrue(Self.isBlack(card.background), "the card is solid: \(card.background)")
    }

    /// Purple and Yellow over the white scene and Hot Pink over the black scene, the worst cases
    /// by calculation of a dark and of a light panel at 90%, and Blue over white and White over
    /// black, the two themes at 88%: every text color keeps its minimum on the readout tile, the
    /// meter scale, the dial and the Timer card; the audit passes.
    @MainActor
    func testOverlaysInThemesOverTheirWorstScenes() throws {
        for (theme, scene, text) in [
            ("purpleAndYellow", "white", Self.purpleAndYellowOverlayText), ("hotPink", "black", Self.hotPinkOverlayText),
            ("blue", "white", Self.blueOverlayText), ("white", "black", Self.whiteOverlayText),
        ] {
            let app = launch(
                "lightMeter",
                extraArguments: ["-NopeSettings.showsManualControls", "YES", "-NopeSettings.appearance", theme] + Self.scene(scene))
            _ = try checkManualOverlays(app, "\(theme), \(scene)", text: text)
            try audit(app)
            app.buttons["Shutter"].firstMatch.tap()
            try checkModeCard(app, "\(theme), \(scene)", text: text)
            app.terminate()
        }
    }

    /// At the largest text size over the white scene (the scrolling layout, where the manual
    /// controls are a solid list under the picture), the Timer card over the picture keeps every
    /// text color's contrast, and the audit passes.
    @MainActor
    func testOverlaysAtTheLargestTextSizeOverAWhiteScene() throws {
        let app = launch("manual", extraArguments: Self.largestTextSize + Self.scene("white"))
        XCTAssertTrue(app.buttons["Take Photo"].appears(timeout: 20))
        let word = driveStripWord(app, "Timer")
        scrollUntilHittable(app, word)
        word.tap()
        let card = app.descendants(matching: .any).matching(identifier: "ModeCard").firstMatch
        XCTAssertTrue(card.appears(timeout: 10), "no Timer card")
        // The card opens above the mode rows, so it can be off the top of the screen: slow held
        // drags bring its middle to the window's, whichever way that is. Swiping up only moved it
        // farther away (build run 52138370497).
        let window = app.windows.firstMatch.frame
        let middle = app.asHeld.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        for _ in 0..<8 where !(window.contains(card.frame) && card.isHittable) {
            let distance = max(-window.height * 0.35, min(window.height * 0.35, window.midY - card.frame.midY))
            middle.press(
                forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: distance)), withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertTrue(window.contains(card.frame), "the Timer card can't be scrolled into view: \(card.frame)")
        settle()
        try checkOverlay(app, card, "Timer card, largest, white", text: Self.manualControlColors(Self.standardOverlayText))
        try audit(app)
    }

    /// Overlay Opacity (issue #446): the page at the default, without a way back to it; at 40% with
    /// one. A UI test, because the slider's name and
    /// value for VoiceOver and the page's audit need the running app.
    @MainActor
    func testOverlayOpacityPage() throws {
        // iPad: Settings is a popover, whose contrast the audit misreads (docs/TESTING.md).
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        var app = launchOnSettingsPage("manual", page: "settings.overlayOpacity", title: "Overlay Opacity")
        var slider = app.sliders["Opacity"]
        XCTAssertTrue(slider.appears(timeout: 20))
        XCTAssertEqual(slider.value as? String, "90%")
        let button = "overlayOpacityDefault"
        XCTAssertFalse(app.buttons[button].exists)
        try audit(app, checksContrast: !isPad)

        app = launchOnSettingsPage(
            "manual", page: "settings.overlayOpacity", title: "Overlay Opacity", extraArguments: ["-NopeSettings.overlayOpacity", "40"])
        slider = app.sliders["Opacity"]
        XCTAssertTrue(slider.appears(timeout: 20))
        XCTAssertEqual(slider.value as? String, "40%")
        XCTAssertEqual(app.buttons[button].label, "Use the Default (90%)")
        // Without the Dynamic Type check, here alone: `testOverlayOpacityDefaultButtonGrowsAtEveryTextSize`
        // measures the button it reported instead (the maintainer's decision of 2026-12-30;
        // docs/TESTING.md, "The Overlay Opacity page's text size").
        try audit(app, checksDynamicType: false, checksContrast: !isPad)
    }

    /// The page at the largest text size and right to left.
    @MainActor
    func testOverlayOpacityPageAtTheLargestTextSize() throws {
        let app = launchOnSettingsPage(
            "manual", page: "settings.overlayOpacity", title: "Overlay Opacity",
            extraArguments: ["-NopeSettings.overlayOpacity", "40"] + Self.largestTextSize + Self.rightToLeft)
        XCTAssertTrue(app.sliders["Opacity"].appears(timeout: 20))
        try audit(app, checksContrast: UIDevice.current.userInterfaceIdiom != .pad)
    }

    /// "Use the Default (90%)" grows at every text size and isn't cut: the condition on
    /// which `testOverlayOpacityPage` leaves out the Dynamic Type check at 40% (the maintainer's decision
    /// of 2026-12-30; docs/TESTING.md, "The Overlay Opacity page's text size"; issue #446). The button's frame is its
    /// list row, 20 points wider than the text at each side and about 15 higher above and below it, so
    /// the row less these must hold every line of the text.
    @MainActor
    func testOverlayOpacityDefaultButtonGrowsAtEveryTextSize() throws {
        let words = "Use the Default (90%)"
        var previous: CGFloat?
        var measured: [String] = []
        try atEveryTextSize { size in
            launchOnSettingsPage(
                "manual", page: "settings.overlayOpacity", title: "Overlay Opacity",
                extraArguments: ["-NopeSettings.overlayOpacity", "40"] + size)
        } measure: { app, category in
            let button = app.buttons["overlayOpacityDefault"]
            let window = app.windows.firstMatch.frame
            var swipes = 0
            while !(button.exists && button.isHittable && button.frame.maxY <= window.maxY) && swipes < 8 {
                app.asHeld.swipeUp(velocity: .slow)
                swipes += 1
            }
            XCTAssertTrue(button.exists && button.isHittable, category)
            XCTAssertEqual(button.label, words)
            let frame = button.frame
            let font = UIFont.preferredFont(
                forTextStyle: .body,
                compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(rawValue: "UICTContentSizeCategory" + category)))
            let needed = (words as NSString).boundingRect(
                with: CGSize(width: frame.width - 40 + 1, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil
            ).height
            TextSizeRun.record(words, at: category, frame.size)
            measured.append("\(category): \(frame.width) × \(frame.height), the text needs \(needed)")
            NSLog("Default button %@", measured.last ?? "")
            XCTAssertGreaterThanOrEqual(frame.height - 30, needed - font.lineHeight / 2, "the text is cut at \(category): \(frame)")
            XCTAssertTrue(frame.minX >= window.minX && frame.maxX <= window.maxX, "the button runs past the window at \(category): \(frame)")
            if let previous { XCTAssertGreaterThan(frame.height, previous, "the button isn't taller at \(category)") }
            previous = frame.height
            if category == NopeAppUITests.textSizeCategories.last {
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "Use the Default at the largest text size"
                shot.lifetime = .keepAlways
                add(shot)
            }
        }
        let attachment = XCTAttachment(string: measured.joined(separator: "\n"))
        attachment.name = "Use the Default heights"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The camera over a white scene at 10%, at the default and at 100%, with the controls that lie
    /// on the picture, for the pictures the thin edge is judged by; the ISO readout's background
    /// gets darker with each. The rules are unit-tested (`OverlayOpacityViewsTests`).
    @MainActor
    func testOverlayOpacityChangesTheBackgrounds() throws {
        var lightest = 256
        for percent in ["10", "90", "100"] {
            let app = launch(
                "lightMeter",
                extraArguments: [
                    "-NopeSettings.showsManualControls", "YES", "-NopeSettings.overlayOpacity", percent,
                    "-NopeSettings.overlays.showsGrid", "YES", "-NopeSettings.overlays.showsHistogram", "YES",
                ] + Self.scene("white"))
            let iso = app.buttons["ISO"].firstMatch
            XCTAssertTrue(iso.appears(timeout: 20))
            settle()
            let whole = XCTAttachment(screenshot: app.screenshot())
            whole.name = "Overlay Opacity \(percent)% over white"
            whole.lifetime = .keepAlways
            add(whole)
            let green = try measureOverlay(app, iso, "ISO readout at \(percent)%").background.green
            XCTAssertLessThan(green, lightest, "\(percent)%")
            lightest = green
        }
    }
}
