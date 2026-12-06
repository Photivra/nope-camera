import Testing

@testable import NopeCore

/// Whether Photos could be opened (issue #148; `docs/design/release-1.1.md`, section 21): the
/// message is set when iOS answers that Photos did not open, in the place that asked, and goes on
/// the next success, the next photo, and on closing (the viewer's) or opening (the camera's) the
/// viewer.
@MainActor
struct PhotosOpenStatusTests {
    @Test func aNewStatusShowsNoMessage() {
        let status = PhotosOpenStatus()
        #expect(status.failedPlace == nil)
        #expect(!status.showsMessage(in: .viewer))
        #expect(!status.showsMessage(in: .camera))
        #expect(status.failureCount == 0)
    }

    @Test func theRequestsPlaceFollowsTheViewer() {
        #expect(PhotosOpenStatus.Place.current(isViewerOpen: true) == .viewer)
        #expect(PhotosOpenStatus.Place.current(isViewerOpen: false) == .camera)
    }

    @Test func aFailureShowsTheMessageOnlyWhereItWasAsked() {
        let status = PhotosOpenStatus()
        status.recordOpen(false, from: .viewer)
        #expect(status.showsMessage(in: .viewer))
        #expect(!status.showsMessage(in: .camera))
        status.recordOpen(false, from: .camera)
        #expect(status.showsMessage(in: .camera))
        #expect(!status.showsMessage(in: .viewer))
    }

    @Test func eachFailureIsCountedForItsAnnouncement() {
        let status = PhotosOpenStatus()
        status.recordOpen(false, from: .viewer)
        status.recordOpen(false, from: .viewer)
        #expect(status.failureCount == 2)
        status.recordOpen(true, from: .viewer)
        #expect(status.failureCount == 2)
    }

    @Test func theNextSuccessFromEitherPlaceClearsIt() {
        let status = PhotosOpenStatus()
        status.recordOpen(false, from: .viewer)
        status.recordOpen(true, from: .camera)
        #expect(status.failedPlace == nil)
        status.recordOpen(false, from: .camera)
        status.recordOpen(true, from: .camera)
        #expect(status.failedPlace == nil)
    }

    @Test func theNextPhotoClearsIt() {
        let status = PhotosOpenStatus()
        status.recordOpen(false, from: .viewer)
        status.photoTaken()
        #expect(status.failedPlace == nil)
        status.recordOpen(false, from: .camera)
        status.photoTaken()
        #expect(status.failedPlace == nil)
    }

    @Test func closingTheViewerClearsOnlyTheViewersMessage() {
        let status = PhotosOpenStatus()
        status.recordOpen(false, from: .viewer)
        status.viewerClosed()
        #expect(status.failedPlace == nil)
        status.recordOpen(false, from: .camera)
        status.viewerClosed()
        #expect(status.showsMessage(in: .camera))
    }

    @Test func openingTheViewerClearsOnlyTheCamerasMessage() {
        let status = PhotosOpenStatus()
        status.recordOpen(false, from: .camera)
        status.viewerOpened()
        #expect(status.failedPlace == nil)
        status.recordOpen(false, from: .viewer)
        status.viewerOpened()
        #expect(status.showsMessage(in: .viewer))
    }

    @Test func dismissingTheBannerClearsIt() {
        let status = PhotosOpenStatus()
        status.recordOpen(false, from: .camera)
        status.dismissMessage()
        #expect(status.failedPlace == nil)
    }
}
