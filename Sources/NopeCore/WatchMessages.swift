import Foundation

/// The messages between the Apple Watch app and the iPhone app (issue #63): commands from the
/// watch, and the camera's status and results from the phone.
///
/// Stability: stable since 1.2.
///
/// Both apps encode and decode them with ``WatchMessageCoding``; the apps' WatchConnectivity
/// adapters only carry the bytes. Only commands and short status cross the link, never image
/// data or metadata (issue #63, "How it talks to the phone").
///
/// The iPhone app answers with ``WatchCommandServer``; the watch app sends through
/// ``WatchRemote``.
public enum WatchCommand: Equatable, Codable, Sendable {
    /// Asks for the camera's status, for example when the watch app opens.
    case requestStatus

    /// Takes one photo with the phone's current settings, after the delay.
    case takePhoto(delay: WatchDelay)

    /// Stops a running self-timer countdown, so no photo or burst is taken.
    case cancelTimer

    /// Starts a burst on the phone, as its own Start Burst does (``DriveIntent/startBurst``):
    /// after the delay, counted down by the phone's self-timer, photos are taken until
    /// ``stopBurst``, the phone's Stop or shutter, or a limit ends it (issue #181). Answered only
    /// while the phone's camera is in Burst (``WatchStatus/burstReady``).
    case startBurst(delay: WatchDelay)

    /// Stops the running burst after the photo being taken, as the phone's Stop does. Every photo
    /// already taken is saved.
    case stopBurst

    /// Starts a recording on the phone, as its record button does, after the delay, counted down
    /// by the phone's self-timer (issue #22). Answered only while the phone's camera is in Video
    /// (``WatchStatus/videoReady(_:)``); it never changes the mode.
    case startRecording(delay: WatchDelay)

    /// Stops the recording, as the phone's record button does. What was recorded is saved.
    case stopRecording
}

/// The delays the watch offers before the photo: none, or the self-timer's 3 and 10 seconds
/// (issue #63, "Scope").
///
/// Stability: stable since 1.2.
public enum WatchDelay: Int, CaseIterable, Codable, Sendable {
    /// No delay: the photo is taken at once.
    case none = 0

    /// Three seconds.
    case threeSeconds = 3

    /// Ten seconds.
    case tenSeconds = 10

    /// The delay, in seconds.
    public var seconds: Int {
        rawValue
    }
}

/// What the phone's camera is doing, as the watch shows it.
///
/// Stability: stable since 1.2.
public enum WatchStatus: Equatable, Codable, Sendable {
    /// The camera is running and a photo can be taken. Show the shutter enabled.
    case ready

    /// The camera is running in Burst and a burst can be started (issue #181). Show Start Burst
    /// enabled.
    case burstReady

    /// The self-timer runs. Show and announce the seconds left, and offer to cancel.
    case countingDown(secondsLeft: Int)

    /// The self-timer runs before a burst the watch started (issue #181). Show and announce the
    /// seconds left, and offer to cancel.
    case countingDownToBurst(secondsLeft: Int)

    /// A burst runs, with the photos the phone has taken so far. Offer Stop. The count is the
    /// phone's; the watch doesn't count.
    case burstRunning(count: Int)

    /// A burst has stopped taking photos and its last ones are being saved, with the photos it
    /// took. Keep Start Burst disabled.
    case burstSaving(count: Int)

    /// A photo or series is being taken or saved. Keep the shutter disabled.
    case busy

    /// The camera is running in Video and a recording can start (issue #22). Show Start Recording,
    /// or Start Time-lapse, enabled.
    case videoReady(WatchVideoReady)

    /// The self-timer runs before a recording. Show and announce the seconds left, and offer to
    /// cancel.
    case countingDownToRecording(secondsLeft: Int)

    /// The camera was asked to record and hasn't confirmed it. Keep Start Recording disabled.
    case startingRecording

    /// The phone records. Show "REC" with the time, which the watch counts from
    /// ``PhoneUpdate/recordingSeconds``, and offer Stop. While ``WatchRecording/isPaused``, show
    /// "PAUSED" and a time that stands still.
    case recording(WatchRecording)

    /// The recording stopped and is being finished, checked and saved. Keep Start Recording
    /// disabled.
    case savingVideo

