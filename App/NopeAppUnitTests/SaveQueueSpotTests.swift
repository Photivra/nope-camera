import Foundation
import SwiftUI
import Testing

@testable import NopeCore
@testable import NopeUI

/// The Last Photo spot and the failure message while several photos save (issue #129, step 3;
/// docs/design/release-1.1.md, 3.4, panel 3b and strings 10 and 12; the banner's title,
/// release-1.1-final.md, 3.4, string 403).
@MainActor
struct SaveQueueSpotTests {
    @Test func photosSavingBehindTheNextOneShowAsSaving() {
        // While the camera takes the next photo, earlier photos still show as saving.
        #expect(LastPhotoSpot.showsSaving(.capturing, runsFrames: false, photosSaving: 1))
        // After an earlier photo's result, the newer one still saves.
        #expect(LastPhotoSpot.showsSaving(.saved(SavedPhoto(formats: [.raw], isProcessedFallback: false, signature: .signed, metadata: [:])), runsFrames: false, photosSaving: 1))
        // Nothing waiting: as before.
        #expect(!LastPhotoSpot.showsSaving(.capturing, runsFrames: false, photosSaving: 0))
        #expect(LastPhotoSpot.showsSaving(.saving, runsFrames: false))
    }

    @Test func theCountShowsFromTwoPhotos() {
        #expect(LastPhotoSpot.savingCount(0) == nil)
        #expect(LastPhotoSpot.savingCount(1) == nil, "one photo: the plain saving state")
        #expect(LastPhotoSpot.savingCount(2) == 2)
        #expect(LastPhotoSpot.savingCount(3) == 3)
    }

    @Test func aFailureOfSeveralPhotosSaysHowManyInItsTitleAndTheFirstReasonUnder() {
        // Issue #221, design string 403: the count is the banner's title; the reason is the
        // first failure's own sentence.
        #expect(CaptureMessages.title(for: SaveFailureCount(notSaved: 2, total: 3)) == "2 of 3 Photos Not Saved")
        #expect(CaptureMessages.title(for: SaveFailureCount(notSaved: 1, total: 2)) == "1 of 2 Photos Not Saved")
        let banner = FailureBanner(
            error: .saveFailed, canCapture: false, tryAgain: {}, dismiss: {},
            saveFailures: SaveFailureCount(notSaved: 2, total: 3))
        #expect(banner.title == "2 of 3 Photos Not Saved")
        #expect(banner.sentence == "The photo library couldn't add it. Try again.")
    }

    @Test func theBannerTakesTheCount() {
        let banner = FailureBanner(
            error: .saveFailed, canCapture: false, tryAgain: {}, dismiss: {},
            saveFailures: SaveFailureCount(notSaved: 1, total: 2))
        #expect(banner.saveFailures == SaveFailureCount(notSaved: 1, total: 2))
        let single = FailureBanner(error: .saveFailed, canCapture: false, tryAgain: {}, dismiss: {})
        #expect(single.saveFailures == nil)
        #expect(single.title == "Photo Not Saved")
    }

    @Test func theSpotTakesTheNumberSaving() {
        let slot = ThumbnailSlot(photos: nil, isBusy: true, photosSaving: 2)
        #expect(slot.photosSaving == 2)
        #expect(ThumbnailSlot(photos: nil, isBusy: false).photosSaving == 0)
        let tile = PendingPhotoTile(preview: nil, isNotSaved: false, count: 3)
        #expect(tile.count == 3)
        #expect(PendingPhotoTile(preview: nil, isNotSaved: false).count == nil)
    }

    /// A video still saving after a change to Photo shows here; in Video the record button shows it.
    @Test func aVideoSavingInPhotoShows() throws {
        #expect(LastPhotoSpot.showsVideoSaving(.saving, isInVideo: false))
        #expect(!LastPhotoSpot.showsVideoSaving(.saving, isInVideo: true))
        #expect(!LastPhotoSpot.showsVideoSaving(.idle, isInVideo: false))
        #expect(!LastPhotoSpot.showsVideoSaving(try VideoControlsTests.saved(.person), isInVideo: false))
        #expect(ThumbnailSlot(photos: nil, isBusy: false, isSavingVideo: true).isSavingVideo)
        #expect(!ThumbnailSlot(photos: nil, isBusy: false).isSavingVideo)
    }

    @Test func voiceOverSaysThatAVideoIsSaving() {
        #expect(PendingPhotoTile(preview: nil, isNotSaved: false, isVideo: true).label == Text(verbatim: VideoText.saving))
        #expect(PendingPhotoTile(preview: nil, isNotSaved: false).label == PendingPhotoTile.savingLabel)
        // Two texts with a number in them are never equal, so the count's is told from the others.
        let count = PendingPhotoTile(preview: nil, isNotSaved: false, count: 2).label
        #expect(count != PendingPhotoTile.savingLabel && count != Text(verbatim: VideoText.saving))
        #expect(PendingPhotoTile(preview: nil, isNotSaved: true, isVideo: true).label == PendingPhotoTile.notSavedLabel)
    }
}
