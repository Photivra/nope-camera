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
    /// - Throws: ``recordingError``.
    public func startRecording(metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool) async throws(RecordingError) {
        if let recordingError { throw recordingError }
        recordingFile.withLock { $0 = file }
    }

    /// Writes ``placeholderMovieData`` to the recording's file and sends it as the finished
    /// recording. The receiver deletes the file.
    public func stopRecording() async {
        let url = recordingFile.withLock { $0 } ?? FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
        _ = FileManager.default.createFile(atPath: url.path, contents: Self.placeholderMovieData)
        emit(
            .recordingFinished(
                RecordedMovie(
                    url: url, duration: Self.placeholderMovieDuration, byteCount: Int64(Self.placeholderMovieData.count))))
    }
}
