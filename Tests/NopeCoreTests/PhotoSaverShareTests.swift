import Foundation
import Synchronization
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// A developer that also writes copies without optional details, the way the test asks.
struct CopyingDeveloper: PhotoDeveloping, DetailFreeCopying {
    /// What the copy is.
    enum Mode: Sendable {
        /// The file rebuilt for the plan: clean, with the same image data.
        case clean
        /// No copy.
        case none
        /// The clean copy with a tag the plan doesn't allow.
        case leaksATag
        /// The clean copy with a tag no list names.
        case addsAnUnrecognizedTag
        /// The clean copy with a location the plan doesn't allow.
        case leaksALocation
        /// The clean copy with other image data.
        case changesTheImage
        /// The clean copy with a byte no reader reads.
        case addsAByte
        /// A copy in another format.
        case changesTheFormat
        /// No copy of a plan with Location on, a clean one without.
        case cantWriteALocation
    }

    var mode = Mode.clean
    var developer = FakeDeveloper()

    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        try await developer.develop(raw, to: format, metadata: metadata)
    }

    func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        let allowlist = plan.allowlist(for: file.format, signed: false)
        let extra: [(TIFFDirectory, UInt16)] =
            switch mode {
            case .leaksATag: [(.exif, 0x927C)]
            case .addsAnUnrecognizedTag: [(.primary, 0xEEEE)]
            case .leaksALocation: [(.gps, 0x0002)]
            default: []
            }
        var data: Data
        switch file.format {
        case .raw: data = CleanFiles.dng(for: allowlist, extra: extra)
        case .jpeg: data = CleanFiles.jpeg(for: allowlist, extraTags: extra)
        case .heif:
            let tiff = TIFFBuilder.build(CleanFiles.tiff(for: allowlist, extra: extra))
            data = HEIFBuilder.build(
                items: [.init(id: 1, type: "hvc1"), .init(id: 2, type: "Exif", data: HEIFBuilder.exifItem(tiff))],
                dataInMediaBox: true)
        }
        switch mode {
        case .none: return nil
        case .cantWriteALocation: if plan.settings.isOn(.location) { return nil }
        case .changesTheImage:
            // In a built DNG or JPEG, the last bytes before the end are image data; in a built
            // HEIF, the payload of the `hvcC` property is.
            let index = file.format == .heif ? (data.firstRange(of: Data("hvcC".utf8))?.upperBound ?? 0) : data.count - 3
            data[index] ^= 0xFF
        case .addsAByte:
            data += [0]
        case .changesTheFormat:
            return PhotoFile(format: file.format == .jpeg ? .heif : .jpeg, data: data)
        case .clean, .leaksATag, .addsAnUnrecognizedTag, .leaksALocation: break
        }
        return PhotoFile(format: file.format, data: data)
    }
}

/// Reads with the project reader, and gives every date tag the file holds a real date and time,
/// as a camera writes it (the clean test files hold placeholder text there).
struct DatingReader: MetadataReading {
    func readBack(_ file: PhotoFile) throws(CaptureError) -> MetadataReadBack {
        let read = MetadataFileReader.read(file.data, format: file.format)
        var inventory = read.inventory
        inventory.tags = inventory.tags.map { tag in
            let isDate = (tag.directory == .exif && tag.tag == 0x9003) || (tag.directory == .primary && tag.tag == 0x0132)
            guard isDate, tag.text != MetadataPlan.unknownDateTime else { return tag }
            return MetadataInventory.Tag(directory: tag.directory, tag: tag.tag, text: "2026:11:22 14:03:07")
        }
        return MetadataReadBack(
            file: MetadataFileReader.Result(inventory: inventory, rawImageData: read.rawImageData), imageIOKeys: [])
    }
}

