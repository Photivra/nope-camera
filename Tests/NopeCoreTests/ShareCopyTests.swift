import Foundation
import Testing

@testable import NopeCore

/// The share's three paths as one state machine (issue #132; docs/plans/1.1.0.md, 3.9;
/// docs/design/release-1.1.md, 7.3 and 7.7).
struct ShareCopyTests {
    static let location = MetadataInventory.Tag(directory: .gps, tag: 0x0002, values: [51, 30, 0])
    static let date = MetadataInventory.Tag(directory: .exif, tag: 0x9003, text: "2026:11:22 14:03:07")

    /// A read-back with optional tags or none.
    static func inventory(_ tags: [MetadataInventory.Tag] = []) -> MetadataInventory {
        MetadataInventory(tags: [.init(directory: .primary, tag: 0x0112, values: [1])] + tags)
    }

    /// One photo's held files and its record.
    static func photo(
        formats: [PhotoFormat] = [.heif], tags: [MetadataInventory.Tag] = [], signature: SignatureStatus = .unsigned(.turnedOff)
    ) -> (files: [PhotoFile], saved: SavedPhoto) {
        let files = formats.map { PhotoFile(format: $0, data: Data([UInt8(PhotoFormat.allCases.firstIndex(of: $0) ?? 0)])) }
        var metadata: [PhotoFormat: MetadataInventory] = [:]
        for format in formats { metadata[format] = inventory(tags) }
        return (files, SavedPhoto(formats: formats, isProcessedFallback: false, signature: signature, metadata: metadata))
    }

    /// The copy of a saved file, as ``PhotoSaver`` returns it.
    static func copy(of file: PhotoFile, savedTags: [MetadataInventory.Tag] = []) -> ShareWithoutDetails.Copy {
        ShareWithoutDetails.Copy(
            saved: file, savedInventory: inventory(savedTags), copy: PhotoFile(format: file.format, data: file.data + [0xC0]),
            copyInventory: inventory(), appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel)
    }

