import Foundation

@testable import NopeCore

/// Lenses, options and settings the video tests share.
enum VideoFixture {
    /// 4K.
    static let uhd = PhotoDimensions(width: 3840, height: 2160)
    /// Full HD.
    static let hd = PhotoDimensions(width: 1920, height: 1080)

    /// One option at 4K, 24 to 60 fps, that fits on the device.
    static func option(
        _ format: VideoFormat, _ resolution: VideoResolution = .uhd4K, rates: [VideoFrameRate] = [24, 30, 60],
        levels: [VideoStabilization: [VideoFrameRate]] = [:], storage: VideoFormatOption.StorageNeed = .any
    ) -> VideoFormatOption {
        VideoFormatOption(
            format: format, resolution: resolution, dimensions: resolution == .hd1080 ? hd : uhd, frameRates: rates,
            stabilization: levels, storageNeed: storage)
    }

    /// An app that offers everything and prefers Apple Log.
    static let app = VideoOptions(
        offeredFormats: Set(VideoFormat.allCases), preferredFormats: [.appleLogProRes, .appleLogProRes422, .standard],
        hevcDataRate: .system, clipNames: clipNames)

    /// Names like `A001_Kitchen_T3`, with `_G` for a good take.
    static let clipNames = ClipNamePattern(reelDigits: 3, takePrefix: "T", goodTakeSuffix: "_G")

    /// Two lenses: the wide records Log and standard video, the telephoto only standard.
    static let capabilities = VideoCapabilities(options: [
        "wide": [option(.appleLogProRes422), option(.standard)], "tele": [option(.standard)],
    ])
}

