import NopeCore
import Testing

@testable import NopeUI

/// The accessibility settings the app respects, where the rule is data (issue #321;
/// `docs/store/accessibility-label.md`, "Evidence"). What the running app draws with each setting
/// is in the UI tests the evidence table names.
@MainActor
struct AccessibilitySettingsTests {
    /// Differentiate Without Color: the false color bands show their patterns, as in Night Mode,
    /// and only then.
    @Test func differentiateWithoutColorShowsTheBandPatterns() {
        #expect(ExposurePattern.isShown(isNightMode: false, differentiatesWithoutColor: true))
        #expect(ExposurePattern.isShown(isNightMode: true, differentiatesWithoutColor: false))
        #expect(ExposurePattern.isShown(isNightMode: true, differentiatesWithoutColor: true))
        #expect(!ExposurePattern.isShown(isNightMode: false, differentiatesWithoutColor: false))
    }

    /// With the patterns shown, no two bands look alike without their colors: every band but
    /// Highlights Clipped has a pattern of its own, and Highlights Clipped is the only band left
    /// plain (its full fill), outside Night Mode.
    @Test func everyBandIsToldApartWithoutItsColor() {
        let bands = ExposureBand.allCases
        let patterns = bands.map { ExposurePattern.pattern(for: $0, isNightMode: false) }
        #expect(patterns.filter { $0 == nil }.count == 1)
        #expect(patterns.first == .some(nil), "Highlights Clipped is the plain band")
        let drawn = patterns.compactMap { $0 }
        #expect(Set(drawn.map { "\($0)" }).count == drawn.count, "two bands share a pattern")
        // In Night Mode every band has a pattern, the solid one included.
        let night = bands.compactMap { ExposurePattern.pattern(for: $0, isNightMode: true) }
        #expect(night.count == bands.count)
        #expect(Set(night.map { "\($0)" }).count == bands.count)
    }
}
