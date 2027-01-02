import Foundation

/// How the camera is started again after it stops with a runtime error (issue #402).
///
/// Apple's guidance for a runtime error such as a media services reset is to restart the session
/// (`AVCaptureSession.runtimeErrorNotification`). An error that comes back after every start would
/// then restart the camera without end, against the Battery rules in AGENTS.md. So the first
/// restart is made at once, the next ones after a pause, and after ``errorRestartLimit`` of them
/// the camera stays stopped with a message until the person tries again.
extension CameraModel {
    /// The restarts made for errors that keep coming back before the camera stays stopped. Apple
    /// names no number; 3 is this project's choice.
    static let errorRestartLimit = 3

    /// The pause before every such restart but the first, in seconds. This project's choice.
    static let errorRestartPauseSeconds: Double = 1

    /// How long the camera has to run after a restart for its next error to count as a new one,
    /// in seconds. This project's choice.
    static let steadyRunSeconds: Double = 10

    /// Starts the camera again after a runtime error, or leaves it stopped when it was already
    /// restarted ``errorRestartLimit`` times without running steadily in between.
    ///
    /// The pause before a restart doesn't hold up the caller, so an interruption or a heat event
    /// that arrives meanwhile is applied. An error while a restart is still to come, or after the
    /// camera was left stopped, changes nothing.
    ///
    /// Side effects: starts or stops the camera; turns the light off when the camera stays stopped.
    func restartAfterError() async {
        guard selectedLens != nil, !errorRestarts.isOwed else { return }
        if let last = errorRestarts.last, now() - last >= .seconds(Self.steadyRunSeconds) { errorRestarts.count = 0 }
        guard errorRestarts.count < Self.errorRestartLimit else {
            // Still owed: whatever says the camera may run again (the end of an interruption)
            // has to start it, not only change the status.
            errorRestarts.isOwed = true
            sessionStatus = .failed(.configurationFailed)
            await light.cameraDidPause()
            video.sound.cameraChanges(recordsSound: false)
            await backend.stopSession()
            return
        }
        errorRestarts.count += 1
        guard errorRestarts.count > 1 else {
            await startAfterError()
            return
        }
        errorRestarts.isOwed = true
        sessionStatus = .starting
        errorRestarts.wait = Task { [weak self, clock] in
            // A wait cut short by another start is cancelled, not an error.
            guard (try? await clock.sleep(seconds: Self.errorRestartPauseSeconds)) != nil else { return }
            await self?.endErrorRestartWait()
        }
    }

    /// Starts the camera again because the person asked to after it failed, with every restart
    /// available again.
    func retryAfterFailure() async {
        errorRestarts.count = 0
        await startSession()
    }

    /// Starts the camera once the pause before a restart is over. During an interruption the
    /// restart stays owed, and the interruption's end makes it.
    func endErrorRestartWait() async {
        // Another start may have come between the end of the pause and this call.
        guard errorRestarts.isOwed else { return }
        errorRestarts.wait = nil
        if case .interrupted = sessionStatus { return }
        await startAfterError()
    }

    /// Starts the camera for a runtime error and notes when, for ``steadyRunSeconds``.
    private func startAfterError() async {
        await startSession()
        errorRestarts.last = now()
    }
}

/// The restarts the camera model has made after runtime errors (``CameraModel/restartAfterError()``).
struct ErrorRestarts {
    /// The restarts made since the camera last ran steadily, or since the person tried again.
    var count = 0

    /// When the last of them ended, or `nil` before the first.
    var last: ContinuousClock.Instant?

    /// Whether the camera is stopped by an error, or could not be started, and has not been started
    /// since: a restart waits for its pause or for an interruption to end, or the camera was left
    /// stopped.
    var isOwed = false

    /// The pause before the next restart, while it runs.
    var wait: Task<Void, Never>?

    /// No restarts yet, and none owed.
    init() {}

    /// Forgets the owed restart: the camera is being started now.
    mutating func cameraStarts() {
        wait?.cancel()
        wait = nil
        isOwed = false
    }
}

/// The start of the camera in progress, and what was asked for while it runs
/// (``CameraModel/startSession()``).
struct CameraStarts {
    /// Whether a start is in progress.
    var isRunning = false

    /// Whether another was asked for since it began.
    var isAskedAgain = false

    /// The callers that asked for it, resumed once the last start has ended.
    var waiting: [CheckedContinuation<Void, Never>] = []

    /// No start in progress.
    init() {}
}
