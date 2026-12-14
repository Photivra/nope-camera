import Foundation

/// The requests of a burst or series run, and whether the next one may start before the current
/// frame's photo has returned (plan 1.1.0, 3.56, part 1; issue #179).
///
/// At Fast, the next request starts as soon as the current frame's exposure has begun
/// (``CaptureEvent/exposureStarted``) or its photo has returned, whichever is first, with at most
/// ``mostInFlight`` requests in flight. The camera's own readiness decides when each one is
/// actually taken: `SystemCaptureHardware` waits for `captureReadiness == .ready` before every
/// request (Apple: "Capturing only when the output is ready limits the number of requests
/// inflight"). Each frame keeps its own request and result, in the order taken.
///
/// No overlap for a Slow burst (its start-to-start schedule is kept), an astro run (only saving
/// and signing overlap there, plan 3.56, part 5), or a run of one frame. A stop (the person, an
/// error, the storage, the camera) starts no new request; one already in flight is finished and
/// saved.
///
/// Each frame is still one request for one Bayer RAW photo, checked by the capture policy as any
/// photo is (`CapturePolicy.isSingleUnprocessedFrame` in `NopeCapture`): overlap merges nothing.
struct CaptureQueue: Equatable {
    /// The most requests in flight at once: 2, the current frame and the next.
    static let mostInFlight = 2

    /// Whether the run's requests may overlap.
    let overlaps: Bool

    /// The most frames the run takes.
    let limit: Int

    /// How many requests have started.
    private(set) var started = 0

    /// How many requests have returned, a photo or an error, in the order they started.
    private(set) var returned = 0

    /// Whether the run stopped: no request starts any more.
    private(set) var isStopped = false

    /// Creates the queue of a run.
    ///
    /// - Parameters:
    ///   - limit: The most frames the run takes.
    ///   - minimumInterval: The Slow burst's least time between two frames' starts, or `nil` at
    ///     Fast.
    ///   - pausesWithCamera: Whether the run is an astro run, which pauses with the camera.
    init(limit: Int, minimumInterval: Duration?, pausesWithCamera: Bool) {
        self.limit = limit
        overlaps = minimumInterval == nil && !pausesWithCamera && limit > 1
    }

    /// How many requests are in flight.
    var inFlight: Int {
        started - returned
    }

    /// Whether another request may start while the current one is in flight: the run overlaps,
    /// hasn't stopped or reached its limit, and fewer than ``mostInFlight`` are in flight.
    var mayStartNext: Bool {
        overlaps && !isStopped && started < limit && inFlight < Self.mostInFlight
    }

    /// Records that a request started.
    mutating func start() {
        started += 1
    }

    /// Records that the oldest request in flight returned.
    mutating func finish() {
        returned = min(returned + 1, started)
    }

    /// Records that the run stopped.
    mutating func stop() {
        isStopped = true
    }
}

/// A burst or series frame's request, from the moment it started.
struct CaptureAttempt {
    /// The request, which returns the photo or the error.
    let task: Task<Result<CapturedPhoto, CaptureError>, Never>

    /// When the request started, on the monotonic clock.
    let start: ContinuousClock.Instant

    /// When the request started, on the wall clock, for ``SessionPhoto/takenAt``.
    let takenAt: Date

    /// The value ``CameraModel/exposureStartCount`` reaches when this request's exposure starts.
    let exposureTarget: Int

    /// Creates the record of a request that started.
    ///
    /// - Parameters:
    ///   - task: The request.
    ///   - start: When it started, on the monotonic clock.
    ///   - takenAt: When it started, on the wall clock.
    ///   - exposureTarget: The exposure count that marks its exposure's start.
    init(
        task: Task<Result<CapturedPhoto, CaptureError>, Never>, start: ContinuousClock.Instant, takenAt: Date,
        exposureTarget: Int
    ) {
        self.task = task
        self.start = start
        self.takenAt = takenAt
        self.exposureTarget = exposureTarget
    }
}

/// The burst's wait for an exposure to start or a request to return
/// (``CameraModel/waitForExposure(of:)``).
struct ExposureWait {
    /// Tells this wait apart from a later one.
    let token: ExposureWaitToken

    /// The ``CameraModel/exposureStartCount`` that ends it.
    let target: Int

    /// The waiting run.
    let continuation: CheckedContinuation<Void, Never>

    /// Creates a wait.
    ///
    /// - Parameters:
    ///   - token: Its identity.
    ///   - target: The exposure count that ends it.
    ///   - continuation: The waiting run.
    init(token: ExposureWaitToken, target: Int, continuation: CheckedContinuation<Void, Never>) {
        self.token = token
        self.target = target
        self.continuation = continuation
    }
}

/// The identity of one ``ExposureWait``.
final class ExposureWaitToken: Sendable {
    /// Creates a token.
    init() {}
}

extension CameraModel {
    /// Starts a frame's request.
    ///
    /// - Parameter request: The run's request.
    /// - Returns: The running request.
    func startCapture(_ request: CaptureRequest) -> CaptureAttempt {
        let backend = backend
        let task = Task { () -> Result<CapturedPhoto, CaptureError> in
            do throws(CaptureError) {
                return .success(try await backend.capturePhoto(request))
            } catch {
                return .failure(error)
            }
        }
        return CaptureAttempt(task: task, start: now(), takenAt: wallClock(), exposureTarget: exposureStartCount + 1)
    }

    /// Counts an exposure that started, and ends a burst's wait for it.
    func exposureStarted() {
        exposureStartCount += 1
        if let wait = exposureWait, exposureStartCount >= wait.target { endExposureWait(wait.token) }
    }

    /// Waits until the request's exposure has started or the request has returned.
    ///
    /// - Parameter attempt: The request.
    func waitForExposure(of attempt: CaptureAttempt) async {
        guard exposureStartCount < attempt.exposureTarget else { return }
        let token = ExposureWaitToken()
        // Runs only once this method has suspended below, with the wait in place.
        let watcher = Task { [weak self] in
            _ = await attempt.task.value
            self?.endExposureWait(token)
        }
        await withCheckedContinuation { continuation in
            exposureWait = ExposureWait(token: token, target: attempt.exposureTarget, continuation: continuation)
        }
        watcher.cancel()
    }

    /// Ends the wait with this token, if it is the current one.
    ///
    /// - Parameter token: The wait's token.
    private func endExposureWait(_ token: ExposureWaitToken) {
        guard let wait = exposureWait, wait.token === token else { return }
        exposureWait = nil
        wait.continuation.resume()
    }
}
