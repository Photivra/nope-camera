import NopeCore

// The changes of a recording that Settings › Video › Watch Haptics sets (issue #22;
// docs/design/release-1.3.md, section 2). App logic under the coverage gate (App/NopeUI/Logic/).

/// A change of a recording that the Apple Watch can play a haptic for, in the page's order.
enum WatchHapticChange: String, CaseIterable {
    /// The recording started.
    case started
    /// The recording stopped and was saved.
    case saved
    /// The recording failed, or its drive was disconnected.
    case failed

    /// The change's haptic among the video settings.
    var keyPath: WritableKeyPath<VideoSettings, WatchRecordingHaptics.Event> {
        switch self {
        case .started: \.watchHaptics.started
        case .saved: \.watchHaptics.saved
        case .failed: \.watchHaptics.failed
        }
    }

    /// Whether two changes that play have the same pattern, so that they feel the same on the
    /// watch. The page then says so.
    ///
    /// - Parameter settings: The video settings.
    /// - Returns: `true` when at least two feel the same.
    static func feelTheSame(in settings: VideoSettings) -> Bool {
        let patterns = allCases.map { settings[keyPath: $0.keyPath] }.filter(\.isOn).map(\.pattern)
        return Set(patterns).count < patterns.count
    }
}
