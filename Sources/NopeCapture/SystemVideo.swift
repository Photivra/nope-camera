import AVFoundation
import NopeCore
import os

// Hardware adapter: every call here needs a camera, so this file is listed in
// scripts/coverage-exclusions.txt and verified on a device (docs/TESTING.md, "On-device checks").
// Decisions are made in tested files: VideoCatalog (which formats, and which one records a plan),
// VideoSessionConfiguration (what to configure), MovieOutputEnd (how a recording ended) and
// TimeLapseWriter (a time-lapse's file).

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

    /// The time scale of a frame's duration: every whole frame rate divides it exactly enough.
    private static let frameTimescale: Int32 = 600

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

    /// Writes a time-lapse, in the movie output's place.
    private let timeLapse: SystemTimeLapse

    /// What the session is configured to record, or `nil` outside Video. Queue-confined.
    private var configuration: VideoSessionConfiguration?

    /// The audio session, the level meter and the headphones.
    let sound: SystemSound

    /// The microphone, in the session only while a recording would have sound. Queue-confined.
    private var microphone: AVCaptureDeviceInput?

    /// The recording in progress; the output keeps no reference to its delegate.
    /// Queue-confined.
    private var recording: FileRecording?

    /// Creates the video side for a session.
    ///
    /// - Parameters:
    ///   - session: The capture session.
    ///   - queue: The session queue.
    ///   - rotation: The viewfinder's rotation.
    ///   - continuation: Where the recording's end is sent.
    ///   - soundQueueLabel: The label of the queue the sound arrives on.
    ///   - framesQueueLabel: The label of the queue a time-lapse's frames arrive on.
    ///   - logger: The capture's log.
    init(
        session: AVCaptureSession, queue: DispatchQueue, rotation: PreviewRotation,
        continuation: AsyncStream<CaptureEvent>.Continuation, soundQueueLabel: String, framesQueueLabel: String,
        logger: Logger
    ) {
        self.session = session
        self.queue = queue
        self.rotation = rotation
        self.continuation = continuation
        self.logger = logger
        timeLapse = SystemTimeLapse(queueLabel: framesQueueLabel, continuation: continuation)
        sound = SystemSound(session: session, queue: queue, soundQueueLabel: soundQueueLabel, logger: logger)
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
                supportsHDR: colors.contains(.HLG_BT2020),
                supportsStabilization: format.isVideoStabilizationModeSupported(.standard),
                isBinned: format.isVideoBinned, fieldOfViewDegrees: Double(format.videoFieldOfView),
                isoRange: Double(format.minISO)...Double(max(format.minISO, format.maxISO)),
                exposureDurationRange: format.minExposureDuration.seconds...max(
                    format.minExposureDuration.seconds, format.maxExposureDuration.seconds))
        }
    }

    // MARK: - The session

    /// Adds the movie output, or a time-lapse's own, and the microphone, and sets the camera's format. Call only on
    /// `queue`, inside a configuration transaction, with the camera attached and the photo
    /// output removed.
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
        let isTimeLapse = configuration.timeLapse != nil
        let output: AVCaptureOutput = isTimeLapse ? timeLapse.output : movieOutput
        let other: AVCaptureOutput = isTimeLapse ? movieOutput : timeLapse.output
        if session.outputs.contains(other) { session.removeOutput(other) }
        if !session.outputs.contains(output) {
            guard session.canAddOutput(output) else { throw refused("the movie output was refused") }
            session.addOutput(output)
        }
        try setMicrophone(configuration.soundChannels, id: configuration.microphoneID)
        guard device.formats.indices.contains(configuration.formatIndex) else {
            throw refused("the video format is gone")
        }
        do {
            try device.lockForConfiguration()
        } catch {
            throw refused("the camera could not be locked for video")
        }
        defer { device.unlockForConfiguration() }
        let format = device.formats[configuration.formatIndex]
        device.activeFormat = format
        // HDR combines or tone maps frames; it stays off in every format but HDR's own, in whose
        // color space the camera ignores this property: HDR "is effectively always on and can't be
        // disabled" (Apple's documentation for `isVideoHDREnabled`). Setting it by hand needs the
        // automatic choice off first (AVCaptureDevice.h, `videoHDREnabled`).
        device.automaticallyAdjustsVideoHDREnabled = false
        if format.isVideoHDRSupported { device.isVideoHDREnabled = false }
        guard let color = Self.colorSpace(for: configuration.format, format: format) else {
            throw refused("the color space is not supported")
        }
        device.activeColorSpace = color
        // A fixed rate: the shortest and the longest frame are the same. The automatic frame rate
        // must be off, or setting one raises an exception.
        if format.isAutoVideoFrameRateSupported { device.isAutoVideoFrameRateEnabled = false }
        let frame = CMTime(
            value: CMTimeValue(Self.frameTimescale), timescale: Self.frameTimescale * Int32(configuration.frameRate))
        device.activeVideoMinFrameDuration = frame
        device.activeVideoMaxFrameDuration = frame
        device.videoZoomFactor = 1
        if device.isGeometricDistortionCorrectionSupported {
            device.isGeometricDistortionCorrectionEnabled = configuration.correctsDistortion
        }
        if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
        if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
        if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
            device.whiteBalanceMode = .continuousAutoWhiteBalance
        }
    }

    /// Sets the codec and the connection's switches, once the camera's format is committed. Call
    /// only on `queue`.
    ///
    /// - Parameter configuration: What to configure.
    /// - Throws: `CaptureError.configurationFailed` when the output can't write the codec from
    ///   this format: a recording in another codec would not be what the format line says.
    func prepareOutput(_ configuration: VideoSessionConfiguration) throws(CaptureError) {
        let output: AVCaptureOutput = configuration.timeLapse == nil ? movieOutput : timeLapse.output
        guard let connection = output.connection(with: .video) else { throw refused("the movie has no picture") }
        if configuration.timeLapse == nil {
            guard let codec = movieCodec(for: configuration.format) else { throw refused("the codec is not available") }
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
            movieOutput.movieFragmentInterval = CMTime(seconds: Self.fragmentSeconds, preferredTimescale: Self.frameTimescale)
            // The app adds no metadata of its own; what iOS writes is read back before the file is
            // saved (MovieAllowlist).
            movieOutput.metadata = []
            // The way the phone is held is the track's transform, never a timed metadata track
            // (docs/plans/1.3.0.md, 3.2).
            movieOutput.setRecordsVideoOrientationAndMirroringChangesAsMetadataTrack(false, for: connection)
        } else {
            timeLapse.prepare()
            guard timeLapseCodec(for: configuration.format) != nil else { throw refused("the codec is not available") }
        }
        self.configuration = configuration
        if connection.isVideoStabilizationSupported {
            connection.preferredVideoStabilizationMode = configuration.stabilizes ? .standard : .off
        }
        // As a front photo, a front recording starts unmirrored (issue #45).
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = false
        }
    }

    /// The codec the movie output writes a format in.
    ///
    /// - Parameter format: The format.
    /// - Returns: `nil` when it can't from the camera's format.
    private func movieCodec(for format: VideoFormat) -> AVVideoCodecType? {
        Self.codecs(for: format.codec).first(where: movieOutput.availableVideoCodecTypes.contains)
    }

    /// The codec a time-lapse is written in.
    ///
    /// - Parameter format: The format.
    /// - Returns: `nil` when the system has no settings for it from the camera's format.
    private func timeLapseCodec(for format: VideoFormat) -> AVVideoCodecType? {
        Self.codecs(for: format.codec).first(
            where: timeLapse.output.availableVideoCodecTypesForAssetWriter(writingTo: .mov).contains)
    }

    /// Removes the movie output, a time-lapse's own and the microphone, before the camera is configured for photos.
    /// A recording in progress ends and is reported. Call only on `queue`, inside a configuration
    /// transaction.
    func detach() {
        configuration = nil
        // Unlike the movie output, this one doesn't end a recording by itself.
        timeLapse.stop(end: .cameraStopped)
        if session.outputs.contains(timeLapse.output) { session.removeOutput(timeLapse.output) }
        if session.outputs.contains(movieOutput) { session.removeOutput(movieOutput) }
        if let microphone { session.removeInput(microphone) }
        microphone = nil
        sound.detach()
        session.automaticallyConfiguresCaptureDeviceForWideColor = true
    }

    /// Forgets the microphone after the session's teardown removed every input, and ends a
    /// time-lapse. Call only on `queue`.
    func sessionWasTornDown() {
        configuration = nil
        timeLapse.stop(end: .cameraStopped)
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
    /// - Throws: `CaptureError.configurationFailed` when the microphone is refused.
    private func setMicrophone(_ channels: VideoSettings.SoundChannels?, id: String?) throws(CaptureError) {
        guard let channels else {
            if let microphone { session.removeInput(microphone) }
            microphone = nil
            sound.detach()
            return
        }
        sound.prepare(microphoneID: id)
        if microphone == nil {
            guard let device = AVCaptureDevice.default(for: .audio), let input = try? AVCaptureDeviceInput(device: device),
                session.canAddInput(input)
            else { throw refused("the microphone was refused") }
            session.addInput(input)
            microphone = input
        }
        guard let microphone else { return }
        // Stereo where this microphone has it, else one channel; never spatial audio, which is
        // processed (docs/plans/1.3.0.md, 5.2).
        let mode: AVCaptureMultichannelAudioMode = channels == .stereo ? .stereo : .none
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
            case nil where format.isHDR: [.HLG_BT2020]
            case nil: format == .proResRAW ? camera.supportedColorSpaces : [.sRGB, .P3_D65]
            }
        return wanted.first(where: camera.supportedColorSpaces.contains)
    }

    /// The codecs that write a format's codec, best first.
    ///
    /// - Parameter codec: The codec.
    /// - Returns: AVFoundation's codecs.
    private static func codecs(for codec: VideoFormat.Codec) -> [AVVideoCodecType] {
        switch codec {
        case .proResRAW: [.proResRAWHQ, .proResRAW]
        case .proRes422HQ: [.proRes422HQ]
        case .hevc: [.hevc]
        }
    }

    /// Logs a refusal.
    ///
    /// - Parameter reason: What was refused: a fixed text, never a value.
    /// - Returns: The error to throw.
    private func refused(_ reason: StaticString) -> CaptureError {
        let text = reason.description
        logger.error("Video: \(text, privacy: .private)")
        return .configurationFailed
    }

    // MARK: - Recording

    /// Starts a recording. Call only on `queue`.
    ///
    /// - Parameters:
    ///   - metadata: The items to write into the file. The output keeps them until the next start.
    ///   - file: Where to write, or `nil` for a new temporary file.
    ///   - readableWhileLocked: Whether that temporary file can be opened while the device is locked.
    ///   - started: Called once, with an error when no file was started.
    func start(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, _ started: @escaping @Sendable (RecordingError?) -> Void
    ) {
        guard session.isRunning, let configuration, recording == nil, !movieOutput.isRecording else {
            started(.notRunning)
            return
        }
        let folder = TemporaryFiles.Folder.recording(readableWhileLocked: readableWhileLocked)
        guard let url = try? file ?? TemporaryFiles.app.reserve(in: folder, pathExtension: "mov") else {
            logger.error("Video: no file could be made for the recording")
            started(.startFailed)
            return
        }
        if let lapse = configuration.timeLapse {
            // Checked when the output was prepared.
            guard let codec = timeLapseCodec(for: configuration.format) else {
                TemporaryFiles.app.release(url)
                started(.startFailed)
                return
            }
            timeLapse.start(
                url, configuration: configuration, timeLapse: lapse, codec: codec, rotation: Double(rotation.captureAngle ?? 0),
                metadata: metadata, started: started)
            return
        }
        if let connection = movieOutput.connection(with: .video), let angle = rotation.captureAngle,
            connection.isVideoRotationAngleSupported(angle)
        {
            connection.videoRotationAngle = angle
        }
        let recording = FileRecording(started: started, continuation: continuation) { [weak self] in
            guard let self else { return }
            self.queue.async {
                self.recording = nil
                self.sound.recordingChanged(false)
            }
        }
        self.recording = recording
        sound.recordingChanged(true)
        movieOutput.metadata = MovieMetadataMapping.items(metadata)
        movieOutput.startRecording(to: url, recordingDelegate: recording)
    }

    /// Asks the recording to end. Call only on `queue`.
    func stop() {
        if movieOutput.isRecording { movieOutput.stopRecording() }
        timeLapse.stop()
    }
}

