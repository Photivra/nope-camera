import UIKit

/// The device screen's long side in pixels, for a burst's screen-size previews
/// (`BurstPreviewSize`; docs/design/BURST.md, section 9).
enum ScreenPixelSize {
    /// The long side of the screen of the app's first window scene, from `nativeBounds` (the
    /// screen's pixels in portrait, whatever the window's size or the device's orientation), or
    /// `nil` before a scene is connected.
    @MainActor
    static func longSide() -> Int? {
        let screen = UIApplication.shared.connectedScenes.lazy.compactMap { ($0 as? UIWindowScene)?.screen }.first
        return screen.map { Int(max($0.nativeBounds.width, $0.nativeBounds.height)) }
    }
}
