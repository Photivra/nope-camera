import NopeCore
import SwiftUI

/// A message in the middle of the picture when the camera isn't running (docs/design/BUILD-SPEC.md,
/// 3.7, figure `camera-paused`), on solid black so it stays readable over any scene. Every pause
/// uses the same place: another app or a call, split view, cooling down, could not start, no
/// picture, paused after a while without use, and the spinner while the camera starts. Nothing
/// while the camera runs. No spinner during the camera's first start, while ``StartIndicator``
/// stands in its place (docs/design/LAUNCH-SCREEN.md, 6.3), and none on the camera screen during a
/// later start until it has lasted a moment (``SlowStart``): the camera starts again for a LUT, a
/// lens, a photo size or a camera mode, and a message then made a normal change look like a problem.
///
/// It is the blocking state of the notices (issue #221, form 4; release-1.1-final.md, 3.3): its
/// layout is unchanged, and where its symbol is a severity mark it is the shared one
/// (``NoticeSeverity``).
struct SessionStatusView: View {
    /// The camera's status.
    let status: SessionStatus

    /// Whether ``StartIndicator`` is shown, so the spinner isn't.
    @Environment(\.showsStartIndicator) private var showsStartIndicator

    /// Whether a start of the camera has lasted long enough for the spinner to show.
    @Environment(\.isCameraStartSlow) private var isCameraStartSlow

    /// Resumes a camera paused for being idle, and tries again to start one that couldn't start, or
    /// `nil` where the message has no action.
    @Environment(\.resumePausedCamera) private var resumePausedCamera

    /// Creates the status message.
    ///
    /// - Parameter status: The camera's status.
    init(status: SessionStatus) {
        self.status = status
    }

    /// The message, or nothing.
    var body: some View {
        if status == .pausedWhileIdle, let message {
            // The idle pause's message is one button, so the audit, VoiceOver, Voice Control and
            // Full Keyboard Access reach it (docs/design/release-1.1.md, 37.3).
            Button {
                resumePausedCamera?()
            } label: {
                card(message)
            }
            .buttonStyle(.plain)
            .accessibilityHint(
                Text("Resumes the camera. Doesn't take a photo.", bundle: .module, comment: "VoiceOver hint of the message shown when the camera paused after a while without use (design string 190). Must not claim more than the English: the touch only resumes the camera."))
            // Voice Control's name for it: saying "Resume" resumes the camera (design string 245).
            .accessibilityInputLabels([
                Text("Resume", bundle: .module, comment: "Voice Control name of the message shown when the camera paused after a while without use: saying it resumes the camera and takes no photo (design string 245)."),
            ])
            .accessibilityIdentifier("cameraPausedMessage")
            .padding(NopeSpace.m)
            .messageClearOfWindowButtons()
        } else if case .failed = status, let resumePausedCamera {
            // The camera stays stopped after an error (issue #402), so its message is a button
            // that tries again, reached as the idle pause's is.
            Button {
                resumePausedCamera()
            } label: {
                card(Text("The camera couldn't start. Tap to try again, or choose another lens.", bundle: .module, comment: "Shown over the viewfinder when the camera fails to start, or stopped with errors and stays stopped. The message is a button: a tap tries to start the camera again and takes no photo."))
            }
            .buttonStyle(.plain)
            .accessibilityHint(
                Text("Starts the camera again. Doesn't take a photo.", bundle: .module, comment: "VoiceOver hint of the message shown when the camera couldn't start: a tap tries to start it again. Must not claim more than the English."))
            .accessibilityInputLabels([
                Text(LocalizedStringResource(
                    "Camera couldn't start: Try Again", defaultValue: "Try Again", bundle: SettingsText.bundle, comment: "Voice Control name of the message shown when the camera couldn't start: saying it tries to start the camera again and takes no photo.")),
            ])
            .accessibilityIdentifier("cameraFailedMessage")
            .padding(NopeSpace.m)
            .messageClearOfWindowButtons()
        } else if let message {
            card(message)
                .accessibilityElement(children: .combine)
                .padding(NopeSpace.m)
                .messageClearOfWindowButtons()
        } else if status == .starting, !showsStartIndicator, isCameraStartSlow {
            ProgressView {
                Text("Starting the camera…", bundle: .module, comment: "Shown while the camera starts, also after a changed setting, and VoiceOver's value for Record while a pressed recording waits for the camera.")
            }
            .padding(NopeSpace.m)
            .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
            .messageClearOfWindowButtons()
        }
    }

