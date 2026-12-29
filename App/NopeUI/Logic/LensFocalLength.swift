import Foundation
import NopeCore

// What a lens is called while Lens Buttons in mm is on (the maintainer's decision of 2026-12-29).
// App logic under the coverage gate (App/NopeUI/Logic/).

/// A lens's 35 mm equivalent focal length as the lens buttons, the lens rows and the pinch label
/// show it while Lens Buttons in mm is on: "24" in place of "1×".
///
/// The number is `Lens.equivalentFocalLength`, rounded to a whole millimeter. The package works
/// it out from the camera's angle of view over the lens's largest photo, so it is approximate
/// and can differ by a millimeter or two from the number a device's maker prints. It names the
/// lens, as "1×" does: the app has no digital zoom, and a video's picture can be narrower than
/// the lens's photo. A lens whose focal length isn't known keeps its magnification.
enum LensFocalLength {
    /// The largest focal length shown, in millimeters. No camera's lens is near it; it keeps the
    /// conversion to a whole number safe for any value a camera reports.
    static let largestShown = 9999.0

    /// The lens's 35 mm equivalent focal length, rounded to a whole millimeter.
    ///
    /// - Parameter lens: The lens.
    /// - Returns: The millimeters, or `nil` when the focal length is unknown, not a number,
    ///   rounds to zero or less, or is past ``largestShown``.
    static func millimeters(of lens: Lens) -> Int? {
        guard let length = lens.equivalentFocalLength, length.isFinite, length >= 0.5, length <= largestShown else {
            return nil
        }
        return Int(length.rounded())
    }

    /// The text of a lens button in millimeters: the number alone, such as "24". The button is
    /// as narrow as with "0.5×", so the unit is in the setting's name and in what VoiceOver
    /// reads (``spoken(for:isOn:)``), not on the button.
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - isOn: Whether Lens Buttons in mm is on (`NopeSettings.showsFocalLengths`).
    /// - Returns: The number in the person's locale, or `nil` with the switch off or for a lens
    ///   whose focal length isn't known, which keeps its magnification.
    static func buttonLabel(for lens: Lens, isOn: Bool) -> String? {
        guard isOn, let millimeters = millimeters(of: lens) else { return nil }
        return millimeters.formatted(.number.grouping(.never))
    }

    /// The focal length with its unit, such as "24 mm": the value of a lens row and the first
    /// line of the pinch label, which have room for it.
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - isOn: Whether Lens Buttons in mm is on.
    /// - Returns: The length in the person's locale, or `nil` as ``buttonLabel(for:isOn:)``.
    static func label(for lens: Lens, isOn: Bool) -> String? {
        formatted(lens, isOn: isOn, width: .abbreviated)
    }

    /// The focal length as VoiceOver reads it, such as "24 millimeters": the lens button's
    /// value.
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - isOn: Whether Lens Buttons in mm is on.
    /// - Returns: The length in words, or `nil` as ``buttonLabel(for:isOn:)``.
    static func spoken(for lens: Lens, isOn: Bool) -> String? {
        formatted(lens, isOn: isOn, width: .wide)
    }

    /// Whether the Lens Buttons in mm switch changes anything on these lenses: the camera shows
    /// lens buttons (two or more rear lenses, or a choice of front lenses) and at least one of
    /// those lenses has a known focal length.
    ///
    /// - Parameter lenses: The device's lenses.
    /// - Returns: `true` when a lens button would show millimeters.
    static func isOffered(on lenses: [Lens]) -> Bool {
        let rear = lenses.filter { $0.kind != .front }
        let shown = (rear.count > 1 ? rear : []) + Lens.frontChoices(in: lenses)
        return shown.contains { millimeters(of: $0) != nil }
    }

    /// The focal length in millimeters, formatted by the system.
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - isOn: Whether Lens Buttons in mm is on.
    ///   - width: How the unit is written.
    /// - Returns: The length, or `nil` with the switch off or an unknown focal length.
    private static func formatted(_ lens: Lens, isOn: Bool, width: Measurement<UnitLength>.FormatStyle.UnitWidth) -> String? {
        guard isOn, let millimeters = millimeters(of: lens) else { return nil }
        return Measurement(value: Double(millimeters), unit: UnitLength.millimeters)
            .formatted(.measurement(width: width, usage: .asProvided, numberFormatStyle: .number.grouping(.never)))
    }
}
