import CoreGraphics

/// Measures the contrast of an element from a screenshot of its frame, for the rule that sets
/// aside a contrast finding the measurement contradicts (docs/TESTING.md, "Contrast findings
/// set aside by measurement").
///
/// The accessibility audit of the iOS 26.5 Simulator reported text as low in contrast that
/// screenshots show far above WCAG 2.2's minimum: the "Guides" header of Viewfinder Overlays,
/// black on `#EFEFF3`, about 18:1. A finding is set aside only when the measured ratio is at
/// least ``setAsideMinimum``, 7:1, which is WCAG 2.2's enhanced level for text (1.4.6) and well
/// above the 4.5:1 minimum (1.4.3), so text that is really low in contrast still fails. Night
/// Mode's red on black is 5.25:1 at best and can't reach 7:1, so a frame drawn only in red is
/// judged at the minimum itself, ``nightSetAsideMinimum``.
///
/// The measurement takes the frame's most common color as the background, and as the
/// foreground the color that a share of the frame's pixels reach (``foregroundShare``): the
/// ratio is the lowest contrast against the background among the pixels of highest contrast.
/// A few stray pixels, such as a sliver of a neighboring view, can't raise the result;
/// anti-aliased edges only lower it, toward keeping the finding.
///
/// This file has no XCTest or UI testing code, so the unit tests in
/// `Tests/ContrastMeasurementTests` test it without launching the app (issue #336), and the UI
/// test target builds the same file for its audits (`App/NopeCamera.xcodeproj`).
enum MeasuredContrast {
    /// The lowest measured ratio at which a contrast finding is set aside: WCAG 2.2's enhanced
    /// contrast for text, 7:1 (success criterion 1.4.6).
    static let setAsideMinimum = 7.0

    /// The lowest measured ratio at which a contrast finding on a control that isn't enabled is
    /// set aside: 3:1, the floor of a disabled control's text and symbols in normal colors and
    /// Night Mode (issue #142, decision 51; docs/design/tokens.md, "Disabled controls"). With
    /// Increase Contrast outside Night Mode the floor is 4.5:1; the UI tests can't turn that
    /// setting on, and `DisabledContrastUITests` measures its look in the button gallery.
    static let disabledSetAsideMinimum = 3.0

    /// The lowest measured ratio at which a contrast finding on an element drawn only in Night
    /// Mode's red and black is set aside: 4.5:1, WCAG 2.2's minimum for text (1.4.3). Pure red on
    /// black is 5.25:1, the most Night Mode can reach.
    static let nightSetAsideMinimum = 4.5

    /// The lowest measured ratio at which a contrast finding on text in a sheet or popover on iPad is
    /// set aside: 4.5:1, WCAG 2.2's minimum for text (1.4.3; the maintainer's decision of 2026-12-27).
    /// The system's secondary gray on a dark sheet's rows is 5.3:1, and the audit reports it there in
    /// some runs.
    static let padSheetSetAsideMinimum = 4.5

    /// The most green or blue a pixel may have and still count as Night Mode's red: 2 of 255, for
    /// rounding when a screenshot is converted to sRGB.
    static let nightTolerance: UInt8 = 2

    /// The lowest measured ratio at which a contrast finding is set aside, for an element that
    /// is or isn't enabled. No finding is set aside without a measurement: a disabled control
    /// below its floor fails the audit like any other.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether the element the finding is on is enabled.
    ///   - isNightRed: Whether its frame is drawn only in Night Mode's red and black
    ///     (``isNightRed(ofRGBA:)``).
    ///   - isOnPadSheet: Whether it is in the list of a sheet or popover on iPad.
    /// - Returns: ``disabledSetAsideMinimum`` for an element that isn't enabled; otherwise
    ///   ``nightSetAsideMinimum`` in Night Mode's red, ``padSheetSetAsideMinimum`` on an iPad sheet
    ///   and ``setAsideMinimum`` anywhere else.
    static func setAsideMinimum(isEnabled: Bool, isNightRed: Bool = false, isOnPadSheet: Bool = false) -> Double {
        guard isEnabled else { return disabledSetAsideMinimum }
        if isNightRed { return nightSetAsideMinimum }
        return isOnPadSheet ? padSheetSetAsideMinimum : setAsideMinimum
    }

