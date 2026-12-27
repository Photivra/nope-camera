import Foundation
import NopeCore

/// Where the camera draws the overlays a person can move (issue #259; docs/design/release-1.2.md,
/// section 13), in the picture's own upright space: the overlays left where the app puts them
/// are drawn on their places in the aids row, and each moved one at its stored place, kept off
/// the camera's rows, the other overlays and the picture's edges by `OverlayPlacement`.
///
/// Points here are measured from the leading edge. The frames SwiftUI resolves from anchors and
/// the drags it measures are measured from the left in right-to-left too, while `position`
/// is measured from the leading edge, so ``leading(_:width:isRightToLeft:)`` and
/// ``leading(_:isRightToLeft:)`` turn the first two into leading space.
enum MovableOverlayFrames {
    /// The order in which moved overlays are placed: an earlier one keeps its place, and a later
    /// one moves aside from it. The legend first, as it is the largest; then the histogram, the
    /// waveform, the vectorscope and the readout, top to bottom in the aids panel.
    static let order: [MovableOverlay] = [.falseColorLegend, .histogram, .waveform, .vectorscope, .liveReadout]

    /// The least distance from a moved overlay to the picture's edge, in points: `NopeSpace.s`
    /// (docs/design/release-1.2.md, section 13).
    static let edgeMargin: CGFloat = 12

    /// The least distance between a moved overlay and a control or another overlay, in points:
    /// `NopeSpace.xs`, the gap between the picture's rows (`PictureOverlay`).
    static let gap: CGFloat = 8

    /// How far a finger moves on an overlay before it is dragged, in points: `DragGesture`'s own
    /// default, so a tap whose finger slips a little is never a move.
    static let dragStart: CGFloat = 10

    /// What the camera knows about the overlays at one moment, in the picture's upright space.
    struct Inputs {
        /// The picture's space the overlays share, in points; the rows' bounds less the rows'
        /// padding are inside it.
        let bounds: CGRect

        /// How far inside `bounds` the picture's edge lies: the padding the rows already have,
        /// which counts towards ``MovableOverlayFrames/edgeMargin``.
        let padding: CGFloat

        /// The overlays that are on and have something to show now.
        let shown: Set<MovableOverlay>

        /// Each shown overlay's own size, in points, where measured.
        let sizes: [MovableOverlay: CGSize]

        /// The places in the aids row of the overlays left where the app puts them, in points.
        /// An overlay that isn't moved and has no slot was left out for want of room.
        let slots: [MovableOverlay: CGRect]

        /// The frames of the camera's rows and controls over the picture that a moved overlay
        /// may not cover, in points: the status and notices, the middle's content, the bottom
        /// stack and the zebra line.
        let blocks: [CGRect]

        /// The stored places, in the current layout.
        let places: OverlayPlaces

        /// The current layout.
        let layout: OverlayLayout

        /// Creates the inputs.
        ///
        /// - Parameters:
        ///   - bounds: The picture's space the overlays share, in points.
        ///   - padding: How far inside `bounds` the picture's edge lies, in points.
        ///   - shown: The overlays that are on and have something to show now.
        ///   - sizes: Each shown overlay's own size, in points, where measured.
        ///   - slots: The places in the aids row of the overlays left where the app puts them, in
        ///     points.
        ///   - blocks: The frames a moved overlay may not cover, in points.
        ///   - places: The stored places, in the current layout.
        ///   - layout: The current layout.
        init(
            bounds: CGRect, padding: CGFloat, shown: Set<MovableOverlay>, sizes: [MovableOverlay: CGSize],
            slots: [MovableOverlay: CGRect], blocks: [CGRect], places: OverlayPlaces, layout: OverlayLayout
        ) {
            self.bounds = bounds
            self.padding = padding
            self.shown = shown
            self.sizes = sizes
            self.slots = slots
            self.blocks = blocks
            self.places = places
            self.layout = layout
        }
    }

