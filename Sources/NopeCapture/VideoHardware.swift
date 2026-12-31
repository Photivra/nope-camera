import Foundation
import NopeCore

/// How to configure the session to record, as plain values: everything decided before the
/// hardware is touched.
struct VideoSessionConfiguration: Equatable, Sendable {
    /// The camera's `uniqueID`.
    let deviceID: String
    /// The camera format's place in `AVCaptureDevice.formats`.
    let formatIndex: Int
    /// The camera format's pixel format (``CameraVideoFormat/pixelFormat``), which decides the codecs
    /// the output can write.
    let pixelFormat: String
    /// The size of the camera format's picture.
    let dimensions: PhotoDimensions
    /// What is recorded.
    let format: VideoFormat
    /// The frame rate, in frames per second: every frame lasts the same time.
    let frameRate: VideoFrameRate
    /// The data rate to ask the encoder for, in bits per second, or `nil` to leave it to iOS.
    let bitsPerSecond: Int?
    /// The time-lapse to record, or `nil` to record every frame.
    let timeLapse: TimeLapse?
    /// The stabilization level to ask the camera for.
    let stabilization: VideoStabilization
    /// Whether the camera corrects the lens's distortion, where it can.
    let correctsDistortion: Bool
    /// The channels to record sound in, or `nil` for no sound: then no microphone is attached.
    let soundChannels: VideoSettings.SoundChannels?
    /// Whether to ask for the sound without compression; `false` without sound.
    let recordsUncompressedSound: Bool
    /// Whether the system processes the sound as for a video recording; `false` asks for the least
    /// processing the system has (``SoundSessionRules/mode(systemProcessing:)``), and without sound.
    let usesSystemSoundProcessing: Bool
    /// Whether the camera may reduce the recording's noise in low light, where it can. `false`
    /// turns it off and keeps the system from turning it on
    /// (`AVCaptureConnection.automaticallyEnablesLowLightVideoNoiseReduction`).
    let reducesLowLightNoise: Bool
    /// The microphone to record with, or `nil` for iOS's choice. Never written into a file.
    let microphoneID: String?
    /// The direction the built-in microphones record from, or `nil` for iOS's choice.
    let microphoneDirection: MicrophoneDirection?
    /// Which files a recording makes. Always `off` for a time-lapse, whose frames the app writes itself
    /// with a look or without.
    let lookUse: RecordingLookUse
    /// What a photo taken during a recording is to be, or `off` for no photo output.
    let photos: VideoSettings.PhotoWhileRecording

    /// The highest frame rate at which the movie output records the unmodified file beside the look's.
    /// Above it, at 4K, the two together keep more of the camera's buffers than it has, and the camera
    /// leaves out about every third frame of both files (iPhone17,2, iOS 27.3.1).
    static let highestSharedRate = 30

    /// Whether the app writes the unmodified file itself, beside the one with the look.
    var writesUnmodifiedFrames: Bool {
        timeLapse == nil && lookUse == .besideUnmodified && frameRate.countedFrames > Self.highestSharedRate
    }

    /// Whether the movie output records: every video but a time-lapse, one with a look alone, and one
    /// whose unmodified file the app writes itself.
    var usesMovieOutput: Bool { timeLapse == nil && lookUse != .alone && !writesUnmodifiedFrames }

    /// Whether the app gets the camera's frames and writes them itself.
    var usesFrames: Bool { timeLapse != nil || lookUse != .off }

    /// Whether a camera configured so can record with a look.
    ///
    /// - Parameter look: The look, or `nil` for none.
    /// - Returns: `true` for a time-lapse, and when the camera is ready for just those files.
    func canRecord(_ look: RecordingLook?) -> Bool {
        if timeLapse != nil { return true }
        guard let look else { return lookUse == .off }
        return lookUse == (look.keepsUnmodified ? .besideUnmodified : .alone)
    }

