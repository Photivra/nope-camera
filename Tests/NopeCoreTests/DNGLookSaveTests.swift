import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// A developer that places a look and styles each copy, as `RAWDeveloper` does, and adds a preview
/// when asked to.
struct LookDeveloper: PerCopyPhotoDeveloping, DNGLookWriting, DNGPreviewing {
    var base = FakeDeveloper()
    /// Whether the DNG gets a preview too.
    var makesPreview = false
    /// What the look step returns, instead of the DNG with the look.
    var makes: (@Sendable (DNGLookSettings) -> PhotoFile?)?
    let log = PreviewLog()

    /// A clean DNG with these develop settings, or none.
    static func dng(_ packet: Data?, preview: Bool, type: UInt16 = 1) -> PhotoFile {
        let root = CleanFiles.tiff(for: DNGLookSaveTests.plan().allowlist(for: .raw, signed: false), includePreview: preview)
        if let packet {
            root.entries.append((DNGLookSettings.tag, .raw(type: type, count: UInt32(packet.count), bytes: [UInt8](packet))))
        }
        return PhotoFile(format: .raw, data: Data(TIFFBuilder.build(root)))
    }

    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        try await base.develop(raw, to: format, metadata: metadata)
    }

    func develop(
        _ raw: PhotoFile, to format: PhotoFormat, rendering: CopyRendering, options: DevelopedFileOptions,
        metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile {
        try await base.develop(raw, to: format, metadata: metadata)
    }

    func addingLook(_ look: DNGLookSettings, to dng: PhotoFile) -> PhotoFile? {
        log.record(dng)
        return makes.map { $0(look) } ?? Self.dng(look.packet, preview: false)
    }

    func addingPreview(to dng: PhotoFile, jpeg: DNGPreviewOptions.JPEG) -> PhotoFile? {
        guard makesPreview else { return nil }
        return Self.dng(MetadataFileReader.read(dng.data, format: .raw).developSettings.first, preview: true)
    }
}

/// Signs a DNG by rebuilding it with the store tag and what it held, and fails for a DNG with a
/// style, or for every file.
struct LookSigner: PhotoSigning {
    struct Failure: Error {}
    var failsWithLook = false
    var failsAlways = false
    /// The files it was given, in order.
    let log = PreviewLog()

    func sign(_ file: PhotoFile) async throws -> PhotoFile {
        log.record(file)
        let read = MetadataFileReader.read(file.data, format: file.format)
        if failsAlways || (failsWithLook && !read.developSettings.isEmpty) { throw Failure() }
        guard file.format == .raw else { return try await FakeSigner().sign(file) }
        let root = CleanFiles.tiff(
            for: DNGLookSaveTests.plan().allowlist(for: .raw, signed: false, developSettings: read.developSettings.first),
            includePreview: !read.inventory.previews.isEmpty)
        root.entries.append((0xCD41, .bytes(Array("c2pa".utf8))))
        return PhotoFile(format: .raw, data: Data(TIFFBuilder.build(root)))
    }
}

/// Saving a photo whose DNG carries its picture style as develop settings (issue #362): what the
/// file must hold, and every way the save falls back to a DNG without them.
struct DNGLookSaveTests {
    static let look = DNGLookOptions(baseCurve: nil, groupName: "Test Styles", genericName: "Test Style")

