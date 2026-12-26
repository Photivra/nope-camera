import Foundation
import NopeCore
import Testing

/// Develops clean files for the plan it is given, or throws.
struct FakeDeveloper: PhotoDeveloping {
    var error: CaptureError?
    /// Holds each development until the test opens it, so a test can see the saving state.
    var gate: DevelopGate?
    /// Records the format of every development.
    var developments = FormatRecorder()

    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        await developments.record(format)
        if let gate { await gate.wait() }
        if let error { throw error }
        let allowlist = metadata.allowlist(for: format, signed: false)
        switch format {
        case .jpeg: return PhotoFile(format: .jpeg, data: CleanFiles.jpeg(for: allowlist))
        default: return PhotoFile(format: format, data: FakeFiles.heif(for: allowlist))
        }
    }
}

/// Holds developments until the test opens it.
actor DevelopGate {
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    /// Returns once the gate is open.
    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    /// Opens the gate and lets every held development go.
    func open() {
        isOpen = true
        for continuation in waiting { continuation.resume() }
        waiting = []
    }
}

/// Records the formats a developer was asked for.
actor FormatRecorder {
    private(set) var formats: [PhotoFormat] = []

    func record(_ format: PhotoFormat) {
        formats.append(format)
    }
}

enum FakeFiles {
    /// A clean HEIF: one image item and an EXIF item with the allowed tags.
    static func heif(for allowlist: MetadataAllowlist, extraTopLevel: [[UInt8]] = []) -> Data {
        let tiff = TIFFBuilder.build(CleanFiles.tiff(for: allowlist))
        return HEIFBuilder.build(
            items: [.init(id: 1, type: "hvc1"), .init(id: 2, type: "Exif", data: HEIFBuilder.exifItem(tiff))],
            extraTopLevel: extraTopLevel)
    }
}

/// Signs by adding the format's Content Credentials block, or fails for chosen formats.
struct FakeSigner: PhotoSigning {
    struct Failure: Error {}
    var failing: Set<PhotoFormat> = []
    /// Whether signing also changes the RAW image data (it must never do that).
    var changesRawData = false
    /// Whether the signed files fail the read-back, like a signed DNG ImageIO can't open.
    var breaksFiles: Set<PhotoFormat> = []
    /// The settings the RAW was captured with, which the signed RAW is rebuilt for.
    var rawSettings = MetadataSettings()
    /// The manifest summary each signed file carries.
    var summary: ContentCredentialsSummary?

    func sign(_ file: PhotoFile) async throws -> PhotoFile {
        if failing.contains(file.format) { throw Failure() }
        var data = [UInt8](file.data)
        switch file.format {
        case .raw:
            let root = CleanFiles.tiff(
                for: MetadataPlan(settings: rawSettings, appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false))
            root.entries.append((0xCD41, .bytes(Array("c2pa".utf8))))
            if changesRawData { root.entries.removeAll { $0.0 == 0x0111 }; root.entries.append((0x0111, .blobs([[9]]))) }
            data = TIFFBuilder.build(root)
        case .jpeg:
            data.insert(contentsOf: [0xFF, 0xEB, 0, 4, 0x4A, 0x50], at: 2)
        case .heif:
            data += HEIFBuilder.box("uuid", [1, 2])
        }
        if breaksFiles.contains(file.format) { data = Array(data.prefix(8)) }
        return PhotoFile(format: file.format, data: Data(data), contentCredentials: summary)
    }
}

/// Reads with the project reader only (ImageIO is tested in NopeDevelop), or throws.
struct BytesReader: MetadataReading {
    var error: CaptureError?
    var imageIOKeys: [ImageIOKey] = []

    func readBack(_ file: PhotoFile) throws(CaptureError) -> MetadataReadBack {
        if let error { throw error }
        return MetadataReadBack(file: MetadataFileReader.read(file.data, format: file.format), imageIOKeys: imageIOKeys)
    }
}

/// Records what is added, or throws.
actor FakeLibrary: PhotoLibrary {
    let error: CaptureError?
    /// How many adds succeed before `error` is thrown.
    let failsAfter: Int
    private(set) var added: [[PhotoLibraryAsset]] = []

    init(error: CaptureError? = nil, failsAfter: Int = 0) {
        self.error = error
        self.failsAfter = failsAfter
    }

    func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError) {
        if let error, added.count >= failsAfter { throw error }
        added.append(assets)
    }
}

struct PhotoSaverTests {
    static let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")

    /// A captured RAW whose DNG is clean for the settings.
    static func rawPhoto(_ settings: MetadataSettings = MetadataSettings()) -> CapturedPhoto {
        let allowlist = MetadataPlan(settings: settings, appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false)
        return CapturedPhoto(
            data: CleanFiles.dng(for: allowlist), format: .bayerRAW(pixelFormat: "bgg4"), lensID: "wide",
            dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: nil, iso: nil,
            rawImageData: Data(CleanFiles.rawImageData), isProcessedByChoice: false, mayMergeFrames: false)
    }

