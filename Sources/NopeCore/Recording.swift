import Foundation

/// Whether the camera takes photos or records video (decision V2).
///
/// Stability: stable since 1.3.
public enum CameraMode: String, Codable, CaseIterable, Sendable {
    /// Photos.
    case photo
    /// Video.
    case video
}

/// Which modes the camera offers: Settings › Camera › Camera Modes (decision V29).
///
/// Stability: stable since 1.3.
public enum CameraModeOffer: String, Codable, CaseIterable, Sendable {
    /// Both, with a button to change between them.
    case photoAndVideo
    /// Photos only: the microphone is never asked for.
    case photoOnly
    /// Video only: no photo is taken, also while recording.
    case videoOnly

    /// Whether the camera can be in a mode.
    ///
    /// - Parameter mode: The mode.
    /// - Returns: `true` when the mode is offered.
    public func allows(_ mode: CameraMode) -> Bool {
        switch self {
        case .photoAndVideo: true
        case .photoOnly: mode == .photo
        case .videoOnly: mode == .video
        }
    }

    /// The mode the camera is in for a wish: the wish where it is offered, else the only mode.
    ///
    /// - Parameter mode: The mode asked for.
    /// - Returns: A mode that is offered.
    public func mode(for mode: CameraMode) -> CameraMode {
        switch self {
        case .photoAndVideo: mode
        case .photoOnly: .photo
        case .videoOnly: .video
        }
    }
}

/// Whether the app may use the microphone.
///
/// Stability: stable since 1.3.
public enum MicrophoneAccess: Equatable, Sendable, CaseIterable {
    /// The person hasn't been asked yet.
    case notDetermined
    /// The person declined, or a restriction doesn't allow it. Video is recorded without sound.
    case denied
    /// Allowed.
    case allowed
}

/// Why a recording ended.
///
/// Stability: stable since 1.3.
///
/// Whatever the reason, what was recorded is kept and saved (docs/plans/1.3.0.md, 3.2,
/// "Interrupted recordings are kept"). An interface says the reason beside the result unless it
/// is ``person``.
public enum RecordingEnd: Equatable, Sendable {
    /// The person stopped it.
    case person
    /// The app left the foreground: nothing records in the background.
    case leftForeground
    /// The system paused the camera, for example for a call.
    case interrupted(InterruptionReason)
    /// The device became critically hot.
    case tooHot
    /// The storage is full.
    case storageFull
    /// The external drive was disconnected.
    case driveDisconnected
    /// The camera stopped with an error, and the file up to then is complete.
    case cameraStopped
    /// It was paused for as long as the app allows (``TimingOptions/recordingPauseLimit``).
    case pausedTooLong
}

/// Why a recording didn't start, or wasn't saved.
///
/// Stability: stable since 1.3.
public enum RecordingError: Error, Equatable, Sendable, CaseIterable {
    /// The camera isn't running in Video. Say that nothing was recorded.
    case notRunning
    /// The lens can't record anything on the chosen storage. Say so.
    case noFormat
    /// The chosen external drive isn't connected. Nothing is recorded to the device instead.
    case driveNotConnected
    /// The person hasn't allowed the app to use drives, so the one chosen can't be written to.
    case driveAccessDenied
    /// There is no room for a recording on the device. Say so.
    case storageFull
    /// There is no room for a recording on the external drive. Say so.
    case driveFull
    /// The camera couldn't start recording. Say that the person can try again.
    case startFailed
    /// The device refused to start a ProRes recording to its own storage, which is known only by
    /// trying (an iPad that records ProRes to a drive only, an iPhone that wants Pro Video Storage).
    /// Say that this format didn't start, and that another format or an external drive may; the
    /// chosen format is the person's to change.
    case formatRefused
    /// The camera reported an error, and no playable file is left.
    case recordingFailed
    /// The external drive was disconnected during the recording or its save. What was written is
    /// still on the drive, out of the app's reach: it wasn't checked, signed or named. Say all of
    /// that, and never that the video is saved.
    case driveDisconnected
    /// The file holds an item that isn't on the allowlist, or couldn't be read, so it wasn't saved
    /// (AGENTS.md, "Fail closed"). Say plainly that the video wasn't saved because its details
    /// couldn't be confirmed.
    case metadataNotAllowed
    /// The app has no permission to add to Photos.
    case photosAccessDenied
    /// Photos reported an error.
    case saveFailed
    /// The app has no way to save recordings (previews and some tests).
    case savingUnavailable
}

