import Foundation

/// The sizes of a burst's previews for the Last Photo viewer (issue #104; plan 1.1.0, 3.56,
/// part 4; owner's decision of 2026-12-05; docs/design/BURST.md, section 9).
///
/// Each frame gets a screen-size preview: its longest side is the device screen's long side in
/// pixels (`UIScreen.nativeBounds`, which the app passes in as
/// ``CameraModel/screenPixelSize``), never more than the full preview size. The last frame of
/// the burst then gets a full-size preview, the app's ``ViewerLimits/previewMaximumPixelSize``,
/// as a single photo does. Without a screen size, every frame gets the full size.
@_spi(NopeInternals) public enum BurstPreviewSize {
    /// The longest side of each frame's preview, in pixels.
    ///
    /// - Parameters:
    ///   - screenLongSide: The screen's long side, in pixels, or `nil` when unknown.
    ///   - fullSize: The full preview size, the app's ``ViewerLimits/previewMaximumPixelSize``,
    ///     which the last frame gets.
    /// - Returns: The screen's long side, between 1 and `fullSize`; `fullSize` when unknown.
    public static func frame(screenLongSide: Int?, fullSize: Int) -> Int {
        min(max(screenLongSide ?? fullSize, 1), fullSize)
    }

    /// The memory a preview of a size can take while it is made: its decoded pixels, 4 bytes
    /// each, for a 4:3 picture. The save buffer counts it with each frame
    /// (``SaveBufferPolicy``).
    ///
    /// - Parameter longestSide: The preview's longest side, in pixels.
    /// - Returns: The bytes.
    public static func bytes(longestSide: Int) -> Int {
        longestSide * (longestSide * 3 / 4) * 4
    }
}
