import NopeCore
import SwiftUI

/// Keeps the ends the mode cards show (``EndedRuns``), and gives the feedback that comes with them.
///
/// It is put on the camera screen, a view that is always there, not on the cards: the picture's
/// bottom stack is rebuilt when it starts or stops scrolling (``ScrollingWhenTaller``), and the
/// scrolling layout has cards of its own. Kept in the cards, an end message was lost at that point,
/// and a change that arrived with the rebuild was missed (issue #275). ``SteadyHintPresence`` is
/// here for the same reason.
struct EndedRunsPresence: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// The ends that show; changed here.
    @Binding var ended: EndedRuns

    /// The guard of bursts the Apple Watch starts, or `nil` where there is no watch link (the
    /// Lock Screen camera, previews): it says when the phone ended a watch burst for a lost link.
    @Environment(\.watchBurstGuard) private var watchBurstGuard

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - ended: The ends that show.
    init(model: CameraModel, ended: Binding<EndedRuns>) {
        self.model = model
        _ended = ended
    }

    /// The screen, unchanged, with the ends kept up to date.
    ///
    /// - Parameter content: The camera screen.
    func body(content: Content) -> some View {
        clearing(results(content))
            .bracketFeedback(model)
            // VoiceOver hears once that photos take longer than the interval, when it first applies
            // (docs/design/finish-1.0.md, section 7); the card's line says it while it lasts.
            .onChange(of: model.manual.intervalProgress?.isBehindSchedule == true) { _, isBehind in
                if isBehind { AccessibilityNotification.Announcement(ModeCardText.behindScheduleString).post() }
            }
    }

    /// The content with the changes that bring an end.
    ///
    /// - Parameter content: The camera screen.
    private func results(_ content: some View) -> some View {
        content
            .onChange(of: model.drive.lastBurst) { _, result in ended.burstEnded(result) }
            .onChange(of: watchBurstGuard?.lastEndedBurst) { _, result in
                ended.watchBurstEnded(result, lastBurst: model.drive.lastBurst)
            }
            .onChange(of: model.captureStatus) { _, status in
                ended.captureChanged(to: status, focusRun: model.bracketing.lastRun)
            }
            // A series that missed photos, or stopped for the battery or the storage, says so on
            // its card until the next action, and VoiceOver hears it once (issue #213).
            .onChange(of: model.manual.lastIntervalResult) { _, result in
                if let message = ended.intervalEnded(result) { AccessibilityNotification.Announcement(message).post() }
            }
            // VoiceOver hears an astro run's end from ``AstroFeedback``, in the same sentence.
            .onChange(of: model.astro.lastRun) { _, result in ended.astroEnded(result) }
    }

    /// The content with the next actions, which clear an end.
    ///
    /// - Parameter content: The camera screen.
    private func clearing(_ content: some View) -> some View {
        content
            .onChange(of: model.captureStatus == .capturing) { _, isCapturing in
                if isCapturing { ended.photoStarted(isBurstPhoto: model.drive.burstProgress != nil) }
            }
            .onChange(of: model.drive.mode) { ended.driveModeChanged() }
            .onChange(of: model.selectedLensID) { ended.clear() }
            .onChange(of: model.astro.isOn) { ended.clear() }
            .onChange(of: model.video.isOn) { ended.clear() }
            .onChange(of: model.manual.bracket) { ended.bracketChanged() }
            .onChange(of: model.bracketing.focus) { ended.bracketChanged() }
            .onChange(of: model.bracketing.isFocusOn) { ended.bracketChanged() }
            .onChange(of: model.manual.interval) { ended.intervalChanged() }
            .onChange(of: model.astro.frameCount) { ended.astroChanged() }
            .onChange(of: model.astro.startDelay) { ended.astroChanged() }
            .onChange(of: model.drive.countdown.isRunning) { _, isRunning in
                if isRunning { ended.astroChanged() }
            }
    }
}
