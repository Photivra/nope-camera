import Foundation

// Where a skin's surfaces lie on the camera screen (issue #449), worked out from where the picture
// is and how the controls are arranged. Nothing here moves a control or the picture.

/// Where the main controls are, which decides where the grip is.
enum NopeSkinControls: Equatable, Sendable {
    /// In rows under the picture: an iPhone.
    case below

    /// In a column beside the picture, at the trailing side. The grip starts the margin after the
    /// picture, or at the picture with none.
    case beside(margin: CGFloat)

    /// In a row pinned at the foot of the screen that starts at this place: the largest text sizes.
    case pinned(top: CGFloat)
}

/// The surfaces of the camera's body and the lines where they meet.
struct NopeSkinLayout: Equatable, Sendable {
    /// The space between the picture and the grip beside it where the picture doesn't reach the
    /// grip, as on an iPad, in points. With 7 the shutter stays clear of the plate's
    /// edge; with 14 it had 2.5 points to it (iPad Air 11-inch Simulator, iOS 27.2). More room would
    /// take the metal away beside the picture.
    static let columnMargin: CGFloat = 7

    /// The width of the app's name at the end of an iPhone's format line, in points.
    static let lineMarkWidth: CGFloat = 70

    /// The width of the app's name at the end of the row above a picture beside a column, in points.
    static let columnMarkWidth: CGFloat = 62

    /// The width of the app's name in a free band above or under such a picture, in points.
    static let bandMarkWidth: CGFloat = 88

    /// The least space above and under the app's name in a band, in points.
    static let leastBandMargin: CGFloat = 12

    /// The height a band above a picture beside a column offers the app's name, in points.
    ///
    /// - Parameters:
    ///   - space: The space between the safe area's upper edge and the picture, in points.
    ///   - inset: The safe area's inset above it, in points.
    ///   - holdsStatusBar: Whether the system's time and signal bars are in that inset, above the
    ///     picture, as on an iPad: the name was right beside the signal bars there (13-inch iPad,
    ///     upright, an open gate video; iOS 27.2 Simulator). On an iPhone Duo they are above the
    ///     controls.
    /// - Returns: The height, in points.
    static func bandHeight(space: CGFloat, inset: CGFloat, holdsStatusBar: Bool) -> CGFloat {
        holdsStatusBar ? space : space + inset
    }

    /// The space above and under the app's name in the middle of a band.
    ///
    /// - Parameter height: The band's height, in points.
    /// - Returns: The space, in points, or `nil` where the band is too low for the name.
    static func bandMarkMargin(height: CGFloat) -> CGFloat? {
        let margin = ((height - bandMarkWidth / WordmarkOutline.aspectRatio) / 2).rounded(.down)
        return margin >= leastBandMargin ? margin : nil
    }

    /// The space between the app's name in a band and the grip, in points: as much as the row above
    /// a picture keeps at its end (`NopeSpace.xs`).
    static let bandMarkGripSpace: CGFloat = 8

    /// The space the app's name keeps to the screen's edge where the system's time and signs are beside
    /// it in the band, in points: on the open iPhone Duo, turned. They and the plain area iOS draws
    /// behind them take about 126 points there with the time at 9:41 (measured in a picture of the iOS
    /// 27.2 Simulator). The rest is for a time with one more digit, about 10 points (an estimate), and
    /// the space to the name (``bandMarkGripSpace``).
    static let bandMarkClockSpace: CGFloat = 144

    /// The space after the app's name in a band that is as wide as the picture.
    ///
    /// - Parameters:
    ///   - touchesGrip: Whether the grip starts at the picture's edge, as on an iPhone Duo.
    ///     Elsewhere the plate goes on after the picture (``columnMargin``).
    ///   - spaceBesideClock: The space between the picture and the screen's edge where the system's
    ///     time stands beside the band, in points; `nil` where it doesn't.
    /// - Returns: The space, in points.
    static func bandMarkInset(touchesGrip: Bool, spaceBesideClock: CGFloat?) -> CGFloat {
        let inset = touchesGrip ? bandMarkGripSpace : 0
        guard let spaceBesideClock else { return inset }
        return max(inset, bandMarkClockSpace - spaceBesideClock)
    }

    /// The space after the app's name in an iPhone's status line, in points: the spacing before the line's
    /// pills, which is there without any too (`NopeSpace.xs`). The name keeps it when the iPhone is
    /// turned and the line's content leaves, so it stays in its place.
    static let lineMarkInset: CGFloat = 8

    /// The smallest space beside the picture that shows the plate, in points: less is the rest of a
    /// rounded length.
    static let leastSpace: CGFloat = 1

    /// A line where the plate ends, or where the picture touches the grip.
    struct Join: Equatable, Sendable {
        /// What a line looks like.
        enum Kind: Equatable, Sendable {
            /// The plate's crisp edge: a polished line on the plate and a dark gap toward what it
            /// ends at, which is at the larger coordinate (`true`) or the smaller one.
            case plateEdge(gapIsLast: Bool)

            /// The soft seam where the grip meets the picture, centered on the line.
            case seam
        }

        /// How the line looks.
        let kind: Kind

        /// Its upper or left end.
        let start: CGPoint

        /// Its length.
        let length: CGFloat

        /// Whether it runs from top to bottom.
        let isVertical: Bool

