import NopeCore
import SwiftUI

/// The names and value texts of the manual controls, localized and formatted with the person's
/// locale (`FormatStyle`, `Measurement`).
///
/// It only formats values `NopeCore` publishes; it decides nothing.
enum ControlText {
    /// The full name of a control, for VoiceOver and panel titles, such as "White Balance".
    ///
    /// - Parameter control: A control.
    static func name(_ control: ManualControl) -> String {
        switch control {
        case .exposureCompensation:
            String(localized: "Exposure Compensation", bundle: .module, comment: "Name of the exposure compensation control (makes photos brighter or darker than the meter's reading).")
        case .iso:
            // ISO is the standard's name (ISO 12232) and reads the same in every launch language.
            "ISO"
        case .shutter:
            String(localized: "Shutter", bundle: .module, comment: "Name of the shutter speed (exposure time) control.")
        case .aperture:
            String(localized: "Aperture", bundle: .module, comment: "Name of the lens aperture (f-number) control.")
        case .focus:
            String(localized: "Focus", bundle: .module, comment: "Name of the focus control.")
        case .whiteBalance:
            String(localized: "White Balance", bundle: .module, comment: "Name of the white balance (color temperature) control.")
        }
    }

    /// The short name shown in a grid slot, such as "WB". Voice Control accepts it too.
    ///
    /// - Parameter control: A control.
    static func shortName(_ control: ManualControl) -> String {
        switch control {
        case .exposureCompensation:
            String(localized: "EV", bundle: .module, comment: "Short label of the exposure compensation control in the control grid. EV means exposure value.")
        case .whiteBalance:
            String(localized: "WB", bundle: .module, comment: "Short label of the white balance control in the control grid.")
        case .iso, .shutter, .aperture, .focus:
            name(control)
        }
    }

    /// "Auto" or "Manual".
    ///
    /// - Parameter isManual: Whether the control is set manually.
    static func mode(isManual: Bool) -> String {
        isManual
            ? String(localized: "Manual", bundle: .module, comment: "A control set by the person, not the camera. Also the M exposure mode.")
            : String(localized: "Auto", bundle: .module, comment: "A control set automatically by the camera.")
    }

    /// "Held": the camera measured the value once and keeps it.
    static var held: String {
        String(localized: "Held", bundle: .module, comment: "A value the app or the camera keeps: the exposure value on the Light Meter page while Hold keeps it, the white balance of a ProRes RAW recording, which the camera measured once, the aperture while ISO and the shutter are both set, and the exposure and white balance a recording locks. Also in the live readout, and spoken by VoiceOver before the value.")
    }

    /// "Measured": the white balance was measured from a gray card (issue #418).
    static var measured: String {
        String(localized: "Measured", bundle: .module, comment: "A white balance the person measured from a gray card with Measure in the White Balance dial (issue #418). Shown under the dial's sliders while that value is in use, and spoken by VoiceOver before the value, as in \"Measured, 5,300 K\". Keep it short.")
    }

    /// The value of a control as text, such as "200", "1/500 s", "f/1.8", "+0.3", "5,200 K" or
    /// "Near 12".
    ///
    /// - Parameters:
    ///   - value: The value in the control's unit.
    ///   - control: The control.
    static func value(_ value: Double, of control: ManualControl) -> String {
        switch control {
        case .exposureCompensation:
            value.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
        case .iso:
            value.formatted(.number.precision(.fractionLength(0)))
        case .shutter:
            shutter(value)
        case .aperture:
            // The f-number notation is the same in every launch language.
            "f/" + value.formatted(.number.precision(.fractionLength(0...2)))
        case .focus:
            focus(value)
        case .whiteBalance:
            Measurement(value: value.rounded(), unit: UnitTemperature.kelvin)
                .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
        }
    }

    /// An exposure compensation that always has a sign: "+0.7", "−1.3" or "±0.0", so that it can't be
    /// mistaken for another control's number (issue #442).
    ///
    /// - Parameter compensation: The compensation, in EV.
    static func signedCompensation(_ compensation: Double) -> String {
        guard (compensation * 10).rounded() != 0 else {
            // The sign reads the same in every launch language.
            return "±" + 0.formatted(.number.precision(.fractionLength(1)))
        }
        return value(compensation, of: .exposureCompensation)
    }

    /// The shortest exposure shown as seconds rather than a fraction: 0.3 s, where cameras
    /// switch from fractions to seconds.
    private static let shortestWholeSeconds = 0.3

