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
    /// one moves aside from it. The legend first, as it is the largest; then the histogram and
    /// the readout, top to bottom in the aids panel.
    static let order: [MovableOverlay] = [.falseColorLegend, .histogram, .liveReadout]

    /// The least distance from a moved overlay to the picture's edge, in points: `NopeSpace.s`
    /// (docs/design/release-1.2.md, section 13).
    static let edgeMargin: CGFloat = 12

    /// The least distance between a moved overlay and a control or another overlay, in points:
    /// `NopeSpace.xs`, the gap between the picture's rows (`PictureOverlay`).
    static let gap: CGFloat = 8

    /// How long a touch holds an overlay before it lifts and can be dragged, in seconds, as the
    /// design sets it (docs/design/release-1.2.md, section 13). Long enough that a tap or a
    /// quick swipe on the picture is never a move.
    static let liftDelay: Double = 0.4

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

    /// Where each shown overlay is drawn now. An overlay left where the app puts it is on its
    /// slot; a moved one at its stored place, made to keep the rules; one with no slot, no size
    /// yet, or no free place is left out, as the aids are when there is no room.
    ///
    /// - Parameter inputs: The inputs.
    /// - Returns: The frames, in points, by overlay.
    static func frames(_ inputs: Inputs) -> [MovableOverlay: CGRect] {
        var frames: [MovableOverlay: CGRect] = [:]
        for overlay in order where inputs.shown.contains(overlay) && !isMoved(overlay, inputs) {
            frames[overlay] = inputs.slots[overlay]
        }
        for overlay in order where inputs.shown.contains(overlay) {
            guard let place = inputs.places[overlay, inputs.layout], let size = inputs.sizes[overlay] else { continue }
            let wanted = OverlayPlacement.frame(
                width: Double(size.width), height: Double(size.height), at: place, in: picture(inputs))
            let others = inputs.blocks + frames.values
            frames[overlay] = OverlayPlacement.resolved(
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
    /// the rules, as fractions of the picture.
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
        let resolved = OverlayPlacement.resolved(
            overlayFrame(frame), in: area(inputs), avoiding: obstacles(besides: overlay, frames: frames, inputs), gap: Double(gap))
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

    /// What an overlay may not cover: the camera's rows and controls, and every other overlay
    /// where it is drawn.
    ///
    /// - Parameters:
    ///   - overlay: The overlay being moved.
    ///   - frames: Where every overlay is drawn now.
    ///   - inputs: The inputs.
    /// - Returns: The frames to avoid.
    private static func obstacles(besides overlay: MovableOverlay, frames: [MovableOverlay: CGRect], _ inputs: Inputs)
        -> [OverlayFrame]
    {
        (inputs.blocks + frames.filter { $0.key != overlay }.map(\.value)).map(overlayFrame)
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