/// The copies without optional details (issue #132; docs/plans/1.1.0.md, 3.9) and the names
/// given to Photos (issue #133; 3.10), with fakes. The real writers are tested in
/// `NopeDevelopTests` and, with real signed files, in `NopeSigningTests`.
struct PhotoSaverShareTests {
    static func saver(
        _ mode: CopyingDeveloper.Mode = .clean, reader: any MetadataReading = BytesReader(), library: FakeLibrary = FakeLibrary(),
        policy: MetadataPolicy = .documented
    ) -> PhotoSaver {
        PhotoSaver(
            developer: CopyingDeveloper(mode: mode), signer: nil, reader: reader, library: library, appVersion: "0.2.0", softwareName: TestBrand.softwareName, metadataPolicy: policy, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
    }

    /// The saved files of a photo taken with every optional detail on.
    static func savedFiles(_ formats: [PhotoFormat]) -> [PhotoFile] {
        var settings = MetadataSettings()
        settings.setRemovesAllOptionalDetails(false)
        for item in MetadataItem.allCases { settings.set(item, isOn: true) }
        let allowlist = { (format: PhotoFormat) in
            MetadataPlan(settings: settings, appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: format, signed: false)
        }
        return formats.map { format in
            switch format {
            case .raw: PhotoFile(format: .raw, data: CleanFiles.dng(for: allowlist(.raw)))
            case .jpeg: PhotoFile(format: .jpeg, data: CleanFiles.jpeg(for: allowlist(.jpeg)))
            case .heif: PhotoFile(format: .heif, data: FakeFiles.heif(for: allowlist(.heif)))
            }
        }
    }

    static let formatSets: [[PhotoFormat]] = [[.raw], [.heif], [.jpeg], [.raw, .heif], [.raw, .jpeg], [.raw, .heif, .jpeg]]

    @Test(arguments: formatSets)
    func eachFormatAndPairGetsCheckedCopies(formats: [PhotoFormat]) throws {
        let files = Self.savedFiles(formats)
        let outcome = Self.saver().detailFreeCopies(of: files, metadata: MetadataSettings())
        guard case .copies(let copies) = outcome else {
            Issue.record("\(formats): \(outcome)")
            return
        }
        #expect(copies.map(\.saved) == files)
        #expect(copies.map(\.copy.format) == formats)
        for copy in copies {
            #expect(!ShareWithoutDetails.holdsAnOptionalDetail(copy.copyInventory, appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel))
            #expect(ShareWithoutDetails.held(.location, in: [copy.savedInventory], appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel))
            #expect(copy.copy.contentCredentials == nil)
        }
    }

    @Test(arguments: formatSets)
    func theCopyHoldsExactlyThePlansTags(formats: [PhotoFormat]) throws {
        let plan = MetadataPlan(settings: ShareWithoutDetails.settings(from: MetadataSettings()), appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        guard case .copies(let copies) = Self.saver().detailFreeCopies(of: Self.savedFiles(formats), metadata: MetadataSettings())
        else {
            Issue.record("no copies")
            return
        }
        for copy in copies {
            let allowlist = plan.allowlist(for: copy.copy.format, signed: false)
            let tags = Set(copy.copyInventory.tags.map { MetadataAllowlist.TagID($0.directory, $0.tag) })
            #expect(tags.allSatisfy(allowlist.allows), "\(copy.copy.format)")
        }
    }

    @Test func withoutACopierNoCopyIsMade() {
        let saver = PhotoSaver(
            developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: FakeLibrary(), appVersion: "0.2.0", softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        #expect(saver.detailFreeCopies(of: Self.savedFiles([.heif]), metadata: MetadataSettings()) == .failed(.couldNotMake))
        #expect(saver.shareStaging == nil)
    }

    @Test func noFilesMakeNoCopy() {
        #expect(Self.saver().detailFreeCopies(of: [], metadata: MetadataSettings()) == .failed(.couldNotMake))
    }

    @Test func aCopyTheWriterRefusesCantBeMade() {
        #expect(
            Self.saver(.none).detailFreeCopies(of: Self.savedFiles([.raw, .heif]), metadata: MetadataSettings())
                == .failed(.couldNotMake))
    }

    @Test func anUnreadableSavedFileCantBeCopied() {
        let saver = Self.saver(reader: BytesReader(error: .metadataNotAllowed))
        #expect(saver.detailFreeCopies(of: Self.savedFiles([.jpeg]), metadata: MetadataSettings()) == .failed(.couldNotMake))
    }

    @Test(arguments: [
        CopyingDeveloper.Mode.leaksATag, .leaksALocation, .changesTheImage, .addsAByte, .changesTheFormat,
    ], PhotoFormat.allCases)
    func aCopyThatFailsAnyCheckIsNeverShared(mode: CopyingDeveloper.Mode, format: PhotoFormat) {
        #expect(
            Self.saver(mode).detailFreeCopies(of: Self.savedFiles([format]), metadata: MetadataSettings())
                == .failed(.readBackFailed), "\(mode) \(format)")
    }

    /// An entry no list names stops the copy under the package's own policy. An app that keeps such
    /// entries gets the copy with the entry's name, and the summary lists it once for a pair.
    @Test(arguments: formatSets)
    func anUnrecognizedEntryIsNamedOnlyWhereThePolicyKeepsIt(formats: [PhotoFormat]) {
        let files = Self.savedFiles(formats)
        #expect(
            Self.saver(.addsAnUnrecognizedTag).detailFreeCopies(of: files, metadata: MetadataSettings()) == .failed(.readBackFailed))
        var policy = MetadataPolicy.documented
        policy.unrecognizedEntries = .kept
        let outcome = Self.saver(.addsAnUnrecognizedTag, policy: policy).detailFreeCopies(of: files, metadata: MetadataSettings())
        guard case .copies(let copies) = outcome else {
            Issue.record("\(formats): \(outcome)")
            return
        }
        #expect(copies.allSatisfy { $0.unrecognizedEntryNames == ["primary 0xEEEE"] })
        let name = ExportFileName(base: "A", isDated: false)
        let summary = ShareWithoutDetails.summary(of: copies, savedSignature: .unsigned(.turnedOff), name: name)
        #expect(summary.unrecognizedEntryNames == ["primary 0xEEEE"])
        guard case .copies(let clean) = Self.saver(policy: policy).detailFreeCopies(of: files, metadata: MetadataSettings()) else {
            Issue.record("no clean copies")
            return
        }
        #expect(ShareWithoutDetails.summary(of: clean, savedSignature: .unsigned(.turnedOff), name: name).unrecognizedEntryNames.isEmpty)
    }