    static func plan() -> MetadataPlan {
        MetadataPlan(
            appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
    }

    static func saver(
        developer: any PhotoDeveloping = LookDeveloper(), signer: (any PhotoSigning)? = nil, library: FakeLibrary,
        styles: PictureStyleRenderingOptions? = PhotoSaverStyleTests.options, look: DNGLookOptions? = look
    ) -> PhotoSaver {
        PhotoSaver(
            developer: developer, signer: signer, reader: BytesReader(), library: library, appVersion: "0.2.0",
            softwareName: TestBrand.softwareName, metadataPolicy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
            viewer: TestConfiguration.viewer, pictureStyleOptions: styles, dngLook: look)
    }

    /// Save settings with Picture Style in RAW Files on, unless `stores` is `false`.
    static func settings(
        _ formats: Set<PhotoFormat> = [.raw], style: PictureStyle?, signs: Bool = false, stores: Bool = true
    ) -> SaveSettings {
        var settings = PhotoSaverStyleTests.settings(style: style)
        settings.storesPictureStyleInRAW = stores
        for format in formats { settings.setFormat(format, isSelected: true) }
        for format in PhotoFormat.allCases where !formats.contains(format) { settings.setFormat(format, isSelected: false) }
        settings.metadata.signsPhotos = signs
        return settings
    }

    /// The DNG a library was given.
    static func savedRAW(_ library: FakeLibrary) async -> PhotoFile? {
        await library.added.first?.first?.primary
    }

    static func packets(_ file: PhotoFile?) -> [Data] {
        file.map { MetadataFileReader.read($0.data, format: .raw).developSettings } ?? []
    }

    // MARK: The read-back

    @Test(arguments: [false, true])
    func theReaderRecordsOnlyTheMainDirectorysPacket(bigEndian: Bool) {
        let packet = Array("a packet".utf8)
        func read(_ entries: [(UInt16, TIFFBuilder.Value)]) -> [Data] {
            MetadataFileReader.read(Data(TIFFBuilder.build(TIFFBuilder.Directory(entries), bigEndian: bigEndian)), format: .raw).developSettings
        }
        let value = TIFFBuilder.Value.raw(type: 1, count: 8, bytes: packet)
        #expect(read([(0x02BC, value)]) == [Data(packet)])
        #expect(read([(0x02BC, value), (0x02BC, value)]) == [Data(packet), Data(packet)])
        // Another type, another directory, or a value outside the file.
        #expect(read([(0x02BC, .raw(type: 7, count: 8, bytes: packet))]).isEmpty)
        #expect(read([(0x8769, .directories([TIFFBuilder.Directory([(0x02BC, value)])]))]).isEmpty)
        #expect(read([(0x02BC, .raw(type: 1, count: 99_999, bytes: packet))]).isEmpty)
        // A HEIF's or JPEG's metadata isn't a DNG's.
        #expect(TIFFReader.read(TIFFBuilder.build(TIFFBuilder.Directory([(0x02BC, value)]))).developSettings.isEmpty)
    }

    /// Tag 700 passes only as exactly the packet the check is given.
    @Test func onlyTheExpectedPacketPasses() {
        let packet = Data("the packet".utf8)
        let id = MetadataAllowlist.TagID(.primary, 0x02BC)
        func violations(_ file: PhotoFile, expecting: Data?) -> [MetadataViolation] {
            MetadataVerifier.violations(
                in: MetadataReadBack(file: MetadataFileReader.read(file.data, format: .raw), imageIOKeys: []),
                allowlist: Self.plan().allowlist(for: .raw, signed: false, developSettings: expecting),
                expectedRawImageData: Data(CleanFiles.rawImageData))
        }
        #expect(violations(LookDeveloper.dng(packet, preview: false), expecting: packet).isEmpty)
        #expect(violations(LookDeveloper.dng(packet, preview: false), expecting: nil) == [.unexpectedTag(id)])
        #expect(violations(LookDeveloper.dng(Data("the packeT".utf8), preview: false), expecting: packet) == [.unexpectedValue(id)])
        #expect(violations(LookDeveloper.dng(packet, preview: false, type: 7), expecting: packet) == [.unexpectedValue(id)])
        #expect(violations(LookDeveloper.dng(nil, preview: false), expecting: packet) == [.unexpectedValue(id)])
        // The tag in the preview's or the EXIF directory is a tag like any other.
        let root = CleanFiles.tiff(for: Self.plan().allowlist(for: .raw, signed: false), includePreview: false)
        root.entries.append((0x014A, .directories([CleanFiles.previewDirectory(replacing: [(0x02BC, .bytes([1]))])])))
        let inPreview = PhotoFile(format: .raw, data: Data(TIFFBuilder.build(root)))
        #expect(violations(inPreview, expecting: nil) == [.unexpectedTag(MetadataAllowlist.TagID(.subImage, 0x02BC))])
    }

    /// The exact tag set of a DNG with a style: the plan's, and tag 700; signed and unsigned, with
    /// and without a preview, for a spread of the switches. A HEIF or JPEG never gets the tag.
    @Test func theExactTagSetWithAStyle() {
        let packet = Data("the packet".utf8)
        let id = MetadataAllowlist.TagID(.primary, 0x02BC)
        for mask in stride(from: 0, to: 1 << MetadataItem.allCases.count, by: 101) {
            let plan = MetadataPlan(
                settings: ExpectedTags.settings(mask: mask), appVersion: "0.2.0", softwareName: TestBrand.softwareName,
                policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
            for signed in [false, true] {
                let styled = plan.allowlist(for: .raw, signed: signed, developSettings: packet)
                let expected = ExpectedTags.all(ExpectedTags.settings(mask: mask), .raw, signed: signed)
                #expect(plan.allowlist(for: .raw, signed: signed).tags == expected)
                #expect(styled.tags == expected.union([id]))
                for format in [PhotoFormat.heif, .jpeg] {
                    #expect(plan.allowlist(for: format, signed: signed, developSettings: packet) == plan.allowlist(for: format, signed: signed))
                }
                for preview in [false, true] {
                    let file = Data(TIFFBuilder.build(CleanFiles.tiff(for: styled, includePreview: preview)))
                    let read = MetadataFileReader.read(file, format: .raw)
                    #expect(
                        MetadataVerifier.violations(
                            in: MetadataReadBack(file: read, imageIOKeys: []), allowlist: styled,
                            expectedRawImageData: Data(CleanFiles.rawImageData)
                        ).isEmpty)
                }
            }
        }
    }

    // MARK: The save

    /// The DNG holds the style with RAW alone and beside the copies, named only with the switch.
    @Test(arguments: [false, true], [Set<PhotoFormat>([.raw]), [.raw, .heif]])
    func theDNGHoldsTheStyle(namesStyle: Bool, formats: Set<PhotoFormat>) async throws {
        let style = try PhotoSaverStyleTests.style()
        let library = FakeLibrary()
        let developer = LookDeveloper()
        var settings = Self.settings(formats, style: style)
        settings.metadata.namesPictureStyle = namesStyle
        let photo = DNGPreviewTests.Save.rawPhoto()
        let saved = try await Self.saver(developer: developer, library: library).save(photo, settings: settings)
        let raw = await Self.savedRAW(library)
        let table = try #require(style.table)
        let expected = DNGLookSettings(
            table: table, name: namesStyle ? style.name : "Test Style", group: "Test Styles", baseCurve: nil)
        #expect(Self.packets(raw) == [expected.packet])
        #expect(raw.map { MetadataFileReader.read($0.data, format: .raw).rawImageData } == photo.rawImageData)
        // The look step got the camera's DNG.
        #expect(developer.log.recorded.map(\.data) == [photo.data])
        #expect(saved.details?.rawFile?.storesPictureStyle == true)
        #expect(saved.details?.rawFile?.contents.contains("XMLPacket") == true)
        #expect(saved.details?.files.filter { $0.format != .raw }.allSatisfy { !$0.storesPictureStyle } == true)
    }

    /// With no style, an app without the options, a table space the settings can't state, or a
    /// developer that places none, the DNG is the camera's, byte for byte.
    @Test func otherwiseTheDNGIsTheCameras() async throws {
        let style = try PhotoSaverStyleTests.style()
        let photo = DNGPreviewTests.Save.rawPhoto()
        let cases: [(PictureStyle?, PictureStyleRenderingOptions?, DNGLookOptions?, any PhotoDeveloping)] = [
            (nil, PhotoSaverStyleTests.options, Self.look, LookDeveloper()),
            (style, PhotoSaverStyleTests.options, nil, LookDeveloper()),
            (style, nil, Self.look, LookDeveloper()),
            (style, PictureStyleRenderingOptions(tableSpace: .displayP3), Self.look, LookDeveloper()),
            (style, PhotoSaverStyleTests.options, Self.look, FakeDeveloper()),
        ]
        for (index, (style, styles, look, developer)) in cases.enumerated() {
            let library = FakeLibrary()
            let saver = Self.saver(developer: developer, library: library, styles: styles, look: look)
            #expect(saver.canStoreStyleInRAW == (index == 0))
            let saved = try await saver.save(photo, settings: Self.settings(style: style))
            #expect(await Self.savedRAW(library)?.data == photo.data, "case \(index)")
            #expect(saved.details?.rawFile?.storesPictureStyle == false)
        }
    }

    /// With Picture Style in RAW Files off, the default, a styled photo's DNG is an unstyled one's
    /// byte for byte, with exactly its tags: no tag 700, and neither the signer nor the details are
    /// told of a style in it. The copy keeps its style.
    @Test(arguments: [false, true], [Set<PhotoFormat>([.raw]), [.raw, .heif]])
    func withTheSettingOffTheDNGIsAnUnstyledOne(signs: Bool, formats: Set<PhotoFormat>) async throws {
        let style = try PhotoSaverStyleTests.style()
        let photo = DNGPreviewTests.Save.rawPhoto()
        func save(_ style: PictureStyle?, stores: Bool) async throws
            -> (raw: PhotoFile, details: PhotoDetails.File, signed: [PhotoFile], placed: Int)
        {
            let library = FakeLibrary()
            let signer = LookSigner()
            let developer = LookDeveloper(makesPreview: true)
            var settings = Self.settings(formats, style: style, signs: signs, stores: stores)
            settings.metadata.namesPictureStyle = true
            let saved = try await Self.saver(developer: developer, signer: signer, library: library).save(photo, settings: settings)
            return (
                try #require(await Self.savedRAW(library)), try #require(saved.details?.rawFile), signer.log.recorded,
                developer.log.recorded.count
            )
        }
        let off = try await save(style, stores: false)
        let unstyled = try await save(nil, stores: true)
        #expect(off.raw.data == unstyled.raw.data)
        #expect(off.placed == 0)
        let tags = MetadataFileReader.read(off.raw.data, format: .raw).inventory.tags
        #expect(tags == MetadataFileReader.read(unstyled.raw.data, format: .raw).inventory.tags)
        #expect(!tags.contains { $0.tag == DNGLookSettings.tag })
        #expect(!off.details.storesPictureStyle)
        #expect(off.details == unstyled.details)
        #expect(off.signed.allSatisfy { !$0.storesPictureStyle && $0.storedPictureStyleName == nil })
        #expect(off.signed.compactMap(\.pictureStyle?.name) == (signs && formats.contains(.heif) ? [style.name] : []))
        // On, the same photo holds it.
        let on = try await save(style, stores: true)
        #expect(Self.packets(on.raw).count == 1)
        #expect(on.details.storesPictureStyle)
    }

    /// Without a RAW among the formats nothing is written.
    @Test func aPhotoWithoutARAWNeedsNoSettings() async throws {
        let developer = LookDeveloper()
        _ = try await Self.saver(developer: developer, library: FakeLibrary()).save(
            DNGPreviewTests.Save.rawPhoto(), settings: Self.settings([.heif], style: try PhotoSaverStyleTests.style()))
        #expect(developer.log.recorded.isEmpty)
    }

    /// Fail closed: settings that can't be placed, that read back different, or that come with
    /// changed RAW data are dropped, and the DNG is saved as the camera wrote it.
    @Test(arguments: [0, 1, 2])
    func settingsThatFailAreDropped(kind: Int) async throws {
        let library = FakeLibrary()
        let photo = DNGPreviewTests.Save.rawPhoto()
        let developer = LookDeveloper(makes: { look in
            switch kind {
            case 0: return nil
            case 1: return LookDeveloper.dng(look.packet + [0x20], preview: false)
            default:
                let root = CleanFiles.tiff(
                    for: Self.plan().allowlist(for: .raw, signed: false, developSettings: look.packet), includePreview: false)
                root.entries.removeAll { $0.0 == 0x0111 }
                root.entries.append((0x0111, .blobs([[9]])))
                return PhotoFile(format: .raw, data: Data(TIFFBuilder.build(root)))
            }
        })
        let saved = try await Self.saver(developer: developer, library: library).save(
            photo, settings: Self.settings(style: try PhotoSaverStyleTests.style()))
        #expect(await Self.savedRAW(library)?.data == photo.data)
        #expect(saved.details?.rawFile?.storesPictureStyle == false)
    }

    /// The order: the style, the preview, the signature. The signed DNG holds all three.
    @Test func theSignedDNGHoldsTheStyleAndThePreview() async throws {
        let library = FakeLibrary()
        let saved = try await Self.saver(developer: LookDeveloper(makesPreview: true), signer: LookSigner(), library: library).save(
            DNGPreviewTests.Save.rawPhoto(), settings: Self.settings(style: try PhotoSaverStyleTests.style(), signs: true))
        #expect(saved.signature == .signed)
        let raw = await Self.savedRAW(library)
        #expect(Self.packets(raw).count == 1)
        #expect(DNGPreviewTests.Save.hasPreview(raw))
        #expect(raw.map { MetadataFileReader.read($0.data, format: .raw).inventory.tags.contains { $0.tag == 0xCD41 } } == true)
        #expect(saved.details?.rawFile?.storesPictureStyle == true)
    }

    /// A style never costs a signature: a DNG that signs only without it is saved signed without
    /// it; one that can't be signed at all keeps it.
    @Test func aStyleNeverCostsASignature() async throws {
        let settings = Self.settings(style: try PhotoSaverStyleTests.style(), signs: true)
        let library = FakeLibrary()
        let saved = try await Self.saver(signer: LookSigner(failsWithLook: true), library: library).save(
            DNGPreviewTests.Save.rawPhoto(), settings: settings)
        #expect(saved.signature == .signed)
        #expect(Self.packets(await Self.savedRAW(library)).isEmpty)
        let unsigned = FakeLibrary()
        let failed = try await Self.saver(signer: LookSigner(failsAlways: true), library: unsigned).save(
            DNGPreviewTests.Save.rawPhoto(), settings: settings)
        #expect(failed.signature == .unsigned(.failed))
        #expect(Self.packets(await Self.savedRAW(unsigned)).count == 1)
    }

    /// The signer is told of the style exactly when the DNG it gets holds the settings: not when
    /// they were left out, not without a style, and never for a copy.
    @Test func theSignerIsToldOnlyOfSettingsInTheFile() async throws {
        func signed(_ developer: LookDeveloper, style: PictureStyle?, failsWithLook: Bool = false) async throws -> [PhotoFile] {
            let signer = LookSigner(failsWithLook: failsWithLook)
            _ = try await Self.saver(developer: developer, signer: signer, library: FakeLibrary()).save(
                DNGPreviewTests.Save.rawPhoto(), settings: Self.settings([.raw, .heif], style: style, signs: true))
            for file in signer.log.recorded {
                #expect(file.storesPictureStyle == !Self.packets(file.format == .raw ? file : nil).isEmpty)
            }
            return signer.log.recorded
        }
        let style = try PhotoSaverStyleTests.style()
        #expect(try await signed(LookDeveloper(), style: style).map(\.storesPictureStyle) == [true, false])
        #expect(try await signed(LookDeveloper(makesPreview: true), style: style).map(\.storesPictureStyle) == [true, false])
        // Left out: they can't be placed, or fail the read-back.
        let changed = LookDeveloper(makes: { LookDeveloper.dng($0.packet + [0x20], preview: false) })
        #expect(try await signed(LookDeveloper(makes: { _ in nil }), style: style).map(\.storesPictureStyle) == [false, false])
        #expect(try await signed(changed, style: style).map(\.storesPictureStyle) == [false, false])
        // Signed only without them: the file that is saved is the second one.
        #expect(try await signed(LookDeveloper(), style: style, failsWithLook: true).map(\.storesPictureStyle) == [true, false, false])
        #expect(try await signed(LookDeveloper(), style: nil).map(\.storesPictureStyle) == [false, false])
    }

    /// The signer gets the style's name exactly when the DNG holds the settings and Picture Style
    /// Name is on; a copy's name follows the same switch, in its own mark.
    @Test(arguments: [false, true])
    func theSignerGetsTheNameOnlyWithTheSwitch(namesStyle: Bool) async throws {
        let style = try PhotoSaverStyleTests.style()
        func signed(_ developer: LookDeveloper, style: PictureStyle?) async throws -> [PhotoFile] {
            let signer = LookSigner()
            var settings = Self.settings([.raw, .heif], style: style, signs: true)
            settings.metadata.namesPictureStyle = namesStyle
            _ = try await Self.saver(developer: developer, signer: signer, library: FakeLibrary()).save(
                DNGPreviewTests.Save.rawPhoto(), settings: settings)
            return signer.log.recorded
        }
        let name = namesStyle ? style.name : nil
        let stored = try await signed(LookDeveloper(makesPreview: true), style: style)
        #expect(stored.map(\.format) == [.raw, .heif])
        #expect(stored.map(\.storesPictureStyle) == [true, false])
        #expect(stored.map(\.storedPictureStyleName) == [name, nil])
        #expect(stored.map(\.pictureStyle?.name) == [nil, name])
        // Left out, or no style: the DNG has no mark and no name; the styled copy keeps its own.
        let leftOut = try await signed(LookDeveloper(makes: { _ in nil }), style: style)
        #expect(leftOut.map(\.storedPictureStyleName) == [nil, nil])
        #expect(leftOut.map(\.storesPictureStyle) == [false, false])
        #expect(leftOut.map(\.pictureStyle?.name) == [nil, name])
        let unstyled = try await signed(LookDeveloper(), style: nil)
        #expect(unstyled.allSatisfy { !$0.storesPictureStyle && $0.storedPictureStyleName == nil && $0.pictureStyle == nil })
    }

    /// Only a DNG can be marked, and the mark changes nothing else.
    @Test func onlyADNGStoresAStyle() {
        let raw = PhotoFile(format: .raw, data: Data([1]))
        #expect(!raw.storesPictureStyle)
        for name in [nil, "Warm"] {
            let marked = raw.storingPictureStyle(name: name)
            #expect(marked.storesPictureStyle)
            #expect(marked.storedPictureStyleName == name)
            #expect(marked.data == raw.data)
        }
        for format in [PhotoFormat.heif, .jpeg] {
            let copy = PhotoFile(format: format, data: Data([1]))
            #expect(copy.storingPictureStyle(name: "Warm") == copy)
        }
    }

    /// The tag's name on the Every Tag page, only in IFD0.
    @Test func theTagHasItsName() {
        #expect(PhotoDetails.name(of: MetadataInventory.Tag(directory: .primary, tag: 0x02BC, text: nil)) == "XMLPacket")
        #expect(PhotoDetails.name(of: MetadataInventory.Tag(directory: .exif, tag: 0x02BC, text: nil)) == "exif 0x02BC")
    }
}