    static func start(
        _ setting: WhenSharing, formats: [PhotoFormat] = [.heif], tags: [MetadataInventory.Tag] = [],
        signature: SignatureStatus = .unsigned(.turnedOff), neutral: Bool = false
    ) throws -> (share: ShareCopy, effects: [ShareCopy.Effect], files: [PhotoFile]) {
        let photo = photo(formats: formats, tags: tags, signature: signature)
        let started = try #require(
            ShareCopy.start(
                files: photo.files, photo: photo.saved, setting: setting, neutralFileNames: neutral, random: { "8F3K2QXD" }))
        return (started.share, started.effects, photo.files)
    }

    static let url = URL(fileURLWithPath: "/tmp/NopeShare/A/8F3K2QXD.heic")

    // MARK: - As Saved

    @Test(arguments: PhotoFormat.allCases)
    func asSavedStagesTheSavedFileUnchanged(format: PhotoFormat) throws {
        var (share, effects, files) = try Self.start(.asSaved, formats: [format])
        #expect(share.screen == .staging(.asSaved))
        #expect(effects == [.stage(files, name: ExportFileName(base: "8F3K2QXD", isDated: false))])
        #expect(share.handle(.staged([Self.url])).isEmpty)
        #expect(share.screen == .sheet(ShareCopy.SharedFiles(choice: .asSaved, urls: [Self.url])))
        #expect(share.handle(.sheetClosed) == [.remove([Self.url])])
        #expect(share.screen == .ended)
    }

    @Test func asSavedAPairIsSharedAsItsTwoFilesWithTheirDatedName() throws {
        let (_, effects, files) = try Self.start(.asSaved, formats: [.raw, .heif], tags: [Self.date])
        #expect(files.count == 2)
        #expect(effects == [.stage(files, name: ExportFileName(base: "2026-11-22 14.03.07", isDated: true))])
    }

    @Test func asSavedWithNeutralFileNamesGetsARandomName() throws {
        let (_, effects, files) = try Self.start(.asSaved, tags: [Self.date], neutral: true)
        #expect(effects == [.stage(files, name: ExportFileName(base: "8F3K2QXD", isDated: false))])
    }

    @Test(arguments: [1, 2])
    func asSavedWithALocationConfirmsFirst(fileCount: Int) throws {
        let formats: [PhotoFormat] = fileCount == 1 ? [.jpeg] : [.raw, .jpeg]
        var (share, effects, files) = try Self.start(.asSaved, formats: formats, tags: [Self.location])
        #expect(effects.isEmpty)
        #expect(share.savedFilesHoldALocation)
        #expect(share.screen == .confirmLocation(fileCount: fileCount))
        #expect(share.handle(.confirmLocation) == [.stage(files, name: share.name(for: .asSaved))])
        #expect(share.screen == .staging(.asSaved))
    }

    @Test func cancelingTheLocationConfirmationSharesNothing() throws {
        var (share, _, _) = try Self.start(.asSaved, tags: [Self.location])
        #expect(share.handle(.cancel).isEmpty)
        #expect(share.screen == .ended)
    }

    @Test func aLocationWithoutAValueIsNoLocation() throws {
        let empty = MetadataInventory.Tag(directory: .gps, tag: 0x0001, text: "")
        let (share, _, _) = try Self.start(.asSaved, tags: [empty])
        #expect(!share.savedFilesHoldALocation)
    }

    // MARK: - Without Optional Details

    @Test(arguments: PhotoFormat.allCases)
    func withoutOptionalDetailsSharesOnlyTheCopies(format: PhotoFormat) throws {
        var (share, effects, files) = try Self.start(.withoutOptionalDetails, formats: [format], tags: [Self.location])
        #expect(share.screen == .makingCopy)
        #expect(effects == [.makeCopies(files)])
        let copies = files.map { Self.copy(of: $0, savedTags: [Self.location]) }
        #expect(share.handle(.copiesMade(.copies(copies))).isEmpty)
        guard case .summary(let summary) = share.screen else {
            Issue.record("no summary: \(share.screen)")
            return
        }
        #expect(summary.formats == [format])
        #expect(summary.name == ExportFileName(base: "8F3K2QXD", isDated: false))
        #expect(summary.rows.first { $0.item == .location }?.wasInSavedFile == true)
        #expect(summary.rows.first { $0.item == .dateAndTime }?.wasInSavedFile == false)
        let staged = share.handle(.proceed)
        #expect(staged == [.stage(copies.map(\.copy), name: summary.name)])
        #expect(share.screen == .staging(.withoutOptionalDetails))
        #expect(share.handle(.staged([Self.url])).isEmpty)
        #expect(share.screen == .sheet(ShareCopy.SharedFiles(choice: .withoutOptionalDetails, urls: [Self.url])))
    }

    @Test func aPairGetsTwoCopiesWithOneName() throws {
        var (share, _, files) = try Self.start(.withoutOptionalDetails, formats: [.raw, .jpeg], tags: [Self.date])
        let copies = files.map { Self.copy(of: $0) }
        _ = share.handle(.copiesMade(.copies(copies)))
        let effects = share.handle(.proceed)
        #expect(effects == [.stage(copies.map(\.copy), name: ExportFileName(base: "8F3K2QXD", isDated: false))])
    }

    @Test func aSignedFileSaysTheCopyIsNotSigned() throws {
        for signature in [SignatureStatus.signed, .unsigned(.turnedOff), .unsigned(.failed)] {
            var (share, _, files) = try Self.start(.withoutOptionalDetails, signature: signature)
            _ = share.handle(.copiesMade(.copies(files.map { Self.copy(of: $0) })))
            guard case .summary(let summary) = share.screen else {
                Issue.record("no summary")
                return
            }
            #expect(summary.savedWasSigned == (signature == .signed))
        }
    }

    @Test func aFailedReadBackSharesNothing() throws {
        var (share, _, _) = try Self.start(.withoutOptionalDetails)
        #expect(share.handle(.copiesMade(.failed(.readBackFailed))).isEmpty)
        #expect(share.screen == .failed(.readBackFailed))
        #expect(share.handle(.proceed).isEmpty, "Close is the only action")
        #expect(share.handle(.cancel).isEmpty)
        #expect(share.screen == .ended)
    }

    @Test func aCopyThatCouldNotBeMadeSharesNothing() throws {
        for outcome in [ShareWithoutDetails.Outcome.failed(.couldNotMake), .copies([])] {
            var (share, _, _) = try Self.start(.withoutOptionalDetails)
            _ = share.handle(.copiesMade(outcome))
            #expect(share.screen == .failed(.couldNotMake))
        }
    }

    @Test func copiesOfOtherFilesAreNeverShared() throws {
        // The copies of another photo, made for a share that was canceled, arrive late.
        var (share, _, files) = try Self.start(.withoutOptionalDetails)
        let other = PhotoFile(format: .heif, data: Data([0xEE]))
        #expect(other != files[0])
        #expect(share.handle(.copiesMade(.copies([Self.copy(of: other)]))).isEmpty)
        #expect(share.screen == .failed(.couldNotMake))
        #expect(share.handle(.proceed).isEmpty, "nothing is staged")
        // One copy for a pair isn't the pair's copies either.
        var (pair, _, pairFiles) = try Self.start(.withoutOptionalDetails, formats: [.raw, .heif])
        _ = pair.handle(.copiesMade(.copies([Self.copy(of: pairFiles[0])])))
        #expect(pair.screen == .failed(.couldNotMake))
    }

    @Test func stagingThatFailsSharesNothing() throws {
        var (share, _, _) = try Self.start(.asSaved)
        #expect(share.handle(.stagingFailed).isEmpty)
        #expect(share.screen == .failed(.couldNotMake))
    }

    @Test func backWhileTheCopyIsMadeCancels() throws {
        var (share, _, files) = try Self.start(.withoutOptionalDetails)
        #expect(share.handle(.cancel).isEmpty)
        #expect(share.screen == .ended)
        // The copy that finishes later is dropped.
        #expect(share.handle(.copiesMade(.copies(files.map { Self.copy(of: $0) }))).isEmpty)
        #expect(share.screen == .ended)
    }

    @Test func filesWrittenAfterACancelAreRemoved() throws {
        var (share, _, _) = try Self.start(.asSaved)
        #expect(share.handle(.cancel).isEmpty)
        #expect(share.handle(.staged([Self.url])) == [.remove([Self.url])])
    }

    @Test func aCanceledShareSheetRemovesItsFiles() throws {
        var (share, _, _) = try Self.start(.asSaved)
        _ = share.handle(.staged([Self.url]))
        #expect(share.handle(.cancel) == [.remove([Self.url])])
        #expect(share.screen == .ended)
        #expect(share.handle(.sheetClosed).isEmpty)
    }

    // MARK: - The background (issue #236)

    @Test func goingToTheBackgroundAtTheChoiceEndsTheShare() throws {
        var (share, _, _) = try Self.start(.askEachTime)
        _ = share.handle(.choose(.withoutOptionalDetails))
        #expect(share.handle(.wentToBackground).isEmpty)
        #expect(share.screen == .ended)
        #expect(share.handle(.proceed).isEmpty, "nothing is made after it ended")
    }

    @Test func goingToTheBackgroundWhileTheCopyIsMadeEndsTheShare() throws {
        var (share, _, files) = try Self.start(.withoutOptionalDetails)
        #expect(share.screen == .makingCopy)
        #expect(share.handle(.wentToBackground).isEmpty)
        #expect(share.screen == .ended)
        // The copy that finishes later is dropped, not kept.
        #expect(share.handle(.copiesMade(.copies(files.map { Self.copy(of: $0) }))).isEmpty)
        #expect(share.screen == .ended)
        #expect(share.copies.isEmpty)
    }

    @Test func goingToTheBackgroundAtTheSummaryReleasesTheCopies() throws {
        var (share, _, files) = try Self.start(.withoutOptionalDetails)
        _ = share.handle(.copiesMade(.copies(files.map { Self.copy(of: $0) })))
        guard case .summary = share.screen else {
            Issue.record("no summary: \(share.screen)")
            return
        }
        #expect(!share.copies.isEmpty)
        #expect(share.handle(.wentToBackground).isEmpty)
        #expect(share.screen == .ended)
        #expect(share.copies.isEmpty, "the copies' bytes are released")
    }

    @Test func goingToTheBackgroundAtTheLocationConfirmationEndsTheShare() throws {
        var (share, _, _) = try Self.start(.asSaved, tags: [Self.location])
        #expect(share.screen == .confirmLocation(fileCount: 1))
        #expect(share.handle(.wentToBackground).isEmpty)
        #expect(share.screen == .ended)
    }

    @Test func goingToTheBackgroundWhileStagingRemovesTheFilesWrittenAfter() throws {
        var (share, _, _) = try Self.start(.asSaved)
        #expect(share.handle(.wentToBackground).isEmpty)
        #expect(share.handle(.staged([Self.url])) == [.remove([Self.url])])
    }

    @Test func goingToTheBackgroundWithTheSheetUpRemovesItsFiles() throws {
        var (share, _, _) = try Self.start(.asSaved)
        _ = share.handle(.staged([Self.url]))
        #expect(share.handle(.wentToBackground) == [.remove([Self.url])])
        #expect(share.screen == .ended)
        #expect(share.handle(.wentToBackground).isEmpty, "an ended share does nothing more")
    }

    // MARK: - Ask Each Time

    @Test func askEachTimeShowsTheStepWithNothingChosen() throws {
        var (share, effects, _) = try Self.start(.askEachTime)
        #expect(effects.isEmpty)
        #expect(share.screen == .step(selection: nil))
        #expect(share.handle(.proceed).isEmpty, "Continue is unavailable before a choice")
        #expect(share.screen == .step(selection: nil))
        #expect(ShareCopy.Choice.allCases.first == .withoutOptionalDetails, "listed first")
    }

    @Test func theStepFollowsTheChoice() throws {
        var (share, _, files) = try Self.start(.askEachTime)
        _ = share.handle(.choose(.asSaved))
        #expect(share.screen == .step(selection: .asSaved))
        _ = share.handle(.choose(.withoutOptionalDetails))
        #expect(share.screen == .step(selection: .withoutOptionalDetails))
        #expect(share.handle(.proceed) == [.makeCopies(files)])
        #expect(share.screen == .makingCopy)
    }

    @Test func askEachTimeAnsweredAsSavedConfirmsALocation() throws {
        var (share, _, _) = try Self.start(.askEachTime, formats: [.raw, .heif], tags: [Self.location])
        _ = share.handle(.choose(.asSaved))
        #expect(share.handle(.proceed).isEmpty)
        #expect(share.screen == .confirmLocation(fileCount: 2))
    }

    @Test func eventsOutOfPlaceAreIgnored() throws {
        var (share, _, _) = try Self.start(.askEachTime)
        for event in [ShareCopy.Event.confirmLocation, .staged([Self.url]), .stagingFailed, .sheetClosed, .copiesMade(.copies([]))] {
            #expect(share.handle(event).isEmpty)
            #expect(share.screen == .step(selection: nil))
        }
        _ = share.handle(.cancel)
        #expect(share.handle(.choose(.asSaved)).isEmpty)
        #expect(share.screen == .ended)
    }

    // MARK: - Names

    @Test func theStepShowsTheNameOfEachChoice() throws {
        var (share, _, files) = try Self.start(.askEachTime, tags: [Self.date])
        #expect(share.name(for: .asSaved) == ExportFileName(base: "2026-11-22 14.03.07", isDated: true))
        #expect(share.name(for: .withoutOptionalDetails) == ExportFileName(base: "8F3K2QXD", isDated: false))
        _ = share.handle(.choose(.withoutOptionalDetails))
        _ = share.handle(.proceed)
        _ = share.handle(.copiesMade(.copies(files.map { Self.copy(of: $0, savedTags: [Self.date]) })))
        #expect(share.name(for: .withoutOptionalDetails) == ExportFileName(base: "8F3K2QXD", isDated: false))
    }

    @Test func theSheetShowsTheFileNames() {
        let shared = ShareCopy.SharedFiles(
            choice: .asSaved, urls: [URL(fileURLWithPath: "/a/X/8F3K2QXD.dng"), URL(fileURLWithPath: "/a/X/8F3K2QXD.heic")])
        #expect(shared.fileNames == ["8F3K2QXD.dng", "8F3K2QXD.heic"])
    }

    // MARK: - No file held

    @Test func aPhotoWhoseFilesAreNotHeldCantBeShared() {
        let photo = Self.photo()
        for setting in WhenSharing.allCases {
            #expect(ShareCopy.start(files: [], photo: photo.saved, setting: setting, neutralFileNames: false) == nil)
        }
        // A file whose read-back the record doesn't have can't be named or checked.
        let other = PhotoFile(format: .jpeg, data: Data([9]))
        #expect(ShareCopy.start(files: [other], photo: photo.saved, setting: .asSaved, neutralFileNames: false) == nil)
    }

    // MARK: - The honesty test

    /// Every sequence of events up to a length, from every setting: with Without Optional Details
    /// set or chosen, every file staged is a copy that passed; with As Saved, the saved files
    /// unchanged. A staged file is removed whenever the share ends after it was staged.
    @Test(arguments: WhenSharing.allCases)
    func noPathStagesAFileItShouldNot(setting: WhenSharing) throws {
        let photo = Self.photo(formats: [.raw, .heif], tags: [Self.location, Self.date], signature: .signed)
        let copies = photo.files.map { Self.copy(of: $0, savedTags: [Self.location, Self.date]) }
        let events: [ShareCopy.Event] = [
            .choose(.asSaved), .choose(.withoutOptionalDetails), .proceed, .confirmLocation, .cancel,
            .copiesMade(.copies(copies)), .copiesMade(.failed(.readBackFailed)), .staged([Self.url]), .stagingFailed,
            .sheetClosed,
        ]
        var paths: [[ShareCopy.Event]] = [[]]
        for _ in 0..<4 { paths = paths.flatMap { path in events.map { path + [$0] } } }
        for path in paths {
            var (share, effects) = try #require(
                ShareCopy.start(files: photo.files, photo: photo.saved, setting: setting, neutralFileNames: false))
            var chose: ShareCopy.Choice? =
                switch setting {
                case .asSaved: .asSaved
                case .withoutOptionalDetails: .withoutOptionalDetails
                case .askEachTime: nil
                }
            var staged = false
            var removed = false
            func check(_ effects: [ShareCopy.Effect]) {
                for effect in effects {
                    switch effect {
                    case .stage(let files, let name):
                        if chose == .withoutOptionalDetails {
                            #expect(files == copies.map(\.copy) && !name.isDated, "\(setting) \(path)")
                        } else {
                            #expect(chose == .asSaved && files == photo.files, "\(setting) \(path)")
                        }
                    case .remove: removed = true
                    case .makeCopies: break
                    }
                }
            }
            check(effects)
            for event in path {
                if case .step(let selection?) = share.screen, event == .proceed { chose = selection }
                effects = share.handle(event)
                check(effects)
                if case .sheet = share.screen { staged = true }
            }
            if staged && share.screen == .ended { #expect(removed, "\(setting) \(path)") }
        }
    }
}

