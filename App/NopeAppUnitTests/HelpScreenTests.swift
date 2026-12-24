import Testing

@testable import NopeUI

/// Photivra Nope Camera's screens with a Help link (`App/NopeUI/Logic/HelpScreen.swift`; moved
/// from NopeCore by decision 209).
struct HelpScreenTests {
    @Test func helpScreens() {
        #expect(HelpScreen.allCases.allSatisfy { $0.rawValue.hasPrefix("screen.") })
        #expect(HelpScreen.allCases.filter(\.opensHelpHome) == [.guideLastPage])
        // The screens of the share step and summary (#132) and the Lock Screen notice (#134).
        #expect(HelpScreen.shareStep.rawValue == "screen.shareStep")
        #expect(HelpScreen.shareSummary.rawValue == "screen.shareSummary")
        #expect(HelpScreen.lockScreenNotice.rawValue == "screen.lockScreenNotice")
        // The Every Tag page of What's in This Video (#22).
        #expect(HelpScreen.everyVideoTag.rawValue == "screen.everyVideoTag")
        #expect(HelpScreen.allCases.count == 9)
    }
}
