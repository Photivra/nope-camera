import NopeCore
import SwiftUI

/// The meter scale under the manual readouts (issue #184; `docs/design/release-1.1.md`, 36.2 and
/// 36.5): a number line from −3 to +3 stops in thirds, a marker at the camera's offset from its
/// meter, and the offset as a number ("+1.3"). Shown only while the shutter or ISO is set by hand
/// (`ManualControlsModel.showsMeterScale`); in full auto the camera already exposes to
/// the meter.
///
/// - **Beyond 3 stops** the marker stays at the end and the number keeps counting, with a chevron
///   toward that end ("+4.7 ›").
/// - **Matching** (within a sixth of a stop, `LightMeter.matchTolerance`): the number
///   is "0" and the marker is teal, a fact the app reads from the camera; never the color alone
///   (Differentiate Without Color). In night mode the marker is drawn white, which the night
///   style shows as red, because the night style's multiply turns teal too dark to see.
/// - **Night mode:** the ticks are drawn white too (``CameraColor``), as the words and numbers are
///   in every mode. The secondary gray under the multiply is 2.85:1 on black.
/// - **Right to left:** the line is a number line and is not mirrored, so under is at the left in
///   every language; the label and the number follow the layout direction.
/// - **VoiceOver:** one element, "Meter, 1.3 stops over", "Meter, 2.0 stops under" or "Matches
///   the meter" (string 181), read on focus and not announced as it changes.
struct MeterScale: View {
    /// The camera's offset from its meter, in EV.
    let offset: Double

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the scale.
    ///
    /// - Parameter offset: The camera's offset from its meter, in EV.
    init(offset: Double) {
        self.offset = offset
    }

    /// The label, the line and the number on the readouts' backing. The words and numbers are in
    /// the text color, not the secondary one: they are small and over the live picture, and the
    /// text color keeps 7:1 there in every provided theme (docs/design/tokens.md, "Materials").
    var body: some View {
        HStack(spacing: NopeSpace.xs) {
            Text("Meter", bundle: .module, comment: "VoiceOver name of the exposure meter: how the exposure compares with the camera's reading.")
                .font(NopeFont.tileName)
                .foregroundStyle(NopeColor.label)
            MeterLine(offset: offset, matchColor: isNightMode ? NopeColor.label : NopeColor.fact)
                // A number line: under stays at the left in every language (36.5).
                .environment(\.layoutDirection, .leftToRight)
            MeterNumber(offset: offset)
                .font(NopeFont.tileValue.monospacedDigit())
                .foregroundStyle(NopeColor.label)
        }
        .padding(.horizontal, NopeSpace.s)
        .padding(.vertical, NopeSpace.xxs)
        .frame(maxWidth: .infinity)
        // The shared backing over the picture, as the readouts above it (issue #250).
        .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: MeterText.spoken(offset)))
        .accessibilityIdentifier("meterScale")
    }
}

/// The offset as the scale writes it: "0" when it matches, otherwise one decimal with its sign,
/// and a chevron toward the end it is beyond.
struct MeterNumber: View {
    /// The offset, in EV.
    let offset: Double

    /// Creates the number.
    ///
    /// - Parameter offset: The offset, in EV.
    init(offset: Double) {
        self.offset = offset
    }

    /// The number, with the chevron beyond the scale. The chevron points at the end of the line,
    /// which is not mirrored, so it is not mirrored either.
    var body: some View {
        HStack(spacing: NopeSpace.xxs) {
            if LightMeter.isBeyondScale(offset), offset < 0 {
                Image(systemName: "chevron.left").accessibilityHidden(true)
            }
            Text(verbatim: MeterText.number(offset))
            if LightMeter.isBeyondScale(offset), offset > 0 {
                Image(systemName: "chevron.right").accessibilityHidden(true)
            }
        }
        .fixedSize()
    }
}

/// The scale's line: a tick at every third of a stop, a longer one and a label at each whole
/// stop, and the marker. Drawn left to right.
struct MeterLine: View {
    /// The offset, in EV.
    let offset: Double

    /// The marker's color when the exposure matches the meter.
    let matchColor: Color

    /// The whole stops labeled under the line.
    static let labeledStops = Array(-Int(LightMeter.scaleLimit)...Int(LightMeter.scaleLimit))

    /// The height of a third-stop tick, in points.
    static let tickHeight: CGFloat = 6

    /// The height of a whole-stop tick, in points.
    static let wholeTickHeight: CGFloat = 10

    /// The marker's width, in points.
    static let markerWidth: CGFloat = 4

    /// The marker's height, in points: taller than the ticks, so it reads over them.
    static let markerHeight: CGFloat = 18