    static func saver(
        developer: FakeDeveloper = FakeDeveloper(), signer: FakeSigner? = nil, reader: BytesReader = BytesReader(),
        library: FakeLibrary
    ) -> PhotoSaver {
        PhotoSaver(developer: developer, signer: signer, reader: reader, library: library, appVersion: "0.2.0", softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
    }

    @Test func theRAWClippingMeasuredAtCaptureIsInTheDetails() async throws {
        let photo = Self.rawPhoto()
        let measured = CapturedPhoto(
            data: photo.data, format: photo.format, lensID: photo.lensID, dimensions: photo.dimensions,
            exposureDuration: nil, iso: nil, rawImageData: photo.rawImageData,
            rawClipping: SimulatedCaptureBackend.placeholderClipping, isProcessedByChoice: false, mayMergeFrames: false)
        let saved = try await Self.saver(library: FakeLibrary()).save(measured, settings: SaveSettings.rawPlusHEIFSigned)
        #expect(saved.details?.rawClipping == SimulatedCaptureBackend.placeholderClipping)
        let unmeasured = try await Self.saver(library: FakeLibrary()).save(photo, settings: SaveSettings.rawPlusHEIFSigned)
        #expect(unmeasured.details?.rawClipping == nil)
    }

    @Test func rawPlusHEIFIsSavedAsOnePairedAsset() async throws {
        let library = FakeLibrary()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.metadata.signsPhotos = false
        let saved = try await Self.saver(library: library).save(Self.rawPhoto(), settings: settings)
        #expect(saved.formats == [.raw, .heif])
        #expect(saved.signature == .unsigned(.turnedOff))
        #expect(!saved.isProcessedFallback)
        #expect(Set(saved.metadata.keys) == [.raw, .heif])
        let assets = await library.added
        #expect(assets.count == 1)
        #expect(assets.first?.map(\.primary.format) == [.raw, .heif])
        #expect(assets.first?.allSatisfy { $0.alternate == nil } == true)
    }

    @Test func everyFormatAndEveryCustomSwitchSaves() async throws {
        let library = FakeLibrary()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.setFormat(.jpeg, isSelected: true)
        settings.metadata.setRemovesAllOptionalDetails(false)
        for item in MetadataItem.allCases { settings.metadata.set(item, isOn: true) }
        settings.metadata.ownerName = "A. Person"
        let saved = try await Self.saver(signer: FakeSigner(rawSettings: settings.metadata), library: library).save(
            Self.rawPhoto(settings.metadata), settings: settings)
        #expect(saved.formats == [.raw, .heif, .jpeg])
        #expect(saved.signature == .signed)
        let assets = await library.added.first ?? []
        #expect(assets.map(\.primary.format) == [.raw, .heif, .jpeg])
    }

    /// Each copy is developed with the developer's own development (the app's
    /// `DevelopmentOptions`): the save settings choose no tone curve (#353).
    @Test func eachCopyIsDevelopedOnce() async throws {
        let developer = FakeDeveloper()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.setFormat(.jpeg, isSelected: true)
        _ = try await Self.saver(developer: developer, library: FakeLibrary()).save(Self.rawPhoto(), settings: settings)
        #expect(await developer.developments.formats == [.heif, .jpeg])
    }

    @Test func noSignerSavesUnsignedAndSaysSo() async throws {
        let saved = try await Self.saver(library: FakeLibrary()).save(Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(saved.signature == .unsigned(.unavailable))
    }

    @Test func aSigningFailureSavesUnsignedAndSaysSo() async throws {
        let saved = try await Self.saver(signer: FakeSigner(failing: [.heif]), library: FakeLibrary()).save(
            Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(saved.signature == .unsigned(.failed))
    }

    /// A signed file that changed the RAW data fails the read-back, so it is never saved: the
    /// unsigned DNG, which passed, is saved instead, and the status says it isn't signed.
    @Test func aSignerThatChangesTheRAWDataIsNeverSaved() async throws {
        let library = FakeLibrary()
        let photo = Self.rawPhoto()
        let saved = try await Self.saver(signer: FakeSigner(changesRawData: true), library: library).save(
            photo, settings: SaveSettings.rawPlusHEIFSigned)
        #expect(saved.signature == .unsigned(.signedFileFailedCheck))
        let added = await library.added.first
        #expect(added?.first?.primary.data == photo.data)
        // The HEIF signed fine and is saved signed; the photo as a whole says it isn't signed.
        #expect(added?.last?.primary.data.suffix(10) == Data(HEIFBuilder.box("uuid", [1, 2])))
    }

    /// Issue #66: a signed file that fails the read-back (here one ImageIO couldn't open) is
    /// replaced by its unsigned file, which already passed; an unreadable file is never saved.
    @Test(arguments: [PhotoFormat.raw, .heif, .jpeg])
    func aSignedFileThatFailsTheReadBackFallsBackToItsUnsignedFile(format: PhotoFormat) async throws {
        let library = FakeLibrary()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.setFormat(.jpeg, isSelected: true)
        let photo = Self.rawPhoto()
        let saved = try await Self.saver(signer: FakeSigner(breaksFiles: [format]), library: library).save(
            photo, settings: settings)
        #expect(saved.signature == .unsigned(.signedFileFailedCheck))
        #expect(saved.formats == [.raw, .heif, .jpeg])
        let files = (await library.added.first ?? []).flatMap { [$0.primary] + ($0.alternate.map { [$0] } ?? []) }
        #expect(files.count == 3)
        for file in files {
            let readBack = MetadataFileReader.read(file.data, format: file.format)
            #expect(readBack.inventory.problems.isEmpty, "\(file.format)")
            let isSigned = !readBack.inventory.blocks.filter { $0 == "jpeg:APP11" || $0 == "heif:box:uuid" }.isEmpty
                || readBack.inventory.tags.contains { $0.tag == 0xCD41 }
            #expect(isSigned == (file.format != format), "\(file.format)")
        }
        #expect(saved.metadata[format]?.problems.isEmpty == true)
    }

    /// The first reason a file isn't signed is the one the status gives.
    @Test func theFirstUnsignedReasonIsReported() async throws {
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.setFormat(.jpeg, isSelected: true)
        let signer = FakeSigner(failing: [.heif], breaksFiles: [.raw, .jpeg])
        let saved = try await Self.saver(signer: signer, library: FakeLibrary()).save(Self.rawPhoto(), settings: settings)
        #expect(saved.signature == .unsigned(.signedFileFailedCheck))
        let failingFirst = FakeSigner(failing: [.raw], breaksFiles: [.heif])
        let second = try await Self.saver(signer: failingFirst, library: FakeLibrary()).save(Self.rawPhoto(), settings: settings)
        #expect(second.signature == .unsigned(.failed))
    }

    @Test func aFileWithATagOffTheAllowlistIsNeverSaved() async {
        let library = FakeLibrary()
        let allowlist = MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false)
        let photo = CapturedPhoto(
            data: CleanFiles.dng(for: allowlist, extra: [(.primary, 0xC7FF)]), format: .bayerRAW(pixelFormat: "bgg4"),
            lensID: "wide", dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: nil, iso: nil,
            rawImageData: Data(CleanFiles.rawImageData), isProcessedByChoice: false, mayMergeFrames: false)
        await #expect(throws: CaptureError.metadataNotAllowed) {
            try await Self.saver(library: library).save(photo, settings: SaveSettings.rawPlusHEIFSigned)
        }
        #expect(await library.added.isEmpty)
    }

    @Test func anUnexpectedImageIOKeyIsNeverSaved() async {
        let library = FakeLibrary()
        let reader = BytesReader(imageIOKeys: [ImageIOKey("{MakerApple}", "3")])
        await #expect(throws: CaptureError.metadataNotAllowed) {
            try await Self.saver(reader: reader, library: library).save(Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        }
        #expect(await library.added.isEmpty)
    }

    @Test func readBackAndLibraryErrorsArePassedOn() async {
        await #expect(throws: CaptureError.metadataNotAllowed) {
            try await Self.saver(reader: BytesReader(error: .metadataNotAllowed), library: FakeLibrary()).save(
                Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        }
        await #expect(throws: CaptureError.photosAccessDenied) {
            try await Self.saver(library: FakeLibrary(error: .photosAccessDenied)).save(Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        }
        await #expect(throws: CaptureError.developmentFailed) {
            try await Self.saver(developer: FakeDeveloper(error: .developmentFailed), library: FakeLibrary()).save(
                Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        }
    }

    @Test func rawOnlyAndDevelopedOnlySelections() async throws {
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.setFormat(.heif, isSelected: false)
        #expect(try await Self.saver(library: FakeLibrary()).save(Self.rawPhoto(), settings: settings).formats == [.raw])
        settings.setFormat(.jpeg, isSelected: true)
        settings.setFormat(.raw, isSelected: false)
        let library = FakeLibrary()
        #expect(try await Self.saver(library: library).save(Self.rawPhoto(), settings: settings).formats == [.jpeg])
        #expect(await library.added.first?.first?.alternate == nil)
    }

    /// The saved file carries whether the camera processed it by the app's choice on a lens that
    /// can save RAW, so the signer chooses the claim's sentence from it (decision 211, question 9).
    @Test(arguments: [ProcessedFallback.heif, .jpeg], [false, true])
    func processedFallbackSavesItsOwnFile(fallback: ProcessedFallback, byChoice: Bool) async throws {
        try await processedFallbackSavesItsOwnFile(fallback: fallback, byChoice: byChoice, mayMergeFrames: false)
        try await processedFallbackSavesItsOwnFile(fallback: fallback, byChoice: byChoice, mayMergeFrames: true)
    }

    /// One case of ``processedFallbackSavesItsOwnFile(fallback:byChoice:)``: the saved file also
    /// carries whether its capture let the camera merge frames, for the signed source type
    /// (decision 211, question 9).
    func processedFallbackSavesItsOwnFile(fallback: ProcessedFallback, byChoice: Bool, mayMergeFrames: Bool) async throws {
        let format: PhotoFormat = fallback == .heif ? .heif : .jpeg
        let allowlist = MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: format, signed: false)
        let data = format == .heif ? FakeFiles.heif(for: allowlist) : CleanFiles.jpeg(for: allowlist)
        let photo = CapturedPhoto(
            data: data, format: .processedFallback(fallback), lensID: "tele", dimensions: PhotoDimensions(width: 4, height: 3),
            exposureDuration: nil, iso: nil, isProcessedByChoice: byChoice, mayMergeFrames: mayMergeFrames)
        let library = FakeLibrary()
        let saved = try await Self.saver(library: library).save(photo, settings: SaveSettings.rawPlusHEIFSigned)
        #expect(await library.added.first?.first?.primary.mayMergeFrames == mayMergeFrames)
        #expect(saved.formats == [format])
        #expect(saved.isProcessedFallback)
        // The signer is told the phone processed this file, so its manifest says so.
        #expect(await library.added.first?.first?.primary.isProcessedByDevice == true)
        #expect(await library.added.first?.first?.primary.isProcessedByChoice == byChoice)
        // Without the lens's distortion correction, the details have none.
        #expect(saved.details?.distortionCorrection == nil)
    }