    /// A shutter speed with its unit, the same way everywhere (the maintainer's decision of
    /// 2026-12-31): "1/500 s" below 0.3 s, otherwise whole or tenths of seconds, such as "2 s".
    ///
    /// - Parameter seconds: The exposure duration.
    static func shutter(_ seconds: Double) -> String {
        guard seconds >= shortestWholeSeconds - 0.001 else {
            return inSeconds(fraction(seconds))
        }
        return inSeconds(seconds.formatted(.number.precision(.fractionLength(0...1))))
    }

    /// An exposure as a fraction of a second: "1/500", and "1/16000" without a separator, as cameras
    /// write it. The notation is the same in every launch language.
    ///
    /// - Parameter seconds: The exposure duration.
    static func fraction(_ seconds: Double) -> String {
        "1/" + (1 / seconds).formatted(.number.grouping(.never).precision(.fractionLength(0)))
    }

    /// A shutter speed's number with the symbol for seconds: "1/640 s" or "2 s".
    ///
    /// - Parameter number: The number or fraction, such as "1/640".
    static func inSeconds(_ number: String) -> String {
        String(localized: "\(number) s", bundle: .module, comment: "A shutter speed, such as 1/640 s or 2 s. s is the symbol for seconds.")
    }

    /// The smallest shutter angle ``shortAngle(_:)`` rounds to whole degrees.
    private static let smallestWholeAngle = 10.0

    /// A shutter angle, such as "180°" or "172.8°".
    ///
    /// - Parameter degrees: The angle, in degrees.
    static func angle(_ degrees: Double) -> String {
        angle(degrees, fractionDigits: 0...1)
    }

    /// A shutter angle in at most three digits up to 999°, for a readout's small tile: "173°" for
    /// 172.8°, and "0.7°" below 10°.
    ///
    /// - Parameter degrees: The angle, in degrees.
    static func shortAngle(_ degrees: Double) -> String {
        angle(degrees, fractionDigits: degrees < smallestWholeAngle ? 0...1 : 0...0)
    }

    /// An angle with a number of fraction digits.
    ///
    /// - Parameters:
    ///   - degrees: The angle, in degrees.
    ///   - fractionDigits: How many fraction digits may show.
    private static func angle(_ degrees: Double, fractionDigits: ClosedRange<Int>) -> String {
        Measurement(value: degrees, unit: UnitAngle.degrees)
            .formatted(.measurement(width: .narrow, numberFormatStyle: .number.precision(.fractionLength(fractionDigits))))
    }

    /// A third of the lens's relative focus range, which has a word of its own.
    enum FocusThird: Equatable, Sendable {
        /// The nearest third: positions 0 to 33.
        case near

        /// The middle third: positions 34 to 66.
        case middle

        /// The farthest third: positions 67 to 100.
        case far

        /// The third a shown position lies in. It follows the number the person sees, so the same
        /// number always has the same word.
        ///
        /// - Parameter number: The position from 0 (closest) to 100 (far) (``ControlText/focusNumber(_:)``).
        init(number: Int) {
            self = number <= 33 ? .near : number <= 66 ? .middle : .far
        }
    }

    /// The relative focus position as a whole number from 0 (closest) to 100 (far), one for each step
    /// of the focus dial. There is no distance: the lens doesn't report one.
    ///
    /// - Parameter position: The lens position, 0 (closest) to 1 (far).
    static func focusNumber(_ position: Double) -> Int {
        Int((position * 100).rounded())
    }

    /// The relative focus position as a word and a number: "Near 12", "Middle 50" or "Far 82".
    ///
    /// - Parameter position: The lens position, 0 (closest) to 1 (far).
    static func focus(_ position: Double) -> String {
        let number = focusNumber(position)
        let text = number.formatted()
        return switch FocusThird(number: number) {
        case .near:
            String(localized: "Near \(text)", bundle: .module, comment: "Focus position in the nearest third of the lens's relative range. The value is the position, a whole number from 0 (closest) to 100 (far), such as 12. Not a distance.")
        case .middle:
            String(localized: "Middle \(text)", bundle: .module, comment: "Focus position in the middle third of the lens's relative range. The value is the position, a whole number from 0 (closest) to 100 (far), such as 50. Not a distance.")
        case .far:
            String(localized: "Far \(text)", bundle: .module, comment: "Focus position in the farthest third of the lens's relative range, toward infinity. The value is the position, a whole number from 0 (closest) to 100 (far), such as 82. Not a distance.")
        }
    }

