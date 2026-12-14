import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The words of the Lock Screen copy card for each cause (issues #134, #221; design,
/// release-1.1-final.md, 3.4: strings 412 to 415): one title, and the sentence for the cause.
@MainActor
struct LockScreenCopyTextTests {
    nonisolated static let title = "Lock Screen Camera Not Updated"
    nonisolated static let earlier = "It hasn't received this change and is still using your earlier settings."
    nonisolated static let firstLaunch = "It hasn't received your settings and is using its first-launch settings."
    nonisolated static let tooLargeFirstLaunch =
        "These settings are too large for iOS to pass on. It is using its first-launch settings."
    nonisolated static let tooLarge =
        "These settings are too large for iOS to pass on. It is still using your earlier settings."

    @Test(arguments: [
        (LockScreenCopyStatus.Cause.handOffFailed, earlier), (.readBackDiffers, earlier),
        (.noUsableCopy, firstLaunch), (.tooLarge, tooLarge), (.tooLargeNoUsableCopy, tooLargeFirstLaunch),
    ])
    func eachCauseHasItsSentence(cause: LockScreenCopyStatus.Cause, sentence: String) {
        #expect(String(localized: LockScreenCopyText.sentence(for: cause)) == sentence)
    }

    @Test func theCardHasOneTitleForEveryCause() {
        #expect(String(localized: LockScreenCopyText.title) == Self.title)
    }

    /// The card is a warning, and its owner announces it with the warning's word and the title,
    /// as the card's text element reads them (docs/design/NOTICES.md, "Arrival").
    @Test func theArrivalLeadsWithTheWarningAndTheTitle() {
        #expect(LockScreenCopyNotice.severity == .warning)
        #expect(LockScreenCopyText.arrival == "Warning. " + Self.title)
    }

    @Test func tryAgainSaysTryingWhileItRuns() {
        #expect(String(localized: LockScreenCopyText.tryAgain) == "Try Again")
        #expect(String(localized: LockScreenCopyText.trying) == "Trying…")
    }
}