    /// The camera can't take a photo or record now. Say why, from the problem.
    case unavailable(WatchCameraProblem)
}

/// Why the phone's camera can't take a photo for the watch.
///
/// Stability: stable since 1.2.
public enum WatchCameraProblem: String, Equatable, Codable, Sendable {
    /// Camera access hasn't been asked for yet. Say to open the app on the phone to allow it.
    case needsPermission

    /// Camera access is declined or restricted. Say it can be turned on in the phone's Settings
    /// app.
    case permissionDenied

    /// The phone has no camera the app can use. Say so.
    case noCamera

    /// The camera isn't running: the camera screen isn't open on the phone, the app is in the
    /// background, or the camera is starting, paused or in use elsewhere. Say to open the app on
    /// the phone.
    case notRunning
}

/// How a photo the watch asked for ended. Like ``ShortcutOutcome``, it says only whether photos
/// were saved and signed, never image data or metadata.
///
/// Stability: stable since 1.2.
public enum WatchResult: Equatable, Codable, Sendable {
    /// One photo was saved. Say "Saved and signed", or "Saved, not signed" when `isSigned` is
    /// false.
    case saved(isSigned: Bool)

    /// An exposure bracket was saved, because bracketing is on in the phone's manual controls.
    /// Say "Photos saved and signed", or that not all of them are signed.
    case savedSeveral(allSigned: Bool)

    /// A burst the watch started saved two photos or more (issue #181). Say "Photos saved and
    /// signed", or that not all of them are signed, and show the phone's summary. A burst that
    /// saved one photo is ``saved(isSigned:)``.
    case savedBurst(WatchBurstSummary)

    /// A bracket, burst or focus bracket saved some of its photos and then failed
    /// (``ShortcutOutcome/savedSome(saved:total:)``):
    /// `saved` is how many were saved, `total` how many were planned. Say how many of how many
    /// were saved (string 515) and that the phone shows why the others weren't (string 516), with
    /// the warning mark; say nothing about signing, which the phone's outcome doesn't report for a
    /// part-saved series (docs/design/release-1.1-final.md, section 29). A watch app that doesn't
    /// know this result can't decode the update and shows ``notUnderstood``, which claims nothing.
    case savedSome(saved: Int, total: Int)

    /// The photo was taken but not saved, or couldn't be taken. Say that it wasn't saved and that
    /// the phone shows why.
    case notSaved

    /// The phone stopped waiting for the photo before it was taken and saved (issue #149): it
    /// may still be saved. Say the photo can't be confirmed and to check the phone. Never says
    /// it was saved or that it wasn't.
    case notConfirmed

    /// A burst was asked for, but the phone's camera is no longer in Burst: nothing was started.
    /// Say no photo was taken (string 164); the status line shows the camera ready.
    case notInBurst

    /// The countdown was cancelled, on the watch or on the phone. Say no photo was taken.
    case cancelled

    /// A photo, countdown, burst or series was already in progress. Say so; nothing changed.
    case busy

    /// Nothing was taken because the camera can't take a photo now. Say why.
    case notTaken(WatchCameraProblem)

    /// A recording was saved, whoever started and stopped it. Say "Saved and signed", or "Saved,
    /// not signed", with its length, or that frames are missing (``WatchVideoSummary/missesFrames``).
    case savedVideo(WatchVideoSummary)

    /// A recording failed, or ended because its drive was disconnected. Say that it stopped and to
    /// check the phone, which says what was kept; claim nothing about it.
    case recordingStopped

    /// No recording started: the camera wasn't ready in Video, or couldn't start. Say that nothing
    /// was recorded.
    case notRecorded

    /// The countdown before a recording was cancelled, on the watch or on the phone. Say that
    /// nothing was recorded.
    case recordingCancelled

    /// The other app sent a message this version can't read, because the two apps are different
    /// versions. Say to update the app on both devices.
    case notUnderstood
}

/// The phone's summary of a burst the watch started (issue #181): what its burst card shows, and
/// whether every photo is signed. Only counts and times, never image data or metadata.
///
/// Stability: stable since 1.2.
public struct WatchBurstSummary: Equatable, Codable, Sendable {
    /// The photos saved, each its own photo.
    public let saved: Int

    /// Whether every photo saved is signed.
    public let allSigned: Bool

    /// The time from the first photo to the last, in seconds.
    public let seconds: Double