/// A finished recording, still in the app's own file.
///
/// Stability: stable since 1.3.
public struct RecordedMovie: Equatable, Sendable {
    /// The file. Whoever saves it deletes or moves it (AGENTS.md, "Photos never linger").
    public let url: URL

    /// How long it is, in seconds.
    public let duration: Double

    /// The file's size, in bytes.
    public let byteCount: Int64

    /// Why the camera ended it by itself, or `nil` when it was asked to stop.
    public let systemEnd: RecordingEnd?

    /// The frames the saved file is to keep, or `nil` for all of them: set for an automatic
    /// time-lapse that recorded more frames than it needs.
    public let selection: MovieFrameSelection?

    /// Whether the picture in ``url`` was recorded through the look asked for (``RecordingLook``).
    /// `false` when none was, or when only the unmodified file could be made.
    public let hasLook: Bool

    /// The unmodified recording made at the same time, beside one with a look.
    public let unmodified: UnmodifiedMovie

    /// The frames a time-lapse should have between its first and its last and doesn't, or `nil` when the
    /// camera doesn't know. A time-lapse's file gives every frame a time of its own making, so only the
    /// camera can say it; for any other recording leave it `nil`.
    public let missedFrames: Int?

    /// The stabilization the camera reported while it recorded, or `nil` when it reported none that has a
    /// name here: the file is then described with the level that was asked for.
    public var stabilization: VideoStabilization?

    /// Where in the file the recording was paused, in seconds from its start, for a file the system
    /// joined itself: a small gap in the frames there is the pause's and no missing frame. Leave it empty
    /// for a file whose maker leaves no gap.
    public let pauses: [Double]

    /// Describes a recording.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - duration: How long it is, in seconds.
    ///   - byteCount: The file's size, in bytes.
    ///   - systemEnd: Why the camera ended it by itself, or `nil`.
    ///   - selection: The frames the saved file is to keep, or `nil` for all.
    ///   - hasLook: Whether its picture was recorded through a look. Defaults to `false`.
    ///   - unmodified: The unmodified recording beside it. Defaults to ``UnmodifiedMovie/none``.
    ///   - missedFrames: The frames missing from a time-lapse. Defaults to `nil`, unknown.
    ///   - stabilization: The stabilization the camera reported. Defaults to `nil`, unknown.
    ///   - pauses: Where it was paused, in seconds. Defaults to none.
    public init(
        url: URL, duration: Double, byteCount: Int64, systemEnd: RecordingEnd? = nil, selection: MovieFrameSelection? = nil,
        hasLook: Bool = false, unmodified: UnmodifiedMovie = .none, missedFrames: Int? = nil,
        stabilization: VideoStabilization? = nil, pauses: [Double] = []
    ) {
        self.url = url
        self.duration = RecordingLength.limited(duration)
        self.byteCount = byteCount
        self.systemEnd = systemEnd
        self.selection = selection
        self.hasLook = hasLook
        self.unmodified = unmodified
        self.missedFrames = missedFrames
        self.stabilization = stabilization
        self.pauses = pauses.filter(\.isFinite)
    }

    /// Every file of the recording, which whoever takes it deletes or moves.
    public var files: [URL] {
        guard case .recorded(let second, _) = unmodified else { return [url] }
        return [url, second]
    }
}

