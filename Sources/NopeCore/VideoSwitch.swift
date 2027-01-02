import Foundation

/// A video setting that is on or off and that Siri and Shortcuts can set (AGENTS.md, "Siri and
/// Shortcuts").
///
/// Stability: stable since 1.3.
public enum VideoSwitch: CaseIterable, Sendable {
    /// Stabilization (``VideoSettings/stabilizes``), used where the format allows it. On gives the
    /// Standard level, unless a level is already chosen.
    case stabilization
    /// Low Light Noise Reduction (``VideoSettings/reducesLowLightNoise``), used where the camera
    /// has it.
    case lowLightNoiseReduction
    /// Smooth Autofocus (``VideoSettings/smoothsFocus``), used where the lens can.
    case smoothFocus
    /// Keep Shutter Angle (``VideoSettings/keepsShutterAngle``).
    case keepShutterAngle
    /// Lock Exposure and White Balance (``VideoSettings/locksExposureAndWhiteBalance``).
    case lockExposureAndWhiteBalance
    /// Uncompressed Sound (``VideoSettings/recordsUncompressedSound``), used where sound is recorded.
    case uncompressedSound
    /// The system's sound processing (``VideoSettings/usesSystemSoundProcessing``), used where
    /// sound is recorded.
    case systemSoundProcessing
    /// Show Timecode (``VideoSettings/showsTimecode``).
    case showTimecode
    /// Show Shutter Angle (``VideoSettings/showsShutterAngle``).
    case showShutterAngle
    /// Clean Picture on Monitor (``VideoSettings/showsCleanMonitorPicture``).
    case cleanMonitorPicture
    /// Safe Area (``VideoSettings/showsSafeArea``).
    case safeArea
    /// Red Frame While Recording (``VideoSettings/showsRedFrame``).
    case redFrame
    /// Flicker Hint (``VideoSettings/showsFlickerHint``).
    case flickerHint
    /// Too Bright Hint (``VideoSettings/showsTooBrightHint``).
    case tooBrightHint
    /// Watch Haptics (``WatchRecordingHaptics/isOn``).
    case watchHaptics

    /// The setting it changes.
    var keyPath: WritableKeyPath<VideoSettings, Bool> {
        switch self {
        case .stabilization: \.stabilizes
        case .lowLightNoiseReduction: \.reducesLowLightNoise
        case .smoothFocus: \.smoothsFocus
        case .keepShutterAngle: \.keepsShutterAngle
        case .lockExposureAndWhiteBalance: \.locksExposureAndWhiteBalance
        case .uncompressedSound: \.recordsUncompressedSound
        case .systemSoundProcessing: \.usesSystemSoundProcessing
        case .showTimecode: \.showsTimecode
        case .showShutterAngle: \.showsShutterAngle
        case .cleanMonitorPicture: \.showsCleanMonitorPicture
        case .safeArea: \.showsSafeArea
        case .redFrame: \.showsRedFrame
        case .flickerHint: \.showsFlickerHint
        case .tooBrightHint: \.showsTooBrightHint
        case .watchHaptics: \.watchHaptics.isOn
        }
    }
}

extension NopeSettings {
    /// Turns a video setting on or off, and saves the change.
    ///
    /// - Parameters:
    ///   - videoSwitch: The setting.
    ///   - isOn: Whether it is on.
    public func setVideoSwitch(_ videoSwitch: VideoSwitch, isOn: Bool) {
        var changed = video
        changed[keyPath: videoSwitch.keyPath] = isOn
        setVideo(changed)
    }

    /// Turns Sound for recordings on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether recordings have sound, where the app may use the microphone.
    public func setRecordsSound(_ isOn: Bool) {
        var changed = video
        changed.recordsSound = isOn
        setVideo(changed)
    }
}
