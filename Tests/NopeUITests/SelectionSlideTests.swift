import Foundation
import SwiftUI
import Testing

@testable import NopeUI

/// The rules of slide to select on the lens row and the mode row (issue #239;
/// docs/design/release-1.1-final.md, section 17; decisions 125 and 126), as plain functions of
/// points and frames.
struct SelectionSlideTests {
    typealias Item = SelectionSlide.Item<String>

    /// Three items 44 points square, 8 points apart, in a horizontal row at y 0 to 44: "a" at 0,
    /// "b" at 52, "c" at 104.
    static let row: [Item] = [
        Item(id: "a", frame: CGRect(x: 0, y: 0, width: 44, height: 44)),
        Item(id: "b", frame: CGRect(x: 52, y: 0, width: 44, height: 44)),
        Item(id: "c", frame: CGRect(x: 104, y: 0, width: 44, height: 44)),
    ]

    /// The same row standing up: x 0 to 44, the items one above the other.
    static let column: [Item] = row.map { Item(id: $0.id, frame: CGRect(x: 0, y: $0.frame.minX, width: 44, height: 44)) }

    /// The row as right-to-left lays it out: the first item at the right.
    static let mirrored: [Item] = row.map { Item(id: $0.id, frame: CGRect(x: 104 - $0.frame.minX, y: 0, width: 44, height: 44)) }

    @Test func theTokensAreTheDesignsDistances() {
        #expect(NopeSize.slideStart == 10)
        #expect(NopeSize.slideCancel == 44)
        #expect(SelectionSlide.outlineWidth == 2)
        #expect(SelectionSlide.edgeScrollRate == 120)
    }

    @Test func everyItemIsUnderTheFingerAcrossItsWholeSpan() {
        for item in Self.row {
            for x in [item.frame.minX, item.frame.midX, item.frame.maxX] {
                #expect(SelectionSlide.target(at: CGPoint(x: x, y: 22), items: Self.row, axis: .horizontal) == .item(item.id))
            }
        }
    }

    @Test func aGapGoesToTheNearerItemSplitAtItsMiddle() {
        // The gap between "a" and "b" runs from 44 to 52; its middle is 48.
        #expect(SelectionSlide.target(at: CGPoint(x: 45, y: 22), items: Self.row, axis: .horizontal) == .item("a"))
        #expect(SelectionSlide.target(at: CGPoint(x: 47.9, y: 22), items: Self.row, axis: .horizontal) == .item("a"))
        #expect(SelectionSlide.target(at: CGPoint(x: 48, y: 22), items: Self.row, axis: .horizontal) == .item("b"))
        #expect(SelectionSlide.target(at: CGPoint(x: 51, y: 22), items: Self.row, axis: .horizontal) == .item("b"))
        #expect(SelectionSlide.target(at: CGPoint(x: 100, y: 22), items: Self.row, axis: .horizontal) == .item("c"))
    }

    @Test func beyondTheFirstOrLastItemNothingIsUnderTheFinger() {
        // Such as over Manual Controls or Switch Camera at the lens row's ends (design 17).
        #expect(SelectionSlide.target(at: CGPoint(x: -1, y: 22), items: Self.row, axis: .horizontal) == .outside)
        #expect(SelectionSlide.target(at: CGPoint(x: 149, y: 22), items: Self.row, axis: .horizontal) == .outside)
        #expect(SelectionSlide.target(at: CGPoint(x: 149, y: 22), items: Self.row, axis: .horizontal).id == nil)
    }

    @Test func bothDirectionsReachEveryItem() {
        let forward = stride(from: 0, through: 148, by: 4).compactMap {
            SelectionSlide.target(at: CGPoint(x: $0, y: 22), items: Self.row, axis: .horizontal).id
        }
        let backward = stride(from: 148, through: 0, by: -4).compactMap {
            SelectionSlide.target(at: CGPoint(x: $0, y: 22), items: Self.row, axis: .horizontal).id
        }
        #expect(Self.changes(forward) == ["a", "b", "c"])
        #expect(Self.changes(backward) == ["c", "b", "a"])
    }

