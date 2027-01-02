import Foundation

/// How many frames a video has each second: a whole number, or one of broadcast television's rates, a
/// whole number divided by 1.001 (23.98, 29.97 and 59.94).
///
/// Stability: stable since 1.3.
///
/// The broadcast rates are kept as exact fractions (24000/1001, 30000/1001 and 60000/1001; SMPTE ST
/// 12-1), so nothing worked out from them drifts. A whole rate can be written as a number:
///
/// ```swift
/// settings.frameRate = 24
/// settings.frameRate = .fps23_98
/// ```
public struct VideoFrameRate: Hashable, Sendable {
    /// The frames a timecode counts in each second: the rate itself, or for a broadcast rate the whole
    /// number above it, such as 30 for 29.97. From 1 to 1,000.
    public let countedFrames: Int

    /// Whether the rate is ``countedFrames`` divided by 1.001.
    public let isBroadcast: Bool

    /// 24000/1001 frames a second.
    public static let fps23_98 = VideoFrameRate(countedFrames: 24, isBroadcast: true)
    /// 30000/1001 frames a second.
    public static let fps29_97 = VideoFrameRate(countedFrames: 30, isBroadcast: true)
    /// 60000/1001 frames a second.
    public static let fps59_94 = VideoFrameRate(countedFrames: 60, isBroadcast: true)

    /// The broadcast rates, rising. There are no others.
    public static let broadcastRates = [fps23_98, fps29_97, fps59_94]

    /// The most frames a second a rate can have, far above any camera's: stored data can hold any
    /// number, and one with more can't be counted in a movie's time.
    private static let fastest = 1000

    /// Creates a rate of a whole number of frames a second.
    ///
    /// - Parameter framesPerSecond: The frames in each second; less than 1 counts as 1, and more than
    ///   1,000 as 1,000.
    public init(_ framesPerSecond: Int) {
        self.init(countedFrames: min(max(framesPerSecond, 1), Self.fastest), isBroadcast: false)
    }

    /// Creates a rate from its parts.
    ///
    /// - Parameters:
    ///   - countedFrames: See ``countedFrames``.
    ///   - isBroadcast: See ``isBroadcast``.
    private init(countedFrames: Int, isBroadcast: Bool) {
        self.countedFrames = countedFrames
        self.isBroadcast = isBroadcast
    }

    /// The units of time in a second (``unitsPerFrame``): 24,000 for 23.98, and the rate for a whole one.
    public var unitsPerSecond: Int { isBroadcast ? countedFrames * 1000 : countedFrames }

    /// How long one frame lasts, in units of time (``unitsPerSecond``): 1,001 for a broadcast rate, and 1
    /// for a whole one. The two are a movie frame's exact duration.
    public var unitsPerFrame: Int { isBroadcast ? 1001 : 1 }

    /// The frames in each second, such as 29.97002997 for 29.97.
    public var framesPerSecond: Double { Double(unitsPerSecond) / Double(unitsPerFrame) }

    /// Whether a timecode at this rate leaves frame numbers out, so that it stays with the clock: at
    /// 29.97 and 59.94. SMPTE ST 12-1 defines no such count for 23.98.
    public var usesDropFrameTimecode: Bool { isBroadcast && countedFrames.isMultiple(of: 30) }
}

extension VideoFrameRate: Comparable {
    /// Whether one rate has fewer frames a second than another.
    ///
    /// - Parameters:
    ///   - left: A rate.
    ///   - right: Another rate.
    /// - Returns: `true` when `left` is the slower.
    public static func < (left: VideoFrameRate, right: VideoFrameRate) -> Bool {
        left.framesPerSecond < right.framesPerSecond
    }
}

extension VideoFrameRate: ExpressibleByIntegerLiteral {
    /// Creates a whole rate from a number in code (``init(_:)``).
    ///
    /// - Parameter value: The frames in each second.
    public init(integerLiteral value: Int) {
        self.init(value)
    }
}

extension VideoFrameRate: CustomStringConvertible {
    /// The rate as it is usually written, in every language alike: `30`, or `29.97`. An interface
    /// formats ``framesPerSecond`` for the person's language instead.
    public var description: String {
        guard isBroadcast else { return "\(countedFrames)" }
        let hundredths = Int((framesPerSecond * 100).rounded())
        return "\(hundredths / 100).\(hundredths % 100)"
    }
}

extension VideoFrameRate: Codable {
    /// Reads a stored rate: a whole number, as every version has stored it, or a broadcast rate's name
    /// (``description``).
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: A decoding error for anything else, which settings read as their base value.
    public init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let whole = try? value.decode(Int.self) {
            self.init(whole)
            return
        }
        let name = try value.decode(String.self)
        guard let rate = Self.broadcastRates.first(where: { $0.description == name }) else {
            throw DecodingError.dataCorruptedError(in: value, debugDescription: "an unknown frame rate")
        }
        self = rate
    }

    /// Stores the rate: a whole one as a number, a broadcast rate as its name.
    ///
    /// - Parameter encoder: The encoder.
    /// - Throws: The encoder's error.
    public func encode(to encoder: any Encoder) throws {
        var value = encoder.singleValueContainer()
        if isBroadcast { try value.encode(description) } else { try value.encode(countedFrames) }
    }
}
