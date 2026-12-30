import AVFoundation
import NopeCore
import NopeExceptionCatcher
import os

// Hardware adapter: every call here needs a camera, so this file is listed in
// scripts/coverage-exclusions.txt and verified on a device (docs/TESTING.md, "On-device checks").
// Decisions are made in tested files: VideoCatalog (which formats, and which one records a plan),
// VideoSessionConfiguration (what to configure), SoundEncoding (how the sound is
// coded), MovieOutputEnd (how a recording ended), TimeLapseWriter and LookMovieWriter (the files the
// app writes itself) and LookRecording (a recording made of two files).

/// The video side of ``SystemCaptureHardware``: the movie output, the microphone and the
/// camera's video format (issue #22).
///
/// It works on the app's only capture session and never makes one of its own. What it adds to the
/// session is there only while the camera is configured for video: the microphone too, so nothing
/// listens in Photo.
///
/// `@unchecked Sendable`: every mutable property and every session call is confined to the session
/// `queue`; ``FileRecording`` keeps its own state behind a lock.
final class SystemVideo: @unchecked Sendable {
    /// How often the output closes what it has written, in seconds, so a recording that ends
    /// without a proper stop keeps everything before
    /// (`AVCaptureMovieFileOutput.movieFragmentInterval`; docs/plans/1.3.0.md, 3.2).
    private static let fragmentSeconds = 10.0

    /// The time scale of ``fragmentSeconds``.
    private static let fragmentTimescale: Int32 = 600

    /// The capture session, owned by ``SystemCaptureHardware``.
    private let session: AVCaptureSession

    /// The session queue every session call runs on.
    private let queue: DispatchQueue

    /// The viewfinder's rotation, whose capture angle makes a recording upright.
    private let rotation: PreviewRotation

    /// Feeds the camera's events.
    private let continuation: AsyncStream<CaptureEvent>.Continuation

    /// Logs failures without values (AGENTS.md, "Logs mark every value private").
    private let logger: Logger

    /// Writes the movie.
    private let movieOutput = AVCaptureMovieFileOutput()

    /// Gives the frames of a time-lapse and of a video with a look, which the app writes itself.
    private let frames: SystemFrameRecorder

    /// Makes the renderer of a look, or `nil` in an app that applies none.
    private let makeRenderer: (@Sendable (CopyLook) -> MovieFrameRenderer)?

    /// What the session is configured to record, or `nil` outside Video. Queue-confined.
    private var configuration: VideoSessionConfiguration?

    /// The formats each camera was found not to write, by the camera's `uniqueID`
    /// (``VideoHardware/unwrittenVideoFormats()``). Queue-confined.
    private(set) var unwrittenFormats: [String: Set<VideoFormat>] = [:]

    /// The audio session, the level meter and the headphones.
    let sound: SystemSound

    /// The microphone, in the session only while a recording would have sound. Queue-confined.
    private var microphone: AVCaptureDeviceInput?

    /// The recording in progress; the output keeps no reference to its delegate.
    /// Queue-confined.
    private var recording: FileRecording?

    /// Whether a recording is in progress, of whatever files. Queue-confined.
    private var isRecording = false

    /// Creates the video side for a session.
    ///
    /// - Parameters:
    ///   - session: The capture session.
    ///   - queue: The session queue.
    ///   - rotation: The viewfinder's rotation.
    ///   - continuation: Where the recording's end is sent.
    ///   - soundQueueLabel: The label of the queue the sound arrives on.
    ///   - framesQueueLabel: The label of the queue the frames the app writes itself arrive on.
    ///   - makeRenderer: Makes the renderer of a look, or `nil` in an app that applies none.
    ///   - logger: The capture's log.
    init(
        session: AVCaptureSession, queue: DispatchQueue, rotation: PreviewRotation,
        continuation: AsyncStream<CaptureEvent>.Continuation, soundQueueLabel: String, framesQueueLabel: String,
        makeRenderer: (@Sendable (CopyLook) -> MovieFrameRenderer)?, logger: Logger
    ) {
        self.session = session
        self.queue = queue
        self.rotation = rotation
        self.continuation = continuation
        self.logger = logger
        self.makeRenderer = makeRenderer
        frames = SystemFrameRecorder(queueLabel: framesQueueLabel, logger: logger)
        sound = SystemSound(session: session, queue: queue, soundQueueLabel: soundQueueLabel, logger: logger)
    }

    /// Whether the session is configured to record: one of the outputs is in it. Call only on `queue`.
    var isInSession: Bool {
        session.outputs.contains(movieOutput) || session.outputs.contains(frames.output)
    }

    // MARK: - Formats

    /// A camera's video formats, as plain values.
    ///
    /// - Parameter device: The camera.
    /// - Returns: The formats, in the camera's order.
    static func formats(of device: AVCaptureDevice) -> [CameraVideoFormat] {
        device.formats.enumerated().map { index, format in
            let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            let colors = format.supportedColorSpaces
            var curves: Set<VideoFormat.LogCurve> = []
            if colors.contains(.appleLog) { curves.insert(.appleLog) }
            if colors.contains(.appleLog2) { curves.insert(.appleLog2) }
            return CameraVideoFormat(
                index: index, dimensions: PhotoDimensions(width: Int(size.width), height: Int(size.height)),
                pixelFormat: FourCharacterCode.string(CMFormatDescriptionGetMediaSubType(format.formatDescription)),
                frameRateRanges: format.videoSupportedFrameRateRanges.map {
                    $0.minFrameRate...max($0.minFrameRate, $0.maxFrameRate)
                }, logCurves: curves, supportsStandardRange: colors.contains(.sRGB) || colors.contains(.P3_D65),
                stabilization: Set(
                    VideoStabilization.allCases.filter { $0 != .off && format.isVideoStabilizationModeSupported($0.captureMode) }),
                isBinned: format.isVideoBinned, fieldOfViewDegrees: Double(format.videoFieldOfView),
                isoRange: Double(format.minISO)...Double(max(format.minISO, format.maxISO)),
                exposureDurationRange: format.minExposureDuration.seconds...max(
                    format.minExposureDuration.seconds, format.maxExposureDuration.seconds),
                exposureSupport: format.exposureSupport(lensAperture: Double(device.lensAperture)))
        }
    }

