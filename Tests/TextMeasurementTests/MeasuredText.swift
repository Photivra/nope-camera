import Foundation

/// Decides whether a text is shown whole and grows with the text size, from what was measured of
/// it at two or more text sizes, for the trial of one rule for the accessibility audit's "Text
/// clipped" and Dynamic Type findings (docs/TESTING.md, "Trial: text findings settled by
/// measurement").
///
/// A text passes only when one style of the system's (body, footnote and so on, in one weight)
/// lays the whole text out at every measured size with the size the text has on screen, and the
/// drawn letters reach as far and cover as much as that layout's. A text cut short, one drawn in a
/// size that doesn't follow the text size, and one that something covers or crops don't match, and
/// neither does anything that couldn't be measured: whatever doesn't match keeps its finding.
///
/// This file has no UIKit or UI testing code, so the unit tests in `Tests/TextMeasurementTests`
/// test it without the app, and the UI test target builds the same file (`App/NopeCamera.xcodeproj`).
enum MeasuredText {
    /// Where a picture's letters are, and how much of it they cover.
    struct Ink: Equatable {
        /// The letters' edges from the picture's left and top, in points.
        var left, top, right, bottom: Double
        /// The area the letters cover, in square points.
        var area: Double
    }

    /// A text as it is on screen, or as a style lays it out whole.
    struct Shape: Equatable {
        /// The width and height in points.
        var width, height: Double
        /// The letters drawn in it, or `nil` when the picture shows none.
        var ink: Ink?
    }

    /// The whole text laid out in one style at one text size, in the width it has on screen.
    struct Layout: Equatable {
        /// The style and weight, such as "body semibold": the same name at every size.
        var style: String
        /// The size of one line, in points.
        var lineHeight: Double
        /// The laid out text.
        var shape: Shape
    }

    /// One measurement: the text on screen at one text size, and the layouts it is compared with.
    struct Reading: Equatable {
        /// The text size's name, for the log.
        var size: String
        /// The text on screen.
        var shown: Shape
        /// The whole text in each style at this text size.
        var layouts: [Layout]
    }

    /// What the measurements show.
    enum Verdict: Equatable {
        /// The text is whole at every size and grows, drawn in this style.
        case wholeAndGrowing(style: String)
        /// The finding stays, for this reason.
        case kept(reason: String)
    }

    /// How far a width or the letters' edge may be from the layout's, in points: a frame is rounded
    /// to the pixel on both sides, half a point each at two pixels a point, and drawing is smoothed
    /// over a pixel more.
    static let edgeTolerance = 1.5

    /// How far one line's height may be from the layout's, in points: less than the 1.2 points
    /// between the closest styles, body and callout, at the default size.
    static let lineTolerance = 0.75

    /// How much each further line may add to ``lineTolerance``, as a share of a line: SwiftUI and
    /// UIKit space the lines of a text differently by up to 2% (docs/TESTING.md, "The text size in
    /// What's in This Video": two lines of body are 125.3 points high and one is 63.3).
    static let furtherLineTolerance = 0.02

    /// The least and the most the letters may cover, as a share of the layout's.
    static let areaRange = 0.8...1.25

    /// How far a color channel must be from the background, as a share of the farthest one in the
    /// picture, for a pixel to count as part of a letter.
    static let inkShare = 0.5

    /// The least difference from the background, of 255, that counts as letters at all.
    static let leastContrast = 40

    /// Whether the text on screen is the whole text as a layout draws it.
    ///
    /// - Parameters:
    ///   - shown: The text on screen.
    ///   - layout: The whole text in one style.
    static func matches(_ shown: Shape, _ layout: Layout) -> Bool {
        let whole = layout.shape
        guard layout.lineHeight > 0, let ink = shown.ink, let wholeInk = whole.ink, wholeInk.area > 0 else { return false }
        let furtherLines = max(0, (whole.height / layout.lineHeight).rounded() - 1)
        let heightTolerance = lineTolerance + furtherLines * furtherLineTolerance * layout.lineHeight
        guard abs(shown.width - whole.width) <= edgeTolerance, abs(shown.height - whole.height) <= heightTolerance else { return false }
        // Compared from the nearest edge, so that a difference in line spacing counts once.
        return abs(ink.left - wholeInk.left) <= edgeTolerance
            && abs((shown.width - ink.right) - (whole.width - wholeInk.right)) <= edgeTolerance
            && abs(ink.top - wholeInk.top) <= edgeTolerance
            && abs((shown.height - ink.bottom) - (whole.height - wholeInk.bottom)) <= edgeTolerance
            && areaRange.contains(ink.area / wholeInk.area)
    }

