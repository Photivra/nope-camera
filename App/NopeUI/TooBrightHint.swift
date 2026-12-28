import NopeCore
import SwiftUI

/// "Too bright for this shutter. Use an ND filter or a faster shutter.": a hint (issue #221, form 3)
/// with Learn More and Dismiss, which hides it for at least the app's quiet time, an hour
/// (`TimingConfig`). It doesn't change Too Bright Hint in Settings, and nothing else either: the person
/// changes the shutter or puts a filter on.
///
/// When it shows and is announced is decided on the camera screen (``SteadyHintPresence``).
struct TooBrightHint: View {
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
    static let systemImage = "sun.max"

    /// Whether the hint has its place: one hint at a time shows in Video, and this one comes after the
    /// flicker hint (``FlickerHint/hasPlace(isWanted:hasAssistantNotice:suggestsCloseUp:isCleanView:)``),
    /// whose faster shutters can make the picture darker too.
    ///
    /// - Parameters:
    ///   - isWanted: Whether the camera wants it (`CameraModel.showsTooBrightHint`).
    ///   - showsFlickerHint: Whether the flicker hint shows, or is about to.
    ///   - hasAssistantNotice: Whether the camera says what an assistant did.
    ///   - suggestsCloseUp: Whether the camera suggests another lens for a close subject.
    ///   - isCleanView: Whether the controls are hidden.
    /// - Returns: `true` to show it.
    static func hasPlace(
        isWanted: Bool, showsFlickerHint: Bool, hasAssistantNotice: Bool, suggestsCloseUp: Bool, isCleanView: Bool
    ) -> Bool {
        isWanted && !showsFlickerHint && !hasAssistantNotice && !suggestsCloseUp && !isCleanView
    }

    /// The sentence.
    static var text: String {
        String(
            localized: "Too bright for this shutter. Use an ND filter or a faster shutter.", table: "Honesty", bundle: .module,
            comment: "Hint on the camera in Video when the video is too bright at the shutter speed the person set by hand, and ISO and the aperture can't make it darker. An ND filter is a gray filter in front of the lens that takes light away; keep the name photographers use in your language. Must not claim more than the English. Approved by the maintainer, 2026-12-28.")
    }

    /// The hint's announcement, queued behind others rather than interrupting them.
    static var announcement: AttributedString {
        var announcement = AttributedString(text)
        announcement.accessibilitySpeechAnnouncementPriority = .low
        return announcement
    }

    /// The hint, or nothing.
    var body: some View {
        Group {
            if isShown {
                NoticeHint(
                    systemImage: Self.systemImage, sentence: Self.text, learnMore: SettingsID.videoTooBrightHint.rawValue, announces: false
                ) {
                    // Hidden at once, without the minimum time shown, as the steady hint is.
                    isShown = false
                    let model = model
                    Task { await model.send(.auto(.dismissTooBrightHint)) }
                }
                .transition(.opacity)
            }
        }
        .animation(NopeMotion.fade, value: isShown)
    }
}
