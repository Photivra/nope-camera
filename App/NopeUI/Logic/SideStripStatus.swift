import CoreGraphics

/// The height the system's clock takes at the top of a side strip, kept while the controls are hidden, so
/// that the shutter stays where it is when they come back.
///
/// While the controls are hidden the status bar is too, and iOS then lists no area for the clock, so a height
/// reported then isn't the clock's. The one exception is the first height: at a start in clean view the bar
/// is shown for the layout that measures it (`KeptTopInset`), and that height is kept. Without it, the open
/// iPhone Duo held like a book kept the closed one's height, 50 points more, and its shutter was 25 points
/// too low until the controls first showed (iOS 27.2 Simulator, 2026-12-31).
struct SideStripStatus: Equatable {
    /// The height, in points; the closed iPhone Duo's until one is reported.
    private(set) var height = CameraLayout.sideStripStatusHeight(regions: [], width: 0)

    /// Whether a height was reported.
    private var isMeasured = false

    /// Takes a height iOS reported.
    ///
    /// - Parameters:
    ///   - reported: The height, in points (``CameraLayout/sideStripStatusHeight(regions:width:)``).
    ///   - showsControls: Whether the controls are shown, and so the status bar.
    mutating func update(reported: CGFloat, showsControls: Bool) {
        guard showsControls || !isMeasured else { return }
        height = reported
        isMeasured = true
    }
}
