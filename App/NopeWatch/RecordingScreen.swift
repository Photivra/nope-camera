import NopeCore
import SwiftUI

/// The watch's screen while the phone records a video (issue #22; docs/design/release-1.3-ux.md,
/// section 9): "REC", the time counted on the watch, "Drive" for a recording to an external
/// drive, and Stop. It is red so that someone in front of the camera sees it from a distance, and
/// always says "REC", so it never rests on color alone. While the recording is paused it says "PAUSED"
/// on black, and the time stands still.
///
/// With the wrist down (Always On) it is black with "REC" and the whole minutes, without Stop:
/// the seconds aren't updated then, and no large area stays lit.
struct RecordingScreen<Stop: View>: View {
    /// The watch app's model.
    let remote: WatchRemote

    /// The recording.
    let recording: WatchRecording

    /// The Stop button.
    @ViewBuilder let stop: Stop

    /// Whether the wrist is down (Always On).
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    /// The colors.
    private var style: RecordingScreenStyle {
        RecordingScreenStyle(isNightMode: recording.isNightMode, isPaused: recording.isPaused)
    }

    /// The time over Stop at the bottom edge, or both in a scrolling column where they don't fit.
    var body: some View {
        ViewThatFits(in: .vertical) {
            column
            ScrollView { column }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { (isLuminanceReduced ? Color.black : style.background).ignoresSafeArea() }
    }

    /// The time and Stop.
    private var column: some View {
        VStack(spacing: NopeSpace.xs) {
            Spacer(minLength: 0)
            clock
            Spacer(minLength: 0)
            if !isLuminanceReduced { stop }
        }
        .frame(maxWidth: .infinity)
    }

    /// "REC" or "PAUSED", the time and "Drive", read by VoiceOver as one element. The time redraws each
    /// second, and each minute with the wrist down and while the recording is paused.
    private var clock: some View {
        TimelineView(.periodic(from: startDate, by: isLuminanceReduced || recording.isPaused ? 60 : 1)) { timeline in
            let elapsed = remote.recordingElapsed(at: timeline.date) ?? .zero
            VStack(spacing: 0) {
                Text(verbatim: recording.isPaused ? WatchText.paused : WatchText.rec)
                    .font(.title.weight(.heavy))
                Text(verbatim: isLuminanceReduced ? WatchText.recordingMinutes(elapsed) : WatchText.recordingTime(elapsed))
                    .font(.title2.weight(.semibold).monospacedDigit())
                    .fixedSize(horizontal: false, vertical: true)
                if recording.isOnDrive {
                    Text(verbatim: WatchText.drive)
                        .font(.footnote.weight(.semibold))
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(isLuminanceReduced && !recording.isNightMode ? NopeColor.labelSecondary : style.words)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: WatchText.spokenRecording(elapsed, isOnDrive: recording.isOnDrive, isPaused: recording.isPaused)))
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityIdentifier("WatchRecording")
        }
    }

    /// When the recording started, for the ticks to fall on its whole seconds.
    private var startDate: Date {
        remote.recordingStart.map(remote.clock.date(of:)) ?? .now
    }
}

/// The recording screen's colors: white on red, or in the phone's Night Mode red on black, which
/// keeps the eyes used to the dark. White on black while the recording is paused.
struct RecordingScreenStyle {
    /// Whether the phone is in Night Mode.
    let isNightMode: Bool

    /// Whether the recording is paused.
    let isPaused: Bool

    /// The screen's color.
    var background: Color { isNightMode || isPaused ? .black : NopeColor.recordingScreen }

    /// The words' color.
    var words: Color { isNightMode ? NopeColor.night : .white }

    /// Stop's fill.
    var buttonFill: Color { isNightMode ? .black : .white }

    /// Stop's outline in Night Mode, where its fill is the screen's black, or `nil`.
    var buttonOutline: Color? { isNightMode ? NopeColor.night : nil }

    /// Stop's words and symbol.
    var buttonLabel: Color { isNightMode ? NopeColor.night : NopeColor.recordingScreen }
}
