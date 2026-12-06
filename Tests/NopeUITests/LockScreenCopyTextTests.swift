import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// Which sentence the Lock Screen copy notice shows for each cause (issue #134; design,
/// release-1.1.md, 9.3): string 111 or 112, or the first-launch form of either.
@MainActor
struct LockScreenCopyTextTests {
    nonisolated static let earlier = "The Lock Screen camera hasn't received this change. It is still using your earlier settings."
    nonisolated static let firstLaunch = "The Lock Screen camera hasn't received your settings. It is using its first-launch settings."
    nonisolated static let tooLargeFirstLaunch =
        "The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is using its first-launch settings."
    nonisolated static let tooLarge =
        "The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is still using your earlier settings."

    @Test(arguments: [
        (LockScreenCopyStatus.Cause.handOffFailed, earlier), (.readBackDiffers, earlier),
        (.noUsableCopy, firstLaunch), (.tooLarge, tooLarge), (.tooLargeNoUsableCopy, tooLargeFirstLaunch),
    ])
    func eachCauseHasItsSentence(cause: LockScreenCopyStatus.Cause, sentence: String) {
        #expect(String(localized: LockScreenCopyText.sentence(for: cause)) == sentence)
    }

    @Test func theVoiceOverLabelLeadsWithTheWarning() {
        let sentence = String(localized: LockScreenCopyText.sentence(for: .noUsableCopy))
        #expect(LockScreenCopyText.warning(sentence) == "Warning. " + Self.firstLaunch)
    }
}
