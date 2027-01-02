#if DEBUG
import Foundation
import os

/// Debug-only, for a device check: counts the frames the viewfinder draws through a LUT and how long each
/// takes. It keeps times alone, never a picture. This file belongs to a test build and isn't merged.
@_spi(NopeInternals)
public enum PreviewMeter {
    /// What was counted, in seconds since the device started and in milliseconds.
    public struct Counts: Sendable {
        /// When each frame began to be drawn.
        public var times: [Double] = []
        /// How long the video queue was busy with each frame, in milliseconds.
        public var drawing: [Double] = []
        /// How long the GPU was busy with each frame, in milliseconds.
        public var graphics: [Double] = []
        /// When the screen showed each frame. The Simulator doesn't say.
        public var shown: [Double] = []
        /// Frames the layer had no drawable for.
        public var withoutDrawable = 0
    }

    private static let state = OSAllocatedUnfairLock<Counts?>(initialState: nil)

    /// Starts counting, from nothing.
    public static func start() { state.withLock { $0 = Counts() } }

    /// Changes the counts while it counts, and does nothing otherwise.
    ///
    /// - Parameter change: The change.
    public static func note(_ change: @Sendable (inout Counts) -> Void) {
        state.withLock { if $0 != nil { change(&$0!) } }
    }

    /// Ends counting and hands over what was counted.
    ///
    /// - Returns: The counts.
    public static func take() -> Counts {
        state.withLock {
            defer { $0 = nil }
            return $0 ?? Counts()
        }
    }
}
#endif