    /// Works out the configuration for a request.
    ///
    /// - Parameters:
    ///   - request: The request.
    ///   - formats: The formats of the request's camera.
    /// - Returns: `nil` when no format of the camera can record the plan.
    init?(_ request: VideoRequest, formats: [CameraVideoFormat]) {
        guard let format = VideoCatalog.format(for: request.plan, from: formats) else { return nil }
        deviceID = request.lens.id
        formatIndex = format.index
        pixelFormat = format.pixelFormat
        dimensions = format.dimensions
        self.format = request.plan.format
        frameRate = request.plan.frameRate
        bitsPerSecond = request.plan.bitsPerSecond
        timeLapse = request.plan.timeLapse
        stabilization = request.plan.stabilization
        correctsDistortion = request.correctsDistortion
        soundChannels = request.plan.recordsSound ? request.plan.soundChannels : nil
        recordsUncompressedSound = request.plan.recordsUncompressedSound
        usesSystemSoundProcessing = request.plan.usesSystemSoundProcessing
        reducesLowLightNoise = request.plan.reducesLowLightNoise
        microphoneID = request.microphoneID
        microphoneDirection = request.microphoneDirection
        lookUse = request.lookUse
        photos = request.photos
    }
}

/// What the photo output gives while the camera is configured to record, as plain values
/// (docs/plans/1.3.0.md, group VQ).
struct VideoPhotoOffer: Equatable, Sendable {
    /// The RAW pixel format codes, best first (`AVCapturePhotoOutput.availableRawPhotoPixelFormatTypes`).
    let rawPixelFormats: [UInt32]
    /// The codes that are Bayer RAW (`AVCapturePhotoOutput.isBayerRAWPixelFormat(_:)`); the others are
    /// Apple ProRAW, which the app never takes.
    let bayerPixelFormats: Set<UInt32>
    /// Whether it gives HEIF (`AVCapturePhotoOutput.availablePhotoCodecTypes`).
    let hasHEIF: Bool

    /// Creates an offer.
    ///
    /// - Parameters:
    ///   - rawPixelFormats: The RAW pixel format codes, best first.
    ///   - bayerPixelFormats: The codes that are Bayer RAW.
    ///   - hasHEIF: Whether the output gives HEIF.
    init(rawPixelFormats: [UInt32], bayerPixelFormats: Set<UInt32>, hasHEIF: Bool) {
        self.rawPixelFormats = rawPixelFormats
        self.bayerPixelFormats = bayerPixelFormats
        self.hasHEIF = hasHEIF
    }
}

/// The camera calls of video, apart from ``CaptureHardware`` so a fake without video needs
/// nothing extra. ``SystemCaptureHardware`` implements it and is verified on a device.
protocol VideoHardware: Sendable {
    /// Lists each camera's video formats, by the camera's `uniqueID`. Reads values only: attaches
    /// no camera.
    ///
    /// - Returns: The formats.
    func videoFormats() async -> [String: [CameraVideoFormat]]

    /// The formats each camera was found not to write, by the camera's `uniqueID`: those whose codec
    /// its output didn't list when ``configureVideo(_:photoSwitches:)`` last configured it for their
    /// picture and pixels (``VideoCatalog/unwrittenFormats(_:afterConfiguring:from:listed:)``). Empty before a camera
    /// was configured for video.
    ///
    /// - Returns: The formats.
    func unwrittenVideoFormats() async -> [String: Set<VideoFormat>]

    /// The size of the device's own storage, in bytes, which decides what ProRes it records inside
    /// (``VideoCatalog/smallStorageBytes``). Privacy: read to check that a recording can be written
    /// there, and kept nowhere.
    ///
    /// - Returns: The bytes, or `nil` when the system can't say.
    func deviceStorageBytes() async -> Int64?

    /// Reads the microphone access without asking.
    ///
    /// - Returns: The access.
    func microphoneAccess() async -> MicrophoneAccess