    /// The picture as `OverlayPlacement` sees it: the bounds the overlays share.
    ///
    /// - Parameter inputs: The inputs.
    /// - Returns: The picture's frame.
    static func picture(_ inputs: Inputs) -> OverlayFrame {
        overlayFrame(inputs.bounds)
    }

    /// Where a moved overlay may be: the bounds less the margin the rows' padding doesn't give.
    ///
    /// - Parameter inputs: The inputs.
    /// - Returns: The area.
    static func area(_ inputs: Inputs) -> OverlayFrame {
        overlayFrame(inputs.bounds).grown(by: -max(edgeMargin - inputs.padding, 0))
    }

    /// Whether an overlay was moved in the current layout.
    ///
    /// - Parameters:
    ///   - overlay: The overlay.
    ///   - inputs: The inputs.
    /// - Returns: `true` when it has a stored place.
    static func isMoved(_ overlay: MovableOverlay, _ inputs: Inputs) -> Bool {
        inputs.places[overlay, inputs.layout] != nil
    }

    /// Where each shown overlay is drawn now. A moved overlay is at its stored place, made to
    /// keep the rules, and one left where the app puts it is on its slot, or at the nearest free
    /// place when a moved one is there: the overlay the person placed stays put, and the others
    /// make way. One with no slot, no size yet, or no free place is left out, as the aids are
    /// when there is no room.
    ///
    /// Moved overlays are placed one at a time: an earlier one keeps its place, and a later one
    /// moves aside from it. ``order`` is tried first; when it leaves one out, the other orders
    /// are tried, then the same orders with the slots kept and the moved overlays making way,
    /// and the first that shows the most is used. With the three stored at the
    /// middle of the upright iPhone's leading edge, ``order`` put the histogram above the legend
    /// and left the readout no room; legend, readout, histogram fits all three
    /// (`MoveOverlaysUITests`).
    ///
    /// - Parameter inputs: The inputs.
    /// - Returns: The frames, in points, by overlay.
    static func frames(_ inputs: Inputs) -> [MovableOverlay: CGRect] {
        var slotted: [MovableOverlay: CGRect] = [:]
        for overlay in order where inputs.shown.contains(overlay) && !isMoved(overlay, inputs) {
            slotted[overlay] = inputs.slots[overlay]
        }
        let moved = order.compactMap { overlay -> Moved? in
            guard inputs.shown.contains(overlay), let place = inputs.places[overlay, inputs.layout],
                let size = inputs.sizes[overlay]
            else { return nil }
            return Moved(overlay: overlay, place: place, size: size)
        }
        guard !moved.isEmpty else { return slotted }
        var best: [MovableOverlay: CGRect] = [:]
        for slotsMakeWay in [true, false] {
            for candidate in orders(of: moved) where best.count < slotted.count + moved.count {
                let frames =
                    slotsMakeWay
                    ? makingWay(slotted, for: placed(candidate, onto: [:], inputs), inputs)
                    : placed(candidate, onto: slotted, inputs)
                if frames.count > best.count {
                    best = frames
                }
            }
        }
        return best
    }

    /// The overlays on their slots added to moved ones already placed: each on its slot where
    /// that is clear of the moved ones, and otherwise at the free place nearest to it, or left out
    /// when there is none.
    ///
    /// - Parameters:
    ///   - slotted: The slots of the overlays left where the app puts them.
    ///   - moved: The frames of the moved overlays.
    ///   - inputs: The inputs.
    /// - Returns: The frames, in points, by overlay.
    private static func makingWay(
        _ slotted: [MovableOverlay: CGRect], for moved: [MovableOverlay: CGRect], _ inputs: Inputs
    ) -> [MovableOverlay: CGRect] {
        let kept = moved.values.map { overlayFrame($0).grown(by: Double(gap)) }
        var frames = moved
        var covered: [(overlay: MovableOverlay, slot: CGRect)] = []
        for overlay in order {
            guard let slot = slotted[overlay] else { continue }
            if kept.contains(where: { $0.overlaps(overlayFrame(slot)) }) {
                covered.append((overlay, slot))
            } else {
                frames[overlay] = slot
            }
        }
        for (overlay, slot) in covered {
            let others = inputs.blocks + order.compactMap { frames[$0] }
            frames[overlay] = OverlayPlacement.resolved(
                overlayFrame(slot), in: area(inputs), avoiding: others.map(overlayFrame), gap: Double(gap)
            ).map(cgRect)
        }
        return frames
    }