    @Test func rightToLeftFollowsTheFingerOverTheMirroredOrder() {
        #expect(SelectionSlide.target(at: CGPoint(x: 126, y: 22), items: Self.mirrored, axis: .horizontal) == .item("a"))
        #expect(SelectionSlide.target(at: CGPoint(x: 22, y: 22), items: Self.mirrored, axis: .horizontal) == .item("c"))
        let leftward = stride(from: 148, through: 0, by: -4).compactMap {
            SelectionSlide.target(at: CGPoint(x: $0, y: 22), items: Self.mirrored, axis: .horizontal).id
        }
        #expect(Self.changes(leftward) == ["a", "b", "c"])
    }

    @Test func aVerticalRowRunsAlongItsHeight() {
        #expect(SelectionSlide.target(at: CGPoint(x: 22, y: 74), items: Self.column, axis: .vertical) == .item("b"))
        #expect(SelectionSlide.target(at: CGPoint(x: 22, y: 160), items: Self.column, axis: .vertical) == .outside)
        // Across a vertical row is sideways.
        #expect(SelectionSlide.target(at: CGPoint(x: 44 + 45, y: 74), items: Self.column, axis: .vertical) == .cancelled)
        #expect(SelectionSlide.target(at: CGPoint(x: 44 + 44, y: 74), items: Self.column, axis: .vertical) == .item("b"))
        #expect(SelectionSlide.hasStarted(translation: CGSize(width: 0, height: 10), axis: .vertical))
        #expect(!SelectionSlide.hasStarted(translation: CGSize(width: 30, height: 9), axis: .vertical))
    }

    @Test func moreThanTheCancelDistanceAwayCancelsAndComingBackResumes() {
        // The row's edges are y 0 and 44; up to 44 points beyond either still slides.
        #expect(SelectionSlide.target(at: CGPoint(x: 74, y: 44 + 44), items: Self.row, axis: .horizontal) == .item("b"))
        #expect(SelectionSlide.target(at: CGPoint(x: 74, y: -44), items: Self.row, axis: .horizontal) == .item("b"))
        #expect(SelectionSlide.target(at: CGPoint(x: 74, y: 44 + 44.5), items: Self.row, axis: .horizontal) == .cancelled)
        #expect(SelectionSlide.target(at: CGPoint(x: 74, y: -45), items: Self.row, axis: .horizontal) == .cancelled)
        #expect(SelectionSlide.target(at: CGPoint(x: 74, y: -45), items: Self.row, axis: .horizontal).id == nil)
        #expect(SelectionSlide.target(at: CGPoint(x: 74, y: 30), items: Self.row, axis: .horizontal) == .item("b"))
        // Cancelled wins over beyond the ends.
        #expect(SelectionSlide.target(at: CGPoint(x: -20, y: 100), items: Self.row, axis: .horizontal) == .cancelled)
    }

    @Test func theSlideStartsAfterTenPointsAlongTheRowOnly() {
        #expect(!SelectionSlide.hasStarted(translation: CGSize(width: 9.9, height: 0), axis: .horizontal))
        #expect(SelectionSlide.hasStarted(translation: CGSize(width: 10, height: 0), axis: .horizontal))
        #expect(SelectionSlide.hasStarted(translation: CGSize(width: -10, height: 0), axis: .horizontal))
        // Movement across the row doesn't count.
        #expect(!SelectionSlide.hasStarted(translation: CGSize(width: 5, height: 40), axis: .horizontal))
    }

    @Test func aSlideStartsOnlyOnAnItem() {
        #expect(SelectionSlide.item(containing: CGPoint(x: 60, y: 10), in: Self.row) == "b")
        #expect(SelectionSlide.item(containing: CGPoint(x: 48, y: 10), in: Self.row) == nil)
        #expect(SelectionSlide.item(containing: CGPoint(x: 60, y: 50), in: Self.row) == nil)
        #expect(SelectionSlide.item(containing: CGPoint(x: 0, y: 0), in: [Item(id: "empty", frame: .zero)]) == nil)
    }

