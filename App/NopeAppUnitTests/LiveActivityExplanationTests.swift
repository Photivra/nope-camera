import Foundation
import Testing

@testable import NopeUI

/// The Live Activity switch's explanation (issue #282; design, release-1.2.md, section 6,
/// string 539). The same text shows on every device, so it must be true on an iPhone with the
/// Dynamic Island, an iPhone without one and an iPad: iOS has no API that says whether a device
/// has a Dynamic Island, and a list of models would go stale.
struct LiveActivityExplanationTests {
    static let explanation =
        "Shows a series' progress on the Lock Screen, and in the Dynamic Island on iPhones that have one, when you leave Photivra Nope Camera. Counts only; the app sends nothing."

    @Test func theExplanationIsTheOneWordingForEveryDevice() {
        #expect(String(localized: SettingsText.liveActivityExplanation) == Self.explanation)
    }

    /// The Dynamic Island is named only with the words that limit it to iPhones that have one.
    @Test func theDynamicIslandIsNamedOnlyWhereThereIsOne() {
        let text = String(localized: SettingsText.liveActivityExplanation)
        #expect(text.contains("in the Dynamic Island on iPhones that have one"))
        #expect(text.components(separatedBy: "Dynamic Island").count == 2)
    }

    /// The text is Honesty wording, in the table the fluent-speaker review covers.
    @Test func theExplanationIsInTheHonestyTable() {
        #expect(SettingsText.liveActivityExplanation.table == "Honesty")
    }
}
