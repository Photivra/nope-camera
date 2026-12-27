import Foundation
import os

/// A ``CaptureBackend`` that returns fixed answers instead of talking to hardware.
///
/// Stability: stable since 1.2.
///
/// Use it in tests, SwiftUI previews and UI tests. It never shows a system prompt, has no
/// live picture, and returns a small placeholder instead of a real photo. As a
/// ``ManualCaptureBackend`` it accepts every control without changing anything, reports its
/// ``reading`` (``placeholderReading`` by default) when readings are turned on, and returns one
/// placeholder per bracket frame. As a ``LightCaptureBackend`` it reports the torch on at the level asked for, or
/// ``TorchStatus/unavailable`` when created with `torchAvailable: false`. Like a camera, it sends
/// ``CaptureEvent/exposureStarted`` for each photo it takes, and returns each photo with a small
/// preview (``placeholderPreview``) unless created with `deliversPreview: false`.
///
/// ```swift
/// let backend = SimulatedCaptureBackend(
///     permission: .notDetermined,
///     permissionAfterRequest: .authorized,
///     capabilities: DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")]),
///     capturePreference: .bayerRAWWhereAvailable
/// )
/// let model = CameraModel(backend: backend)
/// ```
public struct SimulatedCaptureBackend: ManualCaptureBackend, LightCaptureBackend, VideoCaptureBackend {
    /// The bytes of every simulated photo. They are not an image file.
    public static let placeholderPhotoData = Data("simulated photo".utf8)

    /// The preview returned with every simulated photo while ``deliversPreview`` is on: 4 × 3
    /// pixels of one warm orange, so it can't be taken for the simulated saved thumbnail's
    /// gray-blue.
    public static let placeholderPreview = PhotoThumbnail(
        width: 4, height: 3, rgba: Data(Array(repeating: [UInt8]([200, 120, 40, 255]), count: 12).joined()))

    /// The size reported for a simulated photo when the lens lists no photo sizes: 12 MP, 4:3.
    public static let placeholderDimensions = PhotoDimensions(width: 4032, height: 3024)

    /// The reading sent when readings are turned on: ISO 100, 1/120 s, on target, focus in the
    /// middle, f/1.8 and 5200 K.
    public static let placeholderReading = ExposureReading(
        iso: 100, exposureDuration: 1.0 / 120.0, exposureOffset: 0, lensPosition: 0.5, aperture: 1.8,
        whiteBalance: WhiteBalance(temperature: 5200))

    /// The permission reported before any request.
    public let permission: CameraPermission

    /// The permission reported after ``requestPermission()``.
    public let permissionAfterRequest: CameraPermission

    /// The capabilities reported by ``deviceCapabilities()``.
    public let capabilities: DeviceCapabilities

    /// The app's capture preference, as the real backend reports it from the app's
    /// ``CaptureOptions`` (decision 211, item A11).
    public let capturePreference: CapturePreference

    /// The error ``startSession(_:)`` throws, or `nil` to succeed.
    public let startError: CaptureError?

    /// The error ``capturePhoto(_:)`` throws, or `nil` to succeed.
    public let captureError: CaptureError?

    /// Events emitted each time ``startSession(_:)`` succeeds, for example an interruption.
    public let eventsAfterStart: [CaptureEvent]

    /// Whether the system allows the torch; `false` simulates a device too hot for it.
    public let torchAvailable: Bool

    /// How long ``capturePhoto(_:)`` takes, in seconds: zero, or a camera slow enough for a tap
    /// on the shutter in burst mode to end before a second photo (docs/design/BURST.md, 5.2).
    public let captureSeconds: Double

    /// The number, from 1, of the one photo request that fails with ``CaptureError/captureFailed``,
    /// or `nil` for none: a camera that fails part-way through a burst, as a second RAW request did
    /// on an iPad Air 5 (issue 29b of the 1.1 device findings). The requests before and after it
    /// succeed, so a photo taken after the failure shows. Requests are counted by ``requestLog``.
    public let failingCapture: Int?

    /// The error ``captureComparison(_:)`` throws, or `nil` to succeed.
    public let comparisonError: CaptureError?

    /// Whether each photo comes with ``placeholderPreview``, as a camera's does when the app
    /// asks for one; `false` simulates a camera that delivers none, for the neutral Saving tile
    /// (issue #129).
    public let deliversPreview: Bool

    /// Each photo or bracket request's ``CaptureRequest/silent``, in the order asked for, so a
    /// test can see that Shutter Sound reaches the capture (issue #128). Copies of this backend
    /// share it.
    public let requestLog: SimulatedRequestLog