    /// The photos a second over the whole burst (``BurstResult/rate``), or `nil` under three
    /// photos.
    public let rate: Double?

    /// Whether the phone ended the burst because the watch stayed out of reach for
    /// ``WatchBurstGuard/gracePeriod`` (string 168).
    public let endedByLostLink: Bool

    /// Creates a summary.
    ///
    /// - Parameters:
    ///   - saved: The photos saved.
    ///   - allSigned: Whether every photo saved is signed.
    ///   - seconds: The time from the first photo to the last, in seconds.
    ///   - rate: The photos a second, or `nil`.
    ///   - endedByLostLink: Whether the lost link ended the burst.
    public init(saved: Int, allSigned: Bool, seconds: Double, rate: Double?, endedByLostLink: Bool = false) {
        self.saved = saved
        self.allSigned = allSigned
        self.seconds = seconds
        self.rate = rate
        self.endedByLostLink = endedByLostLink
    }

    /// The summary with a time that can always be shown (``RecordingLength/limited(_:)``): a
    /// summary read from a message holds whatever number the message did.
    var withLimitedTime: WatchBurstSummary {
        WatchBurstSummary(
            saved: saved, allSigned: allSigned, seconds: RecordingLength.limited(seconds), rate: rate,
            endedByLostLink: endedByLostLink)
    }
}

/// What the phone sends the watch: the camera's status, and the result of the watch's last photo
/// request when there is one.
///
/// Stability: stable since 1.2.
///
/// Every reply to a ``WatchCommand`` is one, and the phone also sends one whenever the status
/// changes or a photo ends while the watch app is reachable.
public struct PhoneUpdate: Equatable, Codable, Sendable {
    /// The camera's status.
    public let status: WatchStatus

    /// The result of the last photo the watch asked for, or `nil` when there is no new result.
    public let result: WatchResult?

    /// Why the result's photos aren't all signed, when ``result`` is
    /// ``WatchResult/saved(isSigned:)`` with `false`, ``WatchResult/savedSeveral(allSigned:)``
    /// with `false` or ``WatchResult/savedBurst(_:)`` whose photos aren't all signed; otherwise
    /// `nil`. It is also `nil` from a phone app that doesn't send it.
    ///
    /// Signing is the person's choice and off by default (issue #80), so an interface shows
    /// ``SignatureStatus/UnsignedReason/turnedOff`` as plain status, and any other reason as a
    /// photo that couldn't be signed.
    ///
    /// Optional, so the message stays readable both ways between apps of this protocol version
    /// with and without it (``WatchMessageCoding/version`` is unchanged).
    public let unsignedReason: SignatureStatus.UnsignedReason?

    /// How long the phone had recorded when it sent this, in seconds, while ``status`` is
    /// ``WatchStatus/recording(_:)``; otherwise `nil`. The watch counts on from it, so no message
    /// is sent each second, unless the recording is paused (``WatchRecording/isPaused``).
    public let recordingSeconds: Double?

    /// The haptic the watch plays for this update, from the person's Watch Haptics settings, or
    /// `nil` for none.
    public let haptic: WatchRecordingHaptics.Pattern?

    /// Creates an update.
    ///
    /// - Parameters:
    ///   - status: The camera's status.
    ///   - result: A new result, or `nil`.
    ///   - unsignedReason: Why the result's photos aren't all signed, or `nil` when they are or
    ///     there is no result.
    ///   - recordingSeconds: How long the phone has recorded, in seconds, or `nil` while it
    ///     doesn't record.
    ///   - haptic: The haptic to play, or `nil`.
    public init(
        status: WatchStatus, result: WatchResult? = nil, unsignedReason: SignatureStatus.UnsignedReason? = nil,
        recordingSeconds: Double? = nil, haptic: WatchRecordingHaptics.Pattern? = nil
    ) {
        self.status = status
        self.result = result
        self.unsignedReason = unsignedReason
        self.recordingSeconds = recordingSeconds
        self.haptic = haptic
    }
}

