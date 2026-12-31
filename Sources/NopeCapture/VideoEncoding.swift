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

    /// The settings of an encoder for the camera's own frames, written by the app as the movie output writes
    /// them: the system's, with a higher data rate where one is asked for.
    ///
    /// - Parameters:
    ///   - recommended: The system's settings for the camera's format and the codec.
    ///   - bitsPerSecond: The rate asked for, or `nil` to leave it to iOS.
    /// - Returns: The writer's settings.
    static func settings(_ recommended: [String: Any], bitsPerSecond: Int?) -> [String: Any] {
        guard let raised = compression(bitsPerSecond: bitsPerSecond, system: recommended) else { return recommended }
        var settings = recommended
        settings[AVVideoCompressionPropertiesKey] =
            (settings[AVVideoCompressionPropertiesKey] as? [String: Any] ?? [:]).merging(raised) { $1 }
        return settings
    }

    /// The settings of an HEVC encoder for frames the app writes itself.
    ///
    /// Where the system has none for the camera's format, the
    /// app names the codec, the size and the frame rate, and the encoder fills in the rest. The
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
}