/// A camera that records, whose starts, stops and events a test scripts.
actor ScriptedVideoBackend: VideoCaptureBackend {
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable
    nonisolated let events: AsyncStream<CaptureEvent>
    nonisolated let previewSource: (any CameraPreviewSource)? = nil
    private nonisolated let continuation: AsyncStream<CaptureEvent>.Continuation

    /// What the camera says it can record, which a test changes as a camera that refuses a format does.
    private(set) var recordable: VideoCapabilities
    private var microphone: MicrophoneAccess
    private let answer: MicrophoneAccess
    private var recordingError: RecordingError?
    private var onStartRecording: (@Sendable () async -> Void)?
    /// Whether a fill restores the space. `false` is a device with too little free space for it.
    private var fillsUp = true

    /// Runs during the next start in Video, and says how that start ends.
    private var onNextVideoStart: (@Sendable () async -> CaptureError?)?
    private(set) var stopCount = 0

    private(set) var microphoneRequests = 0
    private(set) var photoStarts: [CaptureRequest] = []
    private(set) var videoStarts: [VideoRequest] = []
    private(set) var recordingStarts = 0
    /// How often the camera had been set up for video when the last recording started.
    private(set) var videoStartsBeforeRecording = 0
    private(set) var recordingStops = 0

    /// What the camera was told about pauses, in order.
    enum PauseCall { case pause, resume }
    private(set) var pauseCalls: [PauseCall] = []
    private var whilePausing: (@Sendable () async -> Void)?
    private var whileResuming: (@Sendable () async -> Void)?
    nonisolated let pausesRecordings: Bool
    private(set) var recordingFiles: [URL?] = []
    private(set) var recordingsReadableWhileLocked: [Bool] = []
    private(set) var recordingMetadata: [MovieMetadataItem] = []
    private(set) var recordingLooks: [RecordingLook?] = []

    let capabilities: DeviceCapabilities

    /// The space kept free for ProRes, which a fill sets back to its size.
    private var reserved: ReservedVideoStorage?
    private(set) var reservedFills = 0
    private(set) var reservedSettingsOpenings = 0
    private var whileFilling: (@Sendable () async -> Void)?

    /// The photo the camera gives beside a recording, unless the request asks for none.
    private let photoFormat: CaptureFormat?
    private let photoError: CaptureError?
    private(set) var videoPhotos: [CaptureRequest] = []

    init(
        capabilities: DeviceCapabilities = DeviceCapabilities(lenses: [
            Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4"),
            Lens(id: "tele", kind: .telephoto, bayerRAWFormat: nil, magnification: 5),
        ]), recordable: VideoCapabilities = VideoFixture.capabilities, microphone: MicrophoneAccess = .allowed,
        answer: MicrophoneAccess = .allowed, recordingError: RecordingError? = nil, photoFormat: CaptureFormat? = nil,
        photoError: CaptureError? = nil, pausesRecordings: Bool = true
    ) {
        self.pausesRecordings = pausesRecordings
        self.photoFormat = photoFormat
        self.photoError = photoError
        self.capabilities = capabilities
        self.recordable = recordable
        self.microphone = microphone
        self.answer = answer
        self.recordingError = recordingError
        (events, continuation) = AsyncStream.makeStream(of: CaptureEvent.self)
    }

    nonisolated func emit(_ event: CaptureEvent) { continuation.yield(event) }
    func setOnStartRecording(_ hook: @escaping @Sendable () async -> Void) { onStartRecording = hook }

    func setOnNextVideoStart(_ hook: @escaping @Sendable () async -> CaptureError?) { onNextVideoStart = hook }
    func setRecordable(_ capabilities: VideoCapabilities) { recordable = capabilities }

    /// Runs during the next reading of the microphone access, before it answers.
    private var onNextMicrophoneRead: (@Sendable () async -> Void)?
    func setOnNextMicrophoneRead(_ hook: @escaping @Sendable () async -> Void) { onNextMicrophoneRead = hook }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { capabilities }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) { photoStarts.append(request) }
    func stopSession() async { stopCount += 1 }
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto { throw .captureFailed }

    func videoCapabilities() async -> VideoCapabilities { recordable }
    func microphoneAccess() async -> MicrophoneAccess {
        let hook = onNextMicrophoneRead
        onNextMicrophoneRead = nil
        await hook?()
        return microphone
    }
    func requestMicrophoneAccess() async -> MicrophoneAccess {
        microphoneRequests += 1
        microphone = answer
        return answer
    }
    func startVideoSession(_ request: VideoRequest) async throws(CaptureError) {
        videoStarts.append(request)
        let hook = onNextVideoStart
        onNextVideoStart = nil
        if let error = await hook?() { throw error }
    }
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {
        recordingStarts += 1
        videoStartsBeforeRecording = videoStarts.count
        recordingLooks.append(look)
        recordingMetadata = metadata
        recordingFiles.append(file)
        recordingsReadableWhileLocked.append(readableWhileLocked)
        await onStartRecording?()
        if let recordingError { throw recordingError }
    }
    func stopRecording() async { recordingStops += 1 }
    func pauseRecording() async {
        pauseCalls.append(.pause)
        await whilePausing?()
    }
    func resumeRecording() async {
        pauseCalls.append(.resume)
        await whileResuming?()
    }
    func setWhilePausing(_ hook: @escaping @Sendable () async -> Void) { whilePausing = hook }
    func setWhileResuming(_ hook: @escaping @Sendable () async -> Void) { whileResuming = hook }
    func setReserved(_ storage: ReservedVideoStorage?, fillsUp: Bool = true, whileFilling: (@Sendable () async -> Void)? = nil) {
        reserved = storage
        self.fillsUp = fillsUp
        self.whileFilling = whileFilling
    }
    func reservedVideoStorage() async -> ReservedVideoStorage? { reserved }
    func fillReservedVideoStorage() async {
        reservedFills += 1
        await whileFilling?()
        guard fillsUp else { return }
        reserved = reserved.map {
            ReservedVideoStorage(capacityBytes: $0.capacityBytes, remainingBytes: $0.capacityBytes, isRequired: $0.isRequired)
        }
    }
    func openReservedVideoStorageSettings() async { reservedSettingsOpenings += 1 }
    func videoPhotoFormat() async -> CaptureFormat? { videoStarts.last?.photos == .off ? nil : photoFormat }
    func captureVideoPhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        videoPhotos.append(request)
        if let photoError { throw photoError }
        let allowlist = request.metadata.allowlist(for: .heif, signed: false)
        return CapturedPhoto(
            data: request.format.isBayerRAW ? Data([1]) : FakeFiles.heif(for: allowlist), format: request.format, lensID: request.lens.id, dimensions: PhotoDimensions(width: 4, height: 3),
            exposureDuration: 0.01, iso: 100, rawImageData: request.format.isBayerRAW ? Data([1]) : nil,
            isProcessedByChoice: request.format.isProcessedByChoice(on: request.lens), mayMergeFrames: false)
    }
}

/// A saver that records what it was given and deletes nothing.
actor FakeRecordingSaver: RecordingSaving {
    private let error: RecordingError?
    private(set) var saved: [(movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan)] = []
    private(set) var destinations: [RecordingDestination] = []

    /// Steps to report before the end, each once the test lets it.
    private let steps: [RecordingSaveStep]
    private let whenReported: @Sendable (RecordingSaveStep) async -> Void

    init(
        error: RecordingError? = nil, steps: [RecordingSaveStep] = [],
        whenReported: @escaping @Sendable (RecordingSaveStep) async -> Void = { _ in }
    ) {
        self.error = error
        self.steps = steps
        self.whenReported = whenReported
    }

    func save(
        _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
        to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
    ) async throws(RecordingError) -> SavedRecording {
        saved.append((movie, plan, end, settings, details))
        destinations.append(destination)
        for step in steps {
            progress(step)
            await whenReported(step)
        }
        if let error { throw error }
        return SavedRecording(
            duration: movie.duration, byteCount: movie.byteCount, plan: plan, end: end, signature: .off,
            droppedFrames: movie.missedFrames)
    }
}