    // MARK: - The session

    /// Adds the movie output, the one that gives the app the frames, or both, and the microphone, and
    /// sets the camera's format. Call only on `queue`, inside a configuration transaction, with the
    /// camera attached and the photo output removed.
    ///
    /// Setting `activeFormat` makes the session use the camera's own format instead of a preset
    /// (`AVCaptureDevice.h`, `activeFormat`), and the color space is set by hand, so the session's
    /// automatic wide color is off (`automaticallyConfiguresCaptureDeviceForWideColor`).
    ///
    /// - Parameters:
    ///   - configuration: What to configure.
    ///   - device: The attached camera.
    /// - Throws: `CaptureError.configurationFailed` when anything asked for is refused.
    func attach(_ configuration: VideoSessionConfiguration, device: AVCaptureDevice) throws(CaptureError) {
        session.automaticallyConfiguresCaptureDeviceForWideColor = false
        self.configuration = nil
        let outputs = self.outputs(of: configuration)
        for output in [movieOutput, frames.output] where !outputs.contains(output) && session.outputs.contains(output) {
            session.removeOutput(output)
        }
        for output in outputs where !session.outputs.contains(output) {
            guard session.canAddOutput(output) else { throw refused(.movieOutput) }
            session.addOutput(output)
        }
        // An app built for iOS 26 or later starts file outputs only after the preview shows, and a
        // recording asked for sooner waits for that (AVCaptureOutput.isDeferredStartEnabled; Apple's
        // engineers, Apple Developer Forums, thread 839021). Video opens to record, so nothing is put off.
        for output in outputs where output.isDeferredStartSupported { output.isDeferredStartEnabled = false }
        try setMicrophone(
            configuration.soundChannels, id: configuration.microphoneID, direction: configuration.microphoneDirection,
            usesFrontCamera: device.position == .front, systemProcessing: configuration.usesSystemSoundProcessing)
        guard device.formats.indices.contains(configuration.formatIndex) else {
            throw refused(.format)
        }
        do {
            try device.lockForConfiguration()
        } catch {
            throw refused(.lock)
        }
        defer { device.unlockForConfiguration() }
        let format = device.formats[configuration.formatIndex]
        device.activeFormat = format
        // HDR combines or tone maps frames; it stays off whatever an app passes. Setting it by hand
        // needs the automatic choice off first (AVCaptureDevice.h, `videoHDREnabled`).
        device.automaticallyAdjustsVideoHDREnabled = false
        if format.isVideoHDRSupported { device.isVideoHDREnabled = false }
        guard let color = Self.colorSpace(for: configuration.format, format: format) else {
            throw refused(.colorSpace)
        }
        device.activeColorSpace = color
        // A fixed rate: the shortest and the longest frame are the same. The automatic frame rate
        // must be off, or setting one raises an exception.
        if format.isAutoVideoFrameRateSupported { device.isAutoVideoFrameRateEnabled = false }
        let frame = CMTime(frameAt: configuration.frameRate)
        device.activeVideoMinFrameDuration = frame
        device.activeVideoMaxFrameDuration = frame
        device.videoZoomFactor = 1
        if device.isGeometricDistortionCorrectionSupported {
            device.isGeometricDistortionCorrectionEnabled = configuration.correctsDistortion
        }
        // Photo's Fast Shutter limit, which this camera may still hold: a video's auto exposure uses the
        // default for the frame rate (AVCaptureDevice.h, `activeMaxExposureDuration`).
        device.activeMaxExposureDuration = .invalid
        if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
        // Off until the controls are applied, whatever this camera was last used with.
        device.setSmoothAutoFocus(false)
        if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
        if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
            device.whiteBalanceMode = .continuousAutoWhiteBalance
        }
    }

    /// The outputs a configuration records with.
    ///
    /// - Parameter configuration: What to configure.
    /// - Returns: One or both.
    private func outputs(of configuration: VideoSessionConfiguration) -> [AVCaptureOutput] {
        (configuration.usesMovieOutput ? [movieOutput] : []) + (configuration.usesFrames ? [frames.output] : [])
    }

    /// Sets the codec and the connections' switches, once the camera's format is committed. Call
    /// only on `queue`.
    ///
    /// - Parameter configuration: What to configure.
    /// - Throws: `CaptureError.configurationFailed` when the output can't write the codec from
    ///   this format, as a recording in another codec would not be what the format line says, or when
    ///   the camera can't give two outputs their frames at this rate.
    func prepareOutput(_ configuration: VideoSessionConfiguration) throws(CaptureError) {
        let connections = outputs(of: configuration).compactMap { $0.connection(with: .video) }
        guard let connection = connections.first else { throw refused(.picture) }
        if configuration.usesFrames { frames.prepare(isTimeLapse: configuration.timeLapse != nil) }
        // Known only now that the session runs in this format (Apple, TN3104): which codecs it writes.
        // Kept before anything is refused, so that the format isn't offered again.
        unwrittenFormats[configuration.deviceID] = VideoCatalog.unwrittenFormats(
            unwrittenFormats[configuration.deviceID] ?? [], afterConfiguring: configuration.format.picture,
            from: configuration.pixelFormat, listed: listedCodecs(for: configuration))
        if configuration.usesFrames {
            guard frameCodec(for: configuration.format) != nil else { throw refused(.codec) }
            // More than 1 and the session can't run (AVCaptureSession.hardwareCost).
            guard session.hardwareCost <= 1 else { throw refused(.cost) }
        }
        // Known only now that the session runs in this format: iOS has no list of it by device.
        var offersUncompressed = configuration.usesFrames && sound.writesUncompressed()
        if configuration.usesMovieOutput {
            guard let codec = movieCodec(for: configuration.format) else { throw refused(.codec) }
            movieOutput.setOutputSettings([AVVideoCodecKey: codec], for: connection)
            // The settings iOS filled in for this codec are read back, then only the rate is changed.
            // A key iOS doesn't list raises an exception, so it is asked first.
            if movieOutput.supportedOutputSettingsKeys(for: connection).contains(AVVideoCompressionPropertiesKey),
                let compression = VideoEncoding.compression(
                    bitsPerSecond: configuration.bitsPerSecond, system: movieOutput.outputSettings(for: connection))
            {
                movieOutput.setOutputSettings(
                    [AVVideoCodecKey: codec, AVVideoCompressionPropertiesKey: compression], for: connection)
            }
            if prepareSound(uncompressed: configuration.recordsUncompressedSound) { offersUncompressed = true }
            movieOutput.movieFragmentInterval = CMTime(seconds: Self.fragmentSeconds, preferredTimescale: Self.fragmentTimescale)
            // The app adds no metadata of its own; what iOS writes is read back before the file is
            // saved (MovieAllowlist).
            movieOutput.metadata = []
            // The way the phone is held is the track's transform, never a timed metadata track
            // (docs/plans/1.3.0.md, 3.2).
            movieOutput.setRecordsVideoOrientationAndMirroringChangesAsMetadataTrack(false, for: connection)
        }
        if configuration.soundChannels != nil { sound.report(offersUncompressed: offersUncompressed, in: configuration.format) }
        self.configuration = configuration
        for connection in connections {
            if connection.isVideoStabilizationSupported {
                connection.preferredVideoStabilizationMode = configuration.stabilization.captureMode
            }
            // Honesty: low light noise reduction changes the picture, so it is the app's choice
            // and never the system's. After the stabilization level, which decides whether the
            // connection has it.
            if #available(iOS 27.0, *) {
                // Apple: "defaults to true for movie file output connections"; setting it where the
                // connection has no noise reduction "is permitted" and does nothing.
                connection.automaticallyEnablesLowLightVideoNoiseReduction = false
                if connection.isLowLightVideoNoiseReductionSupported {
                    connection.isLowLightVideoNoiseReductionEnabled = configuration.reducesLowLightNoise
                }
            }
            // As a front photo, a front recording starts unmirrored (issue #45).
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
        }
    }

    /// Asks the movie output for uncompressed sound, or for the best compressed sound it takes
    /// (``SoundEncoding``). A recording with iOS's own choice is still a recording, so a refusal is only
    /// logged. Call only on `queue`.
    ///
    /// iOS lists the keys the output takes, not the formats, and only for a session that is set up. So
    /// Linear PCM is always tried first, and what the output will write is read back.
    ///
    /// Assumption, to be checked on a device (docs/TESTING.md, "Uncompressed sound on a device"): that
    /// iOS takes the settings with every video format, and says afterwards what it will write.
    ///
    /// - Parameter uncompressed: Whether the person wants Linear PCM.
    /// - Returns: Whether the output writes Linear PCM from this format, also when it wasn't wanted.
    private func prepareSound(uncompressed: Bool) -> Bool {
        guard let connection = movieOutput.connection(with: .audio) else { return false }
        // Undoes an earlier choice: the connection stays when only the video's format changes.
        movieOutput.setOutputSettings(nil, for: connection)
        let system = movieOutput.outputSettings(for: connection)
        let keys = movieOutput.supportedOutputSettingsKeys(for: connection)
        let attempts = SoundEncoding.movieOutputAttempts(system: system, supportedKeys: keys)
        let isOffered = attempts.isEmpty || takesOne(of: attempts, for: connection)
        if !isOffered { logger.info("Video: no uncompressed sound in this format") }
        if uncompressed, isOffered { return true }
        let compressed = SoundEncoding.compressedAttempts(
            system: system, source: nil, supportedKeys: keys, highestBitRate: SoundEncoding.highestAACBitRate)
        if !takesOne(of: compressed, for: connection) { movieOutput.setOutputSettings(nil, for: connection) }
        return isOffered
    }

    /// Gives the movie output one setting after the other, until it says that it writes one. Call only on
    /// `queue`.
    ///
    /// - Parameters:
    ///   - attempts: The settings, in order.
    ///   - connection: The sound's connection.
    /// - Returns: `false` when it took none; the last one is then still set.
    private func takesOne(of attempts: [[String: Any]], for connection: AVCaptureConnection) -> Bool {
        attempts.contains {
            movieOutput.setOutputSettings($0, for: connection)
            return SoundEncoding.takes($0, written: movieOutput.outputSettings(for: connection))
        }
    }

    /// The codec the movie output writes a format in.
    ///
    /// - Parameter format: The format.
    /// - Returns: `nil` when it can't from the camera's format.
    private func movieCodec(for format: VideoFormat) -> AVVideoCodecType? {
        let codec = Self.codec(for: format.codec)
        return movieOutput.availableVideoCodecTypes.contains(codec) ? codec : nil
    }

    /// The codecs the output that records a configuration lists, now that the camera runs in its
    /// format: the movie output's, or those of the frames the app writes itself where it records
    /// alone. Call only on `queue`.
    ///
    /// - Parameter configuration: What the camera is configured to record.
    /// - Returns: The codecs.
    private func listedCodecs(for configuration: VideoSessionConfiguration) -> Set<VideoFormat.Codec> {
        let listed =
            configuration.usesMovieOutput
            ? movieOutput.availableVideoCodecTypes : frames.output.availableVideoCodecTypesForAssetWriter(writingTo: .mov)
        return Set(VideoFormat.Codec.allCases.filter { listed.contains(Self.codec(for: $0)) })
    }

    /// The codec the frames the app writes itself are encoded in.
    ///
    /// - Parameter format: The format.
    /// - Returns: `nil` when the system has no settings for it from the camera's format. HEVC is always
    ///   possible: the app has settings of its own for it (``VideoEncoding/hevcSettings(_:dimensions:frameRate:)``).
    private func frameCodec(for format: VideoFormat) -> AVVideoCodecType? {
        let codec = Self.codec(for: format.codec)
        let isListed = frames.output.availableVideoCodecTypesForAssetWriter(writingTo: .mov).contains(codec)
        return isListed || format.codec == .hevc ? codec : nil
    }

    /// Removes both outputs and the microphone, before the camera is configured for photos. A recording
    /// in progress ends and is reported. Call only on `queue`, inside a configuration transaction.
    func detach() {
        configuration = nil
        // Unlike the movie output, this one doesn't end a recording by itself.
        frames.stop(end: .cameraStopped)
        if session.outputs.contains(frames.output) { session.removeOutput(frames.output) }
        if session.outputs.contains(movieOutput) { session.removeOutput(movieOutput) }
        if let microphone { session.removeInput(microphone) }
        microphone = nil
        sound.detach()
        session.automaticallyConfiguresCaptureDeviceForWideColor = true
    }

    /// Forgets the microphone after the session's teardown removed every input, and ends what the app
    /// writes itself. Call only on `queue`.
    func sessionWasTornDown() {
        configuration = nil
        frames.stop(end: .cameraStopped)
        microphone = nil
        sound.sessionWasTornDown()
        session.automaticallyConfiguresCaptureDeviceForWideColor = true
    }

    /// Adds, changes or removes the microphone. Call only on `queue`, inside a configuration
    /// transaction.
    ///
    /// - Parameters:
    ///   - channels: The channels to record, or `nil` for no sound.
    ///   - id: The chosen microphone, or `nil` for iOS's choice.
    ///   - direction: The built-in microphones' direction, or `nil` for iOS's choice.
    ///   - usesFrontCamera: Whether the camera in use faces the person holding the device.
    ///   - systemProcessing: Whether the system processes the sound as for a video recording.
    /// - Throws: `CaptureError.configurationFailed` when the microphone is refused.
    private func setMicrophone(
        _ channels: VideoSettings.SoundChannels?, id: String?, direction: MicrophoneDirection?, usesFrontCamera: Bool,
        systemProcessing: Bool
    ) throws(CaptureError) {
        guard let channels else {
            if let microphone { session.removeInput(microphone) }
            microphone = nil
            sound.detach()
            return
        }
        sound.prepare(
            microphoneID: id, direction: direction, channels: channels, usesFrontCamera: usesFrontCamera,
            rearAngle: rotation.rearAngle, systemProcessing: systemProcessing)
        if microphone == nil {
            guard let device = AVCaptureDevice.default(for: .audio), let input = try? AVCaptureDeviceInput(device: device),
                session.canAddInput(input)
            else { throw refused(.microphone) }
            session.addInput(input)
            microphone = input
        }
        guard let microphone else { return }
        // Stereo where this microphone and its direction have it, else one channel; never spatial audio, which is
        // processed (docs/plans/1.3.0.md, 5.2).
        let mode: AVCaptureMultichannelAudioMode = sound.asksForStereo(channels) ? .stereo : .none
        microphone.multichannelAudioMode = microphone.isMultichannelAudioModeSupported(mode) ? mode : .none
        if microphone.isWindNoiseRemovalSupported { microphone.isWindNoiseRemovalEnabled = false }
        sound.attach(stereoIsSupported: microphone.isMultichannelAudioModeSupported(.stereo))
    }

    /// The color space a format is recorded in.
    ///
    /// - Parameters:
    ///   - format: The video format.
    ///   - camera: The camera's format.
    /// - Returns: `nil` when the camera's format doesn't have it.
    private static func colorSpace(for format: VideoFormat, format camera: AVCaptureDevice.Format) -> AVCaptureColorSpace? {
        let wanted: [AVCaptureColorSpace] =
            switch format.logCurve {
            case .appleLog: [.appleLog]
            case .appleLog2: [.appleLog2]
            // Rec. 709, the standard every player shows alike; ProRes RAW's color is the editor's.
            case nil: format.isRAW ? camera.supportedColorSpaces : [.sRGB, .P3_D65]
            }
        return wanted.first(where: camera.supportedColorSpaces.contains)
    }

    /// AVFoundation's codec for a format's codec. Each is recorded as itself and never as another: a
    /// file in another codec would not be what the format line says.
    ///
    /// - Parameter codec: The codec.
    /// - Returns: AVFoundation's codec.
    private static func codec(for codec: VideoFormat.Codec) -> AVVideoCodecType {
        switch codec {
        case .proResRAWHQ: .proResRAWHQ
        case .proResRAW: .proResRAW
        case .proRes422HQ: .proRes422HQ
        case .proRes422: .proRes422
        case .proRes422LT: .proRes422LT
        case .proRes422Proxy: .proRes422Proxy
        case .hevc: .hevc
        }
    }

    /// What the camera refused.
    private enum Refusal {
        /// An output of the recording, the camera's format, its lock, its color space, the picture's
        /// connection, the codec, the outputs together, or the microphone.
        case movieOutput, format, lock, colorSpace, picture, codec, cost, microphone
    }

    /// Logs a refusal, each as a fixed text without a value, so that a device's log can be read: a
    /// private value hid the reason when a camera didn't start (2026-12-29).
    ///
    /// - Parameter refusal: What was refused.
    /// - Returns: The error to throw.
    private func refused(_ refusal: Refusal) -> CaptureError {
        switch refusal {
        case .movieOutput: logger.error("Video: the movie output was refused")
        case .format: logger.error("Video: the video format is gone")
        case .lock: logger.error("Video: the camera could not be locked for video")
        case .colorSpace: logger.error("Video: the color space is not supported")
        case .picture: logger.error("Video: the movie has no picture")
        case .codec: logger.error("Video: the codec is not available")
        case .cost: logger.error("Video: the outputs are too much for the camera")
        case .microphone: logger.error("Video: the microphone was refused")
        }
        return .configurationFailed
    }

    // MARK: - Recording

    /// Starts a recording. Call only on `queue`.
    ///
    /// - Parameters:
    ///   - metadata: The items to write into each file. The output keeps them until the next start.
    ///   - file: Where to write, or `nil` for a new temporary file.
    ///   - readableWhileLocked: Whether that temporary file can be opened while the device is locked.
    ///   - look: The look to record through, or `nil` for none.
    ///   - started: Called once, with an error when no file was started.
    func start(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?,
        _ started: @escaping @Sendable (RecordingError?) -> Void
    ) {
        guard session.isRunning, let configuration, !isRecording, recording == nil, !movieOutput.isRecording else {
            started(.notRunning)
            return
        }
        guard configuration.canRecord(look), look == nil || makeRenderer != nil else {
            logger.error("Video: the camera is not ready for the look")
            started(.startFailed)
            return
        }
        let folder = TemporaryFiles.Folder.recording(readableWhileLocked: readableWhileLocked)
        guard let url = try? file ?? TemporaryFiles.app.reserve(in: folder, pathExtension: "mov") else {
            logger.error("Video: no file could be made for the recording")
            started(.startFailed)
            return
        }
        isRecording = true
        sound.recordingWillStart(rearAngle: rotation.rearAngle)
        sound.recordingChanged(true)
        let finished: @Sendable () -> Void = { [weak self] in
            guard let self else { return }
            self.queue.async {
                self.recording = nil
                self.isRecording = false
                self.sound.forward(nil)
                self.sound.recordingChanged(false)
            }
        }
        let didStart: @Sendable (RecordingError?) -> Void = { error in
            if error != nil { finished() }
            started(error)
        }
        // What the camera really does, not only what it was asked for: the file is described with it.
        let stabilization = VideoStabilization.reported(
            outputs(of: configuration).compactMap { $0.connection(with: .video)?.activeVideoStabilizationMode })
        let didEnd: @Sendable (Result<RecordedMovie, RecordingError>) -> Void = { [continuation] result in
            finished()
            switch result {
            case .success(var movie):
                movie.stabilization = stabilization
                continuation.yield(.recordingFinished(movie))
            case .failure(let error): continuation.yield(.recordingFailed(error))
            }
        }
        guard let look, let renderer = makeRenderer?(look.look) else {
            recordUnmodified(
                url, isOnDevice: file == nil, configuration: configuration, metadata: metadata, started: didStart, ended: didEnd)
            return
        }
        // Made first: without it nothing starts, so there is nothing to stop.
        // A ProRes video with a look goes to Pro Video Storage like one without, so that other use of
        // the device's storage doesn't slow it down.
        let inStorage = file == nil && Self.reservedStorage()?.isUsed(for: configuration.format.codec) == true
        guard
            let writer = frameWriter(
                url, configuration: configuration, metadata: metadata, render: renderer, usesReservedStorage: inStorage)
        else {
            TemporaryFiles.app.release(url)
            didStart(.startFailed)
            return
        }
        let both = LookRecording(
            files: look.keepsUnmodified ? [.look, .unmodified] : [.look], started: didStart, ended: didEnd,
            stop: { [weak self] in
                guard let self else { return }
                self.queue.async { self.stop() }
            }, release: { TemporaryFiles.app.release($0) })
        if look.keepsUnmodified {
            if let second = try? look.unmodifiedFile ?? TemporaryFiles.app.reserve(in: folder, pathExtension: "mov") {
                recordUnmodified(
                    second, isOnDevice: look.unmodifiedFile == nil, configuration: configuration, metadata: metadata,
                    started: { both.started(.unmodified, $0) },
                    ended: { both.ended(.unmodified, $0) })
            } else {
                both.started(.unmodified, .startFailed)
            }
        }
        frames.start(url, writer: writer, started: { both.started(.look, $0) }, ended: { both.ended(.look, $0) })
    }

    /// Makes the writer of a video or time-lapse the app writes itself, and has a video's sound sent to
    /// it. Call only on `queue`.
    ///
    /// - Parameters:
    ///   - url: Where it writes.
    ///   - configuration: What the camera is configured to record.
    ///   - metadata: The items to write into the file.
    ///   - render: Draws a frame through a look, or `nil` for the unmodified frames of a time-lapse.
    /// - Returns: `nil` when it is refused, when the camera's format has no settings for the codec, or
    ///   when the video should have sound and can't.
    private func frameWriter(
        _ url: URL, configuration: VideoSessionConfiguration, metadata: [MovieMetadataItem], render: MovieFrameRenderer?,
        usesReservedStorage: Bool = false
    ) -> (any FrameWriting)? {
        // The frames' connection may already turn them, so the file is turned by the rest (FrameTurn).
        let rotation = FrameTurn.angle(
            held: Double(self.rotation.captureAngle ?? 0),
            applied: Double(frames.output.connection(with: .video)?.videoRotationAngle ?? 0))
        if let lapse = configuration.timeLapse {
            return frameCodec(for: configuration.format).flatMap {
                frames.timeLapseWriter(
                    url, configuration: configuration, timeLapse: lapse, codec: $0, rotation: rotation, metadata: metadata,
                    render: render)
            }
        }
        // A video the app writes itself always has a look: the unmodified one is the movie output's.
        guard let render, let codec = frameCodec(for: configuration.format) else { return nil }
        var settings: [[String: Any]] = []
        if configuration.soundChannels != nil {
            settings = sound.writerSettings(uncompressed: configuration.recordsUncompressedSound)
            // Never a silent video that says it has sound.
            guard !settings.isEmpty else { return nil }
            sound.forward { [frames] in frames.append(sound: $0) }
        }
        return frames.videoWriter(
            url, configuration: configuration, codec: codec, soundSettings: settings, rotation: rotation, metadata: metadata,
            render: render, usesReservedStorage: usesReservedStorage)
    }

    /// Records the unmodified picture: the frames of a time-lapse, or everything through the movie
    /// output.
    /// Call only on `queue`.
    ///
    /// - Parameters:
    ///   - url: Where to write.
    ///   - isOnDevice: Whether that is the app's own file on the device, not one on a drive.
    ///   - configuration: What the camera is configured to record.
    ///   - metadata: The items to write into the file.
    ///   - started: Called once, with an error when the file wasn't started.
    ///   - ended: Called once with the end of a file that was started.
    private func recordUnmodified(
        _ url: URL, isOnDevice: Bool, configuration: VideoSessionConfiguration, metadata: [MovieMetadataItem],
        started: @escaping @Sendable (RecordingError?) -> Void,
        ended: @escaping @Sendable (Result<RecordedMovie, RecordingError>) -> Void
    ) {
        guard configuration.usesMovieOutput else {
            let writer = frameWriter(url, configuration: configuration, metadata: metadata, render: nil)
            frames.start(url, writer: writer, started: started, ended: ended)
            return
        }
        if let connection = movieOutput.connection(with: .video), let angle = rotation.captureAngle,
            connection.isVideoRotationAngleSupported(angle)
        {
            connection.videoRotationAngle = angle
        }
        if #available(iOS 27.0, *) {
            // Turning it on where the output doesn't support it raises an exception, and a start fails
            // while iOS is busy with the space (AVCaptureFileOutput.h, AVProVideoStorage.h).
            let storage = Self.reservedStorage()
            let isUsed =
                isOnDevice && movieOutput.isProVideoStorageSupported && storage?.isUsed(for: configuration.format.codec) == true
            // Where iOS records ProRes to the device only there, starting without it raises an exception
            // and ends the app, so nothing is started (``ReservedVideoStorage/isRequired``).
            guard isUsed || !isOnDevice || configuration.format.codec == .hevc || storage?.isRequired != true else {
                logger.error("Video: Pro Video Storage can't be used, which ProRes needs here")
                TemporaryFiles.app.release(url)
                started(.startFailed)
                return
            }
            movieOutput.usesProVideoStorage = isUsed
        }
        movieOutput.metadata = MovieMetadataMapping.items(metadata)
        startMovieOutput(url, isOnDevice: isOnDevice, configuration: configuration, triesBefore: 0, started: started, ended: ended)
    }

    /// Starts the movie output, which is ready for this file, and starts it once more when iOS ends the
    /// file before it started (``MovieOutputEnd/triesAgain(after:triesBefore:isReady:)``). Call only on
    /// `queue`.
    ///
    /// - Parameters:
    ///   - url: Where to write.
    ///   - isOnDevice: Whether that is the app's own file on the device, not one on a drive.
    ///   - configuration: What the camera is configured to record.
    ///   - triesBefore: How often this file was tried before.
    ///   - started: Called once, with an error when the file wasn't started.
    ///   - ended: Called once with the end of a file that was started.
    private func startMovieOutput(
        _ url: URL, isOnDevice: Bool, configuration: VideoSessionConfiguration, triesBefore: Int,
        started: @escaping @Sendable (RecordingError?) -> Void,
        ended: @escaping @Sendable (Result<RecordedMovie, RecordingError>) -> Void
    ) {
        let recording = FileRecording(
            url, logger: logger, started: started,
            refused: { [weak self] refusal, error in
                guard let self else {
                    TemporaryFiles.app.release(url)
                    return started(error)
                }
                self.queue.async {
                    self.recording = nil
                    // iOS no longer uses the file: this is its last callback.
                    let isReady = self.session.isRunning && self.configuration == configuration && !self.movieOutput.isRecording
                    guard MovieOutputEnd.triesAgain(after: refusal, triesBefore: triesBefore, isReady: isReady) else {
                        TemporaryFiles.app.release(url)
                        return started(error)
                    }
                    self.logger.notice("Video: the recording is started once more")
                    // The output writes only where no file is; the place stays reserved.
                    try? FileManager.default.removeItem(at: url)
                    self.startMovieOutput(
                        url, isOnDevice: isOnDevice, configuration: configuration, triesBefore: triesBefore + 1, started: started,
                        ended: ended)
                }
            }, ended: ended)
        self.recording = recording
        // iOS raises an Objective-C exception here for a recording the device doesn't take, which no
        // value says beforehand ("Capturing ProRes on this device requires Pro Video Storage", iPhone 18
        // Pro, 2026-12-29). Uncaught it ends the app, so it is caught and the start fails instead.
        // **Assumption** until the device check "Pro Video Storage": that the output can be used again
        // after it. The exception's text is not logged or shown.
        let refusal = NopeCatchException { [movieOutput] in
            movieOutput.startRecording(to: url, recordingDelegate: recording)
        }
        guard refusal != nil else { return }
        logger.error("Video: iOS refused to start the recording")
        self.recording = nil
        TemporaryFiles.app.release(url)
        // ProRes to the device's own storage is what iOS refuses this way; the camera then says that
        // this format didn't start. An iPhone the model list got wrong also counts as needing the space
        // from now on (``ReservedStorageRequirement/Refusals``).
        guard isOnDevice, configuration.format.codec != .hevc else { return started(.startFailed) }
        ReservedStorageRequirement.Refusals.shared.note()
        started(.formatRefused)
    }

    /// Reads Pro Video Storage, the space the person set aside in iOS Settings for recording at a high
    /// data rate. Reads values only.
    ///
    /// - Returns: The reading, or `nil` where the device or its iOS doesn't have it.
    static func reservedStorage() -> ReservedVideoStorage? {
        guard #available(iOS 27.0, *), AVProVideoStorage.isSupported, let storage = AVProVideoStorage.shared else { return nil }
        return ReservedVideoStorage(
            capacityBytes: Int64(storage.initialCapacity), remainingBytes: Int64(storage.remainingCapacity),
            isBusy: !storage.busyReasons.isEmpty, activities: activities(of: storage.busyReasons),
            isRequired: ReservedStorageRequirement.isRequired(on: ReservedStorageRequirement.deviceModel))
    }

    /// What iOS is doing with Pro Video Storage, from its busy reasons (`AVProVideoStorage.BusyReason`).
    ///
    /// - Parameter reasons: The reasons iOS gives.
    /// - Returns: The same as the package's values. A reason a later iOS adds is left out: the reading
    ///   is still busy.
    @available(iOS 27.0, *)
    static func activities(of reasons: Set<AVProVideoStorage.BusyReason>) -> Set<ReservedVideoStorage.Activity> {
        var activities: Set<ReservedVideoStorage.Activity> = []
        if reasons.contains(.adjustingCapacity) { activities.insert(.resizing) }
        if reasons.contains(.capturing) { activities.insert(.recording) }
        if reasons.contains(.replenishing) { activities.insert(.filling) }
        return activities
    }

    /// Asks the recording to end. Call only on `queue`.
    func stop() {
        if movieOutput.isRecording { movieOutput.stopRecording() }
        frames.stop()
    }

    /// Pauses the recording in progress. Call only on `queue`.
    ///
    /// The movie output goes on in the same file: "This allows you to record multiple media segments that
    /// are not contiguous in time to a single file"
    /// ([Apple: resumeRecording()](https://developer.apple.com/documentation/avfoundation/avcapturefileoutput/resumerecording())).
    /// What it does in each format, ProRes RAW included, isn't checked on a device yet (docs/TESTING.md,
    /// "Pause and resume on a device").
    func pause() {
        if movieOutput.isRecording, !movieOutput.isRecordingPaused { movieOutput.pauseRecording() }
        frames.pause()
    }

    /// Goes on with the paused recording. Call only on `queue`.
    func resume() {
        if movieOutput.isRecording, movieOutput.isRecordingPaused { movieOutput.resumeRecording() }
        frames.resume()
    }
}

