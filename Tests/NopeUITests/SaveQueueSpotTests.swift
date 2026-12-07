import Foundation
import SwiftUI
import Testing

@testable import NopeCore
@testable import NopeUI

/// The Last Photo spot and the failure message while several photos save (issue #129, step 3;
/// docs/design/release-1.1.md, 3.4, panel 3b and strings 10 and 12).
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

    @Test func aFailureOfSeveralPhotosSaysHowManyAndTheFirstReason() {
        #expect(
            CaptureMessages.message(for: SaveFailureCount(notSaved: 2, total: 3), firstError: .saveFailed)
                == "2 of 3 photos were not saved: the photo library couldn't add the photo.")
        #expect(
            CaptureMessages.message(for: SaveFailureCount(notSaved: 1, total: 3), firstError: .saveFailed)
                == "1 of 3 photos was not saved: the photo library couldn't add the photo.")
        #expect(
            CaptureMessages.message(for: SaveFailureCount(notSaved: 1, total: 2), firstError: .metadataNotAllowed)
                == "1 of 2 photos was not saved: Photivra Nope Camera couldn't confirm that the photo holds only the details you chose.")
    }

    @Test func everyReasonContinuesTheSentence() {
        let errors: [CaptureError] = [
            .notRunning, .configurationFailed, .captureFailed, .blankPicture, .developmentFailed, .metadataNotAllowed,
            .photosAccessDenied, .saveFailed, .bracketNotReady, .savingUnavailable,
        ]
        for error in errors {
            let reason = CaptureMessages.reason(for: error)
            #expect(reason.hasSuffix("."), "\(error)")
            #expect(!reason.hasPrefix("Reason"), "\(error): the key's English value is used")
            #expect(!reason.contains("Saved"), "\(error)")
            // Lowercase, except where it starts with the app's name.
            #expect(reason.first?.isLowercase == true || reason.hasPrefix("Photivra Nope Camera ") || reason.hasPrefix("nope. "), "\(error)")
        }
        #expect(CaptureMessages.reason(for: .captureFailed) == CaptureMessages.reason(for: .configurationFailed))
    }

    @Test func theBannerTakesTheCount() {
        let banner = FailureBanner(
            error: .saveFailed, canCapture: false, tryAgain: {}, dismiss: {},
            saveFailures: SaveFailureCount(notSaved: 1, total: 2))
        #expect(banner.saveFailures == SaveFailureCount(notSaved: 1, total: 2))
        let single = FailureBanner(error: .saveFailed, canCapture: false, tryAgain: {}, dismiss: {})
        #expect(single.saveFailures == nil)
    }

    @Test func theSpotTakesTheNumberSaving() {
        let slot = ThumbnailSlot(photos: nil, isBusy: true, photosSaving: 2)
        #expect(slot.photosSaving == 2)
        #expect(ThumbnailSlot(photos: nil, isBusy: false).photosSaving == 0)
        let tile = PendingPhotoTile(preview: nil, isNotSaved: false, count: 3)
        #expect(tile.count == 3)
        #expect(PendingPhotoTile(preview: nil, isNotSaved: false).count == nil)
    }
}
