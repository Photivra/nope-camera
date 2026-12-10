import SwiftUI

/// Where the comparison's divider slider draws its thumb, and how a drag in a touch band
/// around the thumb moves the divider (issue #234; docs/design/release-1.1-final.md, 27).
///
/// The bands give the system slider's thumb a 44 by 44 point target without changing how the
/// slider looks. A drag that starts in a band moves the divider by the drag's distance over the
/// thumb's travel, from where it was at touch down, so the divider never jumps.
enum DividerThumbGeometry {
    /// The width of the system slider's thumb at the default control size, in points: 111
    /// pixels at 3x in a screenshot of the comparison's divider slider at Phone (the thumb at the
    /// leading end, from the slider's leading edge), iPhone 18 Pro Simulator, iOS 27.2,
    /// 2026-12-09. The same width was measured at This App Only and at Split, left to right and
    /// right to left.
    static let thumbWidth: CGFloat = 37

    /// How far the thumb's center moves from one end of the slider to the other: the slider's
    /// width less the thumb's.
    ///
    /// - Parameter sliderWidth: The slider's width, in points.
    /// - Returns: The travel, in points; never less than 1, so a drag can't divide by zero.
    static func thumbTravel(sliderWidth: CGFloat) -> CGFloat {
        max(sliderWidth - thumbWidth, 1)
    }

    /// The thumb's center, measured from the slider's leading edge.
    ///
    /// - Parameters:
    ///   - split: The divider's place, from 0 to 1.
    ///   - sliderWidth: The slider's width, in points.
    /// - Returns: The distance from the leading edge, in points.
    static func thumbCenter(split: Double, sliderWidth: CGFloat) -> CGFloat {
        thumbWidth / 2 + CGFloat(split) * thumbTravel(sliderWidth: sliderWidth)
    }

    /// The divider's place after a drag that started in a band.
    ///
    /// - Parameters:
    ///   - start: The divider's place at touch down, from 0 to 1.
    ///   - movement: The drag's horizontal movement on the screen, in points, positive to the
    ///     right.
    ///   - sliderWidth: The slider's width, in points.
    ///   - isMirrored: Whether the slider is drawn right to left, so its value grows to the left.
    /// - Returns: The new place, which the caller keeps between 0 and 1.
    static func split(from start: Double, movement: CGFloat, sliderWidth: CGFloat, isMirrored: Bool) -> Double {
        let towardTheEnd = isMirrored ? -movement : movement
        return start + Double(towardTheEnd / thumbTravel(sliderWidth: sliderWidth))
    }
}
