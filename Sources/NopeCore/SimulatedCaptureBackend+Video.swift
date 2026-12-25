import Foundation

/// Video without a camera, for tests, previews and UI tests: a recording is a small placeholder
/// file.
extension SimulatedCaptureBackend {
    /// The bytes of every simulated recording. They are not a video file.
    public static let placeholderMovieData = Data("simulated movie".utf8)

    /// The length reported for every simulated recording, in seconds.
    public static let placeholderMovieDuration = 3.0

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

    /// Writes one simulated recording.
    ///
    /// - Parameter file: Where, or `nil` for a new temporary file.
    /// - Returns: The file.
    private static func placeholderMovie(at file: URL?) -> URL {
        let url = file ?? FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
        _ = FileManager.default.createFile(atPath: url.path, contents: placeholderMovieData)
        return url
    }
}