/// The summary of the copy (docs/design/release-1.1.md, 7.4 and 7.7).
struct ShareWithoutDetailsSummaryTests {
    @Test func everyOptionalDetailHasARowInOrder() {
        let summary = ShareWithoutDetails.summary(of: [], savedSignature: .signed, name: ExportFileName(base: "A", isDated: false))
        #expect(summary.rows.map(\.item) == MetadataItem.allCases)
        #expect(summary.rows.allSatisfy { !$0.wasInSavedFile })
        #expect(summary.savedWasSigned)
        #expect(summary.formats.isEmpty)
        #expect(summary.unrecognizedEntryNames.isEmpty)
    }

    @Test func theUnrecognizedEntriesOfAllCopiesAreListedOnceInOrder() {
        var copies = [PhotoFormat.raw, .heif].map { ShareCopyTests.copy(of: PhotoFile(format: $0, data: Data([1]))) }
        copies[0].unrecognizedEntryNames = ["A", "B"]
        copies[1].unrecognizedEntryNames = ["B", "C"]
        let summary = ShareWithoutDetails.summary(
            of: copies, savedSignature: .signed, name: ExportFileName(base: "A", isDated: false))
        #expect(summary.unrecognizedEntryNames == ["A", "B", "C"])
    }

    @Test func aDetailIsRemovedOnlyWhenTheSavedFileHeldIt() {
        let file = PhotoFile(format: .jpeg, data: Data([1]))
        let saved = MetadataInventory(tags: [
            ShareCopyTests.location, ShareCopyTests.date, .init(directory: .primary, tag: 0x010F, text: ""),
        ])
        let copy = ShareWithoutDetails.Copy(
            saved: file, savedInventory: saved, copy: file, copyInventory: MetadataInventory(), appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel)
        let summary = ShareWithoutDetails.summary(
            of: [copy], savedSignature: .unsigned(.turnedOff), name: ExportFileName(base: "A", isDated: false))
        let removed = summary.rows.filter(\.wasInSavedFile).map(\.item)
        #expect(removed == [.location, .dateAndTime])
        #expect(!summary.savedWasSigned)
        #expect(summary.formats == [.jpeg])
    }

