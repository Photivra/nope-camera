import Foundation
import Observation

/// What a light press of the Camera Control locks while it is held (Half-Press, issue #130;
/// docs/design/release-1.1.md, section 3A): nothing, focus and exposure, or focus alone, as a
/// half-press does on a mirrorless camera. A full press still takes the photo.
///
/// The default is ``focusAndExposure``, for new installs and for people who update from 1.0.0,
/// which stored no value (docs/plans/1.1.0.md, decision 83). Presets neither store nor apply it,
/// and Factory Defaults sets the default (``NopeSettings/halfPress``).
///
/// Stored by its raw value, which never changes once released.
public enum HalfPress: String, CaseIterable, Codable, Sendable {
    /// A light press does nothing: the buttons work as in 1.0.0.
    case off
    /// A light press locks focus and exposure where they are, as Lock under the focus square does.
    case focusAndExposure
    /// A light press locks focus where it is, as AF-L does; exposure keeps adjusting.
    case focus

    /// The default: Focus and Exposure (docs/plans/1.1.0.md, decision 83).
    public static let standard = HalfPress.focusAndExposure
}

/// What a light press has locked, which the lock pill shows (docs/design/release-1.1.md, 3A.4).
public enum HalfPressLock: Equatable, Sendable {
    /// Focus and exposure: the pill reads "AE/AF".
    case focusAndExposure
    /// Focus alone: the pill reads "AF-L".
    case focus
    /// Exposure alone, with Focus and Exposure on a lens with fixed focus: the pill reads "AE-L".
    case exposure

    /// Whether focus is locked.
    public var locksFocus: Bool {
        self != .exposure
    }

    /// Whether exposure is locked.
    public var locksExposure: Bool {
        self != .focus
    }
}

/// How the Camera Control's light press moved.
public enum LightPressPhase: Equatable, Sendable {
    /// The light press began.
    case pressed
    /// The light press ended: the button was let go.
    case released
    /// The system ended the light press without a release, such as when the buttons are given back.
    case cancelled
}

/// The rule of a light press, apart from any interface (docs/design/release-1.1.md, 3A.6): given
/// the choice, what the lens can lock and whether anything stops it, what the light press locks.
enum HalfPressRule {
    /// What a light press locks now, or `nil` for nothing.
    ///
    /// Nothing is locked when the choice is ``HalfPress/off``, when something blocks the light
    /// press (`isBlocked`: the camera can't take a photo now, a lock or Manual Controls already
    /// hold focus or exposure, a series or countdown runs; ``CameraModel``'s
    /// `halfPressIsBlocked`), or when the lens can lock nothing the choice names. A lens with
    /// fixed focus (some front cameras) locks exposure alone with Focus and Exposure, and nothing
    /// with Focus.
    ///
    /// - Parameters:
    ///   - choice: The person's Half-Press choice.
    ///   - supportsFocusLock: Whether the lens can lock autofocus
    ///     (``ManualCapabilities/supportsFocusLock``).
    ///   - supportsExposureLock: Whether the lens can lock auto exposure
    ///     (``ManualCapabilities/supportsExposureLock``).
    ///   - isBlocked: Whether something stops a light press now.
    /// - Returns: The lock, or `nil`.
    static func lock(
        for choice: HalfPress, supportsFocusLock: Bool, supportsExposureLock: Bool, isBlocked: Bool
    ) -> HalfPressLock? {
        guard !isBlocked else { return nil }
        switch (choice, supportsFocusLock, supportsExposureLock) {
        case (.off, _, _): return nil
        case (.focus, true, _): return .focus
        case (.focus, false, _): return nil
        case (.focusAndExposure, true, true): return .focusAndExposure
        case (.focusAndExposure, true, false): return .focus
        case (.focusAndExposure, false, true): return .exposure
        case (.focusAndExposure, false, false): return nil
        }
    }