/// The unmodified recording made at the same time as one with a look (decision V11), still in the
/// app's own file.
///
/// Stability: stable since 1.3.
public enum UnmodifiedMovie: Equatable, Sendable {
    /// None was asked for, or the recording itself is the unmodified one.
    case none
    /// Recorded: its file, and the frames the saved file is to keep, or `nil` for all of them.
    case recorded(URL, selection: MovieFrameSelection?)
    /// It was asked for, and no playable file is left.
    case failed
}

/// The look a recording's picture is recorded through, frame by frame while the camera records
/// (group VP of docs/plans/1.3.0.md).
///
/// Stability: stable since 1.3.
public struct RecordingLook: Equatable, Sendable {
    /// The look.
    public let look: CopyLook

    /// Whether the unmodified picture is recorded too, at the same time, into a second file.
    public let keepsUnmodified: Bool

    /// Where the unmodified file goes, on an external drive, or `nil` for a file of the camera's own
    /// on the device.
    public let unmodifiedFile: URL?

    /// Describes how a recording gets its look.
    ///
    /// - Parameters:
    ///   - look: The look.
    ///   - keepsUnmodified: Whether the unmodified picture is recorded too.
    ///   - unmodifiedFile: Where it goes on a drive, or `nil`.
    public init(look: CopyLook, keepsUnmodified: Bool, unmodifiedFile: URL?) {
        self.look = look
        self.keepsUnmodified = keepsUnmodified
        self.unmodifiedFile = unmodifiedFile
    }
}

/// Which files a camera is to be ready to record, so that it is configured for them before a
/// recording starts. Which look it is comes with the start (``RecordingLook``), so changing from one
/// to another doesn't restart the camera.
///
/// Stability: stable since 1.3.
public enum RecordingLookUse: Equatable, Sendable, CaseIterable {
    /// The unmodified picture only.
    case off
    /// The picture through a look only.
    case alone
    /// Both, at the same time, into two files.
    case besideUnmodified
}

/// Which of a recording's two files a fact is about (``SavedRecording/droppedFramesFile``).
///
/// Stability: stable since 1.3.
public enum RecordingFile: Equatable, Sendable {
    /// The recording itself, with the picture style if it has one.
    case recording
    /// The unmodified one beside it (``SavedRecording/unmodified``).
    case unmodified
}

/// A recording that was saved.
///
/// Stability: stable since 1.3.
public struct SavedRecording: Equatable, Sendable {
    /// How long it is, in seconds.
    public let duration: Double

    /// The saved file's size, in bytes.
    public let byteCount: Int64

    /// What was recorded.
    public let plan: VideoPlan

    /// Why it ended.
    public let end: RecordingEnd

    /// Whether signing was on, and how it went.
    public let signature: RecordingSignature

    /// Whether the timecode couldn't be added, for example for lack of room, so the recording was
    /// saved without it. An interface says so.
    public let isMissingTimecode: Bool

    /// Where it was saved.
    public private(set) var place: SavedRecordingPlace
    /// Whether an automatic time-lapse couldn't be made evenly spaced, for example for lack of
    /// room, so every frame was saved and its beginning plays slower than its end. An interface
    /// says so.
    public let isUnevenlySpaced: Bool
    /// Whether it has the picture style the person chose. An interface says when it was to have one
    /// and doesn't (``RecordingStyle/isMissing``).
    public let style: RecordingStyle
    /// What became of the unmodified recording of Also Save Unmodified (decision V11).
    public let unmodified: UnmodifiedRecording
    /// How many frames are missing between the first and the last, or `nil` when the app couldn't tell.
    /// With an unmodified recording beside it, the count of the file that misses more. An interface says
    /// so when it is above 0, and never that nothing is missing when it is `nil`.
    public let droppedFrames: Int?
    /// The file ``droppedFrames`` counts, when two files were saved and miss different numbers of frames, or
    /// `nil` when there is nothing to tell apart. An interface that shows the count says which file it is of.
    public let droppedFramesFile: RecordingFile?
    /// The name on the drive of the unmodified recording beside it, with its extension, or `nil` when
    /// there is none or it isn't on a drive.
    public private(set) var unmodifiedFileName: String?
    /// Its first frame and what's in the file, or `nil`: from a saver that reads neither, and in
    /// ``VideoModel/state``, which holds no picture (``CameraModel/sessionPhotos`` does).
    public private(set) var contents: RecordingContents?