    /// Asks for the microphone. Side effect: may show the system prompt.
    ///
    /// - Returns: The access after the person answers.
    func requestMicrophoneAccess() async -> MicrophoneAccess

    /// Configures the session to record from one camera, and starts it if needed. The photo output
    /// leaves the session, unless photos are asked for and the camera can run it beside the recording;
    /// ``CaptureHardware/configure(_:)`` brings it back.
    ///
    /// - Parameters:
    ///   - configuration: What to configure.
    ///   - photoSwitches: The processing switches of the photo output, where it stays. Zero shutter lag
    ///     and what builds on it are off whatever they say.
    /// - Returns: What the photo output gives, or `nil` when it isn't in the session. No photo output
    ///   is never a reason not to record.
    /// - Throws: `CaptureError.configurationFailed` if the camera or a part of the configuration
    ///   is refused: nothing is recorded otherwise than asked for.
    func configureVideo(
        _ configuration: VideoSessionConfiguration, photoSwitches: ProcessingSwitches
    ) async throws(CaptureError) -> VideoPhotoOffer?

    /// Starts recording to a new file; returns once the file is being written.
    ///
    /// The end arrives as `CaptureEvent.recordingFinished` or `.recordingFailed`, however the
    /// recording ends.
    ///
    /// - Parameters:
    ///   - metadata: The items to write into the file.
    ///   - file: Where to write, or `nil` for a new temporary file.
    ///   - readableWhileLocked: Whether that temporary file can be opened while the device is locked.
    ///   - look: The look to record through, or `nil` for none.
    /// - Throws: `RecordingError.notRunning` when the session isn't configured for video, or
    ///   `RecordingError.storageFull` or `.startFailed` when no file was started.
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError)

    /// Asks the recording to end. Does nothing when none is in progress.
    func stopRecording() async

    /// Pauses the recording in progress. Does nothing when none is.
    func pauseRecording() async

    /// Goes on with the paused recording in the same file. Does nothing when none is paused.
    func resumeRecording() async

    /// Reads Pro Video Storage (`AVProVideoStorage`).
    ///
    /// - Returns: The reading, or `nil` where the device or its iOS doesn't have it.
    func reservedVideoStorage() async -> ReservedVideoStorage?

    /// Asks iOS to fill Pro Video Storage up again, and returns when that has ended.
    func fillReservedVideoStorage() async

    /// Opens Pro Video Storage in iOS Settings.
    func openReservedVideoStorageSettings() async
}

extension AVFoundationCaptureBackend: VideoCaptureBackend {
    /// What each camera found by the last ``deviceCapabilities()`` can record, without the formats a
    /// camera was since found not to write (``VideoHardware/unwrittenVideoFormats()``).
    ///
    /// - Returns: `VideoCapabilities.none` for hardware without video.
    public func videoCapabilities() async -> VideoCapabilities {
        guard let videoHardware else { return .none }
        let formats = await videoHardware.videoFormats()
        let unwritten = await videoHardware.unwrittenVideoFormats()
        let storageBytes = await videoHardware.deviceStorageBytes()
        let options = formats.filter { knownLensIDs.contains($0.key) }.map { camera, formats in
            // A format the camera was found not to write is offered no longer.
            let found = unwritten[camera] ?? []
            return (camera, VideoCatalog.options(from: formats, storageBytes: storageBytes).filter { !found.contains($0.format) })
        }
        return VideoCapabilities(options: Dictionary(uniqueKeysWithValues: options))
    }

    /// Reads the microphone access without asking.
    ///
    /// - Returns: The access; denied for hardware without video.
    public func microphoneAccess() async -> MicrophoneAccess {
        await videoHardware?.microphoneAccess() ?? .denied
    }

    /// Asks for the microphone. Side effect: may show the system prompt.
    ///
    /// - Returns: The access after the person answers; denied for hardware without video.
    public func requestMicrophoneAccess() async -> MicrophoneAccess {
        await videoHardware?.requestMicrophoneAccess() ?? .denied
    }

