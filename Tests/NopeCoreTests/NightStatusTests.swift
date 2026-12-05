import Foundation
import Testing

@testable import NopeCore

/// Night Mode's own time and battery (issue #176; `docs/design/release-1.1.md`, section 31).
struct NightStatusTests {
    /// 22:42 on 2026-12-05, UTC.
    static let evening = Date(timeIntervalSince1970: 1_796_510_520)

    /// The time zone the tests read the time in.
    static let utc = TimeZone(identifier: "UTC")!

    /// A reading at a level, unplugged unless said.
    static func reading(_ level: Double?, charging: Bool = false) -> BatteryReading {
        BatteryReading(level: level, isCharging: charging, isLowPowerMode: false)
    }

    /// A locale with its hour cycle set, as the person's 12- or 24-hour setting sets it.
    static func locale(_ identifier: String, hourCycle: Locale.HourCycle? = nil) -> Locale {
        var components = Locale.Components(identifier: identifier)
        if let hourCycle { components.hourCycle = hourCycle }
        return Locale(components: components)
    }

    /// The status at ``evening`` in UTC.
    static func status(_ battery: BatteryReading?, locale: Locale = Locale(identifier: "en_US")) -> NightStatus {
        NightStatus(date: evening, battery: battery, locale: locale, timeZone: utc)
    }

    /// The time without the space the locale puts before AM or PM, which may be a narrow
    /// no-break space.
    static func plain(_ time: String) -> String {
        time.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    @Test("The evening fixture is 22:42 in UTC")
    func fixture() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Self.utc
        let parts = calendar.dateComponents([.hour, .minute], from: Self.evening)
        #expect(parts.hour == 22)
        #expect(parts.minute == 42)
    }

    @Test("A 12-hour locale shows the time with PM, a 24-hour one without")
    func localesHourCycle() {
        #expect(Self.plain(Self.status(nil).time) == "10:42 PM")
        #expect(Self.status(nil, locale: Locale(identifier: "en_GB")).time == "22:42")
    }

    @Test("The 12- or 24-hour setting overrides the locale's default")
    func settingOverridesLocale() {
        #expect(Self.status(nil, locale: Self.locale("en_US", hourCycle: .zeroToTwentyThree)).time == "22:42")
        #expect(Self.plain(Self.status(nil, locale: Self.locale("en_GB", hourCycle: .oneToTwelve)).time).lowercased() == "10:42 pm")
    }

    @Test("The time is in the locale's own digits, with no seconds")
    func localeDigits() {
        let arabic = Self.status(nil, locale: Locale(identifier: "ar_EG")).time
        #expect(arabic.contains("٤٢"))
        #expect(!Self.status(nil).time.contains(":00"))
    }

    @Test(
        "The level is shown in steps of 5%",
        arguments: [(0.45, 45), (0.44, 45), (0.42, 40), (0.8, 80), (0.99, 100), (1.0, 100), (0.0, 0)])
    func levelSteps(level: Double, shown: Int) {
        #expect(NightStatus.percent(level: level) == shown)
    }

    @Test("A level above 0 that would round to 0 shows 5%", arguments: [0.001, 0.01, 0.024])
    func smallLevelShowsFive(level: Double) {
        #expect(NightStatus.percent(level: level) == 5)
    }

    @Test("A level outside 0 to 1 is kept inside it")
    func levelClamped() {
        #expect(NightStatus.percent(level: 1.2) == 100)
        #expect(NightStatus.percent(level: -0.5) == 0)
    }

    @Test("Unplugged: the time and the level")
    func unplugged() {
        let status = Self.status(Self.reading(0.45))
        #expect(status.batteryPercent == 45)
        #expect(!status.isCharging)
        #expect(status.spoken == .battery(time: status.time, percent: 45))
    }

    @Test("Charging: the time, the level and charging")
    func charging() {
        let status = Self.status(Self.reading(0.8, charging: true), locale: Locale(identifier: "en_GB"))
        #expect(status.spoken == .charging(time: "22:42", percent: 80))
    }

    @Test("Plugged in at 100%: shown as charging, as the system's bar does")
    func pluggedInFull() {
        let status = Self.status(Self.reading(1, charging: true))
        #expect(status.batteryPercent == 100)
        #expect(status.isCharging)
        #expect(status.spoken == .charging(time: status.time, percent: 100))
    }

    @Test("An unknown level or no battery: the time alone")
    func timeAlone() {
        for battery in [Self.reading(nil, charging: true), nil] {
            let status = Self.status(battery)
            #expect(status.batteryPercent == nil)
            #expect(!status.isCharging)
            #expect(status.spoken == .time(status.time))
        }
    }

    @Test(
        "The inner bar is the level's share of the inside, at least 2 points above 0",
        arguments: [(0, 0.0), (5, 2.0), (50, 10.0), (100, 20.0)])
    func barWidth(percent: Int, width: Double) {
        #expect(NightStatus.barWidth(percent: percent, insideWidth: 20) == width)
    }

    @Test("The inner bar never passes the inside, at any minimum or level")
    func barWidthLimits() {
        #expect(NightStatus.barWidth(percent: 5, insideWidth: 1, minimumWidth: 2) == 1)
        #expect(NightStatus.barWidth(percent: 150, insideWidth: 20) == 20)
        #expect(NightStatus.barWidth(percent: 5, insideWidth: 30, minimumWidth: 3) == 3)
    }

    @Test("The outer thirds on a phone with an island or a notch, the margins otherwise")
    func placement() {
        #expect(NightStatus.placement(topInset: 62, isPhone: true) == .outerThirds)
        #expect(NightStatus.placement(topInset: 44, isPhone: true) == .outerThirds)
        #expect(NightStatus.placement(topInset: 20, isPhone: true) == .margins)
        #expect(NightStatus.placement(topInset: 24, isPhone: false) == .margins)
        #expect(NightStatus.placement(topInset: 50, isPhone: false) == .margins)
    }
}