    /// Describes a saved recording.
    ///
    /// - Parameters:
    ///   - duration: How long it is, in seconds.
    ///   - byteCount: The saved file's size, in bytes.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - signature: Whether it is signed.
    ///   - isMissingTimecode: Whether the timecode couldn't be added. Defaults to `false`.
    ///   - isUnevenlySpaced: Whether a time-lapse couldn't be made evenly spaced. Defaults to
    ///     `false`.
    ///   - style: Whether it has a picture style. Defaults to ``RecordingStyle/off``.
    ///   - unmodified: What became of the unmodified recording. Defaults to
    ///     ``UnmodifiedRecording/off``.
    ///   - droppedFrames: How many frames are missing. Defaults to `nil`, unknown.
    ///   - droppedFramesFile: Which of two files the count is of. Defaults to `nil`: one file, or the same
    ///     count in both.
    ///   - unmodifiedFileName: The unmodified recording's name on the drive. Defaults to `nil`.
    ///   - place: Where it was saved. Defaults to Photos.
    ///   - contents: Its first frame and what's in the file. Defaults to `nil`.
    public init(
        duration: Double, byteCount: Int64, plan: VideoPlan, end: RecordingEnd, signature: RecordingSignature,
        isMissingTimecode: Bool = false, isUnevenlySpaced: Bool = false, style: RecordingStyle = .off,
        unmodified: UnmodifiedRecording = .off, droppedFrames: Int? = nil, droppedFramesFile: RecordingFile? = nil,
        unmodifiedFileName: String? = nil, place: SavedRecordingPlace = .photos, contents: RecordingContents? = nil
    ) {
        self.duration = RecordingLength.limited(duration)
        self.byteCount = byteCount
        self.plan = plan
        self.end = end
        self.signature = signature
        self.isMissingTimecode = isMissingTimecode
        self.place = place
        self.isUnevenlySpaced = isUnevenlySpaced
        self.style = style
        self.unmodified = unmodified
        self.droppedFrames = droppedFrames
        self.droppedFramesFile = droppedFramesFile
        self.unmodifiedFileName = unmodifiedFileName
        self.contents = contents
    }

    /// Whether frames were found missing from it. `false` also when the app couldn't tell, so it is no
    /// claim that nothing is missing.
    var missesFrames: Bool { (droppedFrames ?? 0) > 0 }

    /// The same recording without its contents.
    ///
    /// Privacy rule (AGENTS.md, "Photos never linger"): a picture stays only where it is released.
    var withoutContents: SavedRecording { with(nil) }

    /// The same recording after its files on a drive were renamed.
    ///
    /// - Parameter fileNames: The new names with their extensions: the recording's, then the unmodified
    ///   one's if there is one.
    /// - Returns: The recording.
    func renamed(_ fileNames: [String]) -> SavedRecording {
        guard case .drive(let drive, _, _) = place, let fileName = fileNames.first else { return self }
        var recording = self
        recording.place = .drive(drive, fileName: fileName, clipName: (fileName as NSString).deletingPathExtension)
        recording.unmodifiedFileName = fileNames.dropFirst().first
        return recording
    }

    /// The same recording with other contents.
    ///
    /// - Parameter contents: The contents, or `nil` for none.
    /// - Returns: The recording.
    func with(_ contents: RecordingContents?) -> SavedRecording {
        var recording = self
        recording.contents = contents
        return recording
    }
}

