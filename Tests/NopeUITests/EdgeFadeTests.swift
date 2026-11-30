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
        #expect(EdgeFadeRule.length == 16)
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
        // 62 × 0.85 = 52.7, + 8 = 60.7.
        #expect(ReadoutValueLayout.form(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit, tileWidth: 69) == .scaled)
        #expect(ReadoutValueLayout.form(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit, tileWidth: 61) == .scaled)
    }

    @Test func aFiveDigitISOMovesItsUnitUpRatherThanBeingCut() {
        #expect(ReadoutValueLayout.form(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit, tileWidth: 60) == .unitBesideMode)
        #expect(ReadoutValueLayout.form(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit, tileWidth: 46) == .unitBesideMode)
    }

    @Test func aValueWithoutAUnitWordStaysScaled() {
        #expect(ReadoutValueLayout.form(fullWidth: 60, unitBesideModeWidth: nil, tileWidth: 40) == .scaled)
        #expect(ReadoutValueLayout.form(fullWidth: 62, unitBesideModeWidth: 80, tileWidth: 50) == .scaled)
    }

    @Test func theNarrowestTileHoldsTheNarrowestForm() {
        let fiveDigits = ReadoutValueLayout.minimumWidth(fullWidth: Self.fiveDigitISO.full, unitBesideModeWidth: Self.fiveDigitISO.unit)
        #expect(abs(fiveDigits - (Self.fiveDigitISO.unit + 8)) < 0.001)
        let scaled: CGFloat = 40 * 0.85 + 8
        #expect(abs(ReadoutValueLayout.minimumWidth(fullWidth: 40, unitBesideModeWidth: nil) - scaled) < 0.001)
        #expect(abs(ReadoutValueLayout.minimumWidth(fullWidth: 40, unitBesideModeWidth: 60) - scaled) < 0.001)
    }

    @Test func theIdealTileKeepsEightPointsBesideTheValue() throws {
        let text = try #require(ImageRenderer(content: Text(verbatim: "ISO 12,096").font(NopeFont.tileName).fixedSize()).uiImage)
        let value = try #require(
            ImageRenderer(content: ReadoutValue(isManual: true, value: "ISO 12,096", unitAndNumber: ("ISO", "12,096")).fixedSize()).uiImage)
        #expect(abs(value.size.width - (text.size.width + 16)) <= 1)
        // The label takes back the tile style's 8 points, so a tile's ideal is the same.
        let label = try #require(ImageRenderer(content: ReadoutLabel(isManual: false, value: "1/60").fixedSize()).uiImage)
        let plain = try #require(ImageRenderer(content: Text(verbatim: "1/60").font(NopeFont.tileName).fixedSize()).uiImage)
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
        // 360 points: the ideal widths don't fit; the value fits whole at 4 points from each side
        // (358 points in all).
        let whole = ReadoutRowLayout.arrangement(ideals: ideals, minimums: minimums, width: 360, spacing: NopeSpace.xxs)
        #expect(whole.isOneRow)
        #expect(whole.cellWidths[1] == Self.fiveDigitISO.full + 8)
        // 350 points: only the narrowest forms fit (342 points in all).
        let tight = ReadoutRowLayout.arrangement(ideals: ideals, minimums: minimums, width: 350, spacing: NopeSpace.xxs)
        #expect(tight.isOneRow)
        #expect(tight.cellWidths[1] >= minimums[1].width)
        #expect(abs(tight.cellWidths.reduce(0, +) + NopeSize.minTarget + NopeSpace.xxs * 6 - 350) < 0.001)
        // 330 points: two rows, each cell at least the narrowest readout.
        let two = ReadoutRowLayout.arrangement(ideals: ideals, minimums: minimums, width: 330, spacing: NopeSpace.xxs)
        #expect(!two.isOneRow)
        #expect(two.cellWidth >= minimums.dropLast().map(\.width).max() ?? 0)
    }

    @Test func theTriesWithoutMinimumsAreTheIdealWidthsAlone() {
        let ideals = Self.ideals(longest: 70)
        #expect(ReadoutRowLayout.tiers(needs: [1, 2], ideals: ideals, minimums: nil) == [[1, 2]])
        #expect(ReadoutRowLayout.tiers(needs: [1, 2], ideals: ideals, minimums: [CGSize(width: 1, height: 1)]) == [[1, 2]])
        let tiers = ReadoutRowLayout.tiers(needs: [46, 74], ideals: ideals, minimums: [CGSize(width: 44, height: 48), CGSize(width: 50, height: 48)])
        #expect(tiers == [[46, 74], [44, 62], [44, 50]])
    }
}