    /// The event stream. It carries ``eventsAfterStart`` and anything sent with ``emit(_:)``.
    public let events: AsyncStream<CaptureEvent>

    /// What the lenses can record. ``VideoCapabilities/none``, the default, is a camera without
    /// Video.
    public let recordable: VideoCapabilities

    /// The microphone access, and what a request for it gives.
    public let microphone: MicrophoneAccess

    /// The error ``startRecording(metadata:to:readableWhileLocked:look:)`` throws, or `nil` to succeed.
    public let recordingError: RecordingError?

    /// The space kept free for ProRes, or `nil` for a device without it.
    public let reservedStorage: ReservedVideoStorage?

    /// The file the recording in progress was asked to write, or `nil` for one of its own, and its
    /// look.
    let recordingInProgress = OSAllocatedUnfairLock<(file: URL?, look: RecordingLook?)>(initialState: (nil, nil))

    /// The format of a photo during a recording, from the last video request.
    let videoPhotos = OSAllocatedUnfairLock<CaptureFormat?>(initialState: nil)

    /// How far short of a focus position the simulated lens stops, on the 0 to 1 scale
    /// (``setFocus(lensPosition:)``): 0 reaches every position, so tests can also cover a lens
    /// whose reported focus differs from the plan.
    public let focusShortfall: Double

    /// What a white balance measurement reports (``measureWhiteBalance()``), or `nil` for a
    /// camera that gives no usable value.
    public let measuredWhiteBalance: MeasuredWhiteBalance?

    /// The measurement a simulated camera reports unless told otherwise: 4300 K with a tint of 12.
    /// Invented values, of no real light.
    public static let placeholderMeasuredWhiteBalance = MeasuredWhiteBalance(temperature: 4300, tint: 12)

    /// A ``SimulatedPreviewSource``: there is no video.
    public let previewSource: (any CameraPreviewSource)?

    /// Feeds ``events``.
    private let continuation: AsyncStream<CaptureEvent>.Continuation

    /// The readings stream: ``reading``, ``readingCount`` times, each time readings are turned
    /// on.
    public let exposureReadings: AsyncStream<ExposureReading>

    /// The reading sent when readings are turned on.
    public let reading: ExposureReading

    /// How many times ``reading`` is sent when readings are turned on.
    public let readingCount: Int

    /// The readings sent in order when readings are turned on, in place of ``reading``; empty to
    /// send ``reading``. A scene that changes, such as a lens sweeping into its nearest focus.
    public let readingSequence: [ExposureReading]

    /// The time between two readings sent, in seconds: 0 sends them all at once; more sends
    /// them as a camera does, one after another (``ExposureReading`` arrive at most four a
    /// second on a device).
    public let readingInterval: Double

    /// Feeds ``exposureReadings``.
    private let readingsContinuation: AsyncStream<ExposureReading>.Continuation

    /// The live analyses: ``placeholderAnalysis(for:)`` each time analysis is asked for.
    public let frameAnalyses: AsyncStream<FrameAnalysis>

    /// Feeds ``frameAnalyses``.
    let analysesContinuation: AsyncStream<FrameAnalysis>.Continuation

    /// The live readout's values: ``placeholderStats`` each time they are turned on.
    public let statsReadings: AsyncStream<CameraStatsReading>

    /// Feeds ``statsReadings``.
    let statsContinuation: AsyncStream<CameraStatsReading>.Continuation

    /// The sound events: ``placeholderSoundStatus`` and ``placeholderSoundLevels`` each time the
    /// camera starts with sound, and anything sent with ``emitSound(_:)``.
    public let soundEvents: AsyncStream<SoundEvent>

    /// Feeds ``soundEvents``.
    let soundContinuation: AsyncStream<SoundEvent>.Continuation

