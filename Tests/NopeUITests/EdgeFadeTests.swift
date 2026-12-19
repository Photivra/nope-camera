import Foundation
import SwiftUI
import Testing

@testable import NopeUI

/// The camera rows' rules (docs/design/release-1.1.md, section 25.2; issue #169): the edge fade
/// of a row that scrolls, and the three forms of a manual readout's value.
@MainActor
struct EdgeFadeTests {
    /// A row 400 points long in a 300-point container: 100 points can be hidden.
    static let content: CGFloat = 400
    static let container: CGFloat = 300

    @Test func theFadeIsTheDesignsSixteenPoints() {
        #expect(NopeSize.edgeFade == 16)
    }

    @Test func aRowThatFitsHasNoFade() {
        #expect(EdgeFadeRule.edges(offset: 0, contentLength: 200, containerLength: Self.container) == .none)
    }

    @Test func aRowThatExactlyFillsItsContainerHasNoFade() {
        #expect(EdgeFadeRule.edges(offset: 0, contentLength: Self.container, containerLength: Self.container) == .none)
        // Half a point of rounding is still "exactly fills".
        #expect(EdgeFadeRule.edges(offset: 0, contentLength: Self.container + 0.4, containerLength: Self.container) == .none)
    }

    @Test func atTheStartOnlyTheTrailingEdgeFades() {
        let edges = EdgeFadeRule.edges(offset: 0, contentLength: Self.content, containerLength: Self.container)
        #expect(edges == EdgeFadeRule.Edges(leading: 0, trailing: 1))
    }

    @Test func atTheEndOnlyTheLeadingEdgeFades() {
        let edges = EdgeFadeRule.edges(offset: 100, contentLength: Self.content, containerLength: Self.container)
        #expect(edges == EdgeFadeRule.Edges(leading: 1, trailing: 0))
        // A bounce past the end is still the end.
        #expect(EdgeFadeRule.edges(offset: 112, contentLength: Self.content, containerLength: Self.container) == edges)
        #expect(EdgeFadeRule.edges(offset: -12, contentLength: Self.content, containerLength: Self.container) == EdgeFadeRule.Edges(leading: 0, trailing: 1))
    }

    @Test func inTheMiddleBothEdgesFade() {
        let edges = EdgeFadeRule.edges(offset: 50, contentLength: Self.content, containerLength: Self.container)
        #expect(edges == EdgeFadeRule.Edges(leading: 1, trailing: 1))
    }

    @Test func theFadeGrowsWithTheContentBeyondTheEdge() {
        // 8 points scrolled: half the fade at the leading edge; 4 points short of the end: a
        // quarter at the trailing edge.
        #expect(EdgeFadeRule.edges(offset: 8, contentLength: Self.content, containerLength: Self.container).leading == 0.5)
        #expect(EdgeFadeRule.edges(offset: 96, contentLength: Self.content, containerLength: Self.container).trailing == 0.25)
        // Within half a point of an end there is none.
        #expect(EdgeFadeRule.edges(offset: 0.4, contentLength: Self.content, containerLength: Self.container).leading == 0)
    }

    @Test func reduceTransparencyIsAPlainClip() {
        for offset: CGFloat in [0, 50, 100] {
            let edges = EdgeFadeRule.edges(
                offset: offset, contentLength: Self.content, containerLength: Self.container, reduceTransparency: true)
            #expect(edges == .none)
        }
        let normal = EdgeFadeRule.edges(offset: 50, contentLength: Self.content, containerLength: Self.container, reduceTransparency: false)
        #expect(normal == EdgeFadeRule.Edges(leading: 1, trailing: 1))
    }

    @Test func leftToRightTheLeadingEdgeIsOnTheLeft() {
        let start = EdgeFadeRule.edges(offset: 0, contentLength: Self.content, containerLength: Self.container)
        let sides = start.sides(in: .leftToRight)
        #expect(sides.left == 0)
        #expect(sides.right == 1)
    }

    @Test func rightToLeftTheFadeIsMirrored() {
        // At the start of a right-to-left row the hidden words are to the left.
        let start = EdgeFadeRule.edges(offset: 0, contentLength: Self.content, containerLength: Self.container)
        let sides = start.sides(in: .rightToLeft)
        #expect(sides.left == 1)
        #expect(sides.right == 0)
        let end = EdgeFadeRule.edges(offset: 100, contentLength: Self.content, containerLength: Self.container).sides(in: .rightToLeft)
        #expect(end.left == 0)
        #expect(end.right == 1)
        let middle = EdgeFadeRule.edges(offset: 50, contentLength: Self.content, containerLength: Self.container).sides(in: .rightToLeft)
        #expect(middle.left == 1)
        #expect(middle.right == 1)
    }

