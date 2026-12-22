import Foundation
import NopeCore
import Testing

/// Develops like ``FakeDeveloper``, and records the rendering of each copy developed on its own
/// (``PerCopyPhotoDeveloping``), as a styled copy is.
struct FakePerCopyDeveloper: PerCopyPhotoDeveloping {
    var base = FakeDeveloper()
    /// Makes the per-copy files, with a look recorder of its own, so ``base`` records only the
    /// copies developed the usual way.
    var perCopyFiles = FakeDeveloper()
    var renderings = RenderingRecorder()

    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        try await base.develop(raw, to: format, metadata: metadata)
    }

    func develop(
        _ raw: PhotoFile, to format: PhotoFormat, rendering: CopyRendering, options: DevelopedFileOptions,
        metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile {
        await renderings.record(rendering)
        return try await perCopyFiles.develop(raw, to: format, metadata: metadata)
    }
}

/// Records the renderings a developer was asked for.
actor RenderingRecorder {
    private(set) var renderings: [CopyRendering] = []

    func record(_ rendering: CopyRendering) {
        renderings.append(rendering)
    }
}

/// Saving with a picture style (plan group PE, decisions PS23 to PS25).
struct PhotoSaverStyleTests {
    static let options = PictureStyleRenderingOptions(tableSpace: .sRGB)

    /// A style imported from an identity table.
    static func style() throws -> PictureStyle {
        var library = PictureStyleLibrary(capacity: 1)
        _ = library.importFiles([
            PictureStyleFile(fileName: "Style.cube", data: CubeText.data(CubeText.threeDimensional(size: 2)))
        ])
        return try #require(library.styles.first)
    }

    /// RAW, HEIF and JPEG, unsigned, with the style chosen.
    static func settings(style: PictureStyle?, toneCurve: Bool = false, alsoSaveUnmodified: Bool = false)
        -> SaveSettings
    {
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.metadata.signsPhotos = false
        settings.setFormat(.jpeg, isSelected: true)
        settings.chosenPictureStyle = style?.id
        settings.pictureStyle = style
        settings.toneCurveWithStyles = toneCurve
        settings.alsoSaveUnmodified = alsoSaveUnmodified
        return settings
    }

    static func saver(
        developer: any PhotoDeveloping, library: FakeLibrary,
        options: PictureStyleRenderingOptions? = Self.options
    ) -> PhotoSaver {
        PhotoSaver(
            developer: developer, signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0",
            softwareName: TestBrand.softwareName, metadataPolicy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
            viewer: TestConfiguration.viewer, pictureStyleOptions: options)
    }

    @Test(arguments: [false, true])
    func aChosenStyleRendersEachCopyWithItsTable(toneCurve: Bool) async throws {
        let style = try Self.style()
        let developer = FakePerCopyDeveloper()
        let library = FakeLibrary()
        let saved = try await Self.saver(developer: developer, library: library).save(
            PhotoSaverTests.rawPhoto(), settings: Self.settings(style: style, toneCurve: toneCurve))
        let expected = CopyRendering.styled(with: style, toneCurve: toneCurve, options: Self.options)
        #expect(await developer.renderings.renderings == [expected, expected])
        #expect(await developer.base.developments.formats.isEmpty)
        #expect(saved.formats == [.raw, .heif, .jpeg])
        #expect(await library.added.first?.count == 2)
        // The photo's details must not say "no tone curve" for a copy that got one (#353).
        let files = (await library.added.first ?? []).flatMap { [$0.primary] + ($0.alternate.map { [$0] } ?? []) }
        let styled = files.compactMap(\.pictureStyle)
        #expect(styled.count == 2 && styled.allSatisfy { $0.hasToneCurve == toneCurve })
    }

    @Test func noStyleDevelopsAsBefore() async throws {
        let developer = FakePerCopyDeveloper()
        _ = try await Self.saver(developer: developer, library: FakeLibrary()).save(
            PhotoSaverTests.rawPhoto(), settings: Self.settings(style: nil, alsoSaveUnmodified: true))
        #expect(await developer.renderings.renderings.isEmpty)
        #expect(await developer.base.developments.formats == [.heif, .jpeg])
    }

    @Test func anAppWithoutStylesOrAPerCopyDeveloperIgnoresTheStyle() async throws {
        let settings = Self.settings(style: try Self.style(), alsoSaveUnmodified: true)
        let perCopy = FakePerCopyDeveloper()
        let withoutOptions = FakeLibrary()
        _ = try await Self.saver(developer: perCopy, library: withoutOptions, options: nil).save(
            PhotoSaverTests.rawPhoto(), settings: settings)
        #expect(await perCopy.renderings.renderings.isEmpty)
        #expect(await withoutOptions.added.first?.count == 2)
        let plain = FakeDeveloper()
        _ = try await Self.saver(developer: plain, library: FakeLibrary()).save(
            PhotoSaverTests.rawPhoto(), settings: settings)
        #expect(await plain.developments.formats == [.heif, .jpeg])
    }

