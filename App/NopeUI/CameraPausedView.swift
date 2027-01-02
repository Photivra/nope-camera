import NopeCore
import SwiftUI

/// The idle pause on the camera screen (issue #179; docs/design/release-1.1.md, 37.2 and 37.3).
///
/// The message itself is one more case of ``SessionStatusView``, in the picture's place. This
/// modifier adds what the camera screen as a whole does:
/// - runs the model's idle rules (`CameraModel.runIdleRules(pauseAfter:)`) while the screen is
///   shown;
/// - tells the model whether VoiceOver or Switch Control is running, so the camera never pauses
///   then (plan 1.1.0, decision 73);
/// - while the camera is paused, lays a clear layer over the whole screen, so a touch anywhere
///   resumes the camera and reaches nothing under it: no control is pressed and no photo is
///   taken. The layer is hidden from VoiceOver, Voice Control and Full Keyboard Access, which
///   reach the message's own button instead.
struct CameraIdlePause: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// Creates the modifier.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The screen keeper the app gives, or `nil`: a resume brightens a screen Keep Screen On
    /// dimmed when it paused the camera (issue #260).
    @Environment(\.seriesScreenKeeper) private var keeper

    /// Whether VoiceOver is running.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    /// Whether Switch Control is running.
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControlEnabled

    /// Whether the app simulates VoiceOver or Switch Control for the UI tests.
    @Environment(\.simulatesAssistiveTechnology) private var simulatesAssistiveTechnology

    /// Whether VoiceOver or Switch Control is running, or simulated.
    private var isAssistiveTechnologyRunning: Bool {
        voiceOverEnabled || switchControlEnabled || simulatesAssistiveTechnology
    }

    /// The screen with the pause's layer, action and rules.
    ///
    /// - Parameter content: The camera screen.
    func body(content: Content) -> some View {
        content
            .overlay {
                if model.sessionStatus == .pausedWhileIdle {
                    Color.clear
                        .contentShape(Rectangle())
                        // Any touch, a tap or the start of a swipe, ends with the resume.
                        .gesture(DragGesture(minimumDistance: 0).onEnded { _ in resume() })
                        .accessibilityHidden(true)
                        .accessibilityIdentifier("cameraPausedTouchLayer")
                }
            }
            .environment(\.resumePausedCamera, CameraAction { resume() })
            .onChange(of: isAssistiveTechnologyRunning, initial: true) { _, isRunning in
                Task { await model.send(.setAssistiveTechnologyRunning(isRunning)) }
            }
            .task { await model.runIdleRules(pauseAfter: Self.pauseAfter(model.timingOptions)) }
    }

    /// Resumes the paused camera, and brightens the screen when Keep Screen On dimmed it as the
    /// camera paused (`docs/design/release-1.2.md`, section 11: a touch brightens the screen and
    /// resumes the camera, and does nothing else).
    private func resume() {
        keeper?.brighten()
        Task { await model.send(.resumeCamera) }
    }

    #if DEBUG
    /// Debug builds only: `-NopeSimulatedIdlePauseSeconds <seconds>` changes the time before the
    /// pause for the UI tests: shorter for the tests of the pause, which can't wait 3 minutes, and
    /// longer for a test whose audits take longer than that. It changes only the wait; the rule is
    /// the same.
    ///
    /// - Parameter timing: The app's timings, whose idle pause applies otherwise.
    /// - Returns: The time before the pause.
    static func pauseAfter(_ timing: TimingOptions) -> Duration {
        let seconds = UserDefaults.standard.double(forKey: "NopeSimulatedIdlePauseSeconds")
        return seconds > 0 ? .seconds(seconds) : timing.idlePause
    }
    #else
    /// Release builds: always the app's idle pause (``TimingOptions/idlePause``, decision 211,
    /// item A18).
    ///
    /// - Parameter timing: The app's timings.
    /// - Returns: The idle pause.
    static func pauseAfter(_ timing: TimingOptions) -> Duration {
        timing.idlePause
    }
    #endif
}

extension View {
    /// Adds the idle pause to the camera screen (``CameraIdlePause``).
    ///
    /// - Parameter model: The camera model.
    /// - Returns: The screen with the pause.
    func cameraIdlePause(_ model: CameraModel) -> some View {
        modifier(CameraIdlePause(model: model))
    }
}

extension EnvironmentValues {
    /// Resumes a camera paused for being idle, or tries again to start one that couldn't start: the
    /// action of the message's button in ``SessionStatusView``. Set by ``CameraIdlePause``; `nil` elsewhere, where the message
    /// shows without an action.
    @Entry var resumePausedCamera: CameraAction?
}
