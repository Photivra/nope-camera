import AVFoundation
@_spi(NopeInternals) import NopeCore

/// The data rate asked of the encoder, apart from the movie output so it can be tested.
enum VideoEncoding {
    /// The compression settings that raise a recording's data rate.
    ///
    /// They hold the rate alone: the movie output fills in every setting left out
    /// (<https://developer.apple.com/documentation/avfoundation/avcapturemoviefileoutput/setoutputsettings(_:for:)>).
    ///
    /// - Parameters:
    ///   - bitsPerSecond: The rate asked for, or `nil` to leave it to iOS.
    ///   - system: The output settings iOS chose.
    /// - Returns: The settings for `AVVideoCompressionPropertiesKey`, or `nil` when iOS's own rate is
    ///   to be used: none is asked for, or iOS already uses as much.
    static func compression(bitsPerSecond: Int?, system: [String: Any]) -> [String: Any]? {
        guard let bitsPerSecond else { return nil }
        let own = (system[AVVideoCompressionPropertiesKey] as? [String: Any])?[AVVideoAverageBitRateKey] as? NSNumber
        if let own, own.intValue >= bitsPerSecond { return nil }
        return [AVVideoAverageBitRateKey: bitsPerSecond]
    }

    /// The settings of an HEVC encoder for frames the app writes itself.
    ///
    /// The system may have none for the camera's Log formats: the movie output refuses HEVC there. The
    /// app then names the codec, the size and the frame rate, and the encoder fills in the rest. The
    /// color isn't set, so that the encoder takes it from the frames.
    ///
    /// - Parameters:
    ///   - recommended: The system's settings for the camera's format, or `nil` when it has none.
    ///   - dimensions: The size of the camera's frames.
    ///   - frameRate: The frames the camera gives each second.
    /// - Returns: The system's settings where there are any.
    static func hevcSettings(_ recommended: [String: Any]?, dimensions: PhotoDimensions, frameRate: VideoFrameRate) -> [String: Any] {
        recommended ?? [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: dimensions.width, AVVideoHeightKey: dimensions.height,
            AVVideoCompressionPropertiesKey: [AVVideoExpectedSourceFrameRateKey: frameRate.countedFrames],
        ]
    }

    /// Settings with which the encoder keeps the frames in order.
    ///
    /// Reordering makes it hold frames back until later ones arrive. Frames the app didn't draw are the
    /// camera's own buffers, of which there are only a few: held back, the next ones are dropped
    /// (`AVCaptureVideoDataOutput.h`, `captureOutput:didDropSampleBuffer:fromConnection:`).
    ///
    /// - Parameter settings: The settings.
    /// - Returns: The same, without reordering.
    static func withoutReordering(_ settings: [String: Any]) -> [String: Any] {
        var settings = settings
        var compression = settings[AVVideoCompressionPropertiesKey] as? [String: Any] ?? [:]
        compression[AVVideoAllowFrameReorderingKey] = false
        settings[AVVideoCompressionPropertiesKey] = compression
        return settings
    }
}