    /// Judges a text from its measurements.
    ///
    /// - Parameter readings: The text at each measured text size, from the smallest to the largest.
    /// - Returns: ``Verdict/wholeAndGrowing(style:)`` when there are at least two sizes, one style
    ///   matches at all of them, and the style's line is taller at each than at the one before.
    static func verdict(_ readings: [Reading]) -> Verdict {
        guard readings.count > 1 else { return .kept(reason: "measured at fewer than two text sizes") }
        var common = readings[0].layouts.map(\.style)
        for reading in readings {
            let matching = reading.layouts.filter { matches(reading.shown, $0) }.map(\.style)
            if matching.isEmpty { return .kept(reason: "no style shows the whole text this way at \(reading.size)") }
            common = common.filter(matching.contains)
        }
        let growing = common.first { style in
            let lines = readings.compactMap { reading in reading.layouts.first { $0.style == style }?.lineHeight }
            return zip(lines, lines.dropFirst()).allSatisfy { $0 < $1 }
        }
        guard let growing else { return .kept(reason: "no one style fits at every size, larger each time") }
        return .wholeAndGrowing(style: growing)
    }

    /// Finds the letters in a picture: the pixels far from its most common color.
    ///
    /// - Parameters:
    ///   - bytes: Four bytes per pixel, row by row from the top: red, green, blue, alpha (ignored:
    ///     screenshots are opaque).
    ///   - width: The picture's width in pixels.
    ///   - scale: The pixels per point.
    /// - Returns: The letters, or `nil` when the picture is empty or shows nothing on its background.
    static func ink(ofRGBA bytes: [UInt8], width: Int, scale: Double) -> Ink? {
        let count = bytes.count / 4
        guard width > 0, count >= width, scale > 0 else { return nil }
        var colors: [UInt32: Int] = [:]
        for index in 0..<count { colors[color(bytes, index), default: 0] += 1 }
        // Between two colors as common as each other the lower value wins, so the result is the
        // same in every run.
        let background = colors.reduce((key: UInt32.max, value: 0)) { best, next in
            (best.value, next.key) < (next.value, best.key) ? (next.key, next.value) : best
        }.key
        let farthest = colors.keys.reduce(0) { max($0, distance($1, background)) }
        guard farthest >= leastContrast else { return nil }
        let threshold = Double(farthest) * inkShare
        let letters = Set(colors.keys.filter { Double(distance($0, background)) >= threshold })
        var left = width, right = 0, top = count / width, bottom = 0, pixels = 0
        for index in 0..<(count / width * width) where letters.contains(color(bytes, index)) {
            let (row, column) = index.quotientAndRemainder(dividingBy: width)
            left = min(left, column)
            right = max(right, column + 1)
            top = min(top, row)
            bottom = max(bottom, row + 1)
            pixels += 1
        }
        return Ink(
            left: Double(left) / scale, top: Double(top) / scale, right: Double(right) / scale, bottom: Double(bottom) / scale,
            area: Double(pixels) / (scale * scale))
    }

    /// A pixel's color as one number: red, green, blue.
    private static func color(_ bytes: [UInt8], _ index: Int) -> UInt32 {
        UInt32(bytes[index * 4]) << 16 | UInt32(bytes[index * 4 + 1]) << 8 | UInt32(bytes[index * 4 + 2])
    }

    /// The largest difference between two colors in one channel, 0 to 255.
    private static func distance(_ first: UInt32, _ second: UInt32) -> Int {
        [16, 8, 0].reduce(0) { max($0, abs(Int(first >> $1 & 0xFF) - Int(second >> $1 & 0xFF))) }
    }
}
