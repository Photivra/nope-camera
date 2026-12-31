import XCTest

/// The Dynamic Type findings the maintainer set aside on 2026-12-31, each on a text measured at all nine
/// text sizes (docs/TESTING.md, "The hidden controls switches, the Manual Controls notes and the Video page
/// on iPad").
extension NopeAppUITests {
    /// The heading and the switch whose Dynamic Type finding is set aside on All Photo Settings and
    /// on the Video page. `testTheHiddenControlsHeadingIsWholeAtEveryTextSize` and
    /// `testTheKeepSwitchNamesGrowAtEveryTextSize` measure them. On an iPad the audit's larger text turns the
    /// Settings popover into a sheet, as the largest text sizes do, while it measures.
    static let measuredHiddenControlsTexts = ["When controls are hidden", "Keep Guides and Exposure Aids"]

    /// Whether an issue is the audit's Dynamic Type finding on a text that starts with one of `texts`.
    /// Every other finding on it, and every finding on another text or with no element, still fails.
    ///
    /// - Parameters:
    ///   - issue: The audit's finding.
    ///   - texts: The start of each measured text: ``measuredHiddenControlsTexts`` or ``manualControlsNotes``.
    @MainActor
    static func isMeasuredTextSizeFinding(_ issue: XCUIAccessibilityAuditIssue, on texts: [String]) -> Bool {
        let label = issue.currentElement?.label
        return texts.contains { isMeasuredVideoNote(issue.auditType, label: label, note: $0) }
    }

    /// Whether a finding is the Dynamic Type finding that names no element, on iPad, for the audit of the
    /// Video page at the largest text size (`testVideoSettingsAtTheLargestTextSize`).
    /// `testVideoSettingsTextsGrowAtEveryTextSize` and `testVideoSwitchTextsGrowAtEveryTextSize` measure
    /// the page's texts. The same finding on an element, any other finding, and iPhone still fail.
    ///
    /// - Parameters:
    ///   - type: The finding's type.
    ///   - namesElement: Whether the finding names an element.
    ///   - onPad: Whether the test runs on an iPad.
    static func isUnnamedVideoPageTextSizeFinding(
        _ type: XCUIAccessibilityAuditType, namesElement: Bool, onPad: Bool
    ) -> Bool {
        onPad && !namesElement && type == .dynamicType
    }
}
