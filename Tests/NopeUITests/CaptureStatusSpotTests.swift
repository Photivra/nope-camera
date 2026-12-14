import Foundation
import SwiftUI
import Testing

@testable import NopeCore
@testable import NopeUI

/// What the Last Photo spot holds between the capture and the result (issue #129;
/// docs/design/release-1.1.md, 3.2 to 3.4): the photo's preview or the neutral tile while it
/// saves, the not-saved mark exactly as long as the failure's message, and its words.
@MainActor
struct CaptureStatusSpotTests {
    static let saving = PendingPhoto(number: 1, preview: SimulatedCaptureBackend.placeholderPreview)
    static let savingWithoutPreview = PendingPhoto(number: 1, preview: nil)

    static var notSaved: PendingPhoto {
        var pending = saving
        pending.fail(dropsPreview: false)
        return pending
    }

    static var notSavedWithoutPreview: PendingPhoto {
        var pending = saving
        pending.fail(dropsPreview: true)
        return pending
    }

    /// The spot's content with the defaults of a camera in full view that can open Photos.
    func content(
        hasPhotos: Bool = false, isBusy: Bool = false, isSeriesRunning: Bool = false, isCleanView: Bool = false,
        canOpenPhotos: Bool = true, pending: PendingPhoto?, showsFailure: Bool = false
    ) -> LastPhotoSpot {
        LastPhotoSpot.content(
            hasPhotos: hasPhotos, isBusy: isBusy, isSeriesRunning: isSeriesRunning, isCleanView: isCleanView,
            canOpenPhotos: canOpenPhotos, pending: pending, showsFailure: showsFailure)
    }

    @Test func aSavingPhotoShowsItsPreviewBeforeAndAfterTheFirstPhoto() {
        // Before the first photo the spot goes from Open Photos straight to the preview, saving.
        #expect(content(pending: nil) == .openPhotos)
        #expect(content(isBusy: true, pending: Self.saving) == .savingPreview)
        #expect(content(hasPhotos: true, isBusy: true, pending: Self.saving) == .savingPreview)
        // In the Lock Screen camera and during a series too.
        #expect(content(isBusy: true, isSeriesRunning: true, canOpenPhotos: false, pending: Self.saving) == .savingPreview)
    }

    @Test func withoutAPreviewTheSpotIsTheNeutralTile() {
        // The camera gave none, or a burst asks for none: today's spinner state, with a frame.
        #expect(content(isBusy: true, pending: Self.savingWithoutPreview) == .saving)
        #expect(content(hasPhotos: true, isBusy: true, pending: nil) == .saving)
        // A photo being taken has nothing returned yet.
        #expect(content(isBusy: true, pending: nil) == .saving)
    }

    @Test func notSavedLastsExactlyAsLongAsTheMessage() {
        #expect(content(pending: Self.notSaved, showsFailure: true) == .notSaved(hasPreview: true))
        #expect(content(hasPhotos: true, pending: Self.notSaved, showsFailure: true) == .notSaved(hasPreview: true))
        #expect(content(pending: Self.notSavedWithoutPreview, showsFailure: true) == .notSaved(hasPreview: false))
        // Dismissed: the last saved photo returns, or Open Photos when there is none.
        #expect(content(hasPhotos: true, pending: Self.notSaved, showsFailure: false) == .lastPhoto)
        #expect(content(pending: Self.notSaved, showsFailure: false) == .openPhotos)
        // A message with no failed photo behind it (nothing was taken) leaves the spot alone.
        #expect(content(hasPhotos: true, pending: nil, showsFailure: true) == .lastPhoto)
        // The next photo replaces the mark at once.
        #expect(content(hasPhotos: true, isBusy: true, pending: nil, showsFailure: true) == .saving)
    }

    @Test func cleanViewStillShowsNothing() {
        for pending in [Self.saving, Self.savingWithoutPreview, Self.notSaved] {
            for isBusy in [false, true] {
                #expect(content(isBusy: isBusy, isCleanView: true, pending: pending, showsFailure: true) == .nothing)
            }
        }
    }

    @Test func aSavingPhotoIsNeverReadAsSaved() {
        // The spot's words and the announcement say "saving" or "not saved", never "Saved".
        for text in [
            String(localized: "Last photo, saving", table: "Honesty", bundle: .module),
            String(localized: "Last photo, not saved", table: "Honesty", bundle: .module),
            PendingPhotoTile.savingAnnouncement,
        ] {
            #expect(!text.contains("Saved"))
        }
        #expect(PendingPhotoTile.savingAnnouncement == "Photo taken. Saving.")
    }

    @Test func theSpotIsUnchangedUntilThePhotoReturns() {
        // A single photo or a bracket being taken: nothing is saving yet.
        #expect(!LastPhotoSpot.showsSaving(.capturing, runsFrames: false))
        // A burst, focus bracket or astro run: the neutral tile while it runs.
        #expect(LastPhotoSpot.showsSaving(.capturing, runsFrames: true))
        #expect(LastPhotoSpot.showsSaving(.saving, runsFrames: false))
        for status in [CaptureStatus.idle, .savedBracket([]), .savedBurst([]), .failed(.saveFailed)] {
            #expect(!LastPhotoSpot.showsSaving(status, runsFrames: true))
        }
    }

    @Test func aBracketIsAnnouncedInThePlural() {
        let single = PendingPhoto(number: 1, preview: nil)
        let bracket = PendingPhoto(number: 2, preview: nil, isBracket: true)
        #expect(PendingPhotoTile.savingAnnouncement(for: single) == "Photo taken. Saving.")
        #expect(PendingPhotoTile.savingAnnouncement(for: bracket) == "Photos taken. Saving.")
        #expect(!PendingPhotoTile.bracketSavingAnnouncement.contains("Saved"))
    }

    @Test func theDesignsValues() {
        #expect(PendingPhotoTile.previewDimming == 0.6)
        #expect(PictureDimming.darkness == 0.75)
        #expect(PictureDimming.length == .milliseconds(100))
    }
}