    @Test func theModifierAndItsMaskDraw() {
        for axis in [Axis.horizontal, .vertical] {
            for direction in [LayoutDirection.leftToRight, .rightToLeft] {
                let view = ScrollView(axis == .horizontal ? .horizontal : .vertical) { Text(verbatim: "Single Timer Burst") }
                    .edgeFade(axis: axis)
                    .environment(\.layoutDirection, direction)
                _ = ImageRenderer(content: view.frame(width: 120, height: 60)).uiImage
                let mask = EdgeFadeMask(axis: axis, edges: EdgeFadeRule.Edges(leading: 1, trailing: 0.5), layoutDirection: direction)
                _ = ImageRenderer(content: mask.frame(width: 120, height: 60)).uiImage
            }
        }
        #expect(EdgeFadeRule.simulatesReduceTransparency == false)
    }
}

/// The manual readout's three forms, in the design's order (25.2), and the row's tries before it
/// takes two rows.
@MainActor
struct ReadoutValueLayoutTests {
    /// Sample widths, in points, of the full form of three values at about the default text
    /// size: "ISO 800", "1/60" and "ISO 12,096"; and of the unit-beside-mode form of the two ISO
    /// values, which is as wide as the number. The rule is tested on these numbers; the UI tests
    /// measure the drawn readouts.
    static let shortISO: (full: CGFloat, unit: CGFloat) = (44, 22)
    static let shutter: CGFloat = 26
    static let fiveDigitISO: (full: CGFloat, unit: CGFloat) = (62, 38)

    @Test func theInsetsAreTheDesigns() {
        #expect(ReadoutValueLayout.preferredInset == 8)
        #expect(ReadoutValueLayout.minimumInset == 4)
        #expect(ReadoutValueLayout.minimumScale == 0.85)
        // Chosen with room to spare: 85% text is about 87% as wide.
        #expect(ReadoutValueLayout.scaledWidthFactor == 0.88)
    }

    @Test func aShortValueIsShownInFull() {
        #expect(ReadoutValueLayout.form(fullWidth: Self.shortISO.full, unitBesideModeWidth: Self.shortISO.unit, tileWidth: 60) == .full)
        #expect(ReadoutValueLayout.form(fullWidth: Self.shutter, unitBesideModeWidth: nil, tileWidth: 52) == .full)
        // Its ideal tile keeps 8 points on each side.
        #expect(ReadoutValueLayout.idealWidth(fullWidth: Self.shortISO.full) == Self.shortISO.full + 16)
    }

    @Test func aFullValueMayComeToFourPointsFromTheSides() {
        // 62 + 2 × 4 = 70: whole, at the smallest inset.
        #expect(ReadoutValueLayout.form(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit, tileWidth: 70) == .full)
    }

    @Test func aLongValueIsScaledToEightyFivePercentAtMost() {
        // Chosen where it fits at 88%: 62 × 0.88 = 54.56, + 8 = 62.56.
        #expect(ReadoutValueLayout.form(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit, tileWidth: 69) == .scaled)
        #expect(ReadoutValueLayout.form(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit, tileWidth: 63) == .scaled)
    }

    @Test func aFiveDigitISOMovesItsUnitUpRatherThanBeingCut() {
        #expect(ReadoutValueLayout.form(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit, tileWidth: 62) == .unitBesideMode)
        #expect(ReadoutValueLayout.form(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit, tileWidth: 46) == .unitBesideMode)
    }

    @Test func aValueWithoutAUnitWordStaysScaled() {
        #expect(ReadoutValueLayout.form(fullWidth: 60, unitBesideModeWidth: nil, tileWidth: 40) == .scaled)
        #expect(ReadoutValueLayout.form(fullWidth: 62, unitBesideModeWidth: 80, tileWidth: 50) == .scaled)
    }

    @Test func theNarrowestTileHoldsTheNarrowestForm() {
        let fiveDigits = ReadoutValueLayout.minimumWidth(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit)
        #expect(abs(fiveDigits - (Self.fiveDigitISO.unit + 8)) < 0.001)
        let scaled: CGFloat = 40 * 0.88 + 8
        #expect(abs(ReadoutValueLayout.minimumWidth(fullWidth: 40, unitBesideModeWidth: nil) - scaled) < 0.001)
        #expect(abs(ReadoutValueLayout.minimumWidth(fullWidth: 40, unitBesideModeWidth: 60) - scaled) < 0.001)
    }