    /// The height of the labels' row: a caption line, growing with the text size.
    @ScaledMetric(relativeTo: .caption2) private var labelHeight: CGFloat = 14

    /// Creates the line.
    ///
    /// - Parameters:
    ///   - offset: The offset, in EV.
    ///   - matchColor: The marker's color when the exposure matches the meter.
    init(offset: Double, matchColor: Color) {
        self.offset = offset
        self.matchColor = matchColor
    }

    /// The ticks and marker over the labels.
    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .topLeading) {
                    ForEach(-9...9, id: \.self) { third in
                        let isWhole = third % 3 == 0
                        Rectangle()
                            .fill(CameraColor(NopeColor.labelSecondary))
                            .frame(width: 1, height: isWhole ? Self.wholeTickHeight : Self.tickHeight)
                            .position(
                                x: Self.x(of: Double(third) / 3, width: width),
                                y: Self.markerHeight / 2)
                    }
                    Capsule()
                        .fill(LightMeter.matches(offset) ? matchColor : NopeColor.label)
                        .frame(width: Self.markerWidth, height: Self.markerHeight)
                        .position(x: Self.x(of: LightMeter.scalePosition(of: offset), width: width), y: Self.markerHeight / 2)
                }
            }
            .frame(height: Self.markerHeight)
            GeometryReader { proxy in
                ForEach(Self.labeledStops, id: \.self) { stop in
                    Text(verbatim: MeterText.stop(stop))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(NopeColor.label)
                        .fixedSize()
                        .position(x: Self.x(of: Double(stop), width: proxy.size.width), y: proxy.size.height / 2)
                }
            }
            .frame(height: labelHeight)
        }
        .padding(.horizontal, NopeSpace.xs)
        .frame(minWidth: 120, maxWidth: .infinity)
    }

    /// Where a stop is on the line, from the left edge.
    ///
    /// - Parameters:
    ///   - stop: The stop, from −3 to +3.
    ///   - width: The line's width, in points.
    /// - Returns: The x coordinate, in points.
    static func x(of stop: Double, width: CGFloat) -> CGFloat {
        CGFloat((stop + LightMeter.scaleLimit) / (2 * LightMeter.scaleLimit)) * width
    }
}

/// The Light Meter's texts that are values: the meter's offset, the scale's labels and the
/// spoken words, the exposure value, and shutter times with their unit. Formatted with the
/// person's locale (`FormatStyle`); it decides nothing.
enum MeterText {
    /// The offset as the scale shows it: "0" when it matches the meter, otherwise one decimal
    /// with its sign, such as "+1.3" or "−4.7".
    ///
    /// - Parameter offset: The offset, in EV.
    static func number(_ offset: Double) -> String {
        guard !LightMeter.matches(offset) else { return 0.formatted(.number) }
        return offset.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
    }

    /// A whole stop under the line, with its sign: "−3" to "+3", and "0".
    ///
    /// - Parameter stop: The stop.
    static func stop(_ stop: Int) -> String {
        stop.formatted(.number.sign(strategy: .always(includingZero: false)))
    }

    /// The scale's VoiceOver words (string 181): "Meter, 1.3 stops over", "Meter, 2.0 stops
    /// under" or "Matches the meter". One decimal always, so the plural reads correctly.
    ///
    /// - Parameter offset: The offset, in EV.
    static func spoken(_ offset: Double) -> String {
        guard !LightMeter.matches(offset) else {
            return String(localized: "Matches the meter", bundle: .module, comment: "VoiceOver for the meter scale on the camera when the exposure matches the camera's meter, within a sixth of a stop.")
        }
        let stops = abs(offset).formatted(.number.precision(.fractionLength(1)))
        if offset > 0 {
            return String(localized: "Meter, \(stops) stops over", bundle: .module, comment: "VoiceOver for the meter scale on the camera: the exposure is brighter than the camera's meter by a number of stops, with one decimal, such as 1.3.")
        }
        return String(localized: "Meter, \(stops) stops under", bundle: .module, comment: "VoiceOver for the meter scale on the camera: the exposure is darker than the camera's meter by a number of stops, with one decimal, such as 2.0.")
    }

    /// The scene's exposure value: "EV 8.9".
    ///
    /// - Parameter exposureValue: The exposure value, in EV at ISO 100.
    static func exposureValue(_ exposureValue: Double) -> String {
        let number = exposureValue.formatted(.number.precision(.fractionLength(1)))
        return String(
            localized: "Light Meter exposure value", defaultValue: "EV \(number)", bundle: .module,
            comment: "Light Meter: the scene's exposure value, such as EV 8.9. EV means exposure value; the number has one decimal.")
    }