    /// Creates a simulated backend.
    ///
    /// - Parameters:
    ///   - permission: The permission reported before any request.
    ///   - permissionAfterRequest: The permission reported after a request. Defaults to
    ///     `permission`, as if the person dismissed the prompt without changing anything.
    ///   - capabilities: The capabilities to report. Defaults to ``DeviceCapabilities/none``.
    ///   - startError: The error starting the camera throws, or `nil` to succeed.
    ///   - captureError: The error taking a photo throws, or `nil` to succeed.
    ///   - eventsAfterStart: Events to emit each time the camera starts.
    ///   - reading: The reading to report, for example a dim scene. Defaults to
    ///     ``placeholderReading``.
    ///   - readingCount: How many times to report it when readings turn on, for example enough
    ///     for the close-up suggestion. Defaults to 1.
    ///   - readingSequence: Readings to report in order instead, or none. Defaults to none.
    ///   - readingInterval: Seconds between two readings; 0, the default, sends them at once.
    ///   - torchAvailable: Whether the system allows the torch. Defaults to `true`.
    ///   - comparisonError: The error taking the comparison shot's second photo throws, or
    ///     `nil` to succeed.
    ///   - captureSeconds: How long taking a photo takes, in seconds. Defaults to 0.
    ///   - failingCapture: The number, from 1, of the one photo request that fails, or `nil`, the
    ///     default, for none.
    ///   - focusShortfall: How far short of each focus position the simulated lens stops, from 0;
    ///     0 by default.
    ///   - measuredWhiteBalance: What a white balance measurement reports, or `nil` for none.
    ///     Defaults to ``placeholderMeasuredWhiteBalance``.
    ///   - deliversPreview: Whether each photo comes with a preview. Defaults to `true`.
    ///   - recordable: What the lenses can record. Defaults to nothing: a camera without Video.
    ///   - microphone: The microphone access before and after a request. Defaults to allowed.
    ///   - recordingError: The error starting a recording throws, or `nil` to succeed.
    ///   - reservedStorage: The space kept free for ProRes. Defaults to `nil`, a device without it.
    ///   - requestLog: Where each request's silence is recorded. Defaults to a new log.
    ///   - capturePreference: The app's capture preference (``CaptureOptions/preference``).
    ///     Required: the package has no default (decision 209).
    public init(
        permission: CameraPermission,
        permissionAfterRequest: CameraPermission? = nil,
        capabilities: DeviceCapabilities = .none,
        startError: CaptureError? = nil,
        captureError: CaptureError? = nil,
        eventsAfterStart: [CaptureEvent] = [],
        reading: ExposureReading = placeholderReading,
        readingCount: Int = 1,
        readingSequence: [ExposureReading] = [],
        readingInterval: Double = 0,
        torchAvailable: Bool = true,
        comparisonError: CaptureError? = nil,
        captureSeconds: Double = 0,
        failingCapture: Int? = nil,
        focusShortfall: Double = 0,
        measuredWhiteBalance: MeasuredWhiteBalance? = placeholderMeasuredWhiteBalance,
        deliversPreview: Bool = true,
        recordable: VideoCapabilities = .none,
        microphone: MicrophoneAccess = .allowed,
        recordingError: RecordingError? = nil,
        reservedStorage: ReservedVideoStorage? = nil,
        requestLog: SimulatedRequestLog = SimulatedRequestLog(),
        capturePreference: CapturePreference
    ) {
        self.capturePreference = capturePreference
        self.requestLog = requestLog
        self.deliversPreview = deliversPreview
        self.recordable = recordable
        self.microphone = microphone
        self.recordingError = recordingError
        self.reservedStorage = reservedStorage
        self.focusShortfall = focusShortfall
        self.measuredWhiteBalance = measuredWhiteBalance
        self.comparisonError = comparisonError
        self.captureSeconds = captureSeconds
        self.failingCapture = failingCapture
        self.reading = reading
        self.readingCount = readingCount
        self.readingSequence = readingSequence
        self.readingInterval = readingInterval
        self.permission = permission
        self.permissionAfterRequest = permissionAfterRequest ?? permission
        self.capabilities = capabilities
        self.startError = startError
        self.captureError = captureError
        self.eventsAfterStart = eventsAfterStart
        self.torchAvailable = torchAvailable
        (events, continuation) = AsyncStream.makeStream(of: CaptureEvent.self)
        (exposureReadings, readingsContinuation) = AsyncStream.makeStream(of: ExposureReading.self)
        (frameAnalyses, analysesContinuation) = AsyncStream.makeStream(of: FrameAnalysis.self)
        (statsReadings, statsContinuation) = AsyncStream.makeStream(of: CameraStatsReading.self)
        (soundEvents, soundContinuation) = AsyncStream.makeStream(of: SoundEvent.self)
        previewSource = SimulatedPreviewSource()
    }

    /// Sends an event to ``events``, as if the system reported it.
    ///
    /// - Parameter event: The event to send.
    public func emit(_ event: CaptureEvent) {
        continuation.yield(event)
    }

