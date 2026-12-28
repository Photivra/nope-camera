import Foundation

// Where Video's values go on an iPhone held sideways (issue #425; the maintainer's decision of
// 2026-12-28). App logic under the coverage gate (App/NopeUI/Logic/).

/// The column of Video's values beside the picture of an iPhone held sideways: the size, the frame
/// rate, the time left and the line's other values, in the black between the lens buttons and the
/// record button, where the format line is while the iPhone is upright. Nothing of them covers the
/// picture. The format, with "Processed", and the LUT's name stay in the status at the picture's top
/// (`VideoFormatStatus`).
///
/// The camera screen stays upright, so the column is the format line's row, turned: its width as
/// the iPhone is held is the row's height and what the rows around it leave free. Its values stack,
/// and their words wrap, because that width holds about nine letters.
enum SidewaysVideoColumn {
    /// Whether Video's values are in the column.
    ///
    /// - Parameters:
    ///   - isVideoOn: Whether the camera is in Video.
    ///   - isSideways: Whether the iPhone is held sideways.
    ///   - isStacked: Whether the camera has the stacked layout, the iPhone's: a window with the control
    ///     column turns as a whole, and its line stays under the picture.
    /// - Returns: `true` for an iPhone in Video held sideways.
    static func isShown(isVideoOn: Bool, isSideways: Bool, isStacked: Bool) -> Bool {
        isVideoOn && isSideways && isStacked
    }

    /// The values as the column shows them: their spaces may break. On the line a value's spaces
    /// don't, so that it stays whole when the line wraps; in the column each value has lines of its
    /// own, and "6 hr, 20 min left" is wider than the column.
    ///
    /// - Parameter values: The format line's values.
    /// - Returns: The same values with ordinary spaces.
    static func values(_ values: [String]) -> [String] {
        values.map { $0.replacing("\u{00A0}", with: " ") }
    }

    /// How far the column may reach past its row on each side, in points: half of the 8 points the
    /// lens buttons above and the shutter below keep from the row (`CameraLayout.lensRowLift(rowGap:)`,
    /// `CameraLayout.shutterRowTopPadding(shutterRowHeight:)`), so 4 points stay clear.
    static let reach: CGFloat = 4

    /// The column's width as the iPhone is held, in points: the format line's row, the gap the spare
    /// height puts above it, and ``reach`` on each side.
    ///
    /// - Parameter rowGap: The gap between the lens row and the format line's row
    ///   (`CameraLayout.rowGap(spareHeight:)`); a negative one counts as none.
    /// - Returns: 52 points on an iPhone without spare height, more on a taller one.
    static func width(rowGap: CGFloat) -> CGFloat {
        NopeSize.driveRow + max(rowGap, 0) + 2 * reach
    }

    /// How far the column's middle lies from its row's middle, towards the lens row, in points: half
    /// the gap, which is all on that side.
    ///
    /// - Parameter rowGap: The gap between the lens row and the format line's row.
    /// - Returns: The distance; 0 without a gap.
    static func lift(rowGap: CGFloat) -> CGFloat {
        max(rowGap, 0) / 2
    }

    /// The most lines one value takes. A longer one, such as "Stabilized: Cinematic Extended
    /// Enhanced" on the smallest iPhone, is drawn smaller first (``leastScale``).
    static let mostLinesPerValue = 4

    /// How small a value's text may be drawn to keep a word whole on its line, as a part of its size:
    /// "Stabilized:" needs about 66 points at 13 and has 52 on the smallest iPhone (estimated from
    /// the letters' widths, not measured in the app).
    static let leastScale: CGFloat = 0.75
}