    /// Configures the session for the request's lens and plan, and starts it.
    ///
    /// - Parameter request: What to record.
    /// - Throws: `CaptureError.configurationFailed` if the lens wasn't discovered, no camera
    ///   format can record the plan, or the hardware refuses it.
    public func startVideoSession(_ request: VideoRequest) async throws(CaptureError) {
        guard let videoHardware, knownLensIDs.contains(request.lens.id),
            let formats = await videoHardware.videoFormats()[request.lens.id],
            let configuration = VideoSessionConfiguration(request, formats: formats)
        else { throw .configurationFailed }
        sessionWillStart()
        let offer = try await videoHardware.configureVideo(configuration, photoSwitches: .processed(capture))
        videoSessionDidStart(
            photo: offer.flatMap {
                CapturePolicy.videoPhoto($0, wanted: configuration.photos, lens: request.lens, options: capture)
            })
    }

    /// The format of a photo the camera can take while it records.
    ///
    /// - Returns: `nil` when ``startVideoSession(_:)`` left no photo output in the session.
    public func videoPhotoFormat() async -> CaptureFormat? {
        videoPhotoPlan.map(CapturePolicy.captureFormat(of:))
    }

    /// Takes one photo while the camera records, in memory only, and rejects it if it is blank or, for
    /// RAW, not one unprocessed Bayer frame, as ``capturePhoto(_:)`` does.
    ///
    /// - Parameter request: The photo, in the format ``videoPhotoFormat()`` gave.
    /// - Returns: The photo.
    /// - Throws: `CaptureError.notRunning` when the camera isn't ready for that format, or as
    ///   ``capturePhoto(_:)`` does.
    public func captureVideoPhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        guard isVideoSession, let videoPhotoPlan, videoPhotoPlan.deviceID == request.lens.id,
            CapturePolicy.captureFormat(of: videoPhotoPlan) == request.format
        else { throw .notRunning }
        return try await takePhoto(videoPhotoPlan, request: request)
    }

    /// Starts recording to a file.
    ///
    /// - Parameters:
    ///   - metadata: The items to write into the file.
    ///   - file: Where to write, on an external drive the app has access to, or `nil` for a
    ///     temporary file of the app's own.
    ///   - readableWhileLocked: Whether that temporary file can be opened while the device is locked.
    ///   - look: The look to record through, frame by frame, or `nil` for none.
    /// - Throws: `RecordingError.notRunning` unless ``startVideoSession(_:)`` succeeded last, or
    ///   the hardware's error.
    public func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {
        guard isVideoSession, let videoHardware else { throw .notRunning }
        try await videoHardware.startRecording(metadata: metadata, to: file, readableWhileLocked: readableWhileLocked, look: look)
    }

    /// Asks the recording to end; the file arrives as an event.
    public func stopRecording() async {
        await videoHardware?.stopRecording()
    }

    /// `true`: the movie output pauses every recording (iOS 18), and the app pauses the files it writes.
    public nonisolated var pausesRecordings: Bool { true }

    /// Pauses the recording; nothing is written until ``resumeRecording()``.
    public func pauseRecording() async {
        await videoHardware?.pauseRecording()
    }

    /// Goes on with the paused recording, in the same file.
    public func resumeRecording() async {
        await videoHardware?.resumeRecording()
    }

    /// Reads the space the person set aside for ProRes in iOS Settings.
    ///
    /// - Returns: `nil` where there is none to set aside.
    public func reservedVideoStorage() async -> ReservedVideoStorage? {
        await videoHardware?.reservedVideoStorage()
    }

    /// Asks iOS to fill that space up again.
    public func fillReservedVideoStorage() async {
        await videoHardware?.fillReservedVideoStorage()
    }

    /// Opens its page in iOS Settings.
    public func openReservedVideoStorageSettings() async {
        await videoHardware?.openReservedVideoStorageSettings()
    }
}
