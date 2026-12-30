import Foundation

/// Video without a camera, for tests, previews and UI tests: a recording is a small placeholder
/// file.
extension SimulatedCaptureBackend {
    /// The bytes of every simulated recording. They are not a video file.
    public static let placeholderMovieData = Data("simulated movie".utf8)

    /// The length reported for every simulated recording, in seconds.
    public static let placeholderMovieDuration = 3.0

    /// The folder in the temporary directory that a simulated recording without a place of its own is
    /// written to: the one a camera's recordings are in, which the app empties at launch
    /// (`TemporaryFiles` in NopeCapture; a test there holds the two names together). In the temporary
    /// directory itself nothing deleted a file that a UI test left behind, and the later container
    /// scans found it (AGENTS.md, "Photos never linger").
    static let recordingFolder = "NopeRecording"

    /// Returns ``recordable``.
    public func videoCapabilities() async -> VideoCapabilities {
        recordable
    }

    /// Returns ``microphone``.
    public func microphoneAccess() async -> MicrophoneAccess {
        microphone
    }

    /// Returns ``microphone`` without showing a prompt.
    public func requestMicrophoneAccess() async -> MicrophoneAccess {
        microphone
    }

    /// Starts as ``startSession(_:)`` does, and with sound sends ``placeholderSoundStatus`` and
    /// ``placeholderSoundLevels``.
    ///
    /// - Parameter request: Its lens and whether it records sound are used.
    /// - Throws: ``startError``.
    public func startVideoSession(_ request: VideoRequest) async throws(CaptureError) {
        try await startSession(CaptureRequest(lens: request.lens, preference: capturePreference))
        videoPhotos.withLock { $0 = Self.photoFormat(for: request) }
        guard request.plan.recordsSound else { return }
        emitSound(.status(Self.placeholderSoundStatus))
        emitSound(.levels(Self.placeholderSoundLevels))
    }

    /// Succeeds, or throws ``recordingError``.
    ///
    /// - Parameters:
    ///   - metadata: Unused.
    ///   - file: Where ``stopRecording()`` writes, or `nil` for a new temporary file.
    ///   - readableWhileLocked: Unused.
    ///   - look: Reported by ``stopRecording()`` as applied, with the unmodified recording beside it
    ///     when that was asked for.
    /// - Throws: ``recordingError``.
    public func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {
        if let recordingError { throw recordingError }
        recordingInProgress.withLock { $0 = (file, look) }
    }

    /// `true`: a simulated recording has no frames, so pausing one changes nothing in its file.
    public var pausesRecordings: Bool { true }

    /// Writes ``placeholderMovieData`` to the recording's files and sends them as the finished
    /// recording. The receiver deletes them.
    public func stopRecording() async {
        let (file, look) = recordingInProgress.withLock { $0 }
        let url = Self.placeholderMovie(at: file)
        let unmodified: UnmodifiedMovie =
            look?.keepsUnmodified == true
            ? .recorded(Self.placeholderMovie(at: look?.unmodifiedFile), selection: nil) : .none
        emit(
            .recordingFinished(
                RecordedMovie(
                    url: url, duration: Self.placeholderMovieDuration, byteCount: Int64(Self.placeholderMovieData.count),
                    hasLook: look != nil, unmodified: unmodified)))
    }

    /// The format of a photo of the last request: HEIF, as a camera that gives no RAW beside a
    /// recording, or `nil` when the request asks for none.
    public func videoPhotoFormat() async -> CaptureFormat? {
        videoPhotos.withLock { $0 }
    }

    /// Returns ``reservedStorage``.
    public func reservedVideoStorage() async -> ReservedVideoStorage? {
        reservedStorage
    }

    /// Returns a placeholder photo as ``capturePhoto(_:)`` does.
    ///
    /// - Parameter request: The lens and format of the photo.
    /// - Returns: The photo.
    /// - Throws: ``CaptureError/notRunning`` when no photo can be taken, or ``captureError``.
    public func captureVideoPhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto {
        guard await videoPhotoFormat() == request.format else { throw .notRunning }
        return try await capturePhoto(request)
    }

    /// The photo a request gets.
    ///
    /// - Parameter request: The request.
    /// - Returns: The format, or `nil` for none.
    private static func photoFormat(for request: VideoRequest) -> CaptureFormat? {
        request.photos == .off ? nil : .processedFallback(.heif)
    }

    /// Writes one simulated recording.
    ///
    /// - Parameter file: Where, or `nil` for a new file in ``recordingFolder``, which is made if it
    ///   isn't there.
    /// - Returns: The file.
    private static func placeholderMovie(at file: URL?) -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: recordingFolder, directoryHint: .isDirectory)
        let url = file ?? folder.appending(path: "\(UUID().uuidString).mov")
        if file == nil {
            // With the protection `TemporaryFiles` gives the folder, whichever makes it first.
            try? FileManager.default.createDirectory(
                at: folder, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.completeUnlessOpen])
        }
        _ = FileManager.default.createFile(atPath: url.path, contents: placeholderMovieData)
        return url
    }
}