/// One recording: receives the movie output's callbacks and reports the start and the end, each
/// once.
///
/// `@unchecked Sendable`: its only mutable state is behind a lock.
final class FileRecording: NSObject, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    /// Called once with the start, until then; `nil` afterwards.
    private let started: OSAllocatedUnfairLock<(@Sendable (RecordingError?) -> Void)?>

    /// Feeds the camera's events.
    private let continuation: AsyncStream<CaptureEvent>.Continuation

    /// Called when the recording has ended.
    private let ended: @Sendable () -> Void

    /// Creates the delegate of one recording.
    ///
    /// - Parameters:
    ///   - started: Called once, with an error when no file was started.
    ///   - continuation: Where the end is sent.
    ///   - ended: Called when the recording has ended.
    init(
        started: @escaping @Sendable (RecordingError?) -> Void, continuation: AsyncStream<CaptureEvent>.Continuation,
        ended: @escaping @Sendable () -> Void
    ) {
        self.started = OSAllocatedUnfairLock(initialState: started)
        self.continuation = continuation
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

    /// Reports the start.
    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        takeStarted()?(nil)
    }

    /// Reports the end: a complete file as `CaptureEvent.recordingFinished`, anything else as a
    /// failure, with the file deleted. An end before the start was reported is the start's error.
    func fileOutput(
        _ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection],
        error: (any Error)?
    ) {
        ended()
        let outcome = MovieOutputEnd.outcome(of: error.map { $0 as NSError })
        let start = takeStarted()
        switch outcome {
        case .finished(let end):
            start?(nil)
            continuation.yield(
                .recordingFinished(
                    RecordedMovie(
                        url: outputFileURL, duration: output.recordedDuration.seconds, byteCount: output.recordedFileSize,
                        systemEnd: end)))
        case .failed(let failure):
            TemporaryFiles.app.release(outputFileURL)
            if let start {
                start(failure == .storageFull ? .storageFull : .startFailed)
            } else {
                continuation.yield(.recordingFailed(failure))
            }
        }
    }
}
