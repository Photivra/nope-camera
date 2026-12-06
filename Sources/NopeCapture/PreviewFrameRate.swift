import Foundation
import NopeCore

/// The camera's frame durations for a `PreviewRate` (plan 3.56, part 6), as plain values, so
/// ``SystemCaptureHardware`` only applies them.
///
/// The lower rate is set with `AVCaptureDevice.activeVideoMinFrameDuration`, "the reciprocal of
/// its active maximum frame rate", to a value inside one of the active format's
/// `videoSupportedFrameRateRanges` (any other value "throws an NSInvalidArgumentException"). The
/// full rate is `kCMTimeInvalid`, which returns it "to its default value for the given
/// activeFormat" (`AVCaptureDevice.h`). The camera's longest frame duration
/// (`activeVideoMaxFrameDuration`), which bounds auto exposure, is never changed.
enum PreviewFrameRate {
    /// How many times longer a frame lasts at the lower rate: half the format's default rate, so
    /// 30 frames a second become 15. A tool setting, provisional: device check 28 (plan,
    /// section 7) measures the power saved and may change it.
    static let reductionFactor = 2.0

    /// The rate the hardware applies: the asked-for rate, except that it stays full while the
    /// camera reports that it is adjusting exposure or focus, which is how the camera says that
    /// something in the picture moved or changed (`AVCaptureDevice.isAdjustingExposure`, "whether
    /// the camera exposure is stable or is being automatically adjusted", and
    /// `isAdjustingFocus`).
    ///
    /// It also stays full while the photo output has zero shutter lag on. With it, a photo can be
    /// a frame from just before the press (`AVCapturePhotoOutput.isZeroShutterLagEnabled`), so a
    /// frame exposed at the lower rate could become the photo, and a longer frame duration lets
    /// auto exposure choose a longer shutter. Going back to the full rate at the request doesn't
    /// change a frame already taken. Until device check 28 shows that a photo taken at the lower
    /// rate has the same shutter and ISO as one at the full rate with zero shutter lag on, the
    /// lower rate isn't used then: never a silent change to a photo (plan 1.1.0, 3.56, part 6).
    ///
    /// - Parameters:
    ///   - requested: The rate the model asked for (`PreviewRateBackend.setPreviewRate(_:)`).
    ///   - isAdjusting: Whether the camera is adjusting exposure or focus now.
    ///   - zeroShutterLagOn: Whether the photo output has zero shutter lag on.
    /// - Returns: The rate to apply.
    static func applied(_ requested: PreviewRate, isAdjusting: Bool, zeroShutterLagOn: Bool) -> PreviewRate {
        isAdjusting || zeroShutterLagOn ? .full : requested
    }

    /// The shortest frame duration to set for a rate, in seconds.
    ///
    /// - Parameters:
    ///   - rate: The rate to apply.
    ///   - defaultMinimum: The format's default `activeVideoMinFrameDuration`, in seconds.
    ///   - currentMaximum: The camera's `activeVideoMaxFrameDuration`, in seconds; the shortest
    ///     duration may not be longer than it.
    ///   - supportedRanges: The active format's `videoSupportedFrameRateRanges`, each as its
    ///     shortest to longest frame duration, in seconds.
    /// - Returns: `nil` for the format's default (`kCMTimeInvalid`): for `PreviewRate.full`, and
    ///   for `PreviewRate.reduced` when no supported, longer duration exists. Otherwise the
    ///   duration ``reductionFactor`` times the default, shortened to fit the longest frame
    ///   duration and the supported ranges.
    static func minimumFrameDuration(
        for rate: PreviewRate, defaultMinimum: Double, currentMaximum: Double, supportedRanges: [ClosedRange<Double>]
    ) -> Double? {
        guard rate == .reduced else { return nil }
        let target = min(defaultMinimum * reductionFactor, currentMaximum)
        let candidates = supportedRanges.compactMap { range -> Double? in
            guard range.lowerBound <= target else { return nil }
            return min(range.upperBound, target)
        }
        guard let longest = candidates.max(), longest > defaultMinimum else { return nil }
        return longest
    }
}

/// The hardware call behind ``AVFoundationCaptureBackend``'s viewfinder rate. A separate protocol
/// from ``CaptureHardware``, so a fake without it needs nothing extra.
///
/// ``SystemCaptureHardware`` implements it and is verified on a device.
protocol PreviewRateHardware: Sendable {
    /// Asks for a viewfinder rate; the hardware applies it as ``PreviewFrameRate`` decides.
    ///
    /// - Parameter rate: The rate.
    func setPreviewRate(_ rate: PreviewRate) async
}

extension AVFoundationCaptureBackend: PreviewRateBackend {
    /// Asks the hardware for a viewfinder rate. Does nothing with hardware that can't change it.
    ///
    /// - Parameter rate: The rate `PreviewRateRule` gave.
    public func setPreviewRate(_ rate: PreviewRate) async {
        await previewRateHardware?.setPreviewRate(rate)
    }
}