    @Test func oneFailedFileOfAPairFailsThePhoto() {
        // The DNG passes, its JPEG is unreadable: nothing is shared.
        var files = Self.savedFiles([.raw, .jpeg])
        files[1] = PhotoFile(format: .jpeg, data: Data([0xFF, 0xD8, 0xFF]))
        #expect(Self.saver().detailFreeCopies(of: files, metadata: MetadataSettings()) == .failed(.readBackFailed))
    }

    @Test(arguments: [false, true])
    func standardFileTagsFollowThePersonsChoice(isOn: Bool) {
        var settings = MetadataSettings()
        settings.writesColorSpaceTags = isOn
        guard case .copies(let copies) = Self.saver().detailFreeCopies(of: Self.savedFiles([.heif]), metadata: settings) else {
            Issue.record("no copies")
            return
        }
        let plan = MetadataPlan(settings: ShareWithoutDetails.settings(from: settings), appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        #expect(copies.count == 1)
        #expect(plan.settings.writesColorSpaceTags == isOn)
    }

    @Test func imageDataMustMatchInFormatAndBytes() {
        let heif = Self.savedFiles([.heif])[0]
        let jpeg = Self.savedFiles([.jpeg])[0]
        #expect(ShareWithoutDetails.imageDataMatches(saved: jpeg, copy: jpeg))
        #expect(!ShareWithoutDetails.imageDataMatches(saved: heif, copy: heif), "a built HEIF has bytes no reader reads")
        #expect(!ShareWithoutDetails.imageDataMatches(saved: heif, copy: PhotoFile(format: .jpeg, data: heif.data)))
        #expect(!ShareWithoutDetails.imageDataMatches(saved: PhotoFile(format: .jpeg, data: Data([1])), copy: jpeg))
        #expect(!ShareWithoutDetails.imageDataMatches(saved: jpeg, copy: PhotoFile(format: .jpeg, data: Data([1]))))
    }

    @Test(arguments: [false, true])
    func theImageDataCheckGivenDecides(passes: Bool) {
        let checked = Mutex<[PhotoFormat]>([])
        let saver = PhotoSaver(
            developer: CopyingDeveloper(mode: .clean), signer: nil, reader: BytesReader(), library: FakeLibrary(),
            appVersion: "0.2.0", softwareName: TestBrand.softwareName,
            copyImageDataCheck: { saved, copy in
                checked.withLock { $0.append(copy.format) }
                return passes && saved.format == copy.format
            }, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        let outcome = saver.detailFreeCopies(of: Self.savedFiles([.raw, .jpeg]), metadata: MetadataSettings())
        if passes {
            guard case .copies(let copies) = outcome else {
                Issue.record("\(outcome)")
                return
            }
            #expect(copies.map(\.copy.format) == [.raw, .jpeg])
            #expect(checked.withLock { $0 } == [.raw, .jpeg])
        } else {
            #expect(outcome == .failed(.readBackFailed))
            #expect(checked.withLock { $0 } == [.raw], "the first refusal ends the share")
        }
    }

    // MARK: - Names given to Photos (issue #133)

    @Test(arguments: [false, true], [false, true])
    func photosGetsTheNameTheReadBackDecides(dateOn: Bool, neutral: Bool) async throws {
        let library = FakeLibrary()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.metadata.signsPhotos = false
        settings.metadata.set(.dateAndTime, isOn: dateOn)
        settings.neutralFileNames = neutral
        _ = try await Self.saver(reader: DatingReader(), library: library).save(
            PhotoSaverTests.rawPhoto(settings.metadata), settings: settings)
        let assets = try #require(await library.added.first)
        let name = try #require(assets.first?.name)
        #expect(assets.allSatisfy { $0.name == name }, "one name for the photo's assets")
        #expect(name.isDated == (dateOn && !neutral))
        if !name.isDated {
            #expect(name.base.count == 8)
        }
    }

    @Test func theNameIsTakenFromTheFilesNotTheSettings() async throws {
        // The DNG was captured with the date off; the settings now say on (a change while the
        // photo waited to be saved), so only the HEIF developed now holds a date. Not every
        // file holds it, so the name is random.
        let library = FakeLibrary()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.metadata.signsPhotos = false
        let photo = PhotoSaverTests.rawPhoto(settings.metadata)
        settings.metadata.set(.dateAndTime, isOn: true)
        _ = try await Self.saver(reader: DatingReader(), library: library).save(photo, settings: settings)
        let name = try #require(await library.added.first?.first?.name)
        #expect(!name.isDated)
    }

    @Test func neutralFileNamesIsNeverEncoded() throws {
        var settings = SaveSettings()
        settings.neutralFileNames = true
        let decoded = try JSONDecoder().decode(SaveSettings.self, from: try JSONEncoder().encode(settings))
        #expect(!decoded.neutralFileNames)
    }
}

/// The camera's own HEIF or JPEG with an entry the plan refuses: its metadata is written again around
/// the unchanged picture, and it is saved only when that copy passes.
struct PhotoSaverCleaningTests {
    /// A photo the camera processed whose file holds `extra`, which no switch allows.
    static func photo(
        _ fallback: ProcessedFallback = .jpeg, extra: [(TIFFDirectory, UInt16)] = [(.exif, 0x927C)]
    ) -> CapturedPhoto {
        let format: PhotoFormat = fallback == .heif ? .heif : .jpeg
        let plan = PhotoSaverShareTests.saver().plan(for: MetadataSettings())
        let clean = CopyingDeveloper().detailFreeCopy(of: PhotoFile(format: format, data: Data()), plan: plan)
        let data = extra.isEmpty
            ? clean : CopyingDeveloper(mode: .leaksATag).detailFreeCopy(of: PhotoFile(format: format, data: Data()), plan: plan)
        return CapturedPhoto(
            data: data?.data ?? Data(), format: .processedFallback(fallback), lensID: "wide",
            dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: nil, iso: nil, isProcessedByChoice: true,
            mayMergeFrames: true)
    }

    static var unsigned: SaveSettings {
        var settings = SaveSettings()
        settings.metadata.signsPhotos = false
        return settings
    }

    @Test(arguments: [ProcessedFallback.heif, .jpeg])
    func aRefusedEntryIsRemovedAndThePhotoSaved(fallback: ProcessedFallback) async throws {
        let library = FakeLibrary()
        let photo = Self.photo(fallback)
        let saved = try await PhotoSaverShareTests.saver(library: library).save(photo, settings: Self.unsigned)
        let file = try #require(await library.added.first?.first?.primary)
        #expect(file.data == Self.photo(fallback, extra: []).data)
        #expect(file.data != photo.data)
        #expect(file.isProcessedByDevice && file.isProcessedByChoice && file.mayMergeFrames)
        #expect(saved.isProcessedFallback)
    }

    /// Location on: the copy keeps it, and a copier that can't write one doesn't cost the photo.
    @Test(arguments: [(CopyingDeveloper.Mode.clean, true), (.cantWriteALocation, false)])
    func theCopyKeepsTheLocationWhereItCan(mode: CopyingDeveloper.Mode, keepsIt: Bool) async throws {
        let library = FakeLibrary()
        var settings = Self.unsigned
        settings.metadata.set(.location, isOn: true)
        _ = try await PhotoSaverShareTests.saver(mode, library: library).save(Self.photo(), settings: settings)
        let file = try #require(await library.added.first?.first?.primary)
        let tags = MetadataFileReader.read(file.data, format: file.format).inventory.tags
        #expect(tags.contains { $0.directory == .gps } == keepsIt)
        #expect(!tags.contains { $0.directory == .exif && $0.tag == 0x927C })
    }

    @Test func aCopyThatFailsWithAndWithoutTheLocationSavesNothing() async {
        let library = FakeLibrary()
        var settings = Self.unsigned
        settings.metadata.set(.location, isOn: true)
        await #expect(throws: CaptureError.metadataNotAllowed) {
            try await PhotoSaverShareTests.saver(.none, library: library).save(Self.photo(), settings: settings)
        }
        #expect(await library.added.isEmpty)
    }

    @Test func aFileThatPassesIsSavedAsTheCameraMadeIt() async throws {
        let library = FakeLibrary()
        let photo = Self.photo(extra: [])
        _ = try await PhotoSaverShareTests.saver(.none, library: library).save(photo, settings: Self.unsigned)
        #expect(await library.added.first?.first?.primary.data == photo.data)
    }

    @Test(arguments: [CopyingDeveloper.Mode.none, .leaksATag, .leaksALocation, .changesTheImage, .addsAByte, .changesTheFormat])
    func aCopyThatCantBeTrustedSavesNothing(mode: CopyingDeveloper.Mode) async {
        let library = FakeLibrary()
        await #expect(throws: CaptureError.metadataNotAllowed) {
            try await PhotoSaverShareTests.saver(mode, library: library).save(Self.photo(), settings: Self.unsigned)
        }
        #expect(await library.added.isEmpty)
    }

    @Test func aDeveloperThatMakesNoCopiesSavesNothing() async {
        let library = FakeLibrary()
        await #expect(throws: CaptureError.metadataNotAllowed) {
            try await PhotoSaverTests.saver(library: library).save(Self.photo(), settings: Self.unsigned)
        }
        #expect(await library.added.isEmpty)
    }
}