    /// The values draw digits at one width (design 2A), so the plain text is measured with
    /// monospaced digits too.
    @Test func theIdealTileKeepsEightPointsBesideTheValue() throws {
        let text = try #require(ImageRenderer(content: Text(verbatim: "ISO 12,096").font(NopeFont.tileName).monospacedDigit().fixedSize()).uiImage)
        let value = try #require(
            ImageRenderer(content: ReadoutValue(isManual: true, value: "ISO 12,096", unitAndNumber: ("ISO", "12,096")).fixedSize()).uiImage)
        #expect(abs(value.size.width - (text.size.width + 16)) <= 1)
        // The label takes back the tile style's 8 points, so a tile's ideal is the same.
        let label = try #require(ImageRenderer(content: ReadoutLabel(isManual: false, value: "1/60").fixedSize()).uiImage)
        let plain = try #require(ImageRenderer(content: Text(verbatim: "1/60").font(NopeFont.tileName).monospacedDigit().fixedSize()).uiImage)
        #expect(abs(label.size.width - plain.size.width) <= 1)
    }

    @Test func everyFormDrawsInATileOfAnyWidth() {
        for width: CGFloat in [30, 50, 61, 70, 90] {
            let value = ReadoutLabel(isManual: true, value: "ISO 12,096", unitAndNumber: ("ISO", "12,096"))
                .frame(width: width, height: 48)
            #expect(ImageRenderer(content: value).uiImage != nil)
            let plain = ReadoutLabel(isManual: false, value: "1/60").frame(width: width, height: 48)
            #expect(ImageRenderer(content: plain).uiImage != nil)
        }
    }

    /// Six readouts and More: five short values and one "ISO 12,096" (78 points at its ideal).
    static func ideals(longest: CGFloat) -> [CGSize] {
        [CGSize(width: 42, height: 48), CGSize(width: longest, height: 48)] + Array(repeating: CGSize(width: 44, height: 48), count: 4)
            + [CGSize(width: 44, height: 48)]
    }

    /// The readouts' narrowest sizes for ``ideals(longest:)``: 24 points less, and at least 44.
    static func minimums(_ ideals: [CGSize]) -> [CGSize] {
        ideals.map { CGSize(width: max($0.width - 24, 44), height: 48) }
    }

    @Test func theRowTriesTheIdealWidthsFirst() {
        let ideals = Self.ideals(longest: Self.fiveDigitISO.full + 16)
        // The ideal widths with their margin and More and the gaps: 388 points.
        let arrangement = ReadoutRowLayout.arrangement(ideals: ideals, minimums: Self.minimums(ideals), width: 400, spacing: NopeSpace.xxs)
        #expect(arrangement.isOneRow)
        #expect(arrangement.cellWidths[1] >= Self.fiveDigitISO.full + 16)
    }

    @Test func aTightRowGivesUpTheInsetThenTheFullValueBeforeTakingTwoRows() {
        let ideals = Self.ideals(longest: Self.fiveDigitISO.full + 16)
        let minimums = Self.minimums(ideals)
        // 360 points: the ideal widths don't fit, and no equal share (48.7) holds "ISO 12,096"
        // even at 4 points: it is whole at 4 points (70) and the others share the rest.
        let whole = ReadoutRowLayout.arrangement(ideals: ideals, minimums: minimums, width: 360, spacing: NopeSpace.xxs)
        #expect(whole.isOneRow)
        #expect(abs(whole.cellWidths[1] - (Self.fiveDigitISO.full + 8)) < 0.001)
        // 350 points: the values whole at 4 points don't fit; only the narrowest forms do (342
        // points in all).
        let tight = ReadoutRowLayout.arrangement(ideals: ideals, minimums: minimums, width: 350, spacing: NopeSpace.xxs)
        #expect(tight.isOneRow)
        #expect(tight.cellWidths[1] >= minimums[1].width)
        #expect(abs(tight.cellWidths.reduce(0, +) + NopeSize.minTarget + NopeSpace.xxs * 6 - 350) < 0.001)
        // 330 points: two rows, each cell at least the narrowest readout.
        let two = ReadoutRowLayout.arrangement(ideals: ideals, minimums: minimums, width: 330, spacing: NopeSpace.xxs)
        #expect(!two.isOneRow)
        #expect(two.cellWidth >= minimums.dropLast().map(\.width).max() ?? 0)
    }

    @Test func theInsetsGiveWayTogetherAtEqualWidths() {
        // Six readouts whose values are 40 points wide (56 at their ideal): equal shares of 52
        // hold them at 6 points, so every readout is 52 wide and the inset is 6, not 4.
        let ideals = Array(repeating: CGSize(width: 56, height: 48), count: 6) + [CGSize(width: 44, height: 48)]
        let minimums = ideals.map { _ in CGSize(width: 44, height: 48) }
        let tiers = ReadoutRowLayout.tiers(needs: ideals.dropLast().map { $0.width + 4 }, ideals: ideals, minimums: minimums, total: 312)
        #expect(tiers[1].allSatisfy { abs($0 - 52) < 0.02 })
        let arrangement = ReadoutRowLayout.arrangement(ideals: ideals, minimums: minimums, width: 312 + 68, spacing: NopeSpace.xxs)
        #expect(arrangement.isOneRow)
        #expect(arrangement.cellWidths.allSatisfy { abs($0 - 52) < 0.001 })
    }

    @Test func equalSharesComeFirstWhenTheyHoldEveryValue() {
        // Six readouts of 42 to 50 points at their ideal (8 points beside each value) in 270
        // points: the ideal widths with their margin (300) don't fit; equal shares of 45 hold
        // every value at 4 points, so every readout is 45 wide.
        let ideals = [42, 50, 44, 44, 44, 44].map { CGSize(width: $0, height: 48) } + [CGSize(width: 44, height: 48)]
        let minimums = ideals.map { CGSize(width: max($0.width - 16, 44), height: 48) }
        let arrangement = ReadoutRowLayout.arrangement(ideals: ideals, minimums: minimums, width: 270 + 68, spacing: NopeSpace.xxs)
        #expect(arrangement.isOneRow)
        #expect(arrangement.cellWidths.allSatisfy { abs($0 - 45) < 0.001 })
    }

    @Test func theLargestInsetIsFoundBetweenFourAndEight() {
        let needs = { (inset: CGFloat) in [100 + 2 * inset, 90] }
        #expect(ReadoutRowLayout.largestInset(share: 200, needs: needs) == 8)
        #expect(abs(ReadoutRowLayout.largestInset(share: 112, needs: needs) - 6) < 0.01)
        #expect(ReadoutRowLayout.largestInset(share: 100, needs: needs) == 4)
    }

    @Test func theTriesWithoutMinimumsAreTheIdealWidthsAlone() {
        let ideals = Self.ideals(longest: 70)
        #expect(ReadoutRowLayout.tiers(needs: [1, 2], ideals: ideals, minimums: nil, total: 100) == [[1, 2]])
        #expect(ReadoutRowLayout.tiers(needs: [1, 2], ideals: ideals, minimums: [CGSize(width: 1, height: 1)], total: 100) == [[1, 2]])
        let minimums = [CGSize(width: 44, height: 48), CGSize(width: 50, height: 48)]
        // Equal shares of 500 hold both values at 8 points: the ideal widths without the margin.
        #expect(ReadoutRowLayout.tiers(needs: [46, 74], ideals: ideals, minimums: minimums, total: 1000) == [[46, 74], [44, 70], [44, 50]])
        // 128 points: equal shares of 64 hold 54 + 2x at x = 5.
        let five = ReadoutRowLayout.tiers(needs: [46, 74], ideals: ideals, minimums: minimums, total: 128)
        #expect(five.count == 3)
        #expect(abs(five[1][1] - 64) < 0.02)
        // 110 points: shares of 55 don't hold the value even at 4: the needs at 4.
        #expect(ReadoutRowLayout.tiers(needs: [46, 74], ideals: ideals, minimums: minimums, total: 110) == [[46, 74], [44, 62], [44, 50]])
    }
}

