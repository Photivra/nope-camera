import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// What a tap on Last Photo does with each Last Photo Opens choice (issue #263;
/// docs/design/release-1.1-final.md, 35.2 and 35.3), and the words of the choice.
@MainActor
struct LastPhotoTapTests {
    /// The tap with everything open and nothing under way.
    private static func tap(
        _ opens: LastPhotoOpens, canOpenPhotos: Bool = true, canOpenViewer: Bool = true, isSeriesRunning: Bool = false,
        isCapturing: Bool = false
    ) -> LastPhotoSpot.Tap {
        LastPhotoSpot.tap(
            opens: opens, canOpenPhotos: canOpenPhotos, canOpenViewer: canOpenViewer, isSeriesRunning: isSeriesRunning,
            isCapturing: isCapturing)
    }

    @Test func eachChoiceOpensItsPlace() {
        #expect(Self.tap(.photos) == .photos)
        #expect(Self.tap(.viewer) == .viewer)
    }

    @Test func withPhotosNothingLeavesTheAppWhileTheCameraIsBusy() {
        // A countdown or series, running or paused, or a photo being taken: leaving would stop
        // the camera, so the spot is not a button until it is done.
        #expect(Self.tap(.photos, isSeriesRunning: true) == .waitsForCamera)
        #expect(Self.tap(.photos, isCapturing: true) == .waitsForCamera)
        #expect(Self.tap(.photos, isSeriesRunning: true, isCapturing: true) == .waitsForCamera)
    }

    @Test func withViewerTheBusyCameraChangesNothing() {
        // As in 1.0.0: the viewer stays in the app.
        #expect(Self.tap(.viewer, isSeriesRunning: true) == .viewer)
        #expect(Self.tap(.viewer, isCapturing: true) == .viewer)
    }

    @Test func whereThePhotosAppCantOpenTheViewerOpensWhateverIsChosen() {
        // The Lock Screen camera, which has no Photos to open (35.1).
        for opens in LastPhotoOpens.allCases {
            #expect(Self.tap(opens, canOpenPhotos: false) == .viewer)
            #expect(Self.tap(opens, canOpenPhotos: false, isSeriesRunning: true) == .viewer)
            #expect(Self.tap(opens, canOpenPhotos: false, canOpenViewer: false) == .none)
        }
    }

    @Test func withoutAViewerOnlyPhotosOpens() {
        #expect(Self.tap(.viewer, canOpenViewer: false) == .none)
        #expect(Self.tap(.photos, canOpenViewer: false) == .photos)
    }

    @Test func theWordsWithPhotosChosen() {
        // Strings 521 to 523.
        #expect(LastPhotoOpensText.whenCameraIsDone == "Opens Photos when the camera is done.")
        #expect(ThumbnailSlot.holdDuration == 0.5)
    }
}
