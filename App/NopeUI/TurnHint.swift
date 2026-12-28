import NopeCore
import SwiftUI

/// "Wide video. Hold the device sideways…": a hint on the camera in Video while the device is held
/// against the shape recordings have (`VideoTurn.asksToTurn`). The whole frame is still recorded, so
/// a recording started now plays on its side; nothing is blocked. It shows while its cause lasts
/// and has no close button, so nothing disappears on a timer.
struct TurnHint: View {
    /// The shape recordings have, when the device is held against it; `nil` shows nothing.
    let shape: VideoShape?

    /// Creates the hint.
    ///
    /// - Parameter shape: The shape to turn the device for, or `nil` for no hint.
    init(shape: VideoShape?) {
        self.shape = shape
    }

    /// The shape to ask for, or `nil` for no hint: in Video, outside clean view, with a chosen shape
    /// and the device held the other way.
    ///
    /// - Parameters:
    ///   - shape: The shape recordings have.
    ///   - isVideo: Whether the camera is in Video.
    ///   - isCleanView: Whether the controls are hidden.
    ///   - areaIsLandscape: Whether the camera's picture area is wider than high.
    ///   - isHeldAcross: Whether the device is held a quarter turn from the way the area stands.
    /// - Returns: The shape, or `nil`.
    static func shape(
        _ shape: VideoShape, isVideo: Bool, isCleanView: Bool, areaIsLandscape: Bool, isHeldAcross: Bool
    ) -> VideoShape? {
        guard isVideo, !isCleanView,
            VideoTurn.asksToTurn(shape: shape, areaIsLandscape: areaIsLandscape, isHeldAcross: isHeldAcross)
        else { return nil }
        return shape
    }

    /// The hint's symbol.
    ///
    /// - Parameter shape: The shape to turn the device for.
    /// - Returns: The SF Symbol's name.
    static func systemImage(for shape: VideoShape) -> String {
        shape == .vertical ? "rectangle.portrait.rotate" : "rectangle.landscape.rotate"
    }

    /// The sentence (strings VT120 and VT121).
    ///
    /// Honesty: it says what the file will be, and that nothing is cut off is said in Settings.
    ///
    /// - Parameter shape: The shape to turn the device for.
    /// - Returns: The sentence, or `nil` for a shape that follows the device.
    static func text(for shape: VideoShape) -> String? {
        switch shape {
        case .asHeld:
            nil
        case .wide:
            String(
                localized: "Wide video. Hold the device sideways, or the video plays on its side.", table: "Honesty", bundle: .module,
                comment: "Hint on the camera in Video while Vertical Video is off and the device is held upright (string VT120). The whole picture is still recorded; a video recorded now is wide and shows the scene turned a quarter turn. Must not claim more than the English. Awaiting the maintainer's approval.")
        case .vertical:
            String(
                localized: "Vertical video. Hold the device upright, or the video plays on its side.", table: "Honesty", bundle: .module,
                comment: "Hint on the camera in Video while Vertical Video is on and the device is held sideways (string VT121). The whole picture is still recorded; a video recorded now is vertical and shows the scene turned a quarter turn. Must not claim more than the English. Awaiting the maintainer's approval.")
        }
    }

    /// The hint, or nothing.
    var body: some View {
        Group {
            if let shape, let sentence = Self.text(for: shape) {
                NoticeHint(
                    systemImage: Self.systemImage(for: shape), sentence: sentence, learnMore: SettingsID.videoVertical.rawValue)
                    .transition(.opacity)
            }
        }
        .animation(NopeMotion.fade, value: shape)
    }
}
