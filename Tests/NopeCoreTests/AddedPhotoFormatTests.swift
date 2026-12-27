import Foundation
import Synchronization
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The app's check of files in a format it added, the way a test asks: what it returns for the
/// captured file, which read-backs it passes, and what it was asked.
final class ScriptedAddedFileChecker: AddedFileChecking {
    /// What ``prepared(_:plan:)`` returns.
    enum Preparation: Sendable {
        /// The file as it was captured.
        case unchanged
        /// The file with these bytes.
        case bytes(Data)
        /// A file in another format.
        case otherFormat
        /// No file.
        case refused
    }

    private let preparation: Preparation
    private let acceptsUnsigned: Bool
    private let acceptsSigned: Bool
    private let asked = Mutex<[Bool]>([])
    private let handed = Mutex<[PhotoFile]>([])

    init(_ preparation: Preparation = .unchanged, acceptsUnsigned: Bool = true, acceptsSigned: Bool = true) {
        self.preparation = preparation
        self.acceptsUnsigned = acceptsUnsigned
        self.acceptsSigned = acceptsSigned
    }

    /// Whether each file it was asked about was signed, in order.
    var questions: [Bool] { asked.withLock { $0 } }
    /// The captured files it was handed, in order.
    var captured: [PhotoFile] { handed.withLock { $0 } }

    func prepared(_ file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        handed.withLock { $0.append(file) }
        switch preparation {
        case .unchanged: return file
        case .bytes(let data): return PhotoFile(format: file.format, data: data)
        case .otherFormat: return PhotoFile(format: file.format == .jpeg ? .heif : .jpeg, data: file.data)
        case .refused: return nil
        }
    }

    func accepts(_ readBack: MetadataReadBack, signed: Bool, plan: MetadataPlan) -> Bool {
        asked.withLock { $0.append(signed) }
        return signed ? acceptsSigned : acceptsUnsigned
    }
}

/// A photo format an app adds (``AddedPhotoFormat``): the value, the request, the camera model's
/// choice and what it turns off, and saving with the app's own file check.
@MainActor
struct AddedPhotoFormatTests {
    nonisolated static let small = PhotoDimensions(width: 4032, height: 3024)
    nonisolated static let large = PhotoDimensions(width: 8064, height: 6048)

    /// A format whose file is a DNG the camera may merge frames into, at two sizes.
    nonisolated static let merged = AddedPhotoFormat(id: "merged-raw", container: .raw, mayMergeFrames: true, sizes: [small, large])!
    /// A format whose file is a HEIF from one frame, with no size of its own.
    nonisolated static let single = AddedPhotoFormat(id: "single.heif_1", container: .heif, mayMergeFrames: false)!

    /// ``ManualFixtures/wide`` with both formats; the camera's first lens.
    nonisolated static let wide = Lens(
        id: "wide", kind: .wide, bayerRAWFormat: "bgg4", isoRange: 50...6400, exposureDurationRange: 0.0001...1,
        aperture: .fixed(1.8), maxBracketedPhotoCount: 5, manualControls: ManualFixtures.full,
        distortionCorrection: .turnedOff, addedFormats: [merged, single])
    /// A lens without Bayer RAW that offers no added format.
    nonisolated static let tele = Lens(id: "tele", kind: .telephoto, bayerRAWFormat: nil, distortionCorrection: .turnedOff)

