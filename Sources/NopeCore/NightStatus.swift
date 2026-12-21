import Foundation

/// What the app's own Night Mode indicator shows in place of the status bar: the time and the
/// battery, in red (issue #176; `docs/design/release-1.1.md`, section 31).
///
/// Stability: stable since 1.2.
///
/// Night Mode hides the status bar on the camera and in the Last Photo viewer
/// (``SystemBarsRule``), because the system draws it white. The indicator gives back the two
/// things a person reads there at night:
///
/// - the time, with hour and minute, in the locale's short time, following the person's 12- or
///   24-hour setting even where it differs from the locale's default, and in the locale's own
///   digits; no seconds and no date;
/// - the battery as the reported level rounded to the nearest 5%, with whether the device is
///   plugged in. A level above 0 that would round to 0 shows 5%. Where the level is unknown (the
///   Simulator, the Lock Screen camera, which reads no battery) or the device has no battery,
///   only the time is shown.
///
/// No signal strength: an app cannot read it. Low Power Mode has no sign of its own, because the
/// system marks it in yellow, which Night Mode cannot show; the Battery Low warning is separate.
///
/// The values are read on the device and only drawn; nothing is stored (AGENTS.md, "Nothing
/// tracks you").
///
/// ```swift
/// let status = NightStatus(
///     date: .now, battery: BatteryReading(level: 0.45, isCharging: false, isLowPowerMode: false),
///     locale: .autoupdatingCurrent, timeZone: .autoupdatingCurrent)
/// status.time            // "10:42 PM"
/// status.batteryPercent  // 45
/// ```
public struct NightStatus: Equatable, Sendable {
    /// The step the battery level is shown in, in percent: iOS reports the level in steps of 5%
    /// (`UIDevice.batteryLevel`), so the rounding only makes the rule exact.
    public static let percentStep = 5

    /// The narrowest the battery outline's inner bar is drawn while the level is above 0, in
    /// points at the default text size (the design's section 31, "The battery outline").
    public static let minimumBarWidth = 2.0

    /// The time, formatted for the locale and time zone.
    public let time: String

    /// The battery level shown, in percent and in steps of ``percentStep``, or `nil` when it is
    /// unknown or the device has no battery: then only the time is shown.
    public let batteryPercent: Int?

    /// Whether the device is plugged in: charging, or full while plugged in. Drawn as a bolt, as
    /// the system's bar does. Always `false` while the level is unknown.
    public let isCharging: Bool

    /// Creates what the indicator shows at a moment.
    ///
    /// - Parameters:
    ///   - date: The moment to show, from the wall clock.
    ///   - battery: The battery as the system reports it, or `nil` on a device without a battery
    ///     or where the app reads none.
    ///   - locale: The locale for the time: its short time, digits and 12- or 24-hour cycle,
    ///     which includes the person's 12- or 24-hour setting when it is the current locale.
    ///   - timeZone: The time zone the time is shown in.
    public init(date: Date, battery: BatteryReading?, locale: Locale, timeZone: TimeZone) {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.locale = locale
        style.timeZone = timeZone
        time = date.formatted(style)
        if let battery, let level = battery.level {
            batteryPercent = Self.percent(level: level)
            isCharging = battery.isCharging
        } else {
            batteryPercent = nil
            isCharging = false
        }
    }

    /// The level shown for a reported level: the percentage rounded to the nearest
    /// ``percentStep``, with a level above 0 that would round to 0 shown as one step, and the
    /// result kept between 0 and 100.
    ///
    /// - Parameter level: The charge from 0 to 1, as the system reports it.
    /// - Returns: The percentage to show.
    public static func percent(level: Double) -> Int {
        let clamped = min(max(level, 0), 1)
        let step = Double(percentStep)
        let rounded = Int((clamped * 100 / step).rounded()) * percentStep
        if rounded == 0 && clamped > 0 { return percentStep }
        return rounded
    }

    /// The width of the battery outline's inner bar: the level's share of the inside, never
    /// narrower than ``minimumBarWidth`` (scaled with the outline) while the level is above 0.
    ///
    /// - Parameters:
    ///   - percent: The level shown, in percent.
    ///   - insideWidth: The width inside the outline's inset, in points.
    ///   - minimumWidth: The narrowest bar for a level above 0, in points: ``minimumBarWidth``
    ///     scaled as the outline is.
    /// - Returns: The bar's width, in points; 0 for a level of 0.
    public static func barWidth(percent: Int, insideWidth: Double, minimumWidth: Double = minimumBarWidth) -> Double {
        guard percent > 0 else { return 0 }
        let share = insideWidth * Double(min(percent, 100)) / 100
        return min(max(share, minimumWidth), insideWidth)
    }

    /// The smallest top inset of an upright window that marks a phone with a Dynamic Island or a
    /// notch, in points: such phones have a top inset of 44 points or more, other phones 20 and
    /// iPads 24 (the design's section 31, "Where it sits").
    public static let islandTopInset = 44.0

    /// Where the two parts of the indicator sit across the band.
    public enum Placement: Equatable, Sendable {
        /// Each part centered in the outer third of the width on its side, clear of the Dynamic
        /// Island or notch and of the screen's rounded corners.
        case outerThirds

        /// The time a margin from the leading edge and the battery a margin from the trailing edge
        /// (`NopeSpace.m`, 16 points): on iPad, and on a phone without an island or notch.
        case margins
    }

    /// Where the parts sit for a band: the outer thirds on a phone with a Dynamic Island or a
    /// notch, the margins otherwise.
    ///
    /// - Parameters:
    ///   - topInset: The band's height: the kept top inset of the window, in points.
    ///   - isPhone: Whether the window is a phone's (both size classes not regular). An iPad's
    ///     band is never an island's, whatever its height.
    /// - Returns: The placement.
    public static func placement(topInset: Double, isPhone: Bool) -> Placement {
        isPhone && topInset >= islandTopInset ? .outerThirds : .margins
    }

    /// Which of the three forms of its VoiceOver label (string 175) the indicator reads.
    public enum Spoken: Equatable, Sendable {
        /// "10:42 PM": the level is unknown, so the time alone.
        case time(String)

        /// "10:42 PM, battery 45 percent".
        case battery(time: String, percent: Int)

        /// "22:42, battery 80 percent, charging".
        case charging(time: String, percent: Int)
    }

    /// The form of the VoiceOver label for this status.
    public var spoken: Spoken {
        guard let batteryPercent else { return .time(time) }
        return isCharging ? .charging(time: time, percent: batteryPercent) : .battery(time: time, percent: batteryPercent)
    }
}
