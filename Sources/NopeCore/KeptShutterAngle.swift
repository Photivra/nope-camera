import Foundation

/// Keep Shutter Angle (issue #22): a shutter speed set by hand follows the video's frame rate, so its
/// angle stays what the person chose (``VideoSettings/keepsShutterAngle``).
extension ShutterAngle {
    /// The exposure time that has, at another frame rate, the angle an exposure time has now: 1/60 s
    /// at 30 frames a second becomes 1/120 s at 60, both 180°.
    ///
    /// A time longer than its frame, as one set at another frame rate, or in Photo where
    /// both modes share it, can be, is exposed for the whole frame. It
    /// then lasts at least the whole new frame, and is never made shorter, so the next rate gets it back.
    ///
    /// - Parameters:
    ///   - duration: The exposure time, in seconds.
    ///   - rate: The frame rate it was used at, in frames per second.
    ///   - newRate: The new frame rate, in frames per second.
    /// - Returns: The exposure time, in seconds. The camera's own limits aren't applied.
    static func duration(_ duration: Double, keptFrom rate: VideoFrameRate, to newRate: VideoFrameRate) -> Double {
        let framesExposed = duration * rate.framesPerSecond
        guard framesExposed <= 1 else { return max(duration, 1 / newRate.framesPerSecond) }
        return framesExposed / newRate.framesPerSecond
    }
}

extension ManualControlsModel {
    /// Changes the shutter speed the person set, so that its angle stays the same at the camera's new
    /// frame rate. A shutter on Auto stays the camera's. ``CameraModel`` calls it before it starts the
    /// camera at that rate, and the start applies the settings (``sessionDidStart()``).
    ///
    /// The value isn't cut to the camera's range here: ``value(of:)`` and ``DeviceControls`` do that,
    /// so a rate that can't have the angle doesn't lose it for the next one. A time-lapse takes its
    /// frames by the interval, so its rate changes nothing, before or after it.
    ///
    /// - Parameters:
    ///   - last: What the camera recorded until now.
    ///   - plan: What it will record.
    func keepShutterAngle(from last: VideoPlan, to plan: VideoPlan) {
        guard last.timeLapse == nil, plan.timeLapse == nil, last.frameRate != plan.frameRate, let shutter = settings.shutter
        else { return }
        settings.shutter = ShutterAngle.duration(shutter, keptFrom: last.frameRate, to: plan.frameRate)
    }
}