    /// Ends ``events`` and ``exposureReadings``, so ``CameraModel/observeEvents()`` and
    /// ``ManualControlsModel/observeReadings()`` return once they have applied everything sent
    /// so far. Also ends ``frameAnalyses``, ``statsReadings`` and ``soundEvents``.
    public func finishEvents() {
        continuation.finish()
        readingsContinuation.finish()
        analysesContinuation.finish()
        statsContinuation.finish()
        soundContinuation.finish()
    }

    /// Returns ``permission``.
    public func currentPermission() async -> CameraPermission {
        permission
    }

    /// Returns ``permissionAfterRequest`` without showing a prompt.
    public func requestPermission() async -> CameraPermission {
        permissionAfterRequest
    }

    /// Returns ``capabilities``.
    public func deviceCapabilities() async -> DeviceCapabilities {
        capabilities
    }

    /// Throws ``startError`` if set; otherwise emits ``eventsAfterStart``.
    ///
    /// - Parameter request: Ignored.
    /// - Throws: ``startError``.
    public func startSession(_ request: CaptureRequest) async throws(CaptureError) {
        if let startError { throw startError }
        for event in eventsAfterStart { continuation.yield(event) }
    }

    /// Does nothing: there is no camera to stop.
    public func stopSession() async {}

    /// The RAW clipping of every simulated RAW photo: 12 million photosites, 0.4% clipped
    /// highlights and 0.1% clipped shadows, in the proportions of an RGGB pattern.
    public static let placeholderClipping = RAWClippingResult.measured(
        RAWClipping(channels: [
            RAWClipping.Channel(color: .red, photosites: 3_000_000, highlights: 12_000, shadows: 3_000),
            RAWClipping.Channel(color: .green, photosites: 6_000_000, highlights: 24_000, shadows: 6_000),
            RAWClipping.Channel(color: .blue, photosites: 3_000_000, highlights: 12_000, shadows: 3_000),
        ]))