/// Whether a recording carries Content Credentials.
///
/// Stability: stable since 1.3.
public enum RecordingSignature: Equatable, Sendable, CaseIterable {
    /// Signing was off.
    case off
    /// Signed.
    case signed
    /// Signing was on and failed: the recording was saved unsigned, and the interface says so
    /// (AGENTS.md, "Honesty").
    case failed
    /// Signing was on, and there was no room for the signed copy: the recording was saved unsigned,
    /// and the interface says so and that freeing up space helps.
    case noRoom

    /// Whether signing was on and the recording is not signed, which an interface always states.
    public var isMissing: Bool {
        switch self {
        case .off, .signed: false
        case .failed, .noRoom: true
        }
    }
}

/// Whether a recording has the picture style the person chose (decisions V10 and V11).
///
/// Stability: stable since 1.3.
public enum RecordingStyle: Equatable, Sendable {
    /// None was chosen, or the format takes none (``VideoFormat/takesPictureStyles``).
    case off
    /// Applied. The name is for the screen only: it is in the file's signature only while the
    /// person's switch allows it (``MetadataSettings/namesPictureStyle``).
    case applied(name: String)
    /// It couldn't be applied, or the file with it couldn't be saved: the unmodified recording was
    /// saved in its place, and the interface says so (AGENTS.md, "Honesty").
    case failed

    /// Whether a style was chosen and the recording doesn't have it, which an interface always states.
    public var isMissing: Bool {
        switch self {
        case .off, .applied: false
        case .failed: true
        }
    }
}

/// What became of the unmodified recording that Also Save Unmodified keeps beside the styled one, as
/// a second file (decision V11).
///
/// Stability: stable since 1.3.
public enum UnmodifiedRecording: Equatable, Sendable {
    /// There is no second file: the setting is off, or the recording itself is the unmodified one.
    case off
    /// Saved, in the same place as the styled one, signed or not.
    case saved(RecordingSignature)
    /// It couldn't be saved; the styled one is. The interface says so.
    case failed
}

/// Where a recording is, from the press of the button to the saved file.
///
/// Stability: stable since 1.3.
///
/// ``VideoModel/state`` holds it. The states follow one another in the order listed, except that a
/// recording can go from ``recording(since:)`` to ``paused(elapsed:)`` and back; every recording that
/// starts ends in ``saved(_:)`` or ``failed(_:_:)``.
public enum RecordingState: Equatable, Sendable {
    /// Nothing is recording. The record button starts one.
    case idle
    /// The camera was asked to record and hasn't confirmed it. The button waits.
    case starting
    /// Recording since a moment on the monotonic clock, from which an interface counts the
    /// elapsed time. After a pause the moment lies later by the time paused, so what is counted is
    /// always the recorded time. The button stops it.
    case recording(since: ContinuousClock.Instant)
    /// Paused (``VideoIntent/pauseRecording``), with the time recorded so far, which doesn't change
    /// until the recording goes on. Nothing is written to the file. Say that it is paused in words, not
    /// by color alone. The button still stops the recording and saves it.
    case paused(elapsed: Duration)
    /// The camera was asked to stop and is finishing the file.
    case stopping
    /// The file is being checked, signed and saved; ``VideoModel/saveStep`` says which. Another
    /// recording can't start yet.
    case saving
    /// Saved. A new recording can start.
    case saved(SavedRecording)
    /// Not saved, with why the recording ended, or `nil` when it never started: say then that nothing
    /// was recorded. A new recording can start.
    case failed(RecordingError, RecordingEnd?)

    /// Whether a recording is under way: the camera is starting, recording, pausing or finishing one.
    /// The lens, the mode and the format can't change then.
    public var isActive: Bool {
        switch self {
        case .starting, .recording, .paused, .stopping: true
        case .idle, .saving, .saved, .failed: false
        }
    }