    @Test func theCopyHoldsOnlyTheColorSpaceTagsChoice() {
        var current = MetadataSettings()
        current.setRemovesAllOptionalDetails(false)
        for item in MetadataItem.allCases { current.set(item, isOn: true) }
        current.signsPhotos = true
        current.writesRAWPreview = false
        for standard in [false, true] {
            current.writesColorSpaceTags = standard
            let settings = ShareWithoutDetails.settings(from: current)
            #expect(settings.writesColorSpaceTags == standard)
            #expect(!settings.signsPhotos)
            #expect(settings.writesRAWPreview, "a copy keeps the preview the saved file has")
            #expect(MetadataItem.allCases.allSatisfy { !settings.isOn($0) })
        }
    }

    @Test func aReadBackWithADetailIsCaught() {
        #expect(ShareWithoutDetails.holdsAnOptionalDetail(MetadataInventory(tags: [ShareCopyTests.location]), appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel))
        #expect(!ShareWithoutDetails.holdsAnOptionalDetail(MetadataInventory(tags: [.init(directory: .primary, tag: 0x0132, text: "")]), appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel))
        // A blank date holds no date, however it is padded or trimmed; a date does.
        for blank in [MetadataPlan.unknownDateTime, "    :  :     :  :", ":", " "] {
            #expect(!ShareWithoutDetails.holdsAnOptionalDetail(MetadataInventory(tags: [.init(directory: .primary, tag: 0x0132, text: blank)]), appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel), "\(blank)")
        }
        #expect(ShareWithoutDetails.holdsAnOptionalDetail(MetadataInventory(tags: [.init(directory: .primary, tag: 0x0132, text: "2026:11:22 14:03:07")]), appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel))
        #expect(!ShareWithoutDetails.holdsAnOptionalDetail(MetadataInventory(), appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel))
    }
}
