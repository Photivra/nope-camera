import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Match Your Meter (issue #391): the stops the Light Meter adds to its reading. Set by the
    /// camera screen from `NopeSettings.meterMatch`; `MeterMatch.off`
    /// elsewhere (previews and tests).
    @Entry var meterMatch: MeterMatch = .off
}

/// Match Your Meter's words (issue #391; the maintainer, 2026-12-22). What the page and the
/// explanation say about it is Honesty wording: it says "matched to your meter", never
/// "calibrated", and claims no accuracy.
enum MeterMatchText {
    /// The adjustment's amount as the Light Meter's numbers show stops: one decimal with its
    /// sign, "+0.3", "−1.7" or "+2.0". A third of a stop is 0.3 and two thirds 0.7, as the meter
    /// scale shows them (``MeterText/number(_:)``).
    ///
    /// - Parameter match: The adjustment; not Off.
    /// - Returns: The signed number.
    static func amount(_ match: MeterMatch) -> String {
        match.stops.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
    }

    /// The setting's value: "Off", or the amount in stops, such as "+0.3 stops".
    ///
    /// - Parameter match: The adjustment.
    /// - Returns: The value's words.
    static func value(_ match: MeterMatch) -> String {
        guard match.isOn else {
            return String(localized: "Match Your Meter: off", defaultValue: "Off", bundle: .module, comment: "Settings › Light Meter, the value of Match Your Meter when no adjustment is set: the Light Meter shows the camera's own reading.")
        }
        let amount = amount(match)
        return String(localized: "Match Your Meter: amount", defaultValue: "\(amount) stops", bundle: .module, comment: "Settings › Light Meter, the value of Match Your Meter: the adjustment in stops, with its sign and one decimal, such as +0.3 stops or −1.7 stops. A third of a stop is written 0.3.")
    }

    /// The line under the Light Meter's reading while an adjustment is set: "Matched to your
    /// meter: +0.3 stops", so an adjusted value is never taken for the camera's own. Honesty
    /// wording.
    ///
    /// - Parameter match: The adjustment; on.
    /// - Returns: The line.
    static func pageLine(_ match: MeterMatch) -> Text {
        let amount = amount(match)
        return Text("Matched to your meter: \(amount) stops", tableName: "Honesty", bundle: .module, comment: "Light Meter page, under the exposure value, shown only while Match Your Meter in Settings is set: the value and the settings for another camera include this many stops, with its sign and one decimal, such as +0.3. Say matched, never calibrated. Draft wording for the Honesty review (issue #391).")
    }

    /// What the setting does, under its name. Honesty wording.
    static var explanation: Text {
        Text("Adds the difference between your own meter's reading and this one's to the Light Meter's reading and results. The camera's exposure and your photos don't change.", tableName: "Honesty", bundle: .module, comment: "Settings › Light Meter, explains Match Your Meter: the person compares the app's Light Meter with a light meter of their own on the same scene, and enters the difference in stops; the app adds it to its Light Meter's exposure value and to the settings it works out for another camera. The camera's own exposure and the photos are not changed. Say matched, never calibrated; must not claim more than the English. Draft wording for the Honesty review (issue #391).")
    }
}

/// Match Your Meter, the one row of Settings › Light Meter (issue #391): a stepper in thirds of a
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
        .settingsRow(.matchYourMeter)
    }
}