    /// A started camera on ``wide``, whose saver checks added formats with `checker`.
    func makeCamera(checker: ScriptedAddedFileChecker? = ScriptedAddedFileChecker(), library: FakeLibrary = FakeLibrary()) async
        -> (model: CameraModel, backend: GatedLensBackend)
    {
        let backend = GatedLensBackend(lenses: [Self.wide, Self.tele])
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend,
            saver: CameraModelTests.saver(library: library).checkingAddedFormats(with: checker), sleep: { _ in },
            deviceStatusReader: FakeStatusReader(bytes: nil))
        model.comparison.renderer = RecordingRenderer()
        await model.send(.start)
        return (model, backend)
    }

    /// The photo the model saved last, or `nil` when its last capture didn't end in one.
    static func saved(_ model: CameraModel) -> SavedPhoto? {
        if case .saved(let photo) = model.captureStatus { return photo }
        return nil
    }

    // MARK: - The value

    @Test(arguments: [
        ("a", true), ("Wide-Gamut_RAW.2", true), (String(repeating: "x", count: 64), true), ("", false),
        (String(repeating: "x", count: 65), false), ("two words", false), ("naïve", false), ("a/b", false),
    ])
    nonisolated func anIdentifierIsShortPlainText(text: String, isAllowed: Bool) {
        #expect(AddedPhotoFormat.isIdentifier(text) == isAllowed)
        #expect((AddedPhotoFormat(id: text, container: .heif, mayMergeFrames: true) != nil) == isAllowed)
    }

    @Test nonisolated func aFormatKeepsWhatTheAppSaysOfIt() {
        #expect(Self.merged.id == "merged-raw")
        #expect(Self.merged.container == .raw)
        #expect(Self.merged.mayMergeFrames)
        #expect(Self.merged.sizes == [Self.small, Self.large])
        #expect(Self.single.sizes.isEmpty)
        #expect(!Self.single.mayMergeFrames)
    }

    @Test nonisolated func onlyASizeTheFormatOffersIsAskedFor() {
        #expect(Self.merged.size(for: Self.large) == Self.large)
        #expect(Self.merged.size(for: PhotoDimensions(width: 1, height: 1)) == nil)
        #expect(Self.merged.size(for: nil) == nil)
        #expect(Self.single.size(for: Self.large) == nil)
        let choice = AddedFormatChoice(id: "merged-raw", size: Self.large)
        #expect(choice.id == "merged-raw" && choice.size == Self.large)
        #expect(AddedFormatChoice(id: "merged-raw").size == nil)
    }

    @Test nonisolated func aLensListsTheFormatsItOffers() {
        #expect(Self.wide.addedFormats == [Self.merged, Self.single])
        #expect(Self.wide.addedFormat(withID: "single.heif_1") == Self.single)
        #expect(Self.wide.addedFormat(withID: "other") == nil)
        #expect(Self.wide.addedFormat(withID: nil) == nil)
        #expect(Self.tele.addedFormats.isEmpty)
        #expect(Self.tele.addedFormat(withID: "merged-raw") == nil)
    }

    @Test nonisolated func anAddedFormatIsNeitherOfThePackagesOwn() {
        let format = CaptureFormat.added(Self.merged)
        #expect(format.addedFormat == Self.merged)
        #expect(!format.isBayerRAW)
        #expect(!format.isProcessedFallback)
        #expect(!format.isProcessedByChoice(on: Self.wide))
        #expect(CaptureFormat.bayerRAW(pixelFormat: "bgg4").addedFormat == nil)
        #expect(!CaptureFormat.bayerRAW(pixelFormat: "bgg4").isProcessedFallback)
        #expect(CaptureFormat.processedFallback(.heif).addedFormat == nil)
        #expect(CaptureFormat.processedFallback(.heif).isProcessedFallback)
        #expect(CaptureFormat.processedFallback(.heif).isProcessedByChoice(on: Self.wide))
        #expect(!CaptureFormat.processedFallback(.heif).isProcessedByChoice(on: Self.tele))
    }

    @Test nonisolated func aRequestAsksForTheChosenFormatOnlyWhereTheLensOffersIt() {
        let chosen = CaptureRequest(
            lens: Self.wide, photoSize: Self.small, preference: .bayerRAWWhereAvailable,
            addedFormat: AddedFormatChoice(id: "merged-raw", size: Self.large))
        #expect(chosen.format == .added(Self.merged))
        #expect(chosen.photoSize == Self.large)
        // A size the format doesn't offer, and the lens's own size, are not asked for.
        let unsized = CaptureRequest(
            lens: Self.wide, photoSize: Self.small, preference: .bayerRAWWhereAvailable,
            addedFormat: AddedFormatChoice(id: "single.heif_1", size: Self.large))
        #expect(unsized.format == .added(Self.single))
        #expect(unsized.photoSize == nil)
        for choice in [AddedFormatChoice(id: "other"), nil] {
            let own = CaptureRequest(
                lens: Self.wide, photoSize: Self.small, preference: .bayerRAWWhereAvailable, addedFormat: choice)
            #expect(own.format == .bayerRAW(pixelFormat: "bgg4"))
            #expect(own.photoSize == Self.small)
        }
        let other = CaptureRequest(
            lens: Self.tele, preference: .bayerRAWWhereAvailable, addedFormat: AddedFormatChoice(id: "merged-raw"))
        #expect(other.format == .processedFallback(.heif))
    }

    @Test nonisolated func aFileKeepsItsMarkAndSaysWhenFramesMayBeMerged() {
        let plain = PhotoFile(format: .heif, data: Data([1]))
        #expect(plain.addedFormat == nil)
        #expect(!plain.holdsMergedFrames)
        #expect(PhotoFile(format: .heif, data: Data([1]), isProcessedByDevice: true, mayMergeFrames: true).holdsMergedFrames)
        let copy = plain.inAddedFormat(Self.merged)
        #expect(copy.addedFormat == Self.merged)
        #expect(copy.data == plain.data)
        // A copy developed from a merged photo holds merged frames, though no camera made the copy.
        #expect(!copy.mayMergeFrames && copy.holdsMergedFrames)
        #expect(!plain.inAddedFormat(Self.single).holdsMergedFrames)
        #expect(copy.inAddedFormat(nil).addedFormat == nil)
        let styled = copy.applying(AppliedPictureStyle(name: "Style", hasToneCurve: false))
        #expect(styled.addedFormat == Self.merged)
        // A signer's new file gets the marks back: the copy its format, the captured file both.
        let signed = PhotoFile(format: .heif, data: Data([2]))
        #expect(PhotoSaver.keepingAddedMarks(of: plain, on: signed).addedFormat == nil)
        #expect(PhotoSaver.keepingAddedMarks(of: copy, on: signed).addedFormat == Self.merged)
        #expect(!PhotoSaver.keepingAddedMarks(of: copy, on: signed).isProcessedByDevice)
        #expect(!PhotoSaver.isAddedCapture(copy))
        #expect(!PhotoSaver.isAddedCapture(PhotoFile(format: .heif, data: Data(), isProcessedByDevice: true)))
        #expect(PhotoSaver.isAddedCapture(PhotoFile(format: .heif, data: Data(), isProcessedByDevice: true).inAddedFormat(Self.single)))
    }

    @Test nonisolated func choosingAFormatIsAnActionOfTheAppNotOfThePerson() {
        #expect(!CameraIntent.setAddedFormat(AddedFormatChoice(id: "merged-raw")).isActivity)
        #expect(!CameraIntent.setAddedFormat(nil).isActivity)
    }

    // MARK: - The camera model

    @Test func aChoiceMadeBeforeTheCameraStartsIsUsedFromItsFirstStart() async {
        let backend = GatedLensBackend(lenses: [Self.wide, Self.tele])
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in },
            deviceStatusReader: FakeStatusReader(bytes: nil))
        #expect(model.addedFormat == nil)
        #expect(model.offeredAddedFormats.isEmpty)
        #expect(!model.addedFormatChangeRestartsCamera(AddedFormatChoice(id: "merged-raw")))
        await model.send(.setAddedFormat(AddedFormatChoice(id: "merged-raw", size: Self.large)))
        #expect(model.addedFormatChoice == AddedFormatChoice(id: "merged-raw", size: Self.large))
        #expect(await backend.startFormats.isEmpty)
        await model.send(.start)
        #expect(await backend.startFormats == [.added(Self.merged)])
        #expect(await backend.startSizes == [Self.large])
        #expect(model.addedFormat == Self.merged)
        #expect(model.captureFormat == .added(Self.merged))
        #expect(model.offeredAddedFormats == [Self.merged, Self.single])
    }

    @Test func aChoiceRestartsTheCameraAndTheNextPhotoIsTakenAndSavedInIt() async throws {
        let library = FakeLibrary()
        let (model, backend) = await makeCamera(library: library)
        #expect(model.addedFormat == nil)
        await model.send(.setAddedFormat(AddedFormatChoice(id: "single.heif_1")))
        #expect(model.addedFormat == Self.single)
        #expect(await backend.startFormats == [.bayerRAW(pixelFormat: "bgg4"), .added(Self.single)])
        await model.send(.capture)
        #expect(await backend.shotFormats == [.added(Self.single)])
        let saved = try #require(Self.saved(model))
        #expect(saved.addedFormat == Self.single)
        #expect(saved.formats == [.heif])
        #expect(!saved.isProcessedFallback)
        #expect(await library.added.first?.first?.primary.addedFormat == Self.single)

        // Another size of the same format restarts the camera too; the same choice doesn't.
        await model.send(.setAddedFormat(AddedFormatChoice(id: "merged-raw", size: Self.small)))
        await model.send(.setAddedFormat(AddedFormatChoice(id: "merged-raw", size: Self.large)))
        await model.send(.setAddedFormat(AddedFormatChoice(id: "merged-raw", size: Self.large)))
        #expect(await backend.startSizes.suffix(2) == [Self.small, Self.large])
        #expect(await backend.startFormats.count == 4)

        // Back to the package's own format.
        await model.send(.setAddedFormat(nil))
        #expect(model.addedFormat == nil)
        #expect(model.addedFormatChoice == nil)
        #expect(await backend.startFormats.last == .bayerRAW(pixelFormat: "bgg4"))
        await model.send(.capture)
        #expect(Self.saved(model)?.addedFormat == nil)
    }

    @Test func aFormatTheLensDoesNotOfferIsKeptForALensThatDoes() async {
        let (model, backend) = await makeCamera()
        await model.send(.selectLens(Self.tele.id))
        let starts = await backend.startFormats.count
        await model.send(.setAddedFormat(AddedFormatChoice(id: "merged-raw")))
        #expect(model.addedFormatChoice == AddedFormatChoice(id: "merged-raw"))
        #expect(model.addedFormat == nil)
        #expect(model.offeredAddedFormats.isEmpty)
        #expect(await backend.startFormats.count == starts)
        await model.send(.selectLens(Self.wide.id))
        #expect(model.addedFormat == Self.merged)
        #expect(await backend.startFormats.last == .added(Self.merged))
    }

    @Test func videoIsNeverRecordedInAnAddedFormat() async {
        let backend = ScriptedVideoBackend(
            capabilities: DeviceCapabilities(lenses: [Self.wide]))
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        #expect(model.video.isOn)
        await model.send(.setAddedFormat(AddedFormatChoice(id: "merged-raw")))
        #expect(model.addedFormatChoice == AddedFormatChoice(id: "merged-raw"))
        #expect(model.addedFormat == nil)
        #expect(model.manual.takesExposureBrackets)
        #expect(await backend.photoStarts.allSatisfy { $0.format.addedFormat == nil })
        // Back in Photo, the camera starts in the format that was chosen.
        await model.send(.video(.setMode(.photo)))
        #expect(model.addedFormat == Self.merged)
        #expect(await backend.photoStarts.last?.format == .added(Self.merged))
    }

    @Test func aChangeWhileAPhotoIsTakenWaitsForIt() async {
        let (model, backend) = await makeCamera()
        await backend.setHoldsCapture(true)
        let photo = Task { await model.send(.capture) }
        await waitForActor { await backend.isCaptureHeld }
        #expect(!model.canChangePhotoSize)
        await model.send(.setAddedFormat(AddedFormatChoice(id: "single.heif_1")))
        // A second change while waiting replaces the first, with the one wait.
        let wait = model.pendingAddedFormatWait
        await model.send(.setAddedFormat(AddedFormatChoice(id: "merged-raw")))
        #expect(model.addedFormatChoice == nil)
        #expect(model.pendingAddedFormatChoice == .some(AddedFormatChoice(id: "merged-raw")))
        #expect(model.pendingAddedFormatWait == wait)
        #expect(await backend.startFormats.count == 1)
        await backend.releaseCapture()
        await photo.value
        // The photo in flight was taken in the format it was asked in.
        #expect(await backend.shotFormats == [.bayerRAW(pixelFormat: "bgg4")])
        await wait?.value
        #expect(model.addedFormat == Self.merged)
        #expect(model.pendingAddedFormatChoice == nil)
        #expect(model.pendingAddedFormatWait == nil)
        #expect(await backend.startFormats == [.bayerRAW(pixelFormat: "bgg4"), .added(Self.merged)])
    }

    @Test func aWaitingChangeIsDroppedByOneThatRestartsNothing() async {
        let (model, backend) = await makeCamera()
        await backend.setHoldsCapture(true)
        let photo = Task { await model.send(.capture) }
        await waitForActor { await backend.isCaptureHeld }
        await model.send(.setAddedFormat(AddedFormatChoice(id: "single.heif_1")))
        let wait = model.pendingAddedFormatWait
        // No format again is what the camera already runs with, so nothing waits any more.
        await model.send(.setAddedFormat(nil))
        #expect(model.pendingAddedFormatChoice == nil)
        await backend.releaseCapture()
        await photo.value
        await wait?.value
        #expect(model.addedFormat == nil)
        #expect(await backend.startFormats.count == 1)
    }

    @Test func anAddedFormatTakesNoExposureBracket() async {
        let (model, backend) = await makeCamera()
        await model.send(.manual(.setBracket(BracketSettings(frameCount: 3, step: 1, order: .meteredFirst))))
        #expect(model.manual.bracket != nil)
        #expect(!model.manual.bracketFrameCounts.isEmpty)
        await model.send(.setAddedFormat(AddedFormatChoice(id: "merged-raw")))
        #expect(!model.manual.takesExposureBrackets)
        #expect(model.manual.bracket == nil)
        #expect(model.manual.bracketFrameCounts.isEmpty)
        await model.send(.capture)
        #expect(await backend.brackets == 0)
        #expect(await backend.shotFormats == [.added(Self.merged)])
        await model.send(.setAddedFormat(nil))
        #expect(model.manual.takesExposureBrackets)
        #expect(!model.manual.bracketFrameCounts.isEmpty)
    }

    @Test func anAddedFormatTakesNoComparisonShot() async {
        let (model, _) = await makeCamera()
        await model.send(.comparison(.setOn(true)))
        #expect(model.comparisonAppliesToNextPhoto)
        await model.send(.setAddedFormat(AddedFormatChoice(id: "single.heif_1")))
        #expect(model.comparison.isOn)
        #expect(!model.comparisonAppliesToNextPhoto)
        await model.send(.capture)
        #expect(model.comparison.state == .idle)
        #expect(Self.saved(model)?.addedFormat == Self.single)
    }

    @Test func distortionCorrectionIsNotThePackagesToSetInAnAddedFormat() async {
        let (model, backend) = await makeCamera()
        await model.send(.selectLens(Self.tele.id))
        #expect(model.selectedLensDistortionCorrection == .turnedOff)
        await model.send(.selectLens(Self.wide.id))
        await model.send(.setAddedFormat(AddedFormatChoice(id: "single.heif_1")))
        let starts = await backend.startFormats.count
        #expect(model.selectedLensDistortionCorrection == nil)
        await model.send(.setDistortionCorrection(true))
        #expect(model.correctsDistortion)
        #expect(await backend.startFormats.count == starts)
    }

    // MARK: - Saving

    /// A captured photo in an added format, whose file is clean for the documented policy.
    nonisolated static func photo(in format: AddedPhotoFormat, mayMergeFrames: Bool? = nil) -> CapturedPhoto {
        let allowlist = plan().allowlist(for: format.container, signed: false)
        let data: Data =
            switch format.container {
            case .raw: CleanFiles.dng(for: allowlist)
            case .heif: FakeFiles.heif(for: allowlist)
            case .jpeg: CleanFiles.jpeg(for: allowlist)
            }
        return CapturedPhoto(
            data: data, format: .added(format), lensID: "wide", dimensions: PhotoDimensions(width: 4, height: 3),
            exposureDuration: nil, iso: nil, rawImageData: nil, isProcessedByChoice: false,
            mayMergeFrames: mayMergeFrames ?? format.mayMergeFrames)
    }

    nonisolated static func plan() -> MetadataPlan {
        MetadataPlan(
            settings: MetadataSettings(), appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
    }

    /// RAW, HEIF and JPEG, unsigned unless `signs`.
    nonisolated static func settings(signs: Bool = false, formats: Set<PhotoFormat> = [.raw, .heif, .jpeg]) -> SaveSettings {
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.metadata.signsPhotos = signs
        for format in PhotoFormat.allCases { settings.setFormat(format, isSelected: formats.contains(format)) }
        return settings
    }

    /// Every file the library was given, in order.
    nonisolated static func files(in library: FakeLibrary) async -> [PhotoFile] {
        (await library.added.first ?? []).flatMap { [$0.primary] + ($0.alternate.map { [$0] } ?? []) }
    }

    @Test nonisolated func withoutTheAppsCheckAPhotoInAnAddedFormatIsNeverSaved() async {
        let library = FakeLibrary()
        for saver in [PhotoSaverTests.saver(library: library), PhotoSaverTests.saver(library: library).checkingAddedFormats(with: nil)] {
            await #expect(throws: CaptureError.metadataNotAllowed) {
                try await saver.save(Self.photo(in: Self.single), settings: Self.settings())
            }
        }
        #expect(await library.added.isEmpty)
    }

    @Test(arguments: [ScriptedAddedFileChecker.Preparation.refused, .otherFormat])
    nonisolated func aFileTheAppsCheckDoesNotPrepareIsNeverSaved(preparation: ScriptedAddedFileChecker.Preparation) async {
        let library = FakeLibrary()
        let checker = ScriptedAddedFileChecker(preparation)
        await #expect(throws: CaptureError.metadataNotAllowed) {
            try await PhotoSaverTests.saver(library: library).checkingAddedFormats(with: checker).save(
                Self.photo(in: Self.single), settings: Self.settings())
        }
        #expect(await library.added.isEmpty)
        #expect(checker.questions.isEmpty)
    }

    @Test nonisolated func aFileTheAppsCheckRefusesIsNeverSaved() async {
        let library = FakeLibrary()
        let checker = ScriptedAddedFileChecker(acceptsUnsigned: false)
        await #expect(throws: CaptureError.metadataNotAllowed) {
            try await PhotoSaverTests.saver(library: library).checkingAddedFormats(with: checker).save(
                Self.photo(in: Self.single), settings: Self.settings())
        }
        #expect(await library.added.isEmpty)
        #expect(checker.questions == [false])
    }

    /// The file is handed over marked as what it is, the prepared bytes are what is saved, and
    /// the package's own allowlist is not applied to it: the prepared file here holds a block the
    /// documented policy would refuse.
    @Test nonisolated func aFileThatIsNotADNGIsSavedAsTheAppsCheckPreparedIt() async throws {
        let library = FakeLibrary()
        let prepared = FakeFiles.heif(for: Self.plan().allowlist(for: .heif, signed: false), extraTopLevel: [HEIFBuilder.manifestBox([7])])
        let checker = ScriptedAddedFileChecker(.bytes(prepared))
        let developer = FakeDeveloper()
        let photo = Self.photo(in: Self.single, mayMergeFrames: true)
        let saved = try await PhotoSaverTests.saver(developer: developer, library: library)
            .checkingAddedFormats(with: checker).save(photo, settings: Self.settings())
        let handed = try #require(checker.captured.first)
        #expect(handed.data == photo.data)
        #expect(handed.addedFormat == Self.single)
        #expect(handed.isProcessedByDevice && handed.mayMergeFrames)
        #expect(checker.questions == [false])
        #expect(saved.formats == [.heif])
        #expect(saved.addedFormat == Self.single)
        #expect(!saved.isProcessedFallback)
        #expect(saved.signature == .unsigned(.turnedOff))
        let files = await Self.files(in: library)
        #expect(files.map(\.data) == [prepared])
        #expect(files.first?.addedFormat == Self.single)
        #expect(files.first?.isProcessedByDevice == true)
        // This capture may have merged frames, whatever the format says of itself.
        #expect(files.first?.mayMergeFrames == true)
        #expect(await developer.developments.formats.isEmpty)
    }

    @Test nonisolated func aSignedFileIsCheckedByTheAppToo() async throws {
        let library = FakeLibrary()
        let checker = ScriptedAddedFileChecker()
        let saved = try await PhotoSaverTests.saver(signer: FakeSigner(), library: library)
            .checkingAddedFormats(with: checker).save(Self.photo(in: Self.single), settings: Self.settings(signs: true))
        #expect(saved.signature == .signed)
        #expect(checker.questions == [false, true])
        let file = try #require(await Self.files(in: library).first)
        #expect(file.data.suffix(26) == Data(HEIFBuilder.manifestBox([1, 2])))
        // The signer returned a new file; it is still marked.
        #expect(file.addedFormat == Self.single)
    }

    @Test nonisolated func aSignedFileTheAppRefusesIsSavedUnsigned() async throws {
        let library = FakeLibrary()
        let checker = ScriptedAddedFileChecker(acceptsSigned: false)
        let photo = Self.photo(in: Self.single)
        let saved = try await PhotoSaverTests.saver(signer: FakeSigner(), library: library)
            .checkingAddedFormats(with: checker).save(photo, settings: Self.settings(signs: true))
        #expect(saved.signature == .unsigned(.signedFileFailedCheck))
        #expect(await Self.files(in: library).map(\.data) == [photo.data])
    }

    /// The DNG is the app's to check; its copies are the package's, developed and checked as every
    /// copy is, and marked as coming from the added format.
    @Test nonisolated func aDNGIsSavedWithCopiesThePackageDevelops() async throws {
        let library = FakeLibrary()
        let checker = ScriptedAddedFileChecker()
        let developer = FakeDeveloper()
        let photo = Self.photo(in: Self.merged)
        let saved = try await PhotoSaverTests.saver(developer: developer, library: library)
            .checkingAddedFormats(with: checker).save(photo, settings: Self.settings())
        #expect(saved.formats == [.raw, .heif, .jpeg])
        #expect(saved.addedFormat == Self.merged)
        #expect(await developer.developments.formats == [.heif, .jpeg])
        // Only the captured file is the app's to pass.
        #expect(checker.questions == [false])
        let files = await Self.files(in: library)
        #expect(files.map(\.format) == [.raw, .heif, .jpeg])
        #expect(files.allSatisfy { $0.addedFormat == Self.merged })
        #expect(files.map(\.isProcessedByDevice) == [true, false, false])
        #expect(files.map(\.holdsMergedFrames) == [true, true, true])
        #expect(files.first?.data == photo.data)
    }

    @Test nonisolated func withoutRAWSelectedOnlyTheCopiesAreSaved() async throws {
        let library = FakeLibrary()
        let checker = ScriptedAddedFileChecker()
        let saved = try await PhotoSaverTests.saver(library: library).checkingAddedFormats(with: checker).save(
            Self.photo(in: Self.merged), settings: Self.settings(formats: [.heif]))
        #expect(saved.formats == [.heif])
        #expect(saved.addedFormat == Self.merged)
        // The DNG was still prepared by the app before anything was developed from it.
        #expect(checker.captured.count == 1)
        #expect(checker.questions.isEmpty)
        #expect(await Self.files(in: library).map(\.isProcessedByDevice) == [false])
    }

    /// No preview, picture style or lens correction instructions are written into the app's DNG:
    /// the developer that would write a style and a preview is never asked, and the file is saved
    /// byte for byte.
    @Test nonisolated func thePackageWritesNothingIntoTheAppsDNG() async throws {
        let library = FakeLibrary()
        let style = try PhotoSaverStyleTests.style()
        var settings = PhotoSaverStyleTests.settings(style: style, alsoSaveUnmodified: true)
        settings.metadata.setRemovesAllOptionalDetails(false)
        settings.metadata.set(.lensCorrections, isOn: true)
        let developer = LookDeveloper(makesPreview: true)
        let source = Self.photo(in: Self.merged)
        let photo = CapturedPhoto(
            data: source.data, format: source.format, lensID: "wide", dimensions: source.dimensions, exposureDuration: nil,
            iso: nil, rawImageData: nil, lensCorrections: OpcodeLists.list(OpcodeLists.vignette()),
            isProcessedByChoice: false, mayMergeFrames: true)
        let saver = PhotoSaver(
            developer: developer, signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0",
            softwareName: TestBrand.softwareName, metadataPolicy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
            viewer: TestConfiguration.viewer, pictureStyleOptions: PhotoSaverStyleTests.options, dngLook: DNGLookSaveTests.look
        ).checkingAddedFormats(with: ScriptedAddedFileChecker())
        let saved = try await saver.save(photo, settings: settings)
        #expect(developer.log.recorded.isEmpty)
        let assets = await library.added.first ?? []
        let files = assets.map(\.primary)
        #expect(files.first?.data == photo.data)
        // RAW, the two styled copies, and their two unmodified copies, all from the added format.
        #expect(saved.formats == [.raw, .heif, .jpeg])
        #expect(files.count == 5)
        #expect(files.allSatisfy { $0.addedFormat == Self.merged })
        #expect(files.compactMap(\.pictureStyle).count == 2)
    }

    @Test nonisolated func anAddedFormatsFileHasNoCopyWithoutDetails() async throws {
        let captured = PhotoFile(format: .heif, data: Self.photo(in: Self.single).data, isProcessedByDevice: true)
        let saver = PhotoSaver(
            developer: CopyingDeveloper(), signer: nil, reader: BytesReader(), library: FakeLibrary(), appVersion: "0.2.0",
            softwareName: TestBrand.softwareName, metadataPolicy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
            viewer: TestConfiguration.viewer)
        #expect(saver.detailFreeCopies(of: [captured.inAddedFormat(Self.single)], metadata: MetadataSettings()) == .failed(.couldNotMake))
    }

    // MARK: - The simulated camera

    @Test nonisolated func theSimulatedCameraTakesAnAddedFormat() async throws {
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: DeviceCapabilities(lenses: [Self.wide]),
            capturePreference: .bayerRAWWhereAvailable)
        for format in [Self.merged, Self.single] {
            let request = CaptureRequest(
                lens: Self.wide, preference: .bayerRAWWhereAvailable, addedFormat: AddedFormatChoice(id: format.id))
            let photo = try await backend.capturePhoto(request)
            #expect(photo.format == CaptureFormat.added(format))
            #expect(photo.mayMergeFrames == format.mayMergeFrames)
            #expect(photo.rawImageData == nil)
        }
    }
}