    /// Whether the camera has confirmed a recording that nobody has stopped yet, paused or not.
    var isRecordingOrPaused: Bool {
        switch self {
        case .recording, .paused: true
        case .idle, .starting, .stopping, .saving, .saved, .failed: false
        }
    }

    /// Whether a new recording can start.
    public var canStart: Bool {
        !isActive && self != .saving
    }
}

/// What a camera that records is asked to run: one lens, one plan.
///
/// Stability: stable since 1.3.
public struct VideoRequest: Equatable, Sendable {
    /// The lens.
    public let lens: Lens

    /// What will be recorded.
    public let plan: VideoPlan

    /// Whether processed video keeps the camera's geometric distortion correction on, where the
    /// lens lets apps turn it off; the photo setting, shared (docs/plans/1.3.0.md, 3.5). For
    /// ProRes RAW it says instead whether the file keeps the lens's correction data, as a DNG
    /// does (``MetadataItem/lensCorrections``); its pixels are never corrected (decision V14).
    public let correctsDistortion: Bool

    /// The chosen microphone's identifier, or `nil` for the system's pick.
    public let microphoneID: String?

    /// The direction the built-in microphones are to record from, or `nil` for the system's choice.
    /// Ignored while another microphone records.
    public let microphoneDirection: MicrophoneDirection?

    /// Which files the camera is to be ready to record. A time-lapse needs nothing prepared for a
    /// look, so it is always ``RecordingLookUse/off`` there.
    public let lookUse: RecordingLookUse

    /// What a photo taken during a recording is to be, so that the camera is ready for one (decision
    /// V18). Always ``VideoSettings/PhotoWhileRecording/off`` for a plan that allows none
    /// (``VideoPlan/allowsPhotos``).
    public let photos: VideoSettings.PhotoWhileRecording

    /// Creates a request.
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - plan: What will be recorded.
    ///   - correctsDistortion: The person's Distortion Correction setting.
    ///   - keepsLensCorrectionData: Whether their Lens Correction Instructions detail is on.
    ///   - microphoneID: The chosen microphone, or `nil`.
    ///   - microphoneDirection: The built-in microphones' direction. Defaults to the system's choice.
    ///   - lookUse: Which files the next recording makes. Defaults to ``RecordingLookUse/off``.
    ///   - photos: What a photo taken during a recording is to be. Defaults to none.
    public init(
        lens: Lens, plan: VideoPlan, correctsDistortion: Bool, keepsLensCorrectionData: Bool, microphoneID: String?,
        microphoneDirection: MicrophoneDirection? = nil, lookUse: RecordingLookUse = .off, photos: VideoSettings.PhotoWhileRecording = .off
    ) {
        self.lens = lens
        self.plan = plan
        self.correctsDistortion = plan.format.isRAW ? keepsLensCorrectionData : correctsDistortion
        self.microphoneID = plan.recordsSound ? microphoneID : nil
        self.microphoneDirection = plan.recordsSound ? microphoneDirection : nil
        self.lookUse = plan.timeLapse == nil ? lookUse : .off
        self.photos = plan.allowsPhotos ? photos : .off
    }
}

/// A camera that can also record video.
///
/// Stability: stable since 1.3.
///
/// A ``CaptureBackend`` that doesn't conform has no Video. The photo and video sessions are one
/// camera: starting one replaces the other, and ``CaptureBackend/stopSession()`` stops either.
///
/// A recording's end always arrives as ``CaptureEvent/recordingFinished(_:)`` or
/// ``CaptureEvent/recordingFailed(_:)``, whether it was asked for or not, because a camera also
/// ends one by itself (a full disk, a call).
public protocol VideoCaptureBackend: CaptureBackend {
    /// Reads what each lens can record. Call it only after camera access is allowed.
    ///
    /// A camera may only find out that it can't write a format when it is started for it
    /// (``startVideoSession(_:)``). A backend then leaves that format out from the next call on, and
    /// ``CameraModel`` calls this again after every start in Video, so the format is no longer
    /// offered and the nearest one is recorded instead.
    ///
    /// - Returns: The options, or ``VideoCapabilities/none``.
    func videoCapabilities() async -> VideoCapabilities

