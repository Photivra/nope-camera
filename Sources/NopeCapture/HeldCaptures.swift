import NopeCore

/// The photo requests `SystemCaptureHardware` holds back until the request in flight ends, where
/// ``CapturePolicy/mayStartCapture(inFlight:responsiveCaptureOn:plan:)`` says a request must wait
/// (issue 29 of the 1.1 device findings). The hardware layer decides when a request is taken, as
/// docs/design/BURST.md, section 9, says; the model and `CaptureQueue` don't change.
///
/// Queue-confined: the hardware keeps one and touches it only on its session queue. A held request
/// is the closure that starts the same capture again, so when it runs it passes every check of a
/// new request: the camera first (`CaptureError.notRunning` after a teardown or a lens change),
/// then this hold.
struct HeldCaptures {
    /// The held requests, oldest first.
    private var requests: [() -> Void] = []

    /// Creates an empty list.
    init() {}

    /// How many requests are held.
    var count: Int { requests.count }

    /// Holds a request when it may not start now.
    ///
    /// - Parameters:
    ///   - request: Starts the same capture again.
    ///   - inFlight: How many requests the photo output has in flight.
    ///   - responsiveCaptureOn: The output's `isResponsiveCaptureEnabled`.
    ///   - plan: The request's plan.
    /// - Returns: `true` when the request was held, and the caller returns without starting it;
    ///   `false` when it may start now.
    mutating func hold(
        _ request: @escaping () -> Void, inFlight: Int, responsiveCaptureOn: Bool, plan: PhotoSettingsPlan
    ) -> Bool {
        guard !CapturePolicy.mayStartCapture(inFlight: inFlight, responsiveCaptureOn: responsiveCaptureOn, plan: plan)
        else { return false }
        requests.append(request)
        return true
    }

    /// Takes every held request, oldest first, and empties the list. Called when a request in
    /// flight ends and on teardown; the caller runs each one after this returns, so a request that
    /// still can't start is held again behind the one that started.
    ///
    /// - Returns: The held requests, oldest first.
    mutating func takeAll() -> [() -> Void] {
        defer { requests = [] }
        return requests
    }
}