/// The readout's value drawn at every tile width the row can give it, from its narrowest width to
/// its ideal width, point by point (design, 25.2), at two and three pixels a point (iPhone SE and
/// iPad; other iPhones): the value is never cut, its ink stays at least 4 points from the tile's
/// sides, and only the chosen form draws.
@MainActor
struct ReadoutValueDrawingTests {
    /// A drawing of a readout's value, as 8-bit RGBA, with its size in pixels and its scale.
    struct Drawing: Equatable {
        let bytes: [UInt8]
        let width: Int
        let height: Int
        let scale: CGFloat

        /// How far the ink (any pixel more than a quarter opaque) is from the left and the right
        /// edge, in points.
        var inkInsets: (leading: CGFloat, trailing: CGFloat)? {
            var columns = [Int]()
            for x in 0..<width {
                for y in 0..<height where bytes[(y * width + x) * 4 + 3] > 64 {
                    columns.append(x)
                    break
                }
            }
            guard let first = columns.min(), let last = columns.max() else { return nil }
            return (CGFloat(first) / scale, CGFloat(width - 1 - last) / scale)
        }
    }

    /// Draws a view at a proposed width (or its ideal width with `nil`) and the readout's height.
    ///
    /// The view is rendered straight into a bitmap of its size in pixels (rounded up) with
    /// `ImageRenderer.render(rasterizationScale:renderer:)`. The renderer's `cgImage` isn't used: it
    /// is drawn by an image provider when it is first read, and on a busy CI runner that provider
    /// timed out ("image provider … timed out while waiting for phase 6") and left every pixel
    /// clear, with no error (run 49954000736).
    static func draw(_ view: some View, width: CGFloat?, scale: CGFloat) -> Drawing? {
        let renderer = ImageRenderer(content: view)
        // The layout snaps to this scale's pixels; without it, to the host's.
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(width: width, height: NopeSize.readout)
        var drawing: Drawing?
        renderer.render(rasterizationScale: scale) { size, render in
            let pixelWidth = Int((size.width * scale).rounded(.up)), pixelHeight = Int((size.height * scale).rounded(.up))
            guard pixelWidth > 0, pixelHeight > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
            var bytes = [UInt8](repeating: 0, count: pixelWidth * pixelHeight * 4)
            let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
                guard let context = CGContext(
                    data: buffer.baseAddress, width: pixelWidth, height: pixelHeight, bitsPerComponent: 8,
                    bytesPerRow: pixelWidth * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                else { return false }
                context.scaleBy(x: scale, y: scale)
                render(context)
                return true
            }
            if drawn { drawing = Drawing(bytes: bytes, width: pixelWidth, height: pixelHeight, scale: scale) }
        }
        return drawing
    }

