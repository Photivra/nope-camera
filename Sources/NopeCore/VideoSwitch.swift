import Foundation

/// A video setting that is on or off and that Siri and Shortcuts can set (AGENTS.md, "Siri and
/// Shortcuts").
///
/// Stability: stable since 1.3.
public enum VideoSwitch: CaseIterable, Sendable {
    /// Red Frame While Recording (``VideoSettings/showsRedFrame``).
    case redFrame
    /// Watch Haptics (``WatchRecordingHaptics/isOn``).
    case watchHaptics

    /// The setting it changes.
    var keyPath: WritableKeyPath<VideoSettings, Bool> {
        switch self {
        case .redFrame: \.showsRedFrame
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