    /// The message's card: a large symbol above the words, so a paused camera reads clearly, also
    /// in a reduced iPad window (issue #68, "iPad"), on solid black.
    ///
    /// - Parameter message: The words.
    private func card(_ message: Text) -> some View {
        VStack(spacing: NopeSpace.xs) {
            Image(systemName: symbol)
                .font(.largeTitle)
                .accessibilityHidden(true)
            message
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(NopeColor.label)
        .multilineTextAlignment(.center)
        .padding(NopeSpace.m)
        // Solid black: over the material backing the iPad audit reported this text as low
        // contrast.
        .nopeBackground(.solid, in: RoundedRectangle(cornerRadius: NopeRadius.small))
    }

    /// The SF Symbol for the message.
    private var symbol: String {
        switch status {
        case .pausedForHeat, .interrupted(.systemPressure): "thermometer.high"
        // The camera couldn't start: a condition that lasts until another lens or a relaunch, so
        // the warning's shape, as before, from the shared set.
        case .failed: NoticeSeverity.warning.systemImage
        case .noPicture: "video.slash"
        default: "pause.circle"
        }
    }

    /// The message for the status, or `nil` when there is nothing to say.
    private var message: Text? {
        switch status {
        case .stopped, .starting, .running, .interrupted(.backgrounded):
            nil
        case .interrupted(.inUseElsewhere):
            Text("The camera is in use by another app or a call. It comes back when that ends.", bundle: .module, comment: "Shown over the viewfinder when another app or a phone or video call is using the camera.")
        case .interrupted(.multitasking):
            Text("The camera works only when Photivra Nope Camera fills the screen.", bundle: .module, comment: "Shown on iPad in Split View, Slide Over or Stage Manager. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name.")
        case .interrupted(.systemPressure), .pausedForHeat:
            Text("The camera is paused to let your device cool down.", bundle: .module, comment: "Shown over the viewfinder when the device is too hot to run the camera.")
        case .interrupted(.other):
            Text("The camera is paused by the system. It comes back by itself.", bundle: .module, comment: "Shown over the viewfinder when the system pauses the camera for another reason.")
        case .failed:
            Text("The camera couldn't start. Try another lens.", bundle: .module, comment: "Shown when the camera fails to start, where the message isn't a button.")
        case .noPicture:
            Text("The camera isn't sending a picture.", bundle: .module, comment: "Shown over the viewfinder when the camera runs but every picture it delivers is blank, even after the app restarted the camera.")
        case .pausedWhileIdle:
            Text("Camera paused to save battery. Tap to resume.", bundle: .module, comment: "Shown over the viewfinder when the camera paused after a while without a touch or a photo (design string 190). A touch anywhere resumes it and takes no photo. Must not claim more than the English: don't say a button resumes it.")
        }
    }
}

extension EnvironmentValues {
    /// Whether the camera screen shows ``StartIndicator`` for the camera's first start, so
    /// ``SessionStatusView`` draws no spinner under it. Set by ``CameraScreen``.
    @Entry var showsStartIndicator = false

    /// Whether a start of the camera has lasted long enough for ``SessionStatusView`` to show its
    /// spinner (``SlowStart``). ``CameraScreen`` sets it; `true` elsewhere, where the spinner shows
    /// at once.
    @Entry var isCameraStartSlow = true
}