    /// Whether a text in a sheet's list is cut off or hidden by the title bar or by the sheet's lower
    /// edge. A screenshot of its frame then shows the blurred bar, or the camera behind the sheet,
    /// so it can't be measured there.
    ///
    /// - Parameters:
    ///   - frame: The text's frame.
    ///   - visible: The part of the list between the title bar and the sheet's lower edge.
    /// - Returns: `true` when more than half a point of it is outside, above or below.
    static func isCutOff(_ frame: CGRect, visible: CGRect) -> Bool {
        frame.minY < visible.minY - 0.5 || frame.maxY > visible.maxY + 0.5
    }

    /// Whether pixels in 8-bit RGBA order are all shades of red or black, as Night Mode draws
    /// them: read from the picture itself, so no test has to say that Night Mode is on, and one
    /// pixel of another color keeps the 7:1 minimum. `false` when there are no pixels.
    ///
    /// - Parameter bytes: Four bytes per pixel: red, green, blue, alpha.
    static func isNightRed(ofRGBA bytes: [UInt8]) -> Bool {
        let count = bytes.count / 4
        return count > 0
            && (0..<count).allSatisfy { bytes[$0 * 4 + 1] <= nightTolerance && bytes[$0 * 4 + 2] <= nightTolerance }
    }

    /// Whether an image, drawn into an 8-bit sRGB bitmap, is all shades of red or black, or
    /// `false` when it can't be drawn.
    ///
    /// - Parameter image: The image, such as an element's screenshot.
    static func isNightRed(_ image: CGImage) -> Bool {
        rgba(of: image).map(isNightRed(ofRGBA:)) ?? false
    }

    /// The share of a frame's pixels that must reach a contrast for it to count as the
    /// foreground's: 0.5%, far less than the strokes of a line of text cover in its frame.
    static let foregroundShare = 0.005

    /// The fewest pixels that count as the foreground, for a small frame.
    static let minimumForegroundPixels = 9