    /// A moved overlay with a size: what placing it needs.
    struct Moved {
        /// The overlay.
        let overlay: MovableOverlay
        /// Its stored place in the current layout.
        let place: OverlayPlace
        /// Its own size, in points.
        let size: CGSize

        /// Creates a moved overlay with what placing it needs.
        ///
        /// - Parameters:
        ///   - overlay: The overlay.
        ///   - place: Its stored place in the current layout.
        ///   - size: Its own size, in points.
        init(overlay: MovableOverlay, place: OverlayPlace, size: CGSize) {
            self.overlay = overlay
            self.place = place
            self.size = size
        }
    }

    /// Every order of some items, the given one first.
    ///
    /// - Parameter items: The items.
    /// - Returns: The orders.
    static func orders<Item>(of items: [Item]) -> [[Item]] {
        guard let first = items.first else { return [[]] }
        let rest = orders(of: Array(items.dropFirst()))
        return (0...rest[0].count).flatMap { index in
            rest.map { order in
                var order = order
                order.insert(first, at: index)
                return order
            }
        }
    }

    /// The frames with moved overlays placed one at a time, each at its stored place made to
    /// keep the rules, or left out when there is no free place.
    ///
    /// - Parameters:
    ///   - moved: The moved overlays with a size, in the order they are placed.
    ///   - slotted: The frames of the overlays on their slots.
    ///   - inputs: The inputs.
    /// - Returns: The frames, in points, by overlay.
    private static func placed(
        _ moved: [Moved], onto slotted: [MovableOverlay: CGRect], _ inputs: Inputs
    ) -> [MovableOverlay: CGRect] {
        var frames = slotted
        for item in moved {
            let wanted = OverlayPlacement.frame(
                width: Double(item.size.width), height: Double(item.size.height), at: item.place, in: picture(inputs))
            // In ``order``, not the dictionary's order, so the same inputs give the same frames.
            let others = inputs.blocks + order.compactMap { frames[$0] }
            frames[item.overlay] = OverlayPlacement.resolved(
                wanted, in: area(inputs), avoiding: others.map(overlayFrame), gap: Double(gap)
            ).map(cgRect)
        }
        return frames
    }

    /// Where an overlay is drawn while it is dragged: its frame moved by the drag, kept inside
    /// the picture (docs/design/release-1.2.md, section 13: "The overlay never leaves the picture
    /// while dragged"). It may pass over controls until it is dropped.
    ///
    /// - Parameters:
    ///   - frame: Where it was when the drag began, in points.
    ///   - translation: How far the drag has moved, in points.
    ///   - inputs: The inputs.
    /// - Returns: The frame, in points.
    static func dragged(_ frame: CGRect, by translation: CGSize, _ inputs: Inputs) -> CGRect {
        cgRect(OverlayPlacement.clamped(overlayFrame(frame.offsetBy(dx: translation.width, dy: translation.height)), in: area(inputs)))
    }

    /// The place to store when a dragged overlay is dropped: where it was released, made to keep
    /// the rules, as fractions of the picture. An overlay still where the app puts it is not in
    /// the way: it makes way for this one (``frames(_:)``).
    ///
    /// - Parameters:
    ///   - overlay: The overlay.
    ///   - frame: Where it was released, in points.
    ///   - frames: Where every overlay is drawn now (``frames(_:)``).
    ///   - inputs: The inputs.
    /// - Returns: The place, or `nil` when there is no free place, so it stays where it was.
    static func dropped(
        _ overlay: MovableOverlay, at frame: CGRect, frames: [MovableOverlay: CGRect], _ inputs: Inputs
    ) -> OverlayPlace? {
        let others = frames.filter { $0.key != overlay && isMoved($0.key, inputs) }.map(\.value)
        let resolved = OverlayPlacement.resolved(
            overlayFrame(frame), in: area(inputs), avoiding: (inputs.blocks + others).map(overlayFrame), gap: Double(gap))
        return resolved.flatMap { OverlayPlacement.place(of: $0, in: picture(inputs)) }
    }