    /// The microphone access now, without asking.
    ///
    /// - Returns: The access.
    func microphoneAccess() async -> MicrophoneAccess

    /// Asks for the microphone if the person hasn't been asked yet.
    ///
    /// Side effect: may show the system prompt, which uses the localized
    /// `NSMicrophoneUsageDescription`.
    ///
    /// - Returns: The access afterwards.
    func requestMicrophoneAccess() async -> MicrophoneAccess

    /// Configures the camera for video and starts it if it isn't running.
    ///
    /// - Parameter request: The lens and what will be recorded.
    /// - Throws: ``CaptureError/configurationFailed`` if the lens can't be configured so.
    func startVideoSession(_ request: VideoRequest) async throws(CaptureError)

    /// Starts recording into a new file, and returns once the camera confirms it.
    ///
    /// A file on a drive belongs to the caller, which deletes it when the start or the recording
    /// fails (``ExternalStorage/discard(_:)``).
    ///
    /// - Parameter metadata: The items the file is to hold (``MovieMetadataPlan/items``). The
    ///   system may add its own; what isn't allowed is removed before the file is saved.
    /// - Parameter file: Where to write, on an external drive (``ExternalStorage/newFile(on:)``), or
    ///   `nil` for a file of the camera's own on the device.
    /// - Parameter readableWhileLocked: Whether the camera's own file, and a copy beside it, can still
    ///   be opened once the device locks (``VideoSettings/finishesSavingWhileLocked``). It says
    ///   nothing about a file on a drive.
    /// - Parameter look: The look the picture is recorded through, or `nil` for none. The camera must
    ///   be configured for it (``VideoRequest/lookUse``), except for a time-lapse.
    /// - Throws: ``RecordingError/startFailed``, ``RecordingError/notRunning`` or
    ///   ``RecordingError/storageFull``; no end arrives as an event then.
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError)

    /// Asks the camera to stop recording. The file arrives as an event. Does nothing when nothing
    /// records.
    func stopRecording() async

    /// Whether the camera can pause a recording and go on in the same file
    /// (``pauseRecording()``, ``resumeRecording()``). `false` in a camera that says nothing: no pause is
    /// offered then.
    var pausesRecordings: Bool { get }

    /// Pauses the recording in progress: nothing more is written until ``resumeRecording()``. Does
    /// nothing when nothing records. ``stopRecording()`` ends a paused recording like any other.
    func pauseRecording() async

    /// Goes on with the paused recording, in the same file and without a gap in it. Does nothing when
    /// nothing is paused.
    func resumeRecording() async

    /// The format of a photo the camera can take while it records, as it is configured now
    /// (``VideoRequest/photos``). It is known only once the camera runs: what a camera gives beside a
    /// recording depends on the format it records.
    ///
    /// - Returns: The format, or `nil` when it takes none, which never keeps it from recording.
    func videoPhotoFormat() async -> CaptureFormat?

    /// Takes one photo while the camera runs in Video, without touching the recording.
    ///
    /// - Parameter request: The photo, in the format ``videoPhotoFormat()`` gave.
    /// - Returns: The photo, in memory.
    /// - Throws: ``CaptureError/notRunning`` when the camera isn't ready for that format, or why the
    ///   photo wasn't taken.
    func captureVideoPhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto

    /// Reads the space the device keeps free for recordings.
    ///
    /// - Returns: The reading, or `nil` on a device that has no such space.
    func reservedVideoStorage() async -> ReservedVideoStorage?

    /// Asks the system to fill that space up again to what the person set up, and returns when it has
    /// ended, whether or not it could.
    func fillReservedVideoStorage() async

    /// Opens the page of the system's settings where the person sets that space up. Side effect: leaves
    /// the app. Send it only for the person's own tap.
    func openReservedVideoStorageSettings() async
}

