import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The VoiceOver label of Night Mode's indicator, in its three forms (string 175; issue #176).
struct NightStatusIndicatorTests {
    /// 22:42 on 2026-12-05, UTC.
    static let evening = Date(timeIntervalSince1970: 1_796_510_520)

    /// The status at ``evening`` in a 24-hour locale.
    static func status(_ level: Double?, charging: Bool = false) -> NightStatus {
        NightStatus(
            date: evening, battery: BatteryReading(level: level, isCharging: charging, isLowPowerMode: false),
            locale: Locale(identifier: "en_GB"), timeZone: TimeZone(identifier: "UTC")!)
    }

    @Test func labelWithTheBattery() {
        #expect(NightStatusIndicator.label(for: Self.status(0.45)) == "22:42, battery 45 percent")
    }

    @Test func labelWhileCharging() {
        #expect(NightStatusIndicator.label(for: Self.status(0.8, charging: true)) == "22:42, battery 80 percent, charging")
    }

    @Test func labelWithTheTimeAlone() {
        #expect(NightStatusIndicator.label(for: Self.status(nil)) == "22:42")
    }
}