    /// The widths to try: the narrowest a value answers when offered none, exactly, then each
    /// whole point up to its ideal width.
    static func sweep(_ view: some View, scale: CGFloat) -> [CGFloat] {
        let narrowest = draw(view, width: 0, scale: scale).map { CGFloat($0.width) / scale } ?? 0
        let ideal = draw(view, width: nil, scale: scale).map { CGFloat($0.width) / scale } ?? 0
        return [narrowest] + stride(from: narrowest.rounded(.up), through: ideal, by: 1).map { $0 }
    }

    @Test(arguments: [(true, 2), (false, 2), (true, 3), (false, 3)] as [(Bool, CGFloat)])
    func aFiveDigitISOIsWholeAtEveryWidth(isManual: Bool, scale: CGFloat) throws {
        let value = { (number: String, full: String) in
            ReadoutValue(isManual: isManual, value: full, unitAndNumber: ("ISO", number))
        }
        let widths = Self.sweep(value("12,096", "ISO 12,096"), scale: scale)
        #expect((widths.last ?? 0) - (widths.first ?? 0) > 20, "the sweep crosses every form")
        for width in widths {
            let drawn = try #require(Self.draw(value("12,096", "ISO 12,096"), width: width, scale: scale))
            // The last digit is drawn: a cut value ends in "…" whatever its last digit.
            let otherLast = try #require(Self.draw(value("12,097", "ISO 12,097"), width: width, scale: scale))
            #expect(drawn != otherLast, "the last digit isn't drawn at \(width) points")
            let insets = try #require(drawn.inkInsets)
            #expect(min(insets.leading, insets.trailing) >= 4, "the ink is \(insets) from the sides at \(width) points, \(scale)×")
            // One form draws: with the unit form chosen, the full value's text changes nothing;
            // otherwise the unit form's number changes nothing.
            let fullChanged = try #require(Self.draw(value("12,096", "ISO 12,069"), width: width, scale: scale))
            let numberChanged = try #require(Self.draw(value("12,069", "ISO 12,096"), width: width, scale: scale))
            #expect(drawn == fullChanged || drawn == numberChanged, "both forms draw at \(width) points")
        }
    }

    @Test(arguments: [2, 3] as [CGFloat])
    func aValueWithoutAUnitIsWholeAtEveryWidth(scale: CGFloat) throws {
        let value = { (text: String) in ReadoutValue(isManual: true, value: text) }
        for width in Self.sweep(value("1/16000"), scale: scale) {
            let drawn = try #require(Self.draw(value("1/16000"), width: width, scale: scale))
            let otherLast = try #require(Self.draw(value("1/16001"), width: width, scale: scale))
            #expect(drawn != otherLast, "the last digit isn't drawn at \(width) points")
            let insets = try #require(drawn.inkInsets)
            #expect(min(insets.leading, insets.trailing) >= 4, "the ink is \(insets) from the sides at \(width) points, \(scale)×")
        }
    }
}
