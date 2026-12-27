import NopeCore
import SwiftUI

/// "Lights may flicker in the video.", with the shutter speeds that avoid it
/// (docs/design/release-1.3-additions.md, section 8): a hint (issue #221, form 3) with Learn More and
/// Dismiss, which hides it for at least the app's quiet time, an hour (`TimingConfig`). It doesn't
/// change Flicker Hint in Settings, and nothing else either: the person sets the shutter.
///
/// When it shows and is announced is decided on the camera screen (``SteadyHintPresence``).
struct FlickerHint: View {
    /// The camera model.
    let model: CameraModel

    /// Whether the hint shows.
    @Binding var isShown: Bool

    /// Creates the hint.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - isShown: Whether the hint shows; Dismiss sets it to `false`.
    init(model: CameraModel, isShown: Binding<Bool>) {
        self.model = model
        _isShown = isShown
    }

    /// The hint's symbol.
    static let systemImage = "lightbulb"

    /// Whether the hint has its place: one hint at a time shows in Video, what an assistant did first,
    /// then the close-up suggestion, then this one; none in clean view.
    ///
    /// - Parameters:
    ///   - isWanted: Whether the camera wants it (`CameraModel.showsFlickerHint`).
    ///   - hasAssistantNotice: Whether the camera says what an assistant did.
    ///   - suggestsCloseUp: Whether the camera suggests another lens for a close subject.
    ///   - isCleanView: Whether the controls are hidden.
    /// - Returns: `true` to show it.
    static func hasPlace(
        isWanted: Bool, hasAssistantNotice: Bool, suggestsCloseUp: Bool, isCleanView: Bool
    ) -> Bool {
        isWanted && !hasAssistantNotice && !suggestsCloseUp && !isCleanView
    }

    /// The sentence (strings VT112 to VT114).
    ///
    /// Honesty: "may", because the camera reports the light, not what the video shows.
    ///
    /// - Parameter shutters: The shutter speeds to name, in seconds (`CameraModel.evenShutters`).
    /// - Returns: The sentence, with the first two, or with none.
    static func text(naming shutters: [Double]) -> String {
        let speeds = shutters.map(ControlText.shutter)
        return switch speeds.count {
        case 0:
            String(
                localized: "Lights may flicker in the video at this shutter speed.", table: "Honesty", bundle: .module,
                comment: "Hint on the camera in Video when the camera reports flickering artificial light and no other shutter speed fits the frame rate (string VT114). \"May\" matters: the video isn't checked. Must not claim more than the English. Approved by the maintainer, 2026-12-27.")
        case 1:
            String(
                localized: "Lights may flicker in the video. Try a shutter of \(speeds[0]).", table: "Honesty", bundle: .module,
                comment: "Hint on the camera in Video when the camera reports flickering artificial light and the shutter speed may show it (string VT113). The value is a shutter speed such as 1/60. \"May\" matters: the video isn't checked. Must not claim more than the English. Approved by the maintainer, 2026-12-27.")
        default:
            String(
                localized: "Lights may flicker in the video. Try a shutter of \(speeds[0]) or \(speeds[1]).", table: "Honesty", bundle: .module,
                comment: "Hint on the camera in Video when the camera reports flickering artificial light and the shutter speed may show it (string VT112). The values are shutter speeds such as 1/50 and 1/60. \"May\" matters: the video isn't checked. Must not claim more than the English. Approved by the maintainer, 2026-12-27.")
        }
    }

    /// The hint's announcement, queued behind others rather than interrupting them.
    ///
    /// - Parameter shutters: The shutter speeds to name, in seconds.
    static func announcement(naming shutters: [Double]) -> AttributedString {
        var announcement = AttributedString(text(naming: shutters))
        announcement.accessibilitySpeechAnnouncementPriority = .low
        return announcement
    }

    /// The hint, or nothing.
    var body: some View {
        Group {
            if isShown {
                NoticeHint(
                    systemImage: Self.systemImage, sentence: Self.text(naming: model.evenShutters),
                    learnMore: SettingsID.videoFlickerHint.rawValue, announces: false
                ) {
                    // Hidden at once, without the minimum time shown, as the steady hint is.
                    isShown = false
                    let model = model
                    Task { await model.send(.auto(.dismissFlickerHint)) }
                }
                .transition(.opacity)
            }
        }
        .animation(NopeMotion.fade, value: isShown)
    }
}