    /// The relative luminance of an 8-bit sRGB color, as WCAG 2.2 defines it ("relative
    /// luminance", with the sRGB transfer threshold 0.04045).
    ///
    /// - Parameters:
    ///   - red: The red component, 0 to 255.
    ///   - green: The green component, 0 to 255.
    ///   - blue: The blue component, 0 to 255.
    /// - Returns: The luminance, 0 for black to 1 for white.
    static func relativeLuminance(red: UInt8, green: UInt8, blue: UInt8) -> Double {
        func linear(_ component: UInt8) -> Double {
            let value = Double(component) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// The WCAG 2.2 contrast ratio of two relative luminances, 1 to 21, in either order.
    ///
    /// - Parameters:
    ///   - first: One relative luminance.
    ///   - second: The other.
    static func ratio(_ first: Double, _ second: Double) -> Double {
        (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    /// The measured contrast of pixels in 8-bit RGBA order (alpha ignored: screenshots are
    /// opaque), or `nil` when there are no pixels, or too few pixels differ from the background
    /// to count as a foreground.
    ///
    /// - Parameter bytes: Four bytes per pixel: red, green, blue, alpha.
    static func ratio(ofRGBA bytes: [UInt8]) -> Double? {
        let count = bytes.count / 4
        guard count > 0 else { return nil }
        var colors: [UInt32: Int] = [:]
        for index in 0..<count {
            let offset = index * 4
            let key = UInt32(bytes[offset]) << 16 | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2])
            colors[key, default: 0] += 1
        }
        guard colors.count > 1, let background = colors.max(by: { $0.value < $1.value })?.key else { return nil }
        let backgroundLuminance = luminance(of: background)
        // Each other color's contrast against the background, highest first, with its pixel count.
        let contrasts = colors.filter { $0.key != background }
            .map { (ratio(luminance(of: $0.key), backgroundLuminance), $0.value) }
            .sorted { $0.0 > $1.0 }
        let needed = max(minimumForegroundPixels, Int((Double(count) * foregroundShare).rounded(.up)))
        var reached = 0
        for (contrast, pixels) in contrasts {
            reached += pixels
            if reached >= needed { return contrast }
        }
        return nil
    }

    /// The measured contrast of an image, drawn into an 8-bit sRGB bitmap, or `nil` when it
    /// can't be drawn or has a single color.
    ///
    /// - Parameter image: The image, such as an element's screenshot.
    static func ratio(of image: CGImage) -> Double? {
        rgba(of: image).flatMap(ratio(ofRGBA:))
    }

    /// An image's pixels in 8-bit sRGB RGBA order, or `nil` when it can't be drawn.
    ///
    /// - Parameter image: The image.
    private static func rgba(of image: CGImage) -> [UInt8]? {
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

    /// The number of pixels of an image other than its most common color, its background, or
    /// 0 when it can't be drawn: tells which of two cuts holds a letter.
    ///
    /// - Parameter image: The image, such as one end of a section header.
    static func foregroundPixels(of image: CGImage) -> Int {
        let width = image.width, height = image.height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return 0 }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return 0 }
        var colors: [UInt32: Int] = [:]
        for index in 0..<(width * height) {
            let offset = index * 4
            colors[UInt32(bytes[offset]) << 16 | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2]), default: 0] += 1
        }
        return width * height - (colors.values.max() ?? 0)
    }

    /// How far the brushing and the light of Camera Body Look move a metal face toward white or
    /// black, as an opacity: `metalRange` of its materials (`App/NopeUI/Configs/SkinConfig.swift`).
    static let metalRange = 0.16

    /// The share of a metal face that may be nearer to the label than ``lowestRatio(ofRGBA:against:)``
    /// says: 5%, for the single brightest and darkest lines of the brushing.
    static let brushingShare = 0.05

    /// The median color of pixels in 8-bit RGBA order, each component by itself, or `nil` when there
    /// are none: the color of a brushed face, whose pixels have no color in common.
    ///
    /// - Parameter bytes: Four bytes per pixel: red, green, blue, alpha.
    static func medianColor(ofRGBA bytes: [UInt8]) -> (red: Int, green: Int, blue: Int)? {
        let count = bytes.count / 4
        guard count > 0 else { return nil }
        let middles = (0..<3).map { component in
            Int((0..<count).map { bytes[$0 * 4 + component] }.sorted()[count / 2])
        }
        return (middles[0], middles[1], middles[2])
    }

    /// Whether a color is a metal's: between the metal moved toward black and moved toward white by
    /// ``metalRange``, in each component. A flat fill of black, white or a gray isn't.
    ///
    /// - Parameters:
    ///   - color: The measured color, such as a face's ``medianColor(ofRGBA:)``.
    ///   - metal: The metal's color, as `0xRRGGBB`.
    static func isMetal(_ color: (red: Int, green: Int, blue: Int), _ metal: UInt32) -> Bool {
        zip([color.red, color.green, color.blue], [metal >> 16 & 0xFF, metal >> 8 & 0xFF, metal & 0xFF]).allSatisfy {
            let base = Double($1)
            return Double($0) >= (base * (1 - metalRange)).rounded(.down)
                && Double($0) <= (base + (255 - base) * metalRange).rounded(.up)
        }
    }

    /// The contrast that all but ``brushingShare`` of a face's pixels have against a label's color, or
    /// `nil` when there are no pixels.
    ///
    /// - Parameters:
    ///   - bytes: The face's pixels without the label: red, green, blue, alpha.
    ///   - label: The label's color.
    static func lowestRatio(ofRGBA bytes: [UInt8], against label: (red: Int, green: Int, blue: Int)) -> Double? {
        let count = bytes.count / 4
        guard count > 0 else { return nil }
        let own = relativeLuminance(red: UInt8(label.red), green: UInt8(label.green), blue: UInt8(label.blue))
        let ratios = (0..<count).map {
            ratio(own, relativeLuminance(red: bytes[$0 * 4], green: bytes[$0 * 4 + 1], blue: bytes[$0 * 4 + 2]))
        }
        return ratios.sorted()[Int(Double(count) * brushingShare)]
    }

    /// The relative luminance of a color packed as `0xRRGGBB`.
    private static func luminance(of packed: UInt32) -> Double {
        relativeLuminance(red: UInt8(packed >> 16 & 0xFF), green: UInt8(packed >> 8 & 0xFF), blue: UInt8(packed & 0xFF))
    }
}
