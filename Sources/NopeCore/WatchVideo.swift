import Foundation

/// What the next recording is, for the watch's ready line and button (issue #22).
///
/// Stability: stable since 1.3.
public struct WatchVideoReady: Equatable, Codable, Sendable {
    /// Whether it will have sound. Say "no sound" when `false`, except for a time-lapse, which
    /// never has any.
    public let recordsSound: Bool

    /// Whether it is a time-lapse. The button then says so.
    public let isTimeLapse: Bool

    /// Describes the next recording.
    ///
    /// - Parameters:
    ///   - recordsSound: Whether it will have sound.
    ///   - isTimeLapse: Whether it is a time-lapse.
    public init(recordsSound: Bool, isTimeLapse: Bool) {
        self.recordsSound = recordsSound
        self.isTimeLapse = isTimeLapse
    }
}

/// The recording in progress, for the watch's red screen (issue #22).
///
/// Stability: stable since 1.3.
public struct WatchRecording: Equatable, Codable, Sendable {
    /// Whether it is written to an external drive. Show "Drive" under the time.
    public let isOnDrive: Bool

    /// Whether the phone is in Night Mode. Draw the screen red on black, not on a red background.
    public let isNightMode: Bool

    /// Describes the recording.
    ///
    /// - Parameters:
    ///   - isOnDrive: Whether it is written to an external drive.
    ///   - isNightMode: Whether the phone is in Night Mode.
    public init(isOnDrive: Bool, isNightMode: Bool) {
        self.isOnDrive = isOnDrive
        self.isNightMode = isNightMode
    }
}

/// The phone's summary of a saved recording. Only its length and whether it is signed, never
/// image data or metadata.
///
/// Stability: stable since 1.3.
public struct WatchVideoSummary: Equatable, Codable, Sendable {
    /// How long it is, in seconds.
    public let seconds: Double

    /// Whether it is signed.
    public let isSigned: Bool

    /// Creates a summary.
    ///
    /// - Parameters:
    ///   - seconds: How long the recording is, in seconds.
    ///   - isSigned: Whether it is signed.
    public init(seconds: Double, isSigned: Bool) {
        self.seconds = seconds
        self.isSigned = isSigned
    }
}

extension WatchRecordingHaptics {
    /// The haptic of a change, or `nil` when haptics or that change's are off.
    ///
    /// - Parameter event: The change, such as ``started``.
    /// - Returns: The pattern to play, or `nil`.
    func pattern(for event: KeyPath<Self, Event>) -> Pattern? {
        isOn && self[keyPath: event].isOn ? self[keyPath: event].pattern : nil
    }
}

/// What the watch hears when a recording changes: its result, if it ended, and the haptic.
struct WatchRecordingEvent: Equatable {
    /// How the recording ended, or `nil` when it began.
    let result: WatchResult?

    /// Why a saved recording isn't signed, or `nil`.
    let unsignedReason: SignatureStatus.UnsignedReason?

    /// The haptic, or `nil` when it is off.
    let haptic: WatchRecordingHaptics.Pattern?

    /// The event between two states, or `nil` when the watch hears nothing beyond the status.
    ///
    /// - Parameters:
    ///   - old: The state before.
    ///   - new: The state now.
    ///   - haptics: The person's Watch Haptics.
    init?(from old: RecordingState, to new: RecordingState, haptics: WatchRecordingHaptics) {
        guard old != new else { return nil }
        switch new {
        case .recording:
            result = nil
            unsignedReason = nil
            haptic = haptics.pattern(for: \.started)
        case .saved(let recording) where recording.end != .driveDisconnected:
            result = .savedVideo(WatchVideoSummary(seconds: recording.duration, isSigned: recording.signature == .signed))
            unsignedReason =
                switch recording.signature {
                case .signed: nil
                case .off: .turnedOff
                case .failed: .failed
                }
            haptic = haptics.pattern(for: \.saved)
        case .saved, .failed(_, .some):
            result = .recordingStopped
            unsignedReason = nil
            haptic = haptics.pattern(for: \.failed)
        case .failed(_, nil):
            // A recording the camera itself ended has no reason either, so the state before tells
            // whether anything was recorded.
            switch old {
            case .recording, .stopping, .saving: result = .recordingStopped
            case .idle, .starting, .saved, .failed: result = .notRecorded
            }
            unsignedReason = nil
            haptic = haptics.pattern(for: \.failed)
        case .idle, .starting, .stopping, .saving:
            return nil
        }
    }
}

extension WatchResult {
    /// The result of asking for a recording while the camera can't start one, or `nil` when it can.
    ///
    /// - Parameter status: The camera's status when the request arrived.
    init?(refusingRecording status: WatchStatus) {
        if case .videoReady = status { return nil }
        self = .notRecorded
    }

    /// Whether the result is a recording's end, whose haptic the phone's settings choose
    /// (``PhoneUpdate/haptic``). An interface plays none of its own for it.
    public var endsRecording: Bool {
        switch self {
        case .savedVideo, .recordingStopped: true
        default: false
        }
    }
}
