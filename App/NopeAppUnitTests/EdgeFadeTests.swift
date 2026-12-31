import Foundation
import SwiftUI
import Testing

@testable import NopeUI

/// The camera rows' rules (docs/design/release-1.1.md, section 25.2; issue #169): the edge fade
/// of a row that scrolls.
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
                let longer = EdgeFadeMask(
                    axis: axis, edges: EdgeFadeRule.Edges(leading: 1, trailing: 0.5), layoutDirection: direction,
                    length: ManualControlRow.fade)
                #expect(longer.length == 26)
                _ = ImageRenderer(content: longer.frame(width: 120, height: 60)).uiImage
            }
        }
        #expect(EdgeFadeRule.simulatesReduceTransparency == false)
    }
}
