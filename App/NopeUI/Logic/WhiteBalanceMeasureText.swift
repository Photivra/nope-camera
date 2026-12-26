import Foundation
import NopeCore

// The words and the box of measuring the white balance from a gray card (issue #418). The package
// decides when a measurement is offered and what it holds (`ManualControlsModel`,
// `WhiteBalanceMeasurement`); the box is drawn by `WhiteBalanceBoxOverlay` and the buttons by
// `WhiteBalanceMeasureRow`. App logic under the coverage gate (App/NopeUI/Logic/).
//
// No sentence here says that the app checked the surface: the camera reports gains for whatever
// is in the middle of the picture and gives no sign that it is neutral
// (https://developer.apple.com/documentation/avfoundation/avcapturedevice/grayworlddevicewhitebalancegains).

/// The words of measuring the white balance from a gray card, and the box's place.
enum WhiteBalanceMeasureText {
    /// The box in the middle of the picture.
    ///
    /// - Parameter side: The box's side as a part of each side of the picture, 0 to 1
    ///   (`ViewfinderConfig.whiteBalanceBoxSide`). A value outside that range is limited to it.
    /// - Returns: The box, centered.
    static func box(side: Double) -> GuideRectangle {
        let side = min(max(side, 0), 1)
        let edge = (1 - side) / 2
        return GuideRectangle(x: edge, y: edge, width: side, height: side)
    }

    /// What to do while the box is shown.
    static var aiming: String {
        String(localized: "Fill the box with a gray card or a plain white or gray surface, in the same light as your subject.", bundle: .module, comment: "Shown in the White Balance dial while the gray card box is on the camera's picture (issue #418). The person holds a gray card so that it fills the box, then taps Set. The app does not check that the surface is gray; never say that it does.")
    }

    /// The measured value could not be reached: the camera uses the closest it can.
    static var atCameraLimit: String {
        String(localized: "The camera can't fully correct this light. The closest white balance is set.", bundle: .module, comment: "Shown in the White Balance dial, and spoken by VoiceOver, after a gray card measurement whose value is beyond what the camera can set (issue #418). The camera is set to the closest value it allows.")
    }

    /// The measurement failed and nothing changed.
    static var failed: String {
        String(localized: "Couldn't measure the white balance. Try again.", bundle: .module, comment: "Shown in the White Balance dial, and spoken by VoiceOver, when a gray card measurement gave no usable value (issue #418). The white balance has not changed.")
    }

    /// Whether a measurement that is being aimed ends because the dial that holds its buttons is
    /// no longer open: Set and Cancel are in the White Balance dial, so the box never stays on the
    /// picture without them. A result's line stays; only aiming ends.
    ///
    /// - Parameters:
    ///   - measurement: Where the measurement stands.
    ///   - openControl: The control whose dial is open now, or `nil` for none.
    /// - Returns: `true` when the measurement is to be cancelled.
    static func endsAiming(_ measurement: WhiteBalanceMeasurement, openControl: ManualControl?) -> Bool {
        measurement == .aiming && openControl != .whiteBalance
    }

    /// The line under the dial's sliders.
    ///
    /// - Parameters:
    ///   - measurement: Where the measurement stands.
    ///   - isMeasured: Whether the white balance in use was measured (`WhiteBalance.isMeasured`).
    /// - Returns: The line, or `nil` for none.
    static func line(for measurement: WhiteBalanceMeasurement, isMeasured: Bool) -> String? {
        switch measurement {
        case .aiming: aiming
        case .heldAtCameraLimit: atCameraLimit
        case .failed: failed
        case .none, .held: isMeasured ? ControlText.measured : nil
        }
    }

    /// What VoiceOver says when a measurement ends.
    ///
    /// - Parameters:
    ///   - measurement: Where the measurement stands.
    ///   - whiteBalance: The white balance in use, or `nil` on Auto.
    /// - Returns: The words, or `nil` when nothing ended: no measurement, or the box is shown.
    static func announcement(for measurement: WhiteBalanceMeasurement, whiteBalance: WhiteBalance?) -> String? {
        switch measurement {
        case .none, .aiming:
            return nil
        case .failed:
            return failed
        case .held, .heldAtCameraLimit:
            guard let whiteBalance else { return nil }
            let temperature = ControlText.value(whiteBalance.temperature, of: .whiteBalance)
            let tint = whiteBalance.tint.formatted(.number.precision(.fractionLength(0)))
            let result = String(localized: "White balance measured. \(temperature), tint \(tint).", bundle: .module, comment: "Spoken by VoiceOver when a gray card measurement set the white balance (issue #418). The first value is the color temperature, such as 5,300 K; the second is the tint, a whole number from green (negative) to magenta (positive), such as 10.")
            guard measurement == .heldAtCameraLimit else { return result }
            return String(localized: "White balance result with a note", defaultValue: "\(result) \(atCameraLimit)", bundle: .module, comment: "Two whole sentences spoken one after the other by VoiceOver: that the white balance was measured, then that the camera can't fully correct this light (issue #418). Only the order and the space between them can change.")
        }
    }
}
