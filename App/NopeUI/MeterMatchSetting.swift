import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Calibration (issue #391): the stops the Light Meter adds to its reading. Set by the
    /// camera screen from `NopeSettings.meterMatch`; `MeterMatch.off`
    /// elsewhere (previews and tests).
    @Entry var meterMatch: MeterMatch = .off
}

/// Calibration's words (issue #391; the maintainer, 2026-12-22). What the page and the
/// explanation say about it is Honesty wording: the setting is named Calibration (the maintainer,
/// 2026-12-22), and its words claim no accuracy: it adds the person's own difference.
enum MeterMatchText {
    /// The adjustment's amount in thirds of a stop, as a photographer says it: its sign, the
    /// whole stops and the third, "+1/3", "+2/3", "+1", "−1 1/3" or "+2".
    ///
    /// - Parameter match: The adjustment; not Off.
    /// - Returns: The signed amount.
    static func amount(_ match: MeterMatch) -> String {
        let thirds = abs(match.thirds)
        let whole = thirds / MeterMatch.thirdsPerStop
        let third = thirds % MeterMatch.thirdsPerStop
        let sign = match.thirds < 0 ? "\u{2212}" : "+"
        let fraction = "\(third)/\(MeterMatch.thirdsPerStop)"
        switch (whole, third) {
        case (_, 0): return sign + String(whole)
        case (0, _): return sign + fraction
        default: return sign + String(whole) + " " + fraction
        }
    }

    /// The number that picks "stop" or "stops" in the catalog's plural variants: 1 for one third
    /// and for one whole stop ("+1/3 stop", "+1 stop"), the thirds otherwise ("+2/3 stops").
    ///
    /// - Parameter match: The adjustment; not Off.
    /// - Returns: The plural count.
    static func pluralCount(_ match: MeterMatch) -> Int {
        let thirds = abs(match.thirds)
        return thirds == MeterMatch.thirdsPerStop ? 1 : thirds
    }

    /// The setting's value: "Off", or the amount in stops, such as "+1/3 stop" or "+2/3 stops".
    ///
    /// - Parameter match: The adjustment.
    /// - Returns: The value's words.
    static func value(_ match: MeterMatch) -> String {
        guard match.isOn else {
            return String(localized: "Calibration: off", defaultValue: "Off", bundle: .module, comment: "Settings › Light Meter, the value of Calibration when no adjustment is set: the Light Meter shows the camera's own reading.")
        }
        let amount = amount(match)
        let count = pluralCount(match)
        return String(localized: "Calibration: amount", defaultValue: "\(amount) \(count) stops", bundle: .module, comment: "Settings › Light Meter, the value of Calibration: the adjustment in thirds of a stop with its sign, such as +1/3 stop, +2/3 stops or −1 1/3 stops. The second argument is not shown: it only picks stop or stops (1 for one third and for one whole stop).")
    }

    /// The line under the Light Meter's reading while an adjustment is set: "Calibration: +1/3 stop", so an adjusted value is never taken for the camera's own. Honesty
    /// wording.
    ///
    /// - Parameter match: The adjustment; on.
    /// - Returns: The line.
    static func pageLine(_ match: MeterMatch) -> Text {
        Text(verbatim: pageLineWords(match))
    }

    /// The words of ``pageLine(_:)``.
    ///
    /// - Parameter match: The adjustment; on.
    /// - Returns: The line's words.
    static func pageLineWords(_ match: MeterMatch) -> String {
        let amount = amount(match)
        let count = pluralCount(match)
        return String(localized: "Calibration: page line", defaultValue: "Calibration: \(amount) \(count) stops", table: "Honesty", bundle: .module, comment: "Light Meter page, under the exposure value, shown only while Calibration in Settings is set: the value and the settings for another camera include this many thirds of a stop, with its sign, such as +1/3 stop or +2/3 stops. The second argument is not shown: it only picks stop or stops (1 for one third and for one whole stop). Calibration is the setting's name, the maintainer's (2026-12-22); the line claims no accuracy. Follows the maintainer's rename of the setting to Calibration, 2026-12-22 (issue #391).")
    }

    /// What the setting does, under its name. Honesty wording.
    static var explanation: Text {
        Text("Shifts the Light Meter's readings by this amount, so they agree with your own meter. The camera's exposure and your photos don't change.", tableName: "Honesty", bundle: .module, comment: "Settings › Light Meter, explains Calibration: the person compares the app's Light Meter with a light meter of their own on the same scene, and enters the difference in stops; the app adds it to its Light Meter's exposure value and to the settings it works out for another camera. The camera's own exposure and the photos are not changed. Must not claim more than the English. Approved by the maintainer, 2026-12-22 (issue #391).")
    }
}

/// Calibration, the one row of Settings › Light Meter (issue #391): a stepper in thirds of a
/// stop from −2 to +2 stops, with the value under the name and the explanation under it. It is
/// an adjustable element for VoiceOver, with the value as its value.
struct MeterMatchSettingRow: View {
    /// The settings.
    let settings: NopeSettings

    /// Creates the row.
    ///
    /// - Parameter settings: The settings.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The stepper with its label.
    var body: some View {
        Stepper(
            value: Binding(get: { settings.meterMatch.thirds }, set: { settings.setMeterMatch(MeterMatch(thirds: $0)) }),
            in: MeterMatch.thirdsRange
        ) {
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                Text(SettingsText.matchYourMeter)
                Text(verbatim: MeterMatchText.value(settings.meterMatch))
                    .monospacedDigit()
                    .foregroundStyle(CameraStyle.secondaryText)
                    .accessibilityIdentifier("settings.matchYourMeter.value")
                MeterMatchText.explanation
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        // The name and the explanation as the label, the amount as the value: a stepper's label
        // would otherwise read all three as one name.
        .accessibilityLabel { _ in
            Text(SettingsText.matchYourMeter)
            MeterMatchText.explanation
        }
        .accessibilityValue(Text(verbatim: MeterMatchText.value(settings.meterMatch)))
        .nopeStepperColors(
            unavailable: StepperSide.unavailable(at: settings.meterMatch.thirds, in: MeterMatch.thirdsRange))
        .settingsRow(.matchYourMeter)
    }
}