/// One file of the movie output: receives its callbacks and reports the start and the end, each
/// once.
///
/// `@unchecked Sendable`: its only mutable state is behind a lock.
final class FileRecording: NSObject, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    /// The file, as it was asked for: the output may spell its place another way.
    private let url: URL

    /// The capture log: fixed sentences only.
    private let logger: Logger

    /// Called once with the start, until then; `nil` afterwards.
    private let started: OSAllocatedUnfairLock<(@Sendable (RecordingError?) -> Void)?>

    /// Called instead of the start when iOS ends the file before it started.
    private let refused: @Sendable (MovieOutputEnd.StartRefusal, RecordingError) -> Void

    /// Called once with the end of a file that was started.
    private let ended: @Sendable (Result<RecordedMovie, RecordingError>) -> Void

    /// Where in the file it was paused, in seconds.
    private let pauses = OSAllocatedUnfairLock<[Double]>(initialState: [])

    /// Creates the delegate of one recording.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - logger: The capture log.
    ///   - started: Called once, when the file has started.
    ///   - refused: Called instead, with iOS's reason and the start's error, when iOS ended the file
    ///     before. What is left of the file is the caller's to delete.
    ///   - ended: Called once with the end of a file that was started.
    init(
        _ url: URL, logger: Logger, started: @escaping @Sendable (RecordingError?) -> Void,
        refused: @escaping @Sendable (MovieOutputEnd.StartRefusal, RecordingError) -> Void,
        ended: @escaping @Sendable (Result<RecordedMovie, RecordingError>) -> Void
    ) {
        self.url = url
        self.logger = logger
        self.started = OSAllocatedUnfairLock(initialState: started)
        self.refused = refused
        self.ended = ended
    }

    /// Takes the start's callback, which is then used up.
    ///
    /// - Returns: The callback, or `nil` when the start was reported.
    private func takeStarted() -> (@Sendable (RecordingError?) -> Void)? {
        started.withLock { callback in
            defer { callback = nil }
            return callback
        }
    }

    /// Writes down why nothing was recorded: the person only reads that nothing was.
    ///
    /// - Parameter reason: iOS's reason.
    private func logRefusal(_ reason: MovieOutputEnd.StartRefusal) {
        switch reason {
        case .notRunning: logger.error("Video: nothing recorded, the camera wasn't running")
        case .reconfigured: logger.error("Video: nothing recorded, the camera was set up again")
        case .interrupted: logger.error("Video: nothing recorded, the camera was interrupted")
        case .noCamera: logger.error("Video: nothing recorded, the camera was gone")
        case .servicesReset: logger.error("Video: nothing recorded, the media services were restarted")
        case .noEncoder: logger.error("Video: nothing recorded, no encoder")
        case .tooMuch: logger.error("Video: nothing recorded, the outputs are too much for the camera")
        case .gap: logger.error("Video: nothing recorded, a gap in the frames or the sound")
        case .noData: logger.error("Video: nothing recorded, no frame came")
        case .memory: logger.error("Video: nothing recorded, too little memory")
        case .storageFull: logger.error("Video: nothing recorded, no space left")
        case .unknown: logger.error("Video: nothing recorded, iOS gave no reason")
        case .other: logger.error("Video: nothing recorded, for a reason not listed")
        }
    }

    /// Reports the start.
    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        takeStarted()?(nil)
    }

    /// Notes how much was recorded before a pause, so that a gap there isn't taken for missing frames
    /// (`RecordedMovie.pauses`).
    func fileOutput(_ output: AVCaptureFileOutput, didPauseRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        let seconds = output.recordedDuration.seconds
        pauses.withLock { $0.append(seconds) }
    }

    /// Reports the end: a complete file as the recording, anything else as a failure, with the file
    /// deleted. An end before the start was reported is a refused start.
    func fileOutput(
        _ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection],
        error: (any Error)?
    ) {
        let outcome = MovieOutputEnd.outcome(of: error.map { $0 as NSError })
        let start = takeStarted()
        switch outcome {
        case .finished(let end):
            start?(nil)
            ended(
                .success(
                    RecordedMovie(
                        url: url, duration: output.recordedDuration.seconds, byteCount: output.recordedFileSize, systemEnd: end,
                        pauses: pauses.withLock { $0 })))
        case .failed(let failure):
            guard start == nil else {
                let refusal = MovieOutputEnd.startRefusal(of: error.map { $0 as NSError })
                logRefusal(refusal)
                return refused(refusal, failure == .storageFull ? .storageFull : .startFailed)
            }
            TemporaryFiles.app.release(url)
            ended(.failure(failure))
        }
    }
}