    /// The camera's controls with a lock added: what is automatic in `controls` and named by the
    /// lock is locked where it is (`AVCaptureDevice` `.locked` modes); everything else is kept. A
    /// tapped point (never a locked one: that blocks the light press) keeps aiming only what stays
    /// automatic, so the locked part isn't moved to it.
    ///
    /// - Parameters:
    ///   - lock: The light press's lock.
    ///   - controls: The controls the camera has now (``DeviceControls/init(settings:lens:assist:)``).
    /// - Returns: The controls to apply while the light press holds.
    static func controls(_ lock: HalfPressLock, over controls: DeviceControls) -> DeviceControls {
        let exposure: DeviceControls.Exposure =
            if lock.locksExposure, case .automatic = controls.exposure { .locked } else { controls.exposure }
        let focus: DeviceControls.Focus = lock.locksFocus && controls.focus == .automatic ? .locked : controls.focus
        let point = controls.pointOfInterest.flatMap { point -> DeviceControls.PointOfInterest? in
            let focuses = point.focuses && focus == .automatic
            let exposes: Bool
            if point.exposes, case .automatic = exposure { exposes = true } else { exposes = false }
            guard focuses || exposes else { return nil }
            return DeviceControls.PointOfInterest(point: point.point, focuses: focuses, exposes: exposes, locks: point.locks)
        }
        return DeviceControls(
            exposure: exposure, focus: focus, whiteBalance: controls.whiteBalance, metering: controls.metering,
            pointOfInterest: point, nearFocusLimit: controls.nearFocusLimit, longestAutoExposure: controls.longestAutoExposure,
            farFocusLimit: controls.farFocusLimit, followsFaces: controls.followsFaces)
    }
}

/// The Camera Control's light press and its lock (Half-Press, issue #130): the choice the camera
/// follows, whether the device has a Camera Control, and the lock a held light press has set.
///
/// ``CameraModel/halfPress`` holds one. An interface sets ``choice`` from
/// ``NopeSettings/halfPress`` and ``deviceHasCameraControl`` from the system, sends the light
/// press's phases with ``CameraModel/lightPress(_:)``, and shows ``lock`` as the lock pill while it
/// is set. The model holds every rule: an interface never locks or unlocks by itself.
@MainActor
@Observable
public final class HalfPressModel {
    /// The person's choice. ``HalfPress/off`` until an interface sets it, so a camera screen that
    /// never sets it (the Lock Screen camera) keeps the buttons as in 1.0.0.
    public var choice: HalfPress = .off

    /// Whether the device has a Camera Control, read from the system at run time
    /// (`AVCaptureSession.supportsControls`, "only supported on platforms with necessary
    /// hardware"). `false` until an interface sets it, so a device is never said to have one
    /// without the system saying so. On `false` an interface shows the setting as "Not Available".
    public var deviceHasCameraControl = false

    /// What a held light press has locked now, or `nil`. Set when a light press locks; cleared when
    /// it is let go, or after the first photo a full press started has begun its exposure.
    public internal(set) var lock: HalfPressLock?

    /// Whether the last lock ended because a photo was taken with it, for the announcement: after
    /// a photo only the photo's own announcements follow (docs/design/release-1.1.md, 3A.4).
    public internal(set) var lastLockTookPhoto = false

    /// Whether a full press came while the lock was held, so the lock now waits for the first
    /// photo that press started, instead of for the light press's release.
    @ObservationIgnored var isCommitted = false

    /// Whether the light press now held was ignored (``HalfPressRule`` gave nothing), so its
    /// release does nothing either.
    @ObservationIgnored var isHeldWithoutLock = false

    /// The number of the current lock, so a waiter left from an earlier one does nothing.
    @ObservationIgnored var generation = 0

    /// The latest change of the camera's controls for a lock or its end. Each waits for the one
    /// before it, so an unlock never reaches the camera before its lock.
    @ObservationIgnored var controlsTask: Task<Void, Never>?

    /// The wait of a committed lock for the end of what its full press started.
    @ObservationIgnored var commitTask: Task<Void, Never>?

    /// The wait that ends the lock when the camera it was set on changes.
    @ObservationIgnored var invalidationTask: Task<Void, Never>?

    /// Creates the model with Half-Press off and no Camera Control known.
    public init() {}
}
