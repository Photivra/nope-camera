import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The notices in Settings and sheets (issue #221, part 3; docs/design/NOTICES.md): the Lock
/// Screen copy card's height on a page, the severities of the presets' note lines, and the
/// share notices' words.
@MainActor
struct SettingsNoticesTests {
    // MARK: - The Lock Screen copy card's height

    /// Half the page, at least one touch target, and no limit before the page is measured
    /// (release-1.1-final.md, 3.5).
    @Test func theCardTakesAtMostHalfThePage() {
        #expect(LockScreenCopyNoticeInset.maxHeight(onPage: 0) == nil)
        #expect(LockScreenCopyNoticeInset.maxHeight(onPage: 800) == 400)
        #expect(LockScreenCopyNoticeInset.maxHeight(onPage: 60) == NopeSize.minTarget)
    }

    /// A card taller than its limit takes the difference from its words; a card under it gives
    /// the room back, and the limit goes once the words could be whole; a card at its limit keeps
    /// the words' limit.
    @Test func theWordsGiveWayToTheActions() {
        // No limit yet, a card of 470 against 400: the words start at 400 less the 70 over.
        #expect(LockScreenCopyNotice.wordsLimit(current: nil, cardHeight: 470, maxHeight: 400) == 330)
        // Words scrolling at 400 in a card of 470: the actions and padding take 70.
        #expect(LockScreenCopyNotice.wordsLimit(current: 400, cardHeight: 470, maxHeight: 400) == 330)
        // Measured again at the new limit: the card is at its limit, so nothing changes.
        #expect(LockScreenCopyNotice.wordsLimit(current: 330, cardHeight: 400, maxHeight: 400) == 330)
        #expect(LockScreenCopyNotice.wordsLimit(current: 330, cardHeight: 400.4, maxHeight: 400) == 330)
        #expect(LockScreenCopyNotice.wordsLimit(current: nil, cardHeight: 399.6, maxHeight: 400) == nil)
        #expect(LockScreenCopyNotice.wordsLimit(current: nil, cardHeight: 120, maxHeight: 400) == nil)
        // Taken too far (words of 400 and actions of 170 against 350: 130, a card of 300), the
        // room goes back to the words, and the card settles at 350.
        #expect(LockScreenCopyNotice.wordsLimit(current: 130, cardHeight: 300, maxHeight: 350) == 180)
        #expect(LockScreenCopyNotice.wordsLimit(current: 180, cardHeight: 350, maxHeight: 350) == 180)
        // The page grew: room up to the whole limit is no limit.
        #expect(LockScreenCopyNotice.wordsLimit(current: 300, cardHeight: 200, maxHeight: 350) == nil)
        // Never less than one touch target.
        #expect(LockScreenCopyNotice.wordsLimit(current: 60, cardHeight: 500, maxHeight: 100) == NopeSize.minTarget)
    }

    // MARK: - Presets

    /// A preset that was applied with a limit is a warning; one that changed nothing is a failure.
    @Test func presetNoticesAreWarningsUnlessNothingChanged() {
        let applied = PresetApplyResult(choice: .factoryDefaults, name: nil, isApplied: true, notices: [.cameraNotReady])
        let refused = PresetApplyResult(choice: .factoryDefaults, name: nil, isApplied: false, notices: [.cameraBusy])
        #expect(PresetText.severity(of: applied) == .warning)
        #expect(PresetText.severity(of: refused) == .failure)
    }

    // MARK: - Share

    /// The share notices' words are the catalog's strings 239, 34 and 106.
    @Test func theShareNoticesKeepTheirWords() {
        #expect(ShareNoticeText.failure(.couldNotMake) == "Not shared: the copy couldn't be made.")
        #expect(
            ShareNoticeText.failure(.readBackFailed)
                == "Not shared: Photivra Nope Camera couldn't confirm that the copy holds only the details listed.")
        #expect(
            ShareNoticeText.unavailable
                == "Photivra Nope Camera no longer holds this photo's file. Share it from Photos; When Sharing does not apply there.")
    }

    // MARK: - Light Meter

    @Test func theOutOfRangeLineKeepsItsWords() {
        #expect(LightMeterText.endOfRange == "The meter is at the end of its range, so no value is shown.")
    }
}