    /// The relative focus position as a word alone: Near, Middle or Far, the names Help quotes. A
    /// control in the row shows ``focusNumber(_:)`` alone.
    ///
    /// - Parameter position: The lens position, 0 (closest) to 1 (far).
    static func focusWord(_ position: Double) -> String {
        switch FocusThird(number: focusNumber(position)) {
        case .near:
            String(localized: "Near", bundle: .module, comment: "Focus position in the nearest third of the lens's relative range. Not a distance.")
        case .middle:
            String(localized: "Middle", bundle: .module, comment: "Focus position in the middle third of the lens's relative range. Not a distance.")
        case .far:
            String(localized: "Far", bundle: .module, comment: "Focus position in the farthest third of the lens's relative range, toward infinity. Not a distance.")
        }
    }

    /// The range a scale covers, such as "54–12,096" or "1/16000 – 1 s".
    ///
    /// - Parameters:
    ///   - scale: The scale.
    ///   - control: The control.
    static func range(_ scale: ControlScale, of control: ManualControl) -> String {
        if control == .focus {
            return String(localized: "Closest to Far", bundle: .module, comment: "The range of the relative focus scale, from the closest focus to far. Not a distance.")
        }
        let lower = value(scale.range.lowerBound, of: control)
        let upper = value(scale.range.upperBound, of: control)
        return lower == upper ? lower : "\(lower) – \(upper)"
    }

    /// The EV meter reading, such as "−0.7 EV".
    ///
    /// - Parameter offset: The metered offset, in EV.
    static func meter(_ offset: Double) -> String {
        let number = offset.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
        return String(localized: "\(number) EV", bundle: .module, comment: "An exposure value in EV units, such as -0.7 EV. EV means exposure value.")
    }

    /// The name of an exposure mode, such as "Shutter Priority".
    ///
    /// - Parameter mode: The mode.
    static func name(_ mode: ExposureMode) -> String {
        switch mode {
        case .program:
            String(localized: "Program", bundle: .module, comment: "Exposure mode P: the camera sets ISO and shutter.")
        case .aperturePriority:
            String(localized: "Aperture Priority", bundle: .module, comment: "Exposure mode A: the person sets the aperture, the camera sets ISO and the shutter speed. Shown only on a lens that can change its aperture.")
        case .shutterPriority:
            String(localized: "Shutter Priority", bundle: .module, comment: "Exposure mode S: the person sets the shutter speed, the camera sets ISO.")
        case .isoPriority:
            String(localized: "ISO Priority", bundle: .module, comment: "Exposure mode I: the person sets ISO, the camera sets the shutter speed.")
        case .manual:
            Self.mode(isManual: true)
        }
    }

    /// The one-letter mark of an exposure mode: P, A, S, I or M, the marks used on camera dials.
    ///
    /// - Parameter mode: The mode.
    static func mark(_ mode: ExposureMode) -> String {
        switch mode {
        case .program: "P"
        case .aperturePriority: "A"
        case .shutterPriority: "S"
        case .isoPriority: "I"
        case .manual: "M"
        }
    }

    /// The name of a metering mode.
    ///
    /// - Parameter mode: The mode.
    static func name(_ mode: MeteringMode) -> String {
        switch mode {
        case .center:
            String(localized: "Center", bundle: .module, comment: "Metering mode: the camera measures a region at the center of the frame.")
        case .spot:
            String(localized: "Spot", bundle: .module, comment: "Metering mode: the camera measures a small spot at the center of the frame.")
        case .wholeFrame:
            String(localized: "Whole Frame", bundle: .module, comment: "Metering mode: the camera measures the whole frame.")
        }
    }

    /// The name of a white balance preset.
    ///
    /// - Parameter preset: The preset.
    static func name(_ preset: WhiteBalancePreset) -> String {
        switch preset {
        case .tungsten:
            String(localized: "Tungsten", bundle: .module, comment: "White balance preset for incandescent (tungsten) light.")
        case .fluorescent:
            String(localized: "Fluorescent", bundle: .module, comment: "White balance preset for fluorescent light.")
        case .daylight:
            String(localized: "Daylight", bundle: .module, comment: "White balance preset for direct daylight.")
        case .cloudy:
            String(localized: "Cloudy", bundle: .module, comment: "White balance preset for an overcast sky.")
        case .shade:
            String(localized: "Shade", bundle: .module, comment: "White balance preset for open shade.")
        }
    }

    /// An exposure step in EV as text, with thirds as fractions: "⅓ EV", "1 EV".
    ///
    /// - Parameter step: The step, in EV.
    static func step(_ step: Double) -> String {
        let thirds = Int((step * 3).rounded())
        let number: String
        switch thirds {
        case 1: number = "⅓"
        case 2: number = "⅔"
        default: number = step.formatted(.number.precision(.fractionLength(0...1)))
        }
        return String(localized: "\(number) EV", bundle: .module, comment: "An exposure value in EV units, such as -0.7 EV. EV means exposure value.")
    }
}