    /// The place to store after one of the Move actions: a tenth of the picture in the step's
    /// direction, or further to pass what is in the way.
    ///
    /// - Parameters:
    ///   - overlay: The overlay.
    ///   - step: The direction.
    ///   - frames: Where every overlay is drawn now (``frames(_:)``).
    ///   - inputs: The inputs.
    /// - Returns: The place, or `nil` when it can't move that way or isn't drawn.
    static func stepped(
        _ overlay: MovableOverlay, _ step: OverlayStep, frames: [MovableOverlay: CGRect], _ inputs: Inputs
    ) -> OverlayPlace? {
        guard let frame = frames[overlay] else { return nil }
        let moved = OverlayPlacement.stepped(
            overlayFrame(frame), step, picture: picture(inputs), area: area(inputs),
            avoiding: obstacles(besides: overlay, frames: frames, inputs), gap: Double(gap))
        return moved.flatMap { OverlayPlacement.place(of: $0, in: picture(inputs)) }
    }

    /// What a step may not end on: the camera's rows and controls, and every other overlay where
    /// it is drawn. One still where the app puts it makes way (``frames(_:)``), so only its own
    /// frame counts, without the gap: the top row's slots start at the picture's edge, a few
    /// points above where a moved overlay may be, and with the gap a step along that row would
    /// always end on the row below.
    ///
    /// - Parameters:
    ///   - overlay: The overlay being moved.
    ///   - frames: Where every overlay is drawn now.
    ///   - inputs: The inputs.
    /// - Returns: The frames to avoid.
    private static func obstacles(besides overlay: MovableOverlay, frames: [MovableOverlay: CGRect], _ inputs: Inputs)
        -> [OverlayFrame]
    {
        inputs.blocks.map(overlayFrame)
            + frames.filter { $0.key != overlay }.map { other, frame in
                isMoved(other, inputs) ? overlayFrame(frame) : overlayFrame(frame).grown(by: -Double(gap))
            }
    }

    /// A frame measured from the left, in leading space: the same frame in a left-to-right
    /// layout, mirrored across the width in a right-to-left one.
    ///
    /// - Parameters:
    ///   - rect: The frame, measured from the left, in points.
    ///   - width: The width of the space, in points.
    ///   - isRightToLeft: Whether the layout is right to left.
    /// - Returns: The frame, measured from the leading edge.
    static func leading(_ rect: CGRect, width: CGFloat, isRightToLeft: Bool) -> CGRect {
        guard isRightToLeft else { return rect }
        return CGRect(x: width - rect.maxX, y: rect.minY, width: rect.width, height: rect.height)
    }

    /// A drag measured from the left, in leading space: toward the leading edge is negative.
    ///
    /// - Parameters:
    ///   - translation: How far the drag moved, measured from the left, in points.
    ///   - isRightToLeft: Whether the layout is right to left.
    /// - Returns: How far it moved in leading space.
    static func leading(_ translation: CGSize, isRightToLeft: Bool) -> CGSize {
        isRightToLeft ? CGSize(width: -translation.width, height: translation.height) : translation
    }

    /// A Core Graphics rectangle as an `OverlayFrame`.
    ///
    /// - Parameter rect: The rectangle.
    /// - Returns: The frame.
    static func overlayFrame(_ rect: CGRect) -> OverlayFrame {
        OverlayFrame(x: Double(rect.minX), y: Double(rect.minY), width: Double(rect.width), height: Double(rect.height))
    }

    /// An `OverlayFrame` as a Core Graphics rectangle.
    ///
    /// - Parameter frame: The frame.
    /// - Returns: The rectangle.
    static func cgRect(_ frame: OverlayFrame) -> CGRect {
        CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height)
    }
}