    @Test func noItemsNothingUnderTheFinger() {
        #expect(SelectionSlide.target(at: .zero, items: [Item](), axis: .horizontal) == .outside)
        #expect(SelectionSlide.target(at: .zero, items: [Item(id: "empty", frame: .zero)], axis: .horizontal) == .outside)
    }

    @Test func hiddenItemsAreCutToTheVisibleRow() {
        let viewport = CGRect(x: 20, y: 0, width: 100, height: 44)
        let visible = SelectionSlide.visible(Self.row + [Item(id: "d", frame: CGRect(x: 156, y: 0, width: 44, height: 44))], in: viewport)
        #expect(visible.map(\.id) == ["a", "b", "c"])
        #expect(visible[0].frame == CGRect(x: 20, y: 0, width: 24, height: 44))
        #expect(visible[2].frame == CGRect(x: 104, y: 0, width: 16, height: 44))
        // A hidden item is never under the finger; past the visible end, nothing is.
        #expect(SelectionSlide.target(at: CGPoint(x: 130, y: 22), items: visible, axis: .horizontal) == .outside)
    }

    @Test func theEdgeZonesMoveTheRowOnlyTowardHiddenItems() {
        // The visible row is 100 points from x 20: "a" is cut at the left, "c" at the right.
        let viewport = CGRect(x: 20, y: 0, width: 100, height: 44)
        #expect(SelectionSlide.edge(at: CGPoint(x: 64, y: 22), viewport: viewport, items: Self.row, axis: .horizontal) == .minimum)
        #expect(SelectionSlide.edge(at: CGPoint(x: 65, y: 22), viewport: viewport, items: Self.row, axis: .horizontal) == nil)
        #expect(SelectionSlide.edge(at: CGPoint(x: 76, y: 22), viewport: viewport, items: Self.row, axis: .horizontal) == .maximum)
        #expect(SelectionSlide.edge(at: CGPoint(x: 75, y: 22), viewport: viewport, items: Self.row, axis: .horizontal) == nil)
        // Nothing beyond an end: no movement toward it, even in its zone.
        let whole = CGRect(x: 0, y: 0, width: 148, height: 44)
        #expect(SelectionSlide.edge(at: CGPoint(x: 2, y: 22), viewport: whole, items: Self.row, axis: .horizontal) == nil)
        #expect(SelectionSlide.edge(at: CGPoint(x: 146, y: 22), viewport: whole, items: Self.row, axis: .horizontal) == nil)
        // Half a point past an end is rounding, not a hidden item.
        let rounded = CGRect(x: 0.4, y: 0, width: 147.2, height: 44)
        #expect(SelectionSlide.edge(at: CGPoint(x: 2, y: 22), viewport: rounded, items: Self.row, axis: .horizontal) == nil)
        #expect(SelectionSlide.edge(at: CGPoint(x: 146, y: 22), viewport: rounded, items: Self.row, axis: .horizontal) == nil)
        // Along a vertical row.
        let tall = CGRect(x: 0, y: 20, width: 44, height: 100)
        #expect(SelectionSlide.edge(at: CGPoint(x: 22, y: 110), viewport: tall, items: Self.column, axis: .vertical) == .maximum)
    }

    @Test func theScrollingRowStaysBetweenItsEnds() {
        let lengths = ScrollLengths(offset: 0, content: 500, visible: 360)
        #expect(lengths.clamped(-20) == 0)
        #expect(lengths.clamped(70) == 70)
        #expect(lengths.clamped(400) == 140)
        #expect(ScrollLengths(offset: 0, content: 300, visible: 360).clamped(10) == 0)
    }

    @Test func theTargetNamesItsItem() {
        #expect(SelectionSlide.Target<String>.item("a").id == "a")
        #expect(SelectionSlide.Target<String>.outside.id == nil)
        #expect(SelectionSlide.Target<String>.cancelled.id == nil)
    }

    /// The items in the order the outline reaches them: each change of item once.
    private static func changes(_ ids: [String]) -> [String] {
        ids.reduce(into: [String]()) { result, id in
            if result.last != id { result.append(id) }
        }
    }
}