    /// Returns a placeholder photo for the request, or throws ``captureError`` (or
    /// ``CaptureError/captureFailed`` for request number ``failingCapture``). A photo that is
    /// taken first sends ``CaptureEvent/exposureStarted``, as the camera's "will capture" moment.
    ///
    /// - Parameter request: The lens and format of the photo.
    /// - Returns: ``placeholderPhotoData`` labeled with the request's format and lens, the
    ///   lens's largest photo size (or ``placeholderDimensions``), 1/60 s and ISO 100; for Bayer
    ///   RAW, ``placeholderPhotoData`` is also the reference RAW image data. It carries
    ///   ``placeholderPreview`` while ``deliversPreview`` is on.
    /// - Throws: ``captureError``, or ``CaptureError/captureFailed`` for request number
    ///   ``failingCapture``.
    public func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        let number = requestLog.record(silent: request.silent)
        let error = captureError ?? (number == failingCapture ? CaptureError.captureFailed : nil)
        if error == nil { continuation.yield(.exposureStarted) }
        if captureSeconds > 0 { try? await Task.sleep(for: .seconds(captureSeconds)) }
        if let error { throw error }
        return CapturedPhoto(
            data: Self.placeholderPhotoData,
            format: request.format,
            lensID: request.lens.id,
            dimensions: request.lens.photoDimensions.last ?? Self.placeholderDimensions,
            exposureDuration: 1.0 / 60.0,
            iso: 100,
            rawImageData: request.format.isBayerRAW ? Self.placeholderPhotoData : nil,
            rawClipping: request.format.isBayerRAW ? Self.placeholderClipping : nil,
            preview: deliversPreview ? Self.placeholderPreview : nil,
            isProcessedByChoice: request.format.isProcessedByChoice(on: request.lens),
            // The simulator makes one frame per photo and has no quality prioritization; a photo
            // in a format the app added says what that format says of itself.
            mayMergeFrames: request.format.addedFormat?.mayMergeFrames ?? false
        )
    }

    /// Accepts the controls without changing anything.
    ///
    /// - Parameter controls: Ignored.
    public func applyControls(_ controls: DeviceControls) async throws(CaptureError) {}

    /// The readings sent when readings are turned on: ``readingSequence``, or ``reading``
    /// ``readingCount`` times.
    var readingsToSend: [ExposureReading] {
        readingSequence.isEmpty ? Array(repeating: reading, count: max(readingCount, 0)) : readingSequence
    }

    /// Sends ``readingsToSend`` when readings are turned on: at once, or one every
    /// ``readingInterval`` seconds without holding up the caller.
    ///
    /// - Parameter enabled: Whether readings are on.
    public func setExposureReadingsEnabled(_ enabled: Bool) async {
        guard enabled else { return }
        let readings = readingsToSend
        guard readingInterval > 0 else {
            for reading in readings { readingsContinuation.yield(reading) }
            return
        }
        Task { [readingsContinuation, readingInterval] in
            for reading in readings {
                try? await Task.sleep(for: .seconds(readingInterval))
                readingsContinuation.yield(reading)
            }
        }
    }

    /// Returns one placeholder photo per frame, in the order asked for, with the frame's ISO and
    /// duration, or throws ``captureError``. The order is the bracket's order
    /// (``BracketSettings/order``), so the UI tests can check it. Each frame sends
    /// ``CaptureEvent/exposureStarted`` and carries ``placeholderPreview`` while
    /// ``deliversPreview`` is on.
    ///
    /// - Parameters:
    ///   - request: The lens and format of the photos.
    ///   - frames: The frames.
    /// - Returns: One photo per frame.
    /// - Throws: ``captureError``.
    public func captureBracket(_ request: CaptureRequest, frames: [BracketFrame]) async throws(CaptureError)
        -> [CapturedPhoto]
    {
        requestLog.record(silent: request.silent)
        if let captureError { throw captureError }
        for _ in frames { continuation.yield(.exposureStarted) }
        return frames.map { frame in
            CapturedPhoto(
                data: Self.placeholderPhotoData,
                format: request.format,
                lensID: request.lens.id,
                dimensions: request.lens.photoDimensions.last ?? Self.placeholderDimensions,
                exposureDuration: frame.exposureDuration,
                iso: frame.iso,
                rawImageData: request.format.isBayerRAW ? Self.placeholderPhotoData : nil,
                rawClipping: request.format.isBayerRAW ? Self.placeholderClipping : nil,
                preview: deliversPreview ? Self.placeholderPreview : nil,
                isProcessedByChoice: request.format.isProcessedByChoice(on: request.lens),
            // The simulator makes one frame per photo and has no quality prioritization; a photo
            // in a format the app added says what that format says of itself.
            mayMergeFrames: request.format.addedFormat?.mayMergeFrames ?? false
            )
        }
    }

    /// Reports the position asked for, less ``focusShortfall``, within 0 to 1. There is no lens
    /// to move.
    ///
    /// - Parameter lensPosition: The position asked for.
    /// - Returns: The simulated lens's position.
    /// - Throws: ``captureError``.
    public func setFocus(lensPosition: Double) async throws(CaptureError) -> Double {
        if let captureError { throw captureError }
        return (lensPosition - focusShortfall).limited(to: 0...1)
    }

    /// Reports ``measuredWhiteBalance``. There is no scene to measure.
    ///
    /// - Returns: The simulated measurement.
    /// - Throws: ``captureError``, or ``CaptureError/configurationFailed`` when there is no
    ///   measurement to report.
    public func measureWhiteBalance() async throws(CaptureError) -> MeasuredWhiteBalance {
        if let captureError { throw captureError }
        guard let measuredWhiteBalance else { throw .configurationFailed }
        return measuredWhiteBalance
    }

    /// Reports the torch on at `level`, off for `nil`, or ``TorchStatus/unavailable`` when
    /// ``torchAvailable`` is `false`. There is no light to switch.
    ///
    /// - Parameter level: The brightness, or `nil` for off.
    /// - Returns: The simulated light's state.
    public func setTorch(level: Double?) async -> TorchStatus {
        guard let level else { return .off }
        return torchAvailable ? .on(level: level) : .unavailable
    }
}

/// The requests a ``SimulatedCaptureBackend`` was asked to take, as far as Shutter Sound goes
/// (issue #128): each photo or bracket request's ``CaptureRequest/silent``, in order.
///
/// Stability: stable since 1.2.
public final class SimulatedRequestLog: Sendable {
    /// The recorded values.
    private let values = OSAllocatedUnfairLock<[Bool]>(initialState: [])

    /// Creates an empty log.
    public init() {}

    /// Each request's ``CaptureRequest/silent``, oldest first.
    public var silentRequests: [Bool] {
        values.withLock { $0 }
    }

    /// Records one request.
    ///
    /// - Parameter silent: The request's ``CaptureRequest/silent``.
    /// - Returns: How many requests are recorded, this one included.
    @discardableResult
    func record(silent: Bool) -> Int {
        values.withLock {
            $0.append(silent)
            return $0.count
        }
    }
}