/// Turns ``WatchCommand`` and ``PhoneUpdate`` values into bytes for WatchConnectivity
/// (`WCSession.sendMessageData(_:replyHandler:errorHandler:)`) and back.
///
/// Stability: stable since 1.2.
///
/// Each message is JSON with a protocol version. A message of another version, or one that
/// doesn't decode, throws ``WatchMessageError``, so the receiver can answer
/// ``WatchResult/notUnderstood`` instead of guessing.
public enum WatchMessageCoding {
    /// The protocol version both apps must share. Increase it when a message changes in a way an
    /// older app can't read. Version 2 adds Start Burst and Stop, and the burst's statuses and
    /// summary (issue #181); a phone and a watch of versions 1 and 2 say to update both apps.
    ///
    /// Video's commands, statuses and results (issue #22) didn't increase it, so photos still work
    /// between apps with and without Video. An app without it can't read them and says to update
    /// both apps, and a phone without it never reports a status that offers them.
    public static let version = 2

    /// Encodes a command from the watch.
    ///
    /// - Parameter command: The command.
    /// - Returns: The bytes to send.
    public static func encode(_ command: WatchCommand) -> Data {
        encode(Envelope(version: version, body: command))
    }

    /// Encodes an update from the phone.
    ///
    /// - Parameter update: The update.
    /// - Returns: The bytes to send.
    public static func encode(_ update: PhoneUpdate) -> Data {
        encode(Envelope(version: version, body: update))
    }

    /// Decodes a command the watch sent.
    ///
    /// - Parameter data: The bytes received.
    /// - Returns: The command.
    /// - Throws: ``WatchMessageError`` when the bytes aren't a command of this version.
    public static func decodeCommand(_ data: Data) throws(WatchMessageError) -> WatchCommand {
        try decode(WatchCommand.self, from: data)
    }

    /// Decodes an update the phone sent.
    ///
    /// - Parameter data: The bytes received.
    /// - Returns: The update.
    /// - Throws: ``WatchMessageError`` when the bytes aren't an update of this version.
    public static func decodeUpdate(_ data: Data) throws(WatchMessageError) -> PhoneUpdate {
        try decode(PhoneUpdate.self, from: data)
    }

    /// A message body with the protocol version.
    private struct Envelope<Body: Codable>: Codable {
        /// The protocol version the sender uses.
        let version: Int

        /// The command or update.
        let body: Body
    }

    /// Only the version of a message, read first so a message of another version is recognized
    /// even when its body has changed.
    private struct VersionOnly: Codable {
        /// The protocol version the sender uses.
        let version: Int
    }

    /// Encodes an envelope as JSON.
    ///
    /// - Parameter envelope: The envelope.
    /// - Returns: The JSON bytes.
    private static func encode<Body: Codable>(_ envelope: Envelope<Body>) -> Data {
        // The message types hold only enums, integers, Booleans and finite numbers, which
        // JSONEncoder always encodes, so this can't fail. A burst's seconds and rate come from
        // durations of photos taken, and a recording's from the clock, so they are finite.
        try! JSONEncoder().encode(envelope)
    }

    /// Decodes a message body of this protocol version.
    ///
    /// - Parameters:
    ///   - type: The body type.
    ///   - data: The bytes received.
    /// - Returns: The body.
    /// - Throws: ``WatchMessageError``.
    private static func decode<Body: Codable>(_ type: Body.Type, from data: Data) throws(WatchMessageError) -> Body {
        let decoder = JSONDecoder()
        guard let sent = try? decoder.decode(VersionOnly.self, from: data) else { throw .unreadable }
        guard sent.version == version else { throw .otherVersion(sent.version) }
        guard let envelope = try? decoder.decode(Envelope<Body>.self, from: data) else { throw .unreadable }
        return envelope.body
    }
}

/// Why a watch message couldn't be decoded, or why an app's own message (``WatchAppMessages``)
/// got no answer.
///
/// Stability: stable since 1.2.
public enum WatchMessageError: Error, Equatable, Sendable {
    /// The bytes aren't a message this version knows, or the body of an app's message isn't the
    /// type its channel registered.
    case unreadable

    /// The message is of another protocol version, given.
    case otherVersion(Int)

    /// The receiving end has no handler for the app channel with this identifier. The message is
    /// never guessed at or passed to the package's own handler.
    case unknownChannel(String)

    /// The other end is not reachable, or the system reported that the message or its reply was
    /// not delivered.
    case notDelivered

    /// The request or the reply can't be encoded, for example because it holds a number that
    /// isn't finite.
    case unencodable
}
