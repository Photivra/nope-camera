import Foundation
import Testing

@testable import NopeUI

/// Where a skin's surfaces lie on the camera screen (issue #449, `NopeSkinLayout`), for each
/// arrangement of the controls, and the etched wordmark's outline.
struct NopeSkinLayoutTests {
    /// An upright iPhone's screen, in points.
    static let phone = CGSize(width: 402, height: 874)

    /// An iPad's screen on its side, in points.
    static let pad = CGSize(width: 1194, height: 834)

    /// The surfaces for a picture that is seen whole.
    static func layout(
        _ size: CGSize, picture: CGRect, visible: CGRect? = nil, _ controls: NopeSkinControls, isRightToLeft: Bool = false
    ) -> NopeSkinLayout {
        NopeSkinLayout(size: size, frame: picture, visible: visible ?? picture, controls: controls, isRightToLeft: isRightToLeft)
    }

    @Test func aPictureAsWideAsThePhoneHasPlateAboveAndGripBelow() {
        let layout = Self.layout(Self.phone, picture: CGRect(x: 0, y: 106, width: 402, height: 536), .below)
        #expect(layout.plate == CGRect(x: 0, y: 0, width: 402, height: 106))
        #expect(layout.grip == CGRect(x: 0, y: 642, width: 402, height: 232))
        #expect(
            layout.joins == [
                .init(kind: .plateEdge(gapIsLast: true), start: CGPoint(x: 0, y: 106), length: 402, isVertical: false),
                .init(kind: .seam, start: CGPoint(x: 0, y: 642), length: 402, isVertical: false),
            ])
    }

    @Test func aNarrowerPictureHasPlateAtItsSidesToo() {
        let layout = Self.layout(Self.phone, picture: CGRect(x: 12, y: 62, width: 378, height: 672), .below)
        #expect(layout.plate == CGRect(origin: .zero, size: Self.phone))
        #expect(layout.grip.minY == 734)
        #expect(layout.joins.map(\.isVertical) == [false, true, true, false])
        #expect(layout.joins[1].start == CGPoint(x: 12, y: 62))
        #expect(layout.joins[1].kind == .plateEdge(gapIsLast: true))
        #expect(layout.joins[2].start == CGPoint(x: 390, y: 62))
        #expect(layout.joins[2].kind == .plateEdge(gapIsLast: false))
    }

    @Test func aPictureFromTheTopEdgeHasNoPlateAbove() {
        let layout = Self.layout(Self.phone, picture: CGRect(x: 0, y: 0, width: 402, height: 715), .below)
        #expect(layout.plate.height == 0)
        #expect(layout.joins.map(\.kind) == [.seam])
    }

    @Test(arguments: [false, true])
    func anIPadsColumnKeepsAMarginFromThePicture(isRightToLeft: Bool) {
        let picture = CGRect(x: isRightToLeft ? 130 : 24, y: 36, width: 1040, height: 780)
        let layout = Self.layout(Self.pad, picture: picture, .beside(margin: NopeSkinLayout.columnMargin), isRightToLeft: isRightToLeft)
        #expect(layout.plate == CGRect(origin: .zero, size: Self.pad))
        #expect(layout.grip == CGRect(x: isRightToLeft ? 0 : 1071, y: 0, width: 123, height: 834))
        #expect(layout.joins.count == 5)
        #expect(
            layout.joins.last
                == .init(
                    kind: .plateEdge(gapIsLast: !isRightToLeft), start: CGPoint(x: isRightToLeft ? 123 : 1071, y: 0), length: 834,
                    isVertical: true))
    }

    @Test(arguments: [false, true])
    func aFoldingIPhonesColumnTouchesThePicture(isRightToLeft: Bool) {
        let size = CGSize(width: 382, height: 644)
        let picture = CGRect(x: isRightToLeft ? 68 : 0, y: 66, width: 314, height: 420)
        let layout = Self.layout(size, picture: picture, .beside(margin: 0), isRightToLeft: isRightToLeft)
        #expect(layout.grip == CGRect(x: isRightToLeft ? 0 : 314, y: 0, width: 68, height: 644))
        // The plate above and under the picture, and the seam from top to bottom.
        #expect(layout.joins.map(\.isVertical) == [false, false, true])
        #expect(layout.joins.last?.kind == .seam)
    }

    @Test func aScrolledPictureHasNoEdgeWhereItIsCutOff() {
        let picture = CGRect(x: 60, y: 20, width: 280, height: 300)
        let layout = Self.layout(
            Self.phone, picture: picture, visible: CGRect(x: 60, y: 62, width: 280, height: 258), .pinned(top: 760))
        #expect(layout.grip == CGRect(x: 0, y: 760, width: 402, height: 114))
        #expect(layout.joins.map(\.isVertical) == [true, true, false, false])
        #expect(layout.joins[0].length == 258)
        #expect(layout.joins[2].start.y == 320)
        #expect(layout.joins[3].start == CGPoint(x: 0, y: 760))
    }

    @Test func aPictureOutOfViewHasNoEdges() {
        let picture = CGRect(x: 60, y: -400, width: 280, height: 300)
        let layout = Self.layout(Self.phone, picture: picture, visible: .zero, .pinned(top: 760))
        #expect(layout.joins.count == 1)
    }

    @Test func lightRunsFromCornerToCorner() {
        let box = CGRect(x: 10, y: 20, width: 100, height: 40)
        let right = NopeSkinLayout.lightEnds(across: box, degrees: 90)
        #expect(abs(right.start.x - 10) < 0.001 && abs(right.end.x - 110) < 0.001 && abs(right.start.y - 40) < 0.001)
        let down = NopeSkinLayout.lightEnds(across: box, degrees: 180)
        #expect(abs(down.start.y - 20) < 0.001 && abs(down.end.y - 60) < 0.001)
        let slanted = NopeSkinLayout.lightEnds(across: box, degrees: 100)
        #expect(slanted.start.y < slanted.end.y && slanted.end.x - slanted.start.x > 95)
    }

    @Test func aLowBandHasNoMark() {
        // The name is 26.96 points high at 88 points.
        #expect(NopeSkinLayout.bandMarkMargin(height: 100) == 36)
        #expect(NopeSkinLayout.bandMarkMargin(height: 51) == 12)
        #expect(NopeSkinLayout.bandMarkMargin(height: 50) == nil)
        #expect(NopeSkinLayout.bandMarkMargin(height: 0) == nil)
    }

    @Test func theStatusBarsRowIsNotPartOfTheBand() {
        // An iPhone Duo's band reaches to the screen's edge; an iPad's starts under the time.
        #expect(NopeSkinLayout.bandHeight(space: 24, inset: 32, holdsStatusBar: false) == 56)
        #expect(NopeSkinLayout.bandHeight(space: 24, inset: 32, holdsStatusBar: true) == 24)
    }

    @Test func aMarkInABandStaysClearOfTheGrip() {
        #expect(NopeSkinLayout.bandMarkInset(touchesGrip: true, spaceBesideClock: nil) == NopeSpace.xs)
        // The plate goes on for the column's margin after the picture.
        #expect(NopeSkinLayout.bandMarkInset(touchesGrip: false, spaceBesideClock: nil) == 0)
    }

    @Test func aMarkInABandStaysClearOfTheClockBesideIt() {
        // The open iPhone Duo, turned, in Photo: 585 of 669 points, and the clock reaches over the picture.
        #expect(NopeSkinLayout.bandMarkInset(touchesGrip: true, spaceBesideClock: 84) == 60)
        // A 16:9 video ends before the clock.
        #expect(NopeSkinLayout.bandMarkInset(touchesGrip: true, spaceBesideClock: 199) == NopeSpace.xs)
    }

    @Test func theLinesMarkKeepsThePillsSpacing() {
        #expect(NopeSkinLayout.lineMarkInset == NopeSpace.xs)
    }

    @Test func theWordmarkIsReadWhole() {
        let steps = WordmarkOutline.steps
        // Seven outlines: the letters with their openings, and the period.
        #expect(steps.filter { if case .move = $0 { true } else { false } }.count == 7)
        #expect(steps.filter { $0 == .close }.count == 7)
        #expect(steps.first == .move(CGPoint(x: 300, y: 485)))
        #expect(WordmarkOutline.steps(of: "M1 2L3 4H5V6Q7 8 9 10Z") == [
            .move(CGPoint(x: 1, y: 2)), .line(CGPoint(x: 3, y: 4)), .line(CGPoint(x: 5, y: 4)), .line(CGPoint(x: 5, y: 6)),
            .curve(CGPoint(x: 9, y: 10), control: CGPoint(x: 7, y: 8)), .close,
        ])
        for case .line(let point) in steps {
            #expect(CGRect(origin: .zero, size: WordmarkOutline.box).insetBy(dx: -1, dy: -1).contains(point))
        }
    }
}
