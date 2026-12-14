import Foundation
import Testing

@testable import NopeCore

extension CaptureStatusTests {
    /// The camera screen sends ``CameraIntent/dismissFailure`` when the failure's message closes
    /// (design release-1.1.md, 3.4; decision 9): the photo that wasn't saved goes with it.
    @Test func theDismissFailureIntentDropsTheNotSavedPhoto() async {
        let failing = await makeModel(library: FakeLibrary(error: .saveFailed))
        await failing.model.send(.capture)
        #expect(failing.model.pendingPhoto?.phase == .notSaved)
        await failing.model.send(.dismissFailure)
        #expect(failing.model.pendingPhoto == nil)
        await failing.finish()
    }
}
