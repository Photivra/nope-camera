import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Clearing the "Saved in Photos" screen (issue #327, decision 214 of docs/plans/1.2.0.md): the
/// records of photos the app no longer holds, no preview and no files, are dropped by the
/// viewer's Clear action and when the app leaves the foreground, so Last Photo is empty until the
/// next photo. A photo whose preview or files are held keeps its record, and so does a photo of a
/// press still being taken or saved.
@MainActor
struct ClearReleasedPhotosTests {
    typealias Session = SessionPhotosTests

    /// A saved-photo record told apart by its format and signature.
    static func saved(_ format: PhotoFormat, signed: Bool = false) -> SavedPhoto {
        SavedPhoto(
            formats: [format], isProcessedFallback: false,
            signature: signed ? .signed : .unsigned(.turnedOff), metadata: [:])
    }

    // MARK: - The list

    @Test func anEmptyListDropsNothing() {
        let list = Session.list()
        #expect(list.dropReleasedRecords(keeping: []).isEmpty)
        #expect(list.photos.isEmpty)
    }

    @Test func onlyRecordsWithNeitherAPreviewNorFilesAreDropped() {
        let list = Session.list()
        list.add(Self.saved(.raw), lens: nil, takenAt: Session.noon, preview: nil, previewWasReleased: true)
        list.add(Self.saved(.heif), lens: nil, takenAt: Session.noon, preview: nil)
        list.add(Self.saved(.jpeg), lens: nil, takenAt: Session.noon, preview: nil)
        list.add(Self.saved(.raw, signed: true), lens: nil, takenAt: Session.noon, preview: Session.preview(bytes: 4))
        // The third holds its files; the fourth its preview.
        list.hold([PhotoFile(format: .jpeg, data: Data(count: 4))], of: 3)
        let dropped = list.dropReleasedRecords(keeping: [])
        #expect(dropped == [Self.saved(.raw), Self.saved(.heif)], "oldest first")
        #expect(list.photos.map(\.id) == [3, 4])
        // Nothing left to drop: nothing changes.
        #expect(list.dropReleasedRecords(keeping: []).isEmpty)
        #expect(list.photos.map(\.id) == [3, 4])
    }

    @Test func keptPhotosStayWhateverTheyHold() {
        let list = Session.list()
        list.add(Self.saved(.raw), lens: nil, takenAt: Session.noon, preview: nil)
        list.add(Self.saved(.heif), lens: nil, takenAt: Session.noon, preview: nil)
        let dropped = list.dropReleasedRecords(keeping: [Self.saved(.heif)])
        #expect(dropped == [Self.saved(.raw)])
        #expect(list.photos.map(\.id) == [2])
        // IDs are never reused after a drop.
        list.add(Self.saved(.jpeg), lens: nil, takenAt: Session.noon, preview: nil)
        #expect(list.photos.map(\.id) == [2, 3])
    }

    // MARK: - The model

    @Test func clearingWithPreviewsHeldKeepsEverything() async {
        let model = await Session.model()
        await model.send(.setInForeground(true))
        await model.send(.capture)
        #expect(!model.canClearReleasedPhotos, "the preview is held")
        await model.send(.clearReleasedPhotos)
        #expect(model.sessionPhotos.photos.count == 1)
        #expect(model.lastPressPhotos.count == 1)
    }

    @Test func clearingAfterThePreviewsWereReleasedEmptiesLastPhoto() async {
        let model = await Session.model()
        await model.send(.setInForeground(true))
        await model.send(.capture)
        await model.send(.capture)
        await model.send(.releasePhotoPreviews)
        #expect(model.sessionPhotos.photos.count == 2, "a memory warning keeps the records")
        #expect(model.canClearReleasedPhotos)
        await model.send(.clearReleasedPhotos)
        #expect(!model.canClearReleasedPhotos)
        #expect(model.sessionPhotos.photos.isEmpty)
        #expect(model.lastPressPhotos.isEmpty)
        #expect(model.sessionPhotos.newest == nil)
        // The next photo is the newest again, with a new id.
        await model.send(.capture)
        #expect(model.sessionPhotos.photos.map(\.id) == [3])
        #expect(model.lastPressPhotos.count == 1)
    }

    @Test func clearingAnEmptySessionChangesNothing() async {
        let model = await Session.model()
        #expect(!model.canClearReleasedPhotos)
        await model.send(.clearReleasedPhotos)
        #expect(model.sessionPhotos.photos.isEmpty)
        #expect(model.lastPressPhotos.isEmpty)
    }

    @Test func aPhotoWhoseFilesAreHeldKeepsItsRecord() async {
        let model = HeldFilesTests.model()
        let id = HeldFilesTests.keep(PhotoSaverShareTests.savedFiles([.jpeg]), in: model)
        #expect(model.sessionPhotos.photo(id: id)?.preview == nil)
        await model.send(.clearReleasedPhotos)
        #expect(model.sessionPhotos.photo(id: id) != nil, "Share… still works for it")
        // Leaving the foreground releases the files, and the record goes with them.
        await model.send(.setInForeground(false))
        #expect(model.sessionPhotos.photo(id: id) == nil)
    }

    @Test func aPressStillBeingSavedKeepsItsPhotos() async {
        let model = await Session.model()
        await model.send(.setInForeground(true))
        await model.send(.capture)
        let earlier = model.sessionPhotos.photos.map(\.id)
        // A later press whose first frame is saved while the rest are still being taken or saved.
        let frame = Self.saved(.raw, signed: true)
        model.lastPressPhotos = []
        model.keepInSession((frame, nil), lens: Session.wide, takenAt: Session.noon)
        model.captureStatus = .saving
        await model.send(.setInForeground(false))
        #expect(model.sessionPhotos.photos.map(\.photo) == [frame], "only the earlier press's photo goes")
        #expect(!earlier.isEmpty)
        #expect(model.lastPressPhotos == [frame], "the press's result is left as it is")
        #expect(!model.canClearReleasedPhotos, "the only released photo is the press's own")
        // Once the press has ended, clearing drops it too.
        model.captureStatus = .idle
        #expect(model.canClearReleasedPhotos)
        await model.send(.clearReleasedPhotos)
        #expect(model.sessionPhotos.photos.isEmpty)
        #expect(model.lastPressPhotos.isEmpty)
    }
}
