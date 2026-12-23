import Foundation

/// What the live histogram measures (docs/plans/1.3.0.md, decision V19).
///
/// Stability: stable since 1.3.
public enum HistogramSignal: Equatable, Sendable, CaseIterable {
    /// The live preview, which the device has processed: a photo, and standard video.
    case preview
    /// The Log signal as it is recorded, whatever look the viewfinder shows it through.
    case log
}

/// An exposure time as a shutter angle, the way film cameras state it: the part of a frame's time
/// the picture is exposed for, as degrees of a full turn.
///
/// Stability: stable since 1.3.
public enum ShutterAngle {
    /// The angle of an exposure time at a frame rate: the time × the rate × 360. 1/60 s at 30 frames
    /// a second is 180°.
    ///
    /// - Parameters:
    ///   - exposureDuration: The exposure time, in seconds.
    ///   - frameRate: The frame rate, in frames per second.
    /// - Returns: The angle in degrees, or `nil` when either isn't a number above 0, as before the
    ///   camera has reported an exposure.
    public static func degrees(exposureDuration: Double, frameRate: Int) -> Double? {
        let angle = exposureDuration * Double(frameRate) * 360
        guard exposureDuration > 0, frameRate > 0, angle.isFinite else { return nil }
        return angle
    }
}

extension CameraModel {
    /// What the live histogram measures now, for its caption.
    ///
    /// ProRes RAW counts as the preview: which signal iOS delivers beside it isn't known until
    /// device check VS1, so nothing more is claimed.
    public var histogramSignal: HistogramSignal {
        video.isOn && video.plan?.format.logCurve != nil ? .log : .preview
    }
}
