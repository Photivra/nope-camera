import AVFoundation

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
}
