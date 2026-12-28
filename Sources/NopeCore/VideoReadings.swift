import Foundation

/// What a live frame holds, so what the histogram, zebras and false color measure
/// (docs/plans/1.3.0.md, decision V19).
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
    /// - Returns: The angle in degrees, or `nil` when the time isn't a number above 0, as before the
    ///   camera has reported an exposure.
    public static func degrees(exposureDuration: Double, frameRate: VideoFrameRate) -> Double? {
        let angle = exposureDuration * frameRate.framesPerSecond * 360
        guard exposureDuration > 0, angle.isFinite else { return nil }
        return angle
    }

    /// Half a turn, in degrees: the angle of a film camera's usual shutter, open for half of each
    /// frame (<https://www.videomaker.com/how-to/shooting/camera-settings/what-is-shutter-angle-and-why-is-it-important/>).
    public static let halfTurn = 180.0

    /// The exposure time that has an angle at a frame rate: 180° at 24 frames a second is 1/48 s. The
    /// reverse of ``degrees(exposureDuration:frameRate:)``.
    ///
    /// - Parameters:
    ///   - degrees: The angle, in degrees.
    ///   - frameRate: The frame rate, in frames per second.
    /// - Returns: The exposure time in seconds, or `nil` when the angle isn't a number above 0. The
    ///   camera's own limits aren't applied.
    public static func exposureDuration(degrees: Double, frameRate: VideoFrameRate) -> Double? {
        guard degrees > 0, degrees.isFinite else { return nil }
        return degrees / (frameRate.framesPerSecond * 360)
    }
}

extension CameraModel {
    /// What the live histogram measures now, for its caption.
    ///
    /// ProRes RAW counts as the preview: which signal iOS delivers beside it isn't known until
    /// device check VS1, so nothing more is claimed.
    public var histogramSignal: HistogramSignal {
        video.isOn ? video.plan?.format.liveSignal ?? .preview : .preview
    }

    /// The size of what the camera records now, or `nil` in Photo and before the camera is ready.
    /// What is drawn on the video's picture is fitted to it (``FrameGuideGeometry``).
    public var videoDimensions: PhotoDimensions? {
        video.isOn ? video.plan?.option.dimensions : nil
    }

    /// Whether false color's bands are approximate for what the camera records now, for its legend:
    /// in Log, whose bands are worked out from the log curve
    /// (docs/design/release-1.3.md, section 4a), and in ProRes RAW, whose live frames
    /// aren't the RAW values.
    public var falseColorIsApproximate: Bool {
        guard video.isOn, let format = video.plan?.format else { return false }
        return format.picture != .standard
    }

    /// The shutter angle of the exposure in use, in degrees, for an interface to show beside the
    /// shutter's value: the person's shutter speed, or the camera's while it is on Auto, at the
    /// recording's frame rate (``ShutterAngle``). It is worked out whatever
    /// ``VideoSettings/showsShutterAngle`` says: an interface shows it only while that is on.
    ///
    /// `nil` in Photo, with nothing to record, on a lens whose shutter can't be set, and before the
    /// camera's first reading.
    public var shutterAngle: Double? {
        guard video.isOn, let plan = video.plan, manual.availability(of: .shutter).isAdjustable, let duration = manual.value(of: .shutter)
        else { return nil }
        return ShutterAngle.degrees(exposureDuration: duration, frameRate: plan.frameRate)
    }
}

extension VideoPlan {
    /// The exposure time that is 180° at the camera's frame rate, in seconds, or `nil` in a time-lapse,
    /// whose frames follow the interval.
    var matchingShutter: Double? {
        timeLapse == nil ? ShutterAngle.exposureDuration(degrees: ShutterAngle.halfTurn, frameRate: frameRate) : nil
    }
}

extension VideoFormat {
    /// What the live frames hold while the camera records this format (an assumption until device
    /// check VS1).
    public var liveSignal: HistogramSignal {
        logCurve == nil ? .preview : .log
    }
}