        /// Creates a line.
        ///
        /// - Parameters:
        ///   - kind: How the line looks.
        ///   - start: Its upper or left end.
        ///   - length: Its length.
        ///   - isVertical: Whether it runs from top to bottom.
        init(kind: Kind, start: CGPoint, length: CGFloat, isVertical: Bool) {
            self.kind = kind
            self.start = start
            self.length = length
            self.isVertical = isVertical
        }
    }

    /// The plate's box, along which its light runs.
    let plate: CGRect

    /// The textured area under the main controls.
    let grip: CGRect

    /// The lines, each where two surfaces meet.
    let joins: [Join]

    /// Works out the surfaces.
    ///
    /// - Parameters:
    ///   - size: The screen's size.
    ///   - frame: The picture's whole frame.
    ///   - visible: The part of it that is seen: less while it scrolls out of view.
    ///   - controls: Where the main controls are.
    ///   - isRightToLeft: Whether a column of controls is at the left.
    init(size: CGSize, frame: CGRect, visible: CGRect, controls: NopeSkinControls, isRightToLeft: Bool) {
        let bounds = CGRect(origin: .zero, size: size)
        var joins: [Join] = []
        // The plate's edges around the picture, on each side that isn't cut off and has plate.
        var sides = visible.isEmpty ? [] : CGRectEdge.allSides.filter { edge in
            frame.place(of: edge) == visible.place(of: edge) && bounds.space(at: edge, of: visible) >= Self.leastSpace
        }
        switch controls {
        case .below:
            let top = min(max(visible.maxY, 0), size.height)
            grip = CGRect(x: 0, y: top, width: size.width, height: size.height - top)
            sides.removeAll { $0 == .maxYEdge }
            let hasPlateBeside = sides.contains(.minXEdge) || sides.contains(.maxXEdge)
            plate = CGRect(x: 0, y: 0, width: size.width, height: hasPlateBeside ? size.height : max(visible.minY, 0))
            joins.append(Join(kind: .seam, start: CGPoint(x: 0, y: top), length: size.width, isVertical: false))
        case .beside(let margin):
            plate = bounds
            let picture = isRightToLeft ? visible.minX : visible.maxX
            let start = isRightToLeft ? max(picture - margin, 0) : min(picture + margin, size.width)
            grip = CGRect(
                x: isRightToLeft ? 0 : start, y: 0, width: isRightToLeft ? start : size.width - start, height: size.height)
            if margin == 0 { sides.removeAll { $0 == (isRightToLeft ? .minXEdge : .maxXEdge) } }
            joins.append(
                Join(
                    kind: margin == 0 ? .seam : .plateEdge(gapIsLast: !isRightToLeft), start: CGPoint(x: start, y: 0),
                    length: size.height, isVertical: true))
        case .pinned(let top):
            plate = bounds
            let top = min(max(top, 0), size.height)
            grip = CGRect(x: 0, y: top, width: size.width, height: size.height - top)
            joins.append(Join(kind: .plateEdge(gapIsLast: true), start: CGPoint(x: 0, y: top), length: size.width, isVertical: false))
        }
        self.joins = sides.map { edge in
            let isVertical = edge == .minXEdge || edge == .maxXEdge
            return Join(
                kind: .plateEdge(gapIsLast: edge == .minXEdge || edge == .minYEdge),
                start: CGPoint(x: edge == .maxXEdge ? visible.maxX : visible.minX, y: edge == .maxYEdge ? visible.maxY : visible.minY),
                length: isVertical ? visible.height : visible.width, isVertical: isVertical)
        } + joins
    }

    /// The two ends of a light that runs across a box at an angle, as far apart as the box is long
    /// in that direction, so its first and last places lie on the box's corners.
    ///
    /// - Parameters:
    ///   - box: The box.
    ///   - degrees: The direction, clockwise from up: 90 runs to the right.
    /// - Returns: Where the light starts and ends.
    static func lightEnds(across box: CGRect, degrees: Double) -> (start: CGPoint, end: CGPoint) {
        let angle = degrees * .pi / 180
        let direction = CGPoint(x: sin(angle), y: -cos(angle))
        let half = (abs(box.width * direction.x) + abs(box.height * direction.y)) / 2
        return (
            CGPoint(x: box.midX - direction.x * half, y: box.midY - direction.y * half),
            CGPoint(x: box.midX + direction.x * half, y: box.midY + direction.y * half)
        )
    }
}

extension CGRectEdge {
    /// The four sides: top, left, right and bottom.
    fileprivate static let allSides: [CGRectEdge] = [.minYEdge, .minXEdge, .maxXEdge, .maxYEdge]
}

extension CGRect {
    /// Where a side lies.
    ///
    /// - Parameter edge: The side.
    /// - Returns: Its x for a left or right side, its y for an upper or lower one.
    fileprivate func place(of edge: CGRectEdge) -> CGFloat {
        switch edge {
        case .minXEdge: minX
        case .minYEdge: minY
        case .maxXEdge: maxX
        case .maxYEdge: maxY
        }
    }

    /// The space between a side of this rectangle and the same side of one in it.
    ///
    /// - Parameters:
    ///   - edge: The side.
    ///   - inner: The rectangle in it.
    /// - Returns: The space, below zero where the inner one reaches out.
    fileprivate func space(at edge: CGRectEdge, of inner: CGRect) -> CGFloat {
        let space = inner.place(of: edge) - place(of: edge)
        return edge == .minXEdge || edge == .minYEdge ? space : -space
    }
}
