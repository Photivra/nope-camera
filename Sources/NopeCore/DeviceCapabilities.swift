import Foundation

/// What the current device's cameras can do, published as plain values.
///
/// Stability: stable since 1.2.
///
/// A ``CaptureBackend`` builds this at run time (progressive enhancement: AGENTS.md, "Code").
/// Interfaces show a feature only when the matching value says the device supports it.
public struct DeviceCapabilities: Equatable, Sendable {
    /// The physical lenses available, in the order an interface should list them.
    public let lenses: [Lens]

    /// Whether the system lets the app take a photo without the shutter sound
    /// (`AVCapturePhotoOutput.isShutterSoundSuppressionSupported`, which Apple's header says
    /// "returns NO in jurisdictions where shutter sound production cannot be disabled"). When it
    /// is `false`, Shutter Sound is always on, and Settings has no Shutter Sound row: the Honesty
    /// entry says why (``shutterSound(isOn:)``; issue #233).
    public let allowsSilentCapture: Bool

    /// A device with no usable camera, such as the iOS Simulator.
    public static let none = DeviceCapabilities(lenses: [])

    /// Creates a capability description.
    ///
    /// - Parameters:
    ///   - lenses: The physical lenses available, in display order.
    ///   - allowsSilentCapture: Whether the system lets the app suppress the shutter sound.
    ///     Defaults to `true`, the answer everywhere but in the countries and regions where the
    ///     system requires the sound.
    public init(lenses: [Lens], allowsSilentCapture: Bool = true) {
        self.lenses = lenses
        self.allowsSilentCapture = allowsSilentCapture
    }

    /// Whether the device has at least one camera the app can use.
    public var hasCamera: Bool {
        !lenses.isEmpty
    }

    /// Whether at least one lens delivers single-frame Bayer RAW.
    ///
    /// When it's `false`, every photo uses the labeled processed fallback.
    public var supportsBayerRAW: Bool {
        lenses.contains { $0.supportsBayerRAW }
    }

    /// Whether the device has a front camera, so front camera options such as
    /// ``SaveSettings/mirrorsFrontCamera`` apply.
    public var hasFrontCamera: Bool {
        lenses.contains { $0.kind == .front }
    }

    /// The lens the camera starts with: the rear wide camera when there is one, otherwise the
    /// first rear lens, otherwise the default front lens (``Lens/defaultFront(in:display:)``). `nil` when
    /// there are no lenses.
    public var defaultLens: Lens? {
        lenses.first { $0.kind == .wide } ?? lenses.first { $0.kind != .front } ?? Lens.defaultFront(in: lenses)
    }

    /// The rear ultra wide lens when it can autofocus, the lens the close-up hint and the
    /// Honesty entry Lenses Never Switch on Their Own suggest for a close subject
    /// (docs/design/device-feedback-1.0.md, section 3). `nil` on a device without one, or whose
    /// ultra wide lens has fixed focus: suggesting it there might not help.
    public var closeUpFocusLens: Lens? {
        lenses.first { $0.kind == .ultraWide && $0.manualControls.supportsAutoFocus }
    }

    /// Returns the lens with an identifier.
    ///
    /// - Parameter id: A ``Lens/id``.
    /// - Returns: The lens, or `nil` if no lens has that identifier.
    public func lens(withID id: Lens.ID) -> Lens? {
        lenses.first { $0.id == id }
    }

    /// What Shutter Sound is on this device (issue #128): the person's choice where the system
    /// allows silence, and always on where it doesn't.
    ///
    /// - Parameter isOn: The person's choice, ``NopeSettings/shutterSound``.
    /// - Returns: The state an interface shows.
    public func shutterSound(isOn: Bool) -> ShutterSoundState {
        ShutterSoundState(isOn: isOn, allowsSilentCapture: allowsSilentCapture)
    }
}

/// What Shutter Sound is for the next photo (issue #128; docs/design/release-1.1.md, section 2).
///
/// Stability: stable since 1.2.
///
/// The sound is always the system's own: the app ships no sound, starts no audio session and
/// never changes the volume (AGENTS.md, "Hearing"). Off asks the system for a silent capture;
/// on asks for nothing, so the system plays its sound by its own rules.
public enum ShutterSoundState: Equatable, Sendable, CaseIterable {
    /// The person turned Shutter Sound off: each photo asks for silence.
    case off
    /// Shutter Sound is on, the default (issue #233): the app asks for nothing, and the system
    /// plays its sound, which Silent Mode mutes (issue #232).
    case on
    /// The system doesn't allow silence on this device, so the sound always plays whatever the
    /// setting holds, also in Silent Mode. Settings shows no Shutter Sound row, and the Honesty
    /// entry says why (issue #233). The stored choice is kept, and nothing reads it here.
    case alwaysOn

    /// The state for the person's choice on a device.
    ///
    /// - Parameters:
    ///   - isOn: The person's choice, ``NopeSettings/shutterSound``.
    ///   - allowsSilentCapture: Whether the system allows silence
    ///     (``DeviceCapabilities/allowsSilentCapture``).
    public init(isOn: Bool, allowsSilentCapture: Bool) {
        if !allowsSilentCapture {
            self = .alwaysOn
        } else {
            self = isOn ? .on : .off
        }
    }

    /// Whether a photo taken in this state asks the system for silence
    /// (``CaptureRequest/silent``). Only ``off`` does; where silence isn't allowed the hardware
    /// never asks either way.
    public var asksForSilence: Bool {
        self == .off
    }
}