    /// The shortest exposure shown as seconds rather than a fraction, as ``ControlText`` does.
    static let shortestWholeSeconds = 0.3

    /// A marked shutter time with its unit: "1/640 s" or "2 s".
    ///
    /// - Parameter seconds: The exposure time.
    static func shutter(_ seconds: Double) -> String {
        let value = ControlText.shutter(seconds)
        guard seconds < shortestWholeSeconds - 0.001 else { return value }
        return fraction(value)
    }

    /// The longest exact time written to a hundredth of a second, in seconds; longer times are
    /// written to a tenth.
    static let longestToAHundredth = 10.0

    /// An exact shutter time with its unit: "1/29.9 s", "0.76 sec" or "12.7 sec". Under ten
    /// seconds it has two decimals, so it differs from the nearest third it is shown under
    /// (0.76 s under "0.8 sec"), as the fractions do.
    ///
    /// - Parameter seconds: The exposure time.
    static func exactShutter(_ seconds: Double) -> String {
        guard seconds < shortestWholeSeconds - 0.001 else {
            let decimals = seconds < longestToAHundredth ? 2 : 1
            return Measurement(value: seconds, unit: UnitDuration.seconds)
                .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...decimals))))
        }
        // The fraction notation is the same in every launch language.
        return fraction("1/" + (1 / seconds).formatted(.number.precision(.fractionLength(0...1))))
    }

    /// A shutter time spoken in full: "1/640 second", or "2 seconds".
    ///
    /// - Parameter seconds: The exposure time.
    static func spokenShutter(_ seconds: Double) -> String {
        let value = ControlText.shutter(seconds)
        guard seconds < shortestWholeSeconds - 0.001 else {
            return Measurement(value: seconds, unit: UnitDuration.seconds)
                .formatted(.measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1))))
        }
        return String(localized: "\(value) second", bundle: .module, comment: "VoiceOver: a fraction of a second as a shutter time, such as 1/640 second. The fraction is written as on a camera.")
    }

    /// An exact f-number: "f/5.53".
    ///
    /// - Parameter fNumber: The f-number.
    static func exactAperture(_ fNumber: Double) -> String {
        // The f-number notation is the same in every launch language.
        "f/" + fNumber.formatted(.number.precision(.fractionLength(0...2)))
    }

    /// An ISO with its name: "ISO 400". ISO is the standard's name (ISO 12232) and reads the
    /// same in every launch language, as ``ControlText/name(_:)-(ManualControl)`` and
    /// ``spokenValue(_:of:)`` write it.
    ///
    /// - Parameter number: The ISO's number, formatted.
    static func iso(_ number: String) -> String {
        ControlText.name(.iso) + " " + number
    }

    /// The lowest ISO written to three significant figures; below it, one decimal place, such as
    /// "0.4" (`docs/plans/1.2.0-developer-base.md`, 5.9).
    static let lowestThreeFigureISO = 1.0

    /// An exact ISO's number: three significant figures, so no fraction above 100 ("387",
    /// "12.3", "25,600"), and below ISO 1 one decimal place ("0.4"). Grouped by the person's
    /// locale.
    ///
    /// - Parameter iso: The exact ISO.
    static func exactISONumber(_ iso: Double) -> String {
        guard iso >= lowestThreeFigureISO else {
            return iso.formatted(.number.precision(.fractionLength(1)))
        }
        return iso.formatted(.number.precision(.significantDigits(1...3)))
    }

    /// A fraction of a second with its unit: "1/640 s".
    ///
    /// - Parameter fraction: The fraction, such as "1/640".
    private static func fraction(_ fraction: String) -> String {
        String(localized: "\(fraction) s", bundle: .module, comment: "A shutter time that is a fraction of a second, such as 1/640 s. s is the symbol for seconds.")
    }

    /// A value of a control as the Light Meter writes it: shutter times with their unit, ISO
    /// and f-numbers as the readouts do.
    ///
    /// - Parameters:
    ///   - value: The value, in the control's unit.
    ///   - control: The control.
    static func value(_ value: Double, of control: ManualControl) -> String {
        control == .shutter ? shutter(value) : ControlText.value(value, of: control)
    }

    /// A value spoken in full, for Use: "1/640 second", "ISO 160" or "f/2.8".
    ///
    /// - Parameters:
    ///   - value: The value, in the control's unit.
    ///   - control: The control.
    static func spokenValue(_ value: Double, of control: ManualControl) -> String {
        switch control {
        case .shutter: spokenShutter(value)
        case .iso: iso(ControlText.value(value, of: .iso))
        default: ControlText.value(value, of: control)
        }
    }
}
