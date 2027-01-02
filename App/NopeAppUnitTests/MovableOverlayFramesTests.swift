import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Where the camera draws the overlays a person can move (issue #259; docs/design/release-1.2.md,
/// section 13): slots, stored places, drags, drops and the Move actions, and their words.
@MainActor
struct MovableOverlayFramesTests {
    /// A 400 by 300 point picture, its rows padded 8 points.
    static let bounds = CGRect(x: 0, y: 0, width: 400, height: 300)

    /// The inputs with one change at a time.
    ///
    /// - Parameters:
    ///   - shown: The overlays shown.
    ///   - sizes: Their sizes.
    ///   - slots: Their slots.
    ///   - blocks: The rows and controls.
    ///   - places: The stored places.
    ///   - padding: The rows' padding.
    /// - Returns: The inputs, in the column layout.
    static func inputs(
        shown: Set<MovableOverlay> = Set(MovableOverlay.allCases),
        sizes: [MovableOverlay: CGSize] = [.histogram: CGSize(width: 60, height: 40)],
        slots: [MovableOverlay: CGRect] = [:], blocks: [CGRect] = [], places: OverlayPlaces = OverlayPlaces(),
        padding: CGFloat = 8
    ) -> MovableOverlayFrames.Inputs {
        MovableOverlayFrames.Inputs(
            bounds: bounds, padding: padding, shown: shown, sizes: sizes, slots: slots, blocks: blocks, places: places,
            layout: .column)
    }

    /// Places with one overlay moved, in the column layout.
    static func places(_ overlay: MovableOverlay, x: Double, y: Double) throws -> OverlayPlaces {
        var places = OverlayPlaces()
        let place = try #require(OverlayPlace(x: x, y: y))
        places[overlay, .column] = place
        return places
    }

    @Test func aFrameFromTheLeftIsMirroredIntoLeadingSpaceRightToLeft() {
        let rect = CGRect(x: 300, y: 20, width: 60, height: 40)
        #expect(MovableOverlayFrames.leading(rect, width: 400, isRightToLeft: false) == rect)
        #expect(MovableOverlayFrames.leading(rect, width: 400, isRightToLeft: true) == CGRect(x: 40, y: 20, width: 60, height: 40))
    }

    @Test func aDragTowardTheLeftIsTowardTheTrailingEdgeRightToLeft() {
        let translation = CGSize(width: -30, height: 12)
        #expect(MovableOverlayFrames.leading(translation, isRightToLeft: false) == translation)
        #expect(MovableOverlayFrames.leading(translation, isRightToLeft: true) == CGSize(width: 30, height: 12))
    }

    @Test func theMarginCountsTheRowsPadding() {
        #expect(MovableOverlayFrames.area(Self.inputs()) == OverlayFrame(x: 4, y: 4, width: 392, height: 292))
        #expect(MovableOverlayFrames.area(Self.inputs(padding: 20)) == OverlayFrame(x: 0, y: 0, width: 400, height: 300))
        #expect(MovableOverlayFrames.picture(Self.inputs()) == OverlayFrame(x: 0, y: 0, width: 400, height: 300))
    }

    @Test func anOverlayLeftInPlaceIsOnItsSlot() {
        let slot = CGRect(x: 300, y: 10, width: 90, height: 50)
        let inputs = Self.inputs(shown: [.histogram, .falseColorLegend], slots: [.histogram: slot])
        #expect(!MovableOverlayFrames.isMoved(.histogram, inputs))
        // The legend has no slot: it was left out for want of room. The readout isn't shown.
        #expect(MovableOverlayFrames.frames(inputs) == [.histogram: slot])
    }

    @Test func aMovedOverlayIsAtItsPlaceAndClearOfTheRest() throws {
        let slot = CGRect(x: 160, y: 120, width: 80, height: 60)
        let inputs = Self.inputs(
            shown: [.histogram, .liveReadout], slots: [.liveReadout: slot], places: try Self.places(.histogram, x: 0.25, y: 0.5))
        #expect(MovableOverlayFrames.isMoved(.histogram, inputs))
        let frames = MovableOverlayFrames.frames(inputs)
        #expect(frames[.histogram] == CGRect(x: 70, y: 130, width: 60, height: 40))
        #expect(frames[.liveReadout] == slot)

        // Stored on the readout's slot: it stays where it was put, and the readout moves aside.
        let onSlot = Self.inputs(
            shown: [.histogram, .liveReadout], slots: [.liveReadout: slot], places: try Self.places(.histogram, x: 0.5, y: 0.5))
        let made = MovableOverlayFrames.frames(onSlot)
        let histogram = CGRect(x: 170, y: 130, width: 60, height: 40)
        #expect(made[.histogram] == histogram)
        let readout = try #require(made[.liveReadout])
        #expect(readout.size == slot.size)
        #expect(!readout.intersects(histogram.insetBy(dx: -8, dy: -8)))
    }

    /// The histogram dragged sideways along the top row stays there. Its slot starts at the
    /// picture's edge, 4 points above where a moved overlay may be, so it comes closer than the
    /// gap to the readout below it; it used to drop below the readout.
    @Test func anOverlayDraggedAlongTheTopRowStaysThereAndTheReadoutMakesWay() throws {
        let histogramSlot = CGRect(x: 330, y: 0, width: 60, height: 40)
        let readoutBelow = CGRect(x: 0, y: 48, width: 390, height: 150)
        let shown: Set<MovableOverlay> = [.histogram, .liveReadout]
        let before = Self.inputs(shown: shown, slots: [.histogram: histogramSlot, .liveReadout: readoutBelow])
        let frames = MovableOverlayFrames.frames(before)
        let released = MovableOverlayFrames.dragged(histogramSlot, by: CGSize(width: -200, height: 0), before)
        let dropped = try #require(MovableOverlayFrames.dropped(.histogram, at: released, frames: frames, before))
        let stepped = try #require(MovableOverlayFrames.stepped(.histogram, .leading, frames: frames, before))
        #expect(stepped.y == 24 / 300.0, "a Move action along the row stays in it too")

        // The readout's slot moves up into the row the histogram left.
        var places = OverlayPlaces()
        places[.histogram, .column] = dropped
        let after = MovableOverlayFrames.frames(Self.inputs(
            shown: shown, slots: [.liveReadout: CGRect(x: 0, y: 0, width: 390, height: 150)], places: places))
        let histogram = try #require(after[.histogram])
        #expect(abs(histogram.minX - 130) < 0.001 && abs(histogram.minY - 4) < 0.001)
        let readout = try #require(after[.liveReadout])
        #expect(abs(readout.minY - 52) < 0.001 && readout.height == 150)
    }

    /// With no room for the readout beside the histogram's place, the readout keeps its slot and the
    /// histogram goes to the nearest free place, so both show.
    @Test func whenTheReadoutCannotMakeWayTheMovedOverlayDoes() throws {
        let slot = CGRect(x: 4, y: 4, width: 390, height: 200)
        let frames = MovableOverlayFrames.frames(Self.inputs(
            shown: [.histogram, .liveReadout], slots: [.liveReadout: slot], places: try Self.places(.histogram, x: 0.5, y: 0.4)))
        #expect(frames[.liveReadout] == slot)
        #expect(try #require(frames[.histogram]).minY == 212)
    }

    /// A Move action passes one of the camera's rows, and ends at least the gap past it.
    @Test func aStepPassesACameraRow() throws {
        let inputs = Self.inputs(blocks: [CGRect(x: 0, y: 100, width: 400, height: 50)])
        let frames = [MovableOverlay.histogram: CGRect(x: 170, y: 40, width: 60, height: 40)]
        let down = try #require(MovableOverlayFrames.stepped(.histogram, .down, frames: frames, inputs))
        #expect(abs(down.y - 180 / 300.0) < 0.001)
    }

    /// Dropped on an overlay the person placed, it still goes to the nearest free place.
    @Test func aDropOnAMovedOverlayGoesBesideIt() throws {
        let other = CGRect(x: 160, y: 120, width: 80, height: 60)
        let inputs = Self.inputs(places: try Self.places(.falseColorLegend, x: 0.5, y: 0.5))
        let place = try #require(MovableOverlayFrames.dropped(
            .histogram, at: CGRect(x: 170, y: 90, width: 60, height: 40), frames: [.falseColorLegend: other], inputs))
        #expect(abs(place.y - (112 - 20) / 300.0) < 0.001)
        // Nor does a step end within the gap of it.
        let frames: [MovableOverlay: CGRect] = [
            .falseColorLegend: other, .histogram: CGRect(x: 170, y: 48, width: 60, height: 40),
        ]
        let down = try #require(MovableOverlayFrames.stepped(.histogram, .down, frames: frames, inputs))
        #expect(abs(down.y - 218 / 300.0) < 0.001)
    }

    @Test func aMovedOverlayWithoutASizeOrRoomIsLeftOut() throws {
        let places = try Self.places(.falseColorLegend, x: 0.5, y: 0.5)
        // Not measured yet.
        #expect(MovableOverlayFrames.frames(Self.inputs(places: places))[.falseColorLegend] == nil)
        // No free place.
        let full = Self.inputs(
            sizes: [.falseColorLegend: CGSize(width: 60, height: 40)], blocks: [Self.bounds], places: places)
        #expect(MovableOverlayFrames.frames(full)[.falseColorLegend] == nil)
    }

    @Test func aDraggedOverlayStaysInThePicture() {
        let frame = CGRect(x: 300, y: 10, width: 60, height: 40)
        #expect(
            MovableOverlayFrames.dragged(frame, by: CGSize(width: 200, height: -50), Self.inputs())
                == CGRect(x: 336, y: 4, width: 60, height: 40))
        #expect(
            MovableOverlayFrames.dragged(frame, by: CGSize(width: -100, height: 100), Self.inputs())
                == CGRect(x: 200, y: 110, width: 60, height: 40))
    }

    @Test func aDropStoresTheNearestFreePlace() throws {
        let control = CGRect(x: 100, y: 200, width: 200, height: 60)
        let inputs = Self.inputs(blocks: [control])
        let frames = [MovableOverlay.histogram: CGRect(x: 10, y: 10, width: 60, height: 40)]
        let free = try #require(
            MovableOverlayFrames.dropped(.histogram, at: CGRect(x: 170, y: 40, width: 60, height: 40), frames: frames, inputs))
        #expect(free == OverlayPlace(x: 0.5, y: 0.2))
        // Released on the control: it goes just above it.
        let onControl = try #require(
            MovableOverlayFrames.dropped(.histogram, at: CGRect(x: 170, y: 190, width: 60, height: 40), frames: frames, inputs))
        #expect(onControl.y == (192 - 20) / 300.0)
        // Nowhere free: nothing is stored.
        #expect(
            MovableOverlayFrames.dropped(
                .histogram, at: CGRect(x: 170, y: 40, width: 60, height: 40), frames: frames, Self.inputs(blocks: [Self.bounds]))
                == nil)
    }

    @Test func aMoveActionStepsATenthAndKeepsClearOfTheOthers() throws {
        let frames: [MovableOverlay: CGRect] = [
            .histogram: CGRect(x: 170, y: 40, width: 60, height: 40), .liveReadout: CGRect(x: 170, y: 100, width: 60, height: 40),
        ]
        let inputs = Self.inputs()
        let right = try #require(MovableOverlayFrames.stepped(.histogram, .trailing, frames: frames, inputs))
        #expect(right == OverlayPlace(x: 0.6, y: 0.2))
        // Down, the readout is in the way: it goes past it.
        let down = try #require(MovableOverlayFrames.stepped(.histogram, .down, frames: frames, inputs))
        #expect(down.y == 0.6)
        // Not drawn, or at the edge: nothing.
        #expect(MovableOverlayFrames.stepped(.falseColorLegend, .up, frames: frames, inputs) == nil)
        let atTop = [MovableOverlay.histogram: CGRect(x: 170, y: 4, width: 60, height: 40)]
        #expect(MovableOverlayFrames.stepped(.histogram, .up, frames: atTop, inputs) == nil)
    }

    @Test func framesConvertBothWays() {
        let rect = CGRect(x: 1, y: 2, width: 3, height: 4)
        #expect(MovableOverlayFrames.cgRect(MovableOverlayFrames.overlayFrame(rect)) == rect)
    }

    @Test func theOrderIsTheLegendThenTheAidsFromTheTop() {
        #expect(MovableOverlayFrames.order == [.falseColorLegend, .histogram, .waveform, .vectorscope, .liveReadout])
        #expect(Set(MovableOverlayFrames.order) == Set(MovableOverlay.allCases), "every overlay is placed")
        #expect(MovableOverlayFrames.dragStart == 10)
    }

    @Test func everyOrderIsTriedWithTheGivenOneFirst() {
        let three: [MovableOverlay] = [.falseColorLegend, .histogram, .liveReadout]
        let orders = MovableOverlayFrames.orders(of: three)
        #expect(orders.first == three)
        // All five overlays moved to one place: 120 orders, each tried once.
        #expect(MovableOverlayFrames.orders(of: MovableOverlayFrames.order).count == 120)
        #expect(orders.count == 6)
        #expect(Set(orders.map { $0.map(\.rawValue).joined(separator: ",") }).count == 6)
        #expect(MovableOverlayFrames.orders(of: [Int]()) == [[]])
    }

    /// When no order shows them all, the first order that shows the most is used: in a picture
    /// with room for one, the legend, first in ``MovableOverlayFrames/order``, keeps its place.
    @Test func withRoomForOneTheFirstInTheOrderStays() throws {
        var places = OverlayPlaces()
        let center = try #require(OverlayPlace(x: 0.5, y: 0.5))
        for overlay in MovableOverlay.allCases {
            places[overlay, .column] = center
        }
        let frames = MovableOverlayFrames.frames(Self.inputs(
            sizes: [.falseColorLegend: CGSize(width: 300, height: 200), .histogram: CGSize(width: 300, height: 200),
                    .liveReadout: CGSize(width: 300, height: 200)],
            places: places))
        #expect(Array(frames.keys) == [.falseColorLegend])
    }

    /// The upright iPhone 18 Pro as measured: its picture, rows and the three overlays' sizes.
    /// All three stored at the middle of the leading edge all show. Placed in
    /// ``MovableOverlayFrames/order``, the histogram took the room above the legend and left the
    /// readout none; the next order, legend, readout, histogram, fits all three: the readout above
    /// the legend and the histogram below it.
    @Test func anotherOrderFitsAllThreeUpright() throws {
        var places = OverlayPlaces()
        let middleOfTheLeadingEdge = try #require(OverlayPlace(x: 0, y: 0.5))
        for overlay in MovableOverlay.allCases {
            places[overlay, .stackedUpright] = middleOfTheLeadingEdge
        }
        let inputs = MovableOverlayFrames.Inputs(
            bounds: CGRect(x: 0, y: 0, width: 386, height: 520), padding: 8, shown: Set(MovableOverlay.allCases),
            sizes: [
                .liveReadout: CGSize(width: 294, height: 129.7), .falseColorLegend: CGSize(width: 165, height: 137.3),
                .histogram: CGSize(width: 144, height: 117.7),
            ],
            slots: [:], blocks: [CGRect(x: 0, y: 228, width: 386, height: 0), CGRect(x: 0, y: 464, width: 386, height: 56)],
            places: places, layout: .stackedUpright)
        let frames = MovableOverlayFrames.frames(inputs)
        // The waveform and the vectorscope have no size here: they aren't drawn, as when they are off.
        #expect(Set(frames.keys) == [.falseColorLegend, .histogram, .liveReadout])
        let readout = try #require(frames[.liveReadout])
        let legend = try #require(frames[.falseColorLegend])
        let histogram = try #require(frames[.histogram])
        #expect(readout.maxY <= legend.minY && legend.maxY <= histogram.minY)
    }

    // MARK: - Words

    @Test func eachActionHasItsName() {
        #expect(MovableOverlayText.actionName(.up) == Text("Move Up", bundle: .module))
        #expect(MovableOverlayText.actionName(.down) == Text("Move Down", bundle: .module))
        #expect(MovableOverlayText.actionName(.leading) == Text("Move Leading", bundle: .module))
        #expect(MovableOverlayText.actionName(.trailing) == Text("Move Trailing", bundle: .module))
        #expect(MovableOverlayText.originalPlace == Text("Move to Original Place", bundle: .module))
    }

    @Test func theAnnouncementNamesTheNinth() {
        let names = OverlayRegion.allCases.map(MovableOverlayText.regionName)
        #expect(names == [
            "top leading", "top", "top trailing", "leading", "center", "trailing", "bottom leading", "bottom", "bottom trailing",
        ])
        #expect(MovableOverlayText.moved(to: .topLeading) == "Moved to top leading")
    }
}
