import Foundation
import NopeCore

/// How to configure the session to record, as plain values: everything decided before the
/// hardware is touched.
struct VideoSessionConfiguration: Equatable, Sendable {
    /// The camera's `uniqueID`.
    let deviceID: String
    /// The camera format's place in `AVCaptureDevice.formats`.
    let formatIndex: Int
    /// What is recorded.
    let format: VideoFormat
    /// The frame rate, in frames per second: every frame lasts the same time.
    let frameRate: Int
    /// The data rate to ask the encoder for, in bits per second, or `nil` to leave it to iOS.
    let bitsPerSecond: Int?
    /// The time-lapse to record, or `nil` to record every frame.
    let timeLapse: TimeLapse?
    /// Whether standard stabilization is on. Every other stabilization is off whatever the app
    /// asks.
    let stabilizes: Bool
    /// Whether the camera corrects the lens's distortion, where it can.
    let correctsDistortion: Bool
    /// The channels to record sound in, or `nil` for no sound: then no microphone is attached.
    let soundChannels: VideoSettings.SoundChannels?
    /// The microphone to record with, or `nil` for iOS's choice. Never written into a file.
    let microphoneID: String?
    /// Which files a recording makes. Always `off` for a time-lapse, whose frames the app writes itself
    /// with a look or without.
    let lookUse: RecordingLookUse

    /// Whether the movie output records: every video but a time-lapse and one with a look alone.
    var usesMovieOutput: Bool { timeLapse == nil && lookUse != .alone }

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
        self.format = request.plan.format
        frameRate = request.plan.frameRate
        bitsPerSecond = request.plan.bitsPerSecond
        timeLapse = request.plan.timeLapse
        stabilizes = request.plan.stabilizes
        correctsDistortion = request.correctsDistortion
        soundChannels = request.plan.recordsSound ? request.plan.soundChannels : nil
        microphoneID = request.microphoneID
        lookUse = request.lookUse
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

    /// Reads the microphone access without asking.
    ///
    /// - Returns: The access.
    func microphoneAccess() async -> MicrophoneAccess

    /// Asks for the microphone. Side effect: may show the system prompt.
    ///
    /// - Returns: The access after the person answers.
    func requestMicrophoneAccess() async -> MicrophoneAccess

    /// Configures the session to record from one camera, and starts it if needed. The photo output
    /// leaves the session; ``CaptureHardware/configure(_:)`` brings it back.
    ///
    /// - Parameter configuration: What to configure.
    /// - Throws: `CaptureError.configurationFailed` if the camera or a part of the configuration
    ///   is refused: nothing is recorded otherwise than asked for.
    func configureVideo(_ configuration: VideoSessionConfiguration) async throws(CaptureError)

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
}

extension AVFoundationCaptureBackend: VideoCaptureBackend {
    /// What each camera found by the last ``deviceCapabilities()`` can record.
    ///
    /// - Returns: `VideoCapabilities.none` for hardware without video.
    public func videoCapabilities() async -> VideoCapabilities {
        guard let videoHardware else { return .none }
        let formats = await videoHardware.videoFormats()
        return VideoCapabilities(
            options: formats.filter { knownLensIDs.contains($0.key) }.mapValues(VideoCatalog.options(from:)))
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
        try await videoHardware.configureVideo(configuration)
        videoSessionDidStart()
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
}