extension AVCaptureDevice.Format {
    /// The apertures and priority modes the camera takes in this format, for photos or video. Before
    /// iOS 27 the aperture is fixed and there is no priority mode (``OlderSystemFallbacks``).
    ///
    /// - Parameter lensAperture: The camera's own `lensAperture`, used where the format reports no range.
    /// - Returns: What the format supports.
    func exposureSupport(lensAperture: Double) -> FormatExposureSupport {
        guard #available(iOS 27.0, *) else {
            return FormatExposureSupport(
                aperture: OlderSystemFallbacks.aperture(minimum: nil, maximum: nil, stops: [], lensAperture: lensAperture),
                supportsShutterPriority: false, supportsISOPriority: false, supportsAperturePriority: false)
        }
        return FormatExposureSupport(
            aperture: OlderSystemFallbacks.aperture(
                minimum: Double(minLensAperture), maximum: Double(maxLensAperture),
                stops: recommendedLensApertureStops.map { Double($0) }, lensAperture: lensAperture),
            supportsShutterPriority: supportsExposureModeCustom(
                lensAperture: AVCaptureDevice.autoLensAperture, duration: AVCaptureDevice.currentExposureDuration,
                iso: AVCaptureDevice.autoISO),
            supportsISOPriority: supportsExposureModeCustom(
                lensAperture: AVCaptureDevice.autoLensAperture, duration: AVCaptureDevice.autoExposureDuration,
                iso: AVCaptureDevice.currentISO),
            supportsAperturePriority: maxLensAperture > minLensAperture
                && supportsExposureModeCustom(
                    lensAperture: AVCaptureDevice.currentLensAperture, duration: AVCaptureDevice.autoExposureDuration,
                    iso: AVCaptureDevice.autoISO))
    }
}
