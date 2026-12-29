import Foundation

// Sizes of Video's row beside the sound meter (issue #425; the maintainer's decision of 2026-12-29).
// App logic under the coverage gate (App/NopeUI/Logic/).

/// The row along the picture's lower edge on an iPhone held sideways in Video, with the sound meter and
/// the format line's size, frame rate, time left and other values (`SidewaysVideoBottomRow`).
enum SidewaysVideoRow {
    /// How far the line's target reaches past its pill above and below, in points: 8, so a pill of 28
    /// points has a target of 44. Below, it is the space the picture's rows keep from the picture's edge
    /// (`PictureOverlay`), so the target ends at the edge and the pill stays level with the meter.
    static let targetReach: CGFloat = (NopeSize.minTarget - NopeSize.pill) / 2
}
