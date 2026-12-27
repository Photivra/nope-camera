import NopeCore

/// Decides when automatic white balance is measured and then held, for a recording that needs fixed
/// gains, ProRes RAW (`VideoPlan.holdsWhiteBalance`), and keeps the gains in use for one that locks
/// them (`DeviceControls.holdsWhiteBalance`).
///
/// Apple's engineers name `AVCaptureDevice.setWhiteBalanceModeLocked(with:)` as what ProRes RAW is
/// recorded with (Apple Developer Forums, thread 814335), so there is no continuous automatic white
/// balance: the camera follows the scene for ``measuringSeconds`` and keeps what it found. The app
/// sends all its controls again whenever one of them changes, which must not measure the scene anew.
struct WhiteBalanceHold: Equatable, Sendable {
    /// How long the camera follows the scene before its gains are kept, in seconds. **Assumption:**
    /// long enough for automatic white balance to settle; device check VS2 measures it.
    static let measuringSeconds = 1.0

    /// What the camera is asked to do.
    enum Step: Equatable, Sendable {
        /// Follow the scene.
        case follow
        /// Follow the scene, and keep the gains when the measurement with this number is over.
        case measure(Int)
        /// Nothing: the gains are held, or being measured.
        case keep
        /// Keep the gains in use from now on.
        case lock
        /// Set the person's own white balance.
        case set(WhiteBalance)
    }

    /// Whether the camera's format needs fixed gains.
    private(set) var isNeeded = false

    /// Whether the gains are held or being measured.
    private var isHolding = false

    /// Whether a measurement is under way.
    private(set) var isMeasuring = false

    /// The last measurement's number, so one that was replaced ends nothing.
    private var measurement = 0

    /// Creates a hold for a camera whose format needs none, until ``cameraChanged(isNeeded:)``.
    init() {}

    /// Starts over for a newly configured camera.
    ///
    /// - Parameter isNeeded: Whether its format needs fixed gains.
    mutating func cameraChanged(isNeeded: Bool) {
        self.isNeeded = isNeeded
        isHolding = false
        isMeasuring = false
    }

    /// The step for the person's white balance.
    ///
    /// - Parameters:
    ///   - control: Automatic, or fixed at a value.
    ///   - isLocked: Whether a recording locks automatic white balance where it is. A format that needs
    ///     fixed gains holds its own already. Defaults to `false`.
    /// - Returns: What to do now.
    mutating func step(for control: DeviceControls.WhiteBalanceControl, isLocked: Bool = false) -> Step {
        switch control {
        case .fixed(let balance):
            isHolding = false
            isMeasuring = false
            return .set(balance)
        case .automatic:
            guard isNeeded else { return isLocked ? .lock : .follow }
            guard !isHolding else { return .keep }
            isHolding = true
            isMeasuring = true
            measurement += 1
            return .measure(measurement)
        }
    }

    /// Ends a measurement: when its time is over, or at once when a recording starts.
    ///
    /// - Parameter number: The measurement's number, or `nil` for the one under way.
    /// - Returns: Whether the gains in use are to be kept now.
    mutating func ends(_ number: Int? = nil) -> Bool {
        guard isMeasuring, number ?? measurement == measurement else { return false }
        isMeasuring = false
        return true
    }
}