    @Test func alsoSaveUnmodifiedAddsEachUnmodifiedCopyAsItsOwnItem() async throws {
        let developer = FakePerCopyDeveloper()
        let library = FakeLibrary()
        let saved = try await Self.saver(developer: developer, library: library).save(
            PhotoSaverTests.rawPhoto(), settings: Self.settings(style: try Self.style(), alsoSaveUnmodified: true))
        #expect(await developer.renderings.renderings.count == 2)
        #expect(await developer.base.developments.formats == [.heif, .jpeg])
        // The photo's own files are one paired item and the JPEG; each unmodified copy is its own.
        let assets = await library.added
        #expect(assets.count == 1)
        #expect(assets.first?.map(\.primary.format) == [.raw, .jpeg, .heif, .jpeg])
        #expect(assets.first?.first?.alternate?.format == .heif)
        #expect(assets.first?.dropFirst(2).allSatisfy { $0.alternate == nil } == true)
        // The saved photo and its details describe the styled files only.
        #expect(saved.formats == [.raw, .heif, .jpeg])
    }

    @Test func aProcessedFallbackGetsNoStyleAndNoUnmodifiedCopy() async throws {
        let allowlist = MetadataPlan(
            policy: .documented, metadataText: TestConfiguration.metadataText,
            dngPreview: TestConfiguration.dngPreview
        ).allowlist(for: .heif, signed: false)
        let photo = CapturedPhoto(
            data: FakeFiles.heif(for: allowlist), format: .processedFallback(.heif), lensID: "tele",
            dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: nil, iso: nil,
            isProcessedByChoice: false, mayMergeFrames: false)
        let developer = FakePerCopyDeveloper()
        let library = FakeLibrary()
        let saved = try await Self.saver(developer: developer, library: library).save(
            photo, settings: Self.settings(style: try Self.style(), alsoSaveUnmodified: true))
        #expect(saved.formats == [.heif])
        #expect(await library.added.first?.count == 1)
        #expect(await developer.renderings.renderings.isEmpty)
    }

    @Test func theStyleSettingsAreStoredAndTheTableIsNot() throws {
        let defaults = SaveSettings()
        #expect(defaults.chosenPictureStyle == nil)
        #expect(!defaults.toneCurveWithStyles)
        #expect(!defaults.alsoSaveUnmodified)
        #expect(defaults.pictureStyle == nil)
        let style = try Self.style()
        var settings = SaveSettings()
        settings.chosenPictureStyle = style.id
        settings.pictureStyle = style
        settings.toneCurveWithStyles = true
        settings.alsoSaveUnmodified = true
        let decoded = try JSONDecoder().decode(SaveSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.chosenPictureStyle == style.id)
        #expect(decoded.toneCurveWithStyles)
        #expect(decoded.alsoSaveUnmodified)
        #expect(decoded.pictureStyle == nil)
        settings.toneCurveWithStyles = false
        settings.alsoSaveUnmodified = false
        let off = try JSONDecoder().decode(SaveSettings.self, from: JSONEncoder().encode(settings))
        #expect(!off.toneCurveWithStyles)
        #expect(!off.alsoSaveUnmodified)
    }
}

/// The style's name in a styled copy (plan decisions PS8 and PS9).
struct PictureStyleNameSwitchTests {
    @Test(arguments: [false, true])
    func aStyledCopyNamesItsStyleOnlyWithTheSwitchOn(namesStyle: Bool) async throws {
        let style = try PhotoSaverStyleTests.style()
        var settings = PhotoSaverStyleTests.settings(style: style, alsoSaveUnmodified: true)
        settings.metadata.namesPictureStyle = namesStyle
        let library = FakeLibrary()
        _ = try await PhotoSaverStyleTests.saver(developer: FakePerCopyDeveloper(), library: library).save(
            PhotoSaverTests.rawPhoto(), settings: settings)
        let files = (await library.added.first ?? []).flatMap { [$0.primary] + ($0.alternate.map { [$0] } ?? []) }
        let applied = AppliedPictureStyle(name: namesStyle ? style.name : nil)
        // The styled HEIF and JPEG carry the style; the RAW and the unmodified copies don't.
        #expect(files.filter { $0.pictureStyle == applied }.map(\.format).sorted { $0.rawValue < $1.rawValue } == [.heif, .jpeg])
        #expect(files.filter { $0.pictureStyle == nil }.count == 3)
    }

    @Test func theSwitchIsOffByDefaultAndStored() throws {
        var settings = MetadataSettings()
        #expect(!settings.namesPictureStyle)
        settings.namesPictureStyle = true
        let decoded = try JSONDecoder().decode(MetadataSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.namesPictureStyle)
        settings.namesPictureStyle = false
        #expect(!settings.namesPictureStyle)
    }

    @Test func applyingAStyleKeepsEverythingElse() {
        let file = PhotoFile(format: .jpeg, data: Data([1]), isProcessedByDevice: true, isProcessedByChoice: true, mayMergeFrames: true)
        let styled = file.applying(AppliedPictureStyle(name: "A"))
        #expect(styled.pictureStyle?.name == "A")
        #expect(styled.data == file.data)
        #expect(styled.isProcessedByChoice && styled.mayMergeFrames)
    }
}