    @Test(arguments: DistortionCorrection.allCases)
    func theLensDistortionCorrectionReachesOnlyAFallbacksDetails(correction: DistortionCorrection) async throws {
        let allowlist = MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .heif, signed: false)
        let fallback = CapturedPhoto(
            data: FakeFiles.heif(for: allowlist), format: .processedFallback(.heif), lensID: "tele",
            dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: nil, iso: nil, isProcessedByChoice: false, mayMergeFrames: false)
        let saver = Self.saver(library: FakeLibrary())
        let saved = try await saver.save(fallback, settings: SaveSettings(), distortionCorrection: correction)
        #expect(saved.details?.distortionCorrection == correction)
        // RAW never has the camera's distortion correction (AVCaptureDevice.h).
        let raw = try await saver.save(Self.rawPhoto(), settings: SaveSettings(), distortionCorrection: correction)
        #expect(raw.details?.distortionCorrection == nil)
    }

    @Test func planUsesTheAppVersion() {
        let plan = Self.saver(library: FakeLibrary()).plan(for: MetadataSettings())
        #expect(plan.appVersion == "0.2.0")
        #expect(plan.settings == MetadataSettings())
    }

    @Test func withoutAPairingEveryFileIsItsOwnAsset() {
        let files = [PhotoFormat.raw, .heif, .jpeg].map { PhotoFile(format: $0, data: Data([1])) }
        #expect(PhotoLibraryAsset.assets(for: files) == files.map { PhotoLibraryAsset(primary: $0) })
    }

    @Test func assetsPairTheRAWWithTheChosenCopyOnly() {
        let raw = PhotoFile(format: .raw, data: Data([1]))
        #expect(!raw.isProcessedByDevice)
        let heif = PhotoFile(format: .heif, data: Data([2]))
        let jpeg = PhotoFile(format: .jpeg, data: Data([3]))
        #expect(PhotoLibraryAsset.assets(for: [raw, jpeg], pairing: .jpeg) == [PhotoLibraryAsset(primary: raw, alternate: jpeg)])
        #expect(PhotoLibraryAsset.assets(for: [raw, jpeg], pairing: .heif) == [PhotoLibraryAsset(primary: raw), PhotoLibraryAsset(primary: jpeg)])
        #expect(PhotoLibraryAsset.assets(for: [raw], pairing: .heif) == [PhotoLibraryAsset(primary: raw)])
        #expect(PhotoLibraryAsset.assets(for: [heif, jpeg], pairing: .heif) == [PhotoLibraryAsset(primary: heif), PhotoLibraryAsset(primary: jpeg)])
        #expect(
            PhotoLibraryAsset.assets(for: [raw, heif, jpeg], pairing: .heif)
                == [PhotoLibraryAsset(primary: raw, alternate: heif), PhotoLibraryAsset(primary: jpeg)])
    }
}
