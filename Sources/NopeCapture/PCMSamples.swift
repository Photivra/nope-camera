import Foundation

/// How uncompressed sound lies in memory, as plain values from the system's stream description.
struct PCMLayout: Equatable, Sendable {
    /// How one sample is written.
    enum Sample: Equatable, Sendable {
        /// A signed whole number of 16 bits.
        case int16
        /// A signed whole number of 32 bits.
        case int32
        /// A floating point number of 32 bits, where 1 is full scale.
        case float32

        /// The size of one sample, in bytes.
        var byteCount: Int { self == .int16 ? 2 : 4 }
    }

    /// How one sample is written.
    let sample: Sample
    /// The number of channels.
    let channelCount: Int
    /// Whether the channels' samples take turns, rather than each channel following the one before.
    let isInterleaved: Bool

    /// Describes a layout.
    ///
    /// - Parameters:
    ///   - bitsPerChannel: The size of a sample, in bits.
    ///   - isFloat: Whether samples are floating point numbers.
    ///   - channelCount: The number of channels.
    ///   - isInterleaved: Whether the channels' samples take turns.
    /// - Returns: `nil` for a layout the meter can't read: it then shows nothing rather than a
    ///   wrong level.
    init?(bitsPerChannel: Int, isFloat: Bool, channelCount: Int, isInterleaved: Bool) {
        switch (bitsPerChannel, isFloat) {
        case (16, false): sample = .int16
        case (32, false): sample = .int32
        case (32, true): sample = .float32
        default: return nil
        }
        guard channelCount > 0 else { return nil }
        self.channelCount = channelCount
        self.isInterleaved = isInterleaved
    }
}

/// The loudest sample of each channel in one buffer of sound. Nothing else of the sound is kept.
struct SoundPeaks: Equatable, Sendable {
    /// The sample size at which sound is cut off: the largest 16-bit sample.
    static let fullScale = 32767.0 / 32768.0

    /// Each channel's largest distance from 0, where 1 is full scale.
    let magnitudes: [Double]

    /// Whether any sample reached full scale.
    var isClipping: Bool { magnitudes.contains { $0 >= Self.fullScale } }

    /// Measures every sample of a buffer.
    ///
    /// - Parameters:
    ///   - data: The buffer's bytes, in this device's byte order (little-endian). An incomplete
    ///     last frame is left out.
    ///   - layout: How the samples lie in it.
    /// - Returns: `nil` when the buffer holds no complete frame.
    init?(_ data: Data, layout: PCMLayout) {
        let bytes = [UInt8](data)
        let size = layout.sample.byteCount
        let frames = bytes.count / (size * layout.channelCount)
        guard frames > 0 else { return nil }
        let step = layout.isInterleaved ? size * layout.channelCount : size
        magnitudes = (0..<layout.channelCount).map { channel in
            var offset = channel * (layout.isInterleaved ? size : size * frames)
            var loudest = 0.0
            for _ in 0..<frames {
                loudest = max(loudest, Self.magnitude(bytes, at: offset, layout.sample))
                offset += step
            }
            return loudest
        }
    }

    /// The size of one sample.
    ///
    /// - Parameters:
    ///   - bytes: The buffer.
    ///   - offset: Where the sample starts.
    ///   - sample: How it is written.
    /// - Returns: Its distance from 0, where 1 is full scale; 0 for a value that isn't a number.
    private static func magnitude(_ bytes: [UInt8], at offset: Int, _ sample: PCMLayout.Sample) -> Double {
        let low = UInt16(bytes[offset]) | UInt16(bytes[offset + 1]) << 8
        if sample == .int16 { return abs(Double(Int16(bitPattern: low))) / 32768 }
        let high = UInt32(bytes[offset + 2]) << 16 | UInt32(bytes[offset + 3]) << 24
        let word = UInt32(low) | high
        if sample == .int32 { return abs(Double(Int32(bitPattern: word))) / 2_147_483_648 }
        let value = Double(Float(bitPattern: word))
        return value.isNaN ? 0 : abs(value)
    }
}