extension VideoCaptureBackend {
    /// `false`: a camera that can't pause needs nothing more.
    public var pausesRecordings: Bool { false }

    /// Does nothing.
    public func pauseRecording() async {}

    /// Does nothing.
    public func resumeRecording() async {}

    /// None: a camera that takes no photo while it records needs nothing more.
    public func videoPhotoFormat() async -> CaptureFormat? { nil }

    /// Takes none.
    public func captureVideoPhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto { throw .notRunning }

    /// None: a camera without such space needs nothing more.
    public func reservedVideoStorage() async -> ReservedVideoStorage? { nil }

    /// Does nothing.
    public func fillReservedVideoStorage() async {}

    /// Does nothing.
    public func openReservedVideoStorageSettings() async {}
}

/// Checks, signs and saves a finished recording.
///
/// Stability: stable since 1.3.
public protocol RecordingSaving: Sendable {
    /// Saves a recording, and leaves no file of the app's own behind, whether or not it succeeds.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: The person's signing and naming choices when the recording started, with the
    ///     picture style it takes (``SaveSettings/pictureStyle``, `nil` for none). Whether the file has
    ///     it, and whether there is an unmodified one beside it, is the recording's to say
    ///     (``RecordedMovie/hasLook``, ``RecordedMovie/unmodified``).
    ///   - details: What the file may say about the recording: nothing else is saved.
    ///   - destination: Where to keep it. A recording on a drive stays there.
    ///   - progress: Called when the step changes; it starts as ``RecordingSaveStep/saving``.
    /// - Returns: What was saved.
    /// - Throws: Why it wasn't saved.
    func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording

    /// Saves a recording, asking the person about one that still holds what its plan leaves out.
    /// A saver that doesn't implement it refuses such a recording.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: The person's signing and naming choices when the recording started.
    ///   - details: What the file may say about the recording.
    ///   - destination: Where to keep it.
    ///   - keeps: Asks the person whether to keep a recording that holds the details it is given,
    ///     or `nil` to refuse such a recording.
    ///   - progress: Called when the step changes.
    /// - Returns: What was saved.
    /// - Throws: Why it wasn't saved.
    func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, keeps: (@Sendable ([HeldDetail]) async -> Bool)?,
        progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording
}

extension RecordingSaving {
    /// Saves the recording without asking: a saver that has no way to hold a recording refuses one
    /// that holds what its plan leaves out.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - plan: What was recorded.
    ///   - end: Why it ended.
    ///   - settings: The person's signing and naming choices when the recording started.
    ///   - details: What the file may say about the recording.
    ///   - destination: Where to keep it.
    ///   - keeps: Not used.
    ///   - progress: Called when the step changes.
    /// - Returns: What was saved.
    /// - Throws: Why it wasn't saved.
    public func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, keeps: (@Sendable ([HeldDetail]) async -> Bool)?,
        progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        try await save(movie, plan: plan, end: end, settings: settings, details: details, to: destination, progress: progress)
    }
}

/// A recording's length as a number that can always be shown, counted from and sent to a watch.
///
/// The system gives "not a number" for a time it doesn't know and infinity for one without an end
/// (Core Media, `CMTimeGetSeconds`), and neither can be made into a `Duration` or encoded as JSON.
/// **Assumption:** that a camera can report such a length for a recording isn't shown on a device;
/// the limit costs nothing when it never does.
enum RecordingLength {
    /// The longest length kept, in seconds: more than 31 years, far past any recording, and far
    /// inside what a `Duration` holds.
    static let longest = 1e9

    /// Limits a length to 0 through ``longest``.
    ///
    /// - Parameter seconds: The length as reported, in seconds.
    /// - Returns: The length, or 0 for one that isn't a number.
    static func limited(_ seconds: Double) -> Double {
        seconds.isFinite ? min(max(seconds, 0), longest) : 0
    }
}
