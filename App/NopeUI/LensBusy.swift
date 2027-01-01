import NopeCore
import SwiftUI

/// What the lens controls show while the lens can't be changed (issue #96;
/// docs/design/lens-while-busy.md): the lens buttons, the lens rows, Switch Camera and the
/// close-up hint's switch button.
///
/// While ``blocker`` is not `nil`, every lens control except the lens in use is disabled at once
/// and stays where it is; nothing is hidden or moved. Since 1.2.0 the disabled controls keep
/// their normal look during a photo or a series (issue #303, the maintainer's decision of
/// 2026-12-15): they ignore taps and are reported as unavailable to assistive technologies, and
/// only the shutter shows that a photo or series is in progress. While a video is recorded, which
/// can take minutes, they are drawn dimmed (decision V26).
/// Switch Camera keeps its selected look while a front lens is in use (issue #295).
struct LensBusyState: Equatable {
    /// Why the lens can't be changed (`CameraModel.lensChangeBlocker`), or `nil` when it can.
    var blocker: LensChangeBlocker?

    /// Creates a busy state.
    ///
    /// - Parameter blocker: Why the lens can't be changed, or `nil` when it can.
    init(blocker: LensChangeBlocker?) {
        self.blocker = blocker
    }

    /// The lens can be changed: nothing is disabled.
    static let free = LensBusyState(blocker: nil)

    /// Whether a lens control other than the lens in use is disabled.
    var isDisabled: Bool {
        blocker != nil
    }

    /// Whether the disabled controls are drawn with the disabled look: only while a video is
    /// recorded (decision V26), never for photos (issue #303).
    var isDrawnDimmed: Bool {
        blocker == .recording
    }

    /// The VoiceOver hint of a disabled lens control: the reason during a countdown, burst,
    /// interval series or astro run, the sentence presets use, and while a video is recorded;
    /// `nil` otherwise (a single photo is read as "dimmed" only).
    var hint: Text? {
        switch blocker {
        case .runningSeries: Self.takingPhotosHint
        case .recording: VideoText.lensHint
        case .takingPhoto, .comparing, nil: nil
        }
    }

    /// "The camera is taking photos. Try again when it's done."
    static var takingPhotosHint: Text {
        Text(
            "The camera is taking photos. Try again when it's done.", bundle: .module,
            comment: "Shown when a settings preset can't be applied, and VoiceOver hint of a dimmed lens button, during a countdown, burst, series or astro run.")
    }
}

extension EnvironmentValues {
    /// The lens controls' busy state, set once for the camera screen by
    /// ``SwiftUICore/View/tracksLensBusy(_:)`` and read by each lens control.
    @Entry var lensBusy = LensBusyState.free

    /// Whether a disabled custom button is drawn with the disabled look: the disabled color on
    /// the dimmed fill (``NopeControlAppearance/disabled(isSelected:idleFill:isNightMode:increaseContrast:isOverPicture:)``),
    /// never an opacity. `true` by default; the lens controls set it to
    /// ``LensBusyState/isDrawnDimmed``, so that they are disabled but drawn as before, except
    /// while a video is recorded (``NopeDrawnEnabled``; issue #303).
    @Entry var drawsDisabledDimmed = true
}

/// Follows `CameraModel.lensChangeBlocker` for the lens controls under it.
private struct LensBusyTracking: ViewModifier {
    /// Why the lens can't be changed, or `nil`.
    let blocker: LensChangeBlocker?

    /// The content with ``SwiftUICore/EnvironmentValues/lensBusy`` set.
    ///
    /// - Parameter content: The camera screen.
    func body(content: Content) -> some View {
        content.environment(\.lensBusy, LensBusyState(blocker: blocker))
    }
}

/// Disables one lens control while the lens can't be changed, without changing its look
/// (docs/design/lens-while-busy.md, section 2; issue #303).
private struct LensBusyControl: ViewModifier {
    /// Whether the control is the lens in use, which stays enabled and full strength.
    let isSelected: Bool

    /// The control's own VoiceOver hint while it isn't disabled.
    let hint: Text?

    /// The lens controls' busy state.
    @Environment(\.lensBusy) private var busy

    /// The control, disabled while busy unless it is the lens in use.
    ///
    /// - Parameter content: The control.
    func body(content: Content) -> some View {
        let isDisabled = busy.isDisabled && !isSelected
        content
            .disabled(isDisabled)
            .environment(\.drawsDisabledDimmed, busy.isDrawnDimmed)
            .accessibilityHint((isDisabled ? busy.hint : nil) ?? hint ?? Text(verbatim: ""))
    }
}

extension View {
    /// Gives the lens controls under this view the busy state of a camera model: put it once on
    /// the camera screen.
    ///
    /// - Parameter blocker: `CameraModel.lensChangeBlocker`.
    /// - Returns: The view.
    func tracksLensBusy(_ blocker: LensChangeBlocker?) -> some View {
        modifier(LensBusyTracking(blocker: blocker))
    }

    /// Disables this lens control while the lens can't be changed, unless it is the lens in use,
    /// and gives it the busy hint during a series.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the control is the lens in use.
    ///   - hint: The control's own VoiceOver hint, such as why a lens's photos aren't RAW, or `nil`.
    /// - Returns: The view.
    func lensBusyControl(isSelected: Bool = false, hint: Text? = nil) -> some View {
        modifier(LensBusyControl(isSelected: isSelected, hint: hint))
    }
}
