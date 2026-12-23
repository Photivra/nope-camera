import NopeCore
import Testing

@testable import NopeUI

/// Settings › Video › Watch Haptics: what each row sets, and its words (issue #22).
struct WatchHapticChangeTests {
    @Test func eachRowSetsItsOwnChange() {
        for change in WatchHapticChange.allCases {
            var settings = VideoSettings.neutral
            settings[keyPath: change.keyPath] = .init(isOn: false, pattern: .increase)
            let haptics = settings.watchHaptics
            let set = [haptics.started, haptics.saved, haptics.failed].map { $0 == .init(isOn: false, pattern: .increase) }
            #expect(set == WatchHapticChange.allCases.map { $0 == change })
        }
    }

    @Test func equalPatternsFeelTheSame() {
        var settings = VideoSettings.neutral
        #expect(!WatchHapticChange.feelTheSame(in: settings), "the defaults differ")
        settings.watchHaptics.saved.pattern = settings.watchHaptics.started.pattern
        #expect(WatchHapticChange.feelTheSame(in: settings))
        settings.watchHaptics.saved.isOn = false
        #expect(!WatchHapticChange.feelTheSame(in: settings), "one that is off is not felt")
    }

    @Test func everyChangeAndPatternHasItsOwnName() {
        #expect(
            WatchHapticChange.allCases.map { String(localized: WatchHapticsText.name(of: $0)) }
                == ["Recording Started", "Recording Saved", "Recording Failed"])
        #expect(
            WatchRecordingHaptics.Pattern.allCases.map(WatchHapticsText.name(of:))
                == ["Start", "Stop", "Success", "Warning", "Error", "Increase", "Decrease"])
    }
}
