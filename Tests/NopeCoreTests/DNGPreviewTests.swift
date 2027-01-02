import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The DNG's preview for file browsers (issue #131) in `NopeCore`: the reader records it, the
/// verifier accepts exactly the one preview `DNGPreviewRules` describes, and the save gives every
/// DNG its preview before the read-back and the signature, and saves the DNG without it whenever
/// the preview fails. `NopeDevelopTests` cover the byte-level writer.
/// The suite of the DNG's preview in `NopeCore` (plan 3.15, "new DNGPreviewTests").
enum DNGPreviewTests {}

extension DNGPreviewTests {
/// What the reader and the verifier make of a DNG's preview.
struct ReadBack {
    typealias Directory = TIFFBuilder.Directory

    static let allowlist = MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false)

    /// A clean DNG whose preview directory has these entries replaced.
    static func dng(previewReplacing: [(UInt16, TIFFBuilder.Value)] = [], jpeg: [UInt8] = CleanFiles.previewJPEG())
        -> Data
    {
        let root = CleanFiles.tiff(for: allowlist, includePreview: false)
        root.entries.append((0x014A, .directories([CleanFiles.previewDirectory(jpeg: jpeg, replacing: previewReplacing)])))
        return Data(TIFFBuilder.build(root))
    }

    static func violations(_ data: Data, _ format: PhotoFormat = .raw, _ allowlist: MetadataAllowlist = allowlist)
        -> [MetadataViolation]
    {
        MetadataVerifier.violations(
            in: MetadataReadBack(file: MetadataFileReader.read(data, format: format), imageIOKeys: []),
            allowlist: allowlist, expectedRawImageData: Data(CleanFiles.rawImageData))
    }

    @Test(arguments: [false, true])
    func theReaderRecordsThePreviewAndItsJPEG(bigEndian: Bool) {
        let root = CleanFiles.tiff(for: Self.allowlist)
        let result = MetadataFileReader.read(Data(TIFFBuilder.build(root, bigEndian: bigEndian)), format: .raw)
        #expect(result.inventory.problems.isEmpty)
        #expect(result.rawImageData == Data(CleanFiles.rawImageData))
        let preview = result.inventory.previews.first
        #expect(result.inventory.previews.count == 1)
        #expect(preview?.newSubFileType == 1)
        #expect(preview?.width == 1024 && preview?.height == 768 && preview?.longestSide == 1024)
        #expect(preview?.bitsPerSample == [8, 8, 8] && preview?.samplesPerPixel == 3)
        #expect(preview?.compression == 7 && preview?.photometricInterpretation == 6)
        #expect(preview?.byteCount == CleanFiles.previewJPEG().count)
        #expect(preview?.jpeg?.blocks.contains("jpeg:SOF") == true)
        #expect(preview?.jpeg?.tags.map(\.tag).sorted() == [0x8769, 0xA001, 0xA002, 0xA003])
        // The preview's tags are its own directory's; IFD0's size is the RAW's.
        #expect(PhotoDetails.integer(0x0100, in: result.inventory, directory: .subImage) == 1024)
        #expect(Self.violations(Data(TIFFBuilder.build(root, bigEndian: bigEndian))).isEmpty)
    }

    @Test func aDNGWithAndWithoutThePreviewHoldsTheSameRAWDataAndBothPass() {
        let without = CleanFiles.dng(for: Self.allowlist, extra: [])
        let plain = Data(TIFFBuilder.build(CleanFiles.tiff(for: Self.allowlist, includePreview: false)))
        #expect(MetadataFileReader.read(plain, format: .raw).inventory.previews.isEmpty)
        #expect(Self.violations(plain).isEmpty)
        #expect(Self.violations(without).isEmpty)
        #expect(
            MetadataFileReader.read(plain, format: .raw).rawImageData
                == MetadataFileReader.read(without, format: .raw).rawImageData)
    }

    /// Only a DNG's reader looks inside a preview: the EXIF block of a JPEG or HEIF never leads
    /// the readers into each other.
    @Test func onlyADNGsPreviewsAreRecorded() {
        let root = Directory([(0x014A, .directories([CleanFiles.previewDirectory()]))])
        #expect(TIFFReader.read(TIFFBuilder.build(root)).inventory.previews.isEmpty)
        #expect(TIFFReader.read(TIFFBuilder.build(root), extractImageData: true).inventory.previews.count == 1)
    }

    @Test func aPreviewThatIsNotOneJPEGStripHasNoJPEG() {
        let uncompressed = TIFFReader.read(
            TIFFBuilder.build(Directory([(0x014A, .directories([CleanFiles.previewDirectory(replacing: [(0x0103, .short([1]))])]))])),
            extractImageData: true)
        #expect(uncompressed.inventory.previews.first?.jpeg == nil)
        let twoStrips = CleanFiles.previewDirectory(replacing: [
            (0x0111, .blobs([[0xFF, 0xD8], [0xFF, 0xD9]])), (0x0117, .long([2, 2])),
        ])
        let strips = TIFFReader.read(TIFFBuilder.build(Directory([(0x014A, .directories([twoStrips]))])), extractImageData: true)
        #expect(strips.inventory.previews.first?.jpeg == nil)
        #expect(strips.inventory.previews.first?.byteCount == 4)
        let outside = CleanFiles.previewDirectory(replacing: [(0x0111, .long([4])), (0x0117, .long([99_999]))])
        let past = TIFFReader.read(TIFFBuilder.build(Directory([(0x014A, .directories([outside]))])), extractImageData: true)
        #expect(past.inventory.previews.first?.jpeg == nil)
        #expect(past.inventory.previews.first?.byteCount == 0)
        let empty = TIFFReader.read(TIFFBuilder.build(Directory([(0x014A, .directories([Directory([])]))])), extractImageData: true)
        let record = empty.inventory.previews.first
        #expect(record?.newSubFileType == nil && record?.width == nil && record?.longestSide == nil && record?.jpeg == nil)
    }

    /// Every way a preview can differ from the one the app writes fails the read-back.
    @Test func everyRuleOfThePreviewIsChecked() {
        let cases: [([(UInt16, TIFFBuilder.Value)], String)] = [
            ([(0x00FE, .long([0]))], "not a reduced-resolution preview"),
            ([(0x0103, .short([1]))], "not JPEG-compressed"),
            ([(0x0106, .short([2]))], "not YCbCr"),
            ([(0x0115, .short([1]))], "not an 8-bit color picture"),
            ([(0x0102, .short([16, 16, 16]))], "not an 8-bit color picture"),
            ([(0x0100, .long([1025]))], "its size is missing or too large"),
            ([(0x0101, .long([0]))], "its size is missing or too large"),
        ]
        for (replacing, reason) in cases {
            #expect(Self.violations(Self.dng(previewReplacing: replacing)).contains(.unexpectedPreview(reason)), "\(reason)")
        }
        let noWidth = Self.dng(previewReplacing: [(0x0100, .ascii("x"))])
        #expect(Self.violations(noWidth).contains(.unexpectedPreview("its size is missing or too large")))
        let big = Self.dng(jpeg: CleanFiles.previewJPEG() + Array(repeating: 0, count: 300_000))
        #expect(Self.violations(big).contains(.unexpectedPreview("its data is missing or too large")))
        let notJPEG = Self.dng(previewReplacing: [(0x0103, .short([1]))])
        #expect(Self.violations(notJPEG).contains(.unexpectedPreview("its JPEG can't be read")))
        let broken = Self.violations(Self.dng(jpeg: [0x00, 0x01, 0x02, 0x03]))
        #expect(broken.contains(.unexpectedPreview("JPEG: no start-of-image marker")))
    }

    /// The preview holds no details of its own: a date, an XMP segment or anything else in its
    /// JPEG, or a tag off the list in its directory, fails.
    @Test func thePreviewHoldsNoDetailsOfItsOwn() {
        let dated = Self.dng(jpeg: CleanFiles.previewJPEG(extraTags: [(0x9003, .ascii("2026:11:29 10:00:00"))]))
        #expect(Self.violations(dated) == [.unexpectedPreview("a JPEG tag exif 0x9003")])
        let xmpPayload = Array("http://ns.adobe.com/xap/1.0/".utf8) + [0] + HEIFBuilder.xmp([
            (prefix: "xmp", namespace: "http://ns.adobe.com/xap/1.0/", name: "CreateDate", value: "2026"),
        ])
        let xmp = Self.violations(Self.dng(jpeg: CleanFiles.previewJPEG(extraSegments: [(0xE1, xmpPayload)])))
        #expect(xmp.contains(.unexpectedPreview("a JPEG block jpeg:APP1:XMP")))
        let oriented = Self.dng(previewReplacing: [(0x0112, .short([6]))])
        #expect(Self.violations(oriented) == [.unexpectedTag(MetadataAllowlist.TagID(.subImage, 0x0112))])
        let colorSpace = Self.dng(previewReplacing: [(0xC71A, .long([2]))])
        #expect(Self.violations(colorSpace) == [.unexpectedTag(MetadataAllowlist.TagID(.subImage, 0xC71A))])
        let planar = Self.dng(previewReplacing: [(0x011C, .short([2]))])
        #expect(Self.violations(planar) == [.unexpectedValue(MetadataAllowlist.TagID(.subImage, 0x011C))])
    }

    /// The preview's JPEG holds no thumbnail of its own, and what its EXIF states about the
    /// picture matches the picture.
    @Test func theJPEGHoldsNoThumbnailAndStatesItsOwnSize() {
        let thumbnail = Self.dng(jpeg: CleanFiles.previewJPEG(jfifThumbnail: (2, 3)))
        #expect(MetadataFileReader.read(thumbnail, format: .raw).inventory.previews.first?.jfifThumbnailPixels == 6)
        #expect(Self.violations(thumbnail) == [.unexpectedPreview("a thumbnail inside its JPEG")])
        let wide = Self.violations(Self.dng(jpeg: CleanFiles.previewJPEG(width: 1000)))
        #expect(wide == [.unexpectedPreview("a JPEG value exif 0xA002 that doesn't match the picture")])
        let colors = Self.violations(Self.dng(jpeg: CleanFiles.previewJPEG(extraTags: [(0xA001, .short([0xFFFF]))])))
        #expect(colors == [.unexpectedPreview("a JPEG value exif 0xA001 that doesn't match the picture")])
        // A JPEG that leaves the values out states nothing wrong.
        let bare = MetadataInventory.EmbeddedPreview(
            newSubFileType: 1, width: 4, height: 3, bitsPerSample: [8, 8, 8], compression: 7, photometricInterpretation: 6,
            samplesPerPixel: 3, byteCount: 4, jpeg: MetadataInventory())
        #expect(DNGPreviewRules.problems(in: bare, jpeg: TestConfiguration.previewJPEG).isEmpty)
    }

    /// The JFIF thumbnail's size is read from every APP0 segment before the scan, bounds-checked.
    @Test func theJFIFThumbnailIsReadSafely() {
        func segment(_ marker: UInt8, _ payload: [UInt8]) -> [UInt8] {
            [0xFF, marker, UInt8((payload.count + 2) >> 8), UInt8((payload.count + 2) & 0xFF)] + payload
        }
        let jfif = Array("JFIF".utf8) + [0, 1, 1, 0, 0, 72, 0, 72]
        #expect(TIFFReader.jfifThumbnailPixels(in: [0xFF, 0xD8] + segment(0xE0, jfif + [4, 5]) + [0xFF, 0xDA]) == 20)
        #expect(TIFFReader.jfifThumbnailPixels(in: [0xFF, 0xD8] + segment(0xE0, Array("JFXX".utf8) + [0] + jfif.dropFirst(5) + [4, 5])) == 0)
        #expect(TIFFReader.jfifThumbnailPixels(in: [0xFF, 0xD8] + segment(0xE1, jfif + [4, 5])) == 0)
        #expect(TIFFReader.jfifThumbnailPixels(in: [0xFF, 0xD8] + segment(0xE0, jfif)) == 0)
        #expect(TIFFReader.jfifThumbnailPixels(in: [0xFF, 0xD8, 0xFF, 0xE0, 0, 40] + jfif) == 0)
        #expect(TIFFReader.jfifThumbnailPixels(in: [0xFF, 0xD8, 0xFF, 0xE0, 0, 1, 0, 0]) == 0)
        #expect(TIFFReader.jfifThumbnailPixels(in: [0xFF, 0xD8, 0x00, 0xE0, 0, 4, 0, 0]) == 0)
    }

    @Test func aDNGHoldsAtMostOnePreview() {
        let root = CleanFiles.tiff(for: Self.allowlist, includePreview: false)
        root.entries.append((0x014A, .directories([CleanFiles.previewDirectory(), CleanFiles.previewDirectory()])))
        #expect(Self.violations(Data(TIFFBuilder.build(root))) == [.unexpectedPreview("more than one embedded picture")])
        // A second full-size image hidden under the preview's directory fails too.
        let nested = CleanFiles.previewDirectory(replacing: [(0x014A, .directories([CleanFiles.previewDirectory()]))])
        let chained = CleanFiles.tiff(for: Self.allowlist, includePreview: false)
        chained.entries.append((0x014A, .directories([nested])))
        #expect(Self.violations(Data(TIFFBuilder.build(chained))).contains(.unexpectedPreview("more than one embedded picture")))
    }

    @Test func onlyADNGMayHoldAPreview() {
        let preview = MetadataFileReader.read(Self.dng(), format: .raw).inventory.previews
        #expect(MetadataVerifier.previewViolations(preview, format: .raw, dngPreview: TestConfiguration.dngPreview).isEmpty)
        for format in [PhotoFormat.heif, .jpeg] {
            for options in [TestConfiguration.dngPreview, .none] {
                #expect(
                    MetadataVerifier.previewViolations(preview, format: format, dngPreview: options)
                        == [.unexpectedPreview("a preview in a file that may hold none")])
            }
        }
        #expect(MetadataVerifier.previewViolations([], format: .jpeg, dngPreview: TestConfiguration.dngPreview).isEmpty)
        #expect(MetadataVerifier.previewViolations([], format: .raw, dngPreview: .none).isEmpty)
    }

    /// The app's preview options are the verifier's (decision 211, item A15): with
    /// `DNGPreviewOptions.none` a DNG may hold no preview at all, and with a smaller size 1.1.0's
    /// 1024-pixel preview is too large. 1.1.0's options accept it.
    @Test func theVerifierChecksThePreviewAgainstTheAppsOptions() {
        let withPreview = Self.dng()
        #expect(Self.violations(withPreview).isEmpty)
        func allowlist(_ options: DNGPreviewOptions) -> MetadataAllowlist {
            MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: options)
                .allowlist(for: .raw, signed: false)
        }
        #expect(allowlist(.none).dngPreview == .none)
        #expect(Self.violations(withPreview, .raw, allowlist(.none)) == [.unexpectedPreview("a preview the app's options turn off")])
        let plain = Data(TIFFBuilder.build(CleanFiles.tiff(for: Self.allowlist, includePreview: false)))
        #expect(Self.violations(plain, .raw, allowlist(.none)).isEmpty)
        let smaller = DNGPreviewOptions.jpeg(longestSide: 512, maximumByteCount: 300_000, qualities: [0.8, 0.6, 0.4])
        #expect(allowlist(smaller).dngPreview == smaller)
        #expect(Self.violations(withPreview, .raw, allowlist(smaller)) == [.unexpectedPreview("its size is missing or too large")])
        let larger = DNGPreviewOptions.jpeg(longestSide: 2048, maximumByteCount: 300_000, qualities: [0.8, 0.6, 0.4])
        #expect(Self.violations(withPreview, .raw, allowlist(larger)).isEmpty)
    }

    /// The exact tag set of a DNG with the preview, for every switch combination: the plan's
    /// allowlist with the preview's tags, which a clean file with the preview passes; any other
    /// tag in the preview's directory fails.
    @Test func theExactTagSetWithThePreviewForEverySwitchCombination() {
        for mask in stride(from: 0, to: 1 << MetadataItem.allCases.count, by: 37) {
            let plan = MetadataPlan(settings: ExpectedTags.settings(mask: mask), appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
            for signed in [false, true] {
                let allowlist = plan.allowlist(for: .raw, signed: signed)
                #expect(ExpectedTags.preview.isSubset(of: allowlist.tags))
                for format in [PhotoFormat.heif, .jpeg] {
                    #expect(plan.allowlist(for: format, signed: signed).tags.isDisjoint(with: ExpectedTags.preview))
                }
                let file = CleanFiles.dng(for: allowlist)
                #expect(Self.violations(file, .raw, allowlist).isEmpty, "mask \(mask)")
                let found = Set(MetadataFileReader.read(file, format: .raw).inventory.tags.map { MetadataAllowlist.TagID($0.directory, $0.tag) })
                #expect(ExpectedTags.preview.isSubset(of: found))
                let extra = CleanFiles.tiff(for: allowlist, includePreview: false)
                extra.entries.append((0x014A, .directories([CleanFiles.previewDirectory(replacing: [(0x0132, .ascii("x"))])])))
                #expect(
                    Self.violations(Data(TIFFBuilder.build(extra)), .raw, allowlist)
                        == [.unexpectedTag(MetadataAllowlist.TagID(.subImage, 0x0132))])
            }
        }
    }

    /// Damaged previews never crash the reader, and a damaged file passes only if everything in
    /// it, the preview included, is allowed.
    @Test func damagedPreviewsNeverCrashTheReader() {
        var generator = SeededGenerator(seed: 131)
        let seed = [UInt8](Self.dng())
        let previewStart = seed.count - CleanFiles.previewJPEG().count - 200
        for _ in 0..<3000 {
            var bytes = seed
            for _ in 0..<Int.random(in: 1...6, using: &generator) {
                let position = Int.random(in: min(max(0, previewStart), bytes.count - 1)..<bytes.count, using: &generator)
                switch Int.random(in: 0..<3, using: &generator) {
                case 0: bytes[position] = UInt8.random(in: 0...255, using: &generator)
                case 1: bytes.removeSubrange(position...)
                default: bytes.insert(UInt8.random(in: 0...255, using: &generator), at: position)
                }
                if bytes.count < 2 { bytes = [0, 0] }
            }
            let result = MetadataFileReader.read(Data(bytes), format: .raw)
            if Self.violations(Data(bytes)).isEmpty {
                #expect(result.inventory.problems.isEmpty)
                #expect(result.inventory.previews.count <= 1)
                #expect(result.inventory.previews.allSatisfy { DNGPreviewRules.problems(in: $0, jpeg: TestConfiguration.previewJPEG).isEmpty })
            }
        }
    }

    @Test func thePreviewsDetailsComeFromTheReadBack() {
        let inventory = MetadataFileReader.read(Self.dng(), format: .raw).inventory
        #expect(PhotoDetails.Preview(inventory.previews.first) == PhotoDetails.Preview(longestSide: 1024, byteCount: CleanFiles.previewJPEG().count))
        #expect(PhotoDetails.Preview(nil) == nil)
        let sideless = MetadataInventory.EmbeddedPreview(
            newSubFileType: 1, width: nil, height: 4, bitsPerSample: [], compression: 7, photometricInterpretation: 6,
            samplesPerPixel: 3, byteCount: 4, jpeg: nil)
        #expect(PhotoDetails.Preview(sideless) == nil)
        #expect(!DNGPreviewRules.hasAllowedSize(sideless, longestSide: 1024))
        let square = MetadataInventory.EmbeddedPreview(
            newSubFileType: 1, width: 512, height: 512, bitsPerSample: [8, 8, 8], compression: 7, photometricInterpretation: 6,
            samplesPerPixel: 3, byteCount: 4, jpeg: nil)
        #expect(DNGPreviewRules.hasAllowedSize(square, longestSide: 512))
        #expect(!DNGPreviewRules.hasAllowedSize(square, longestSide: 511))
        let withXMP = MetadataInventory.EmbeddedPreview(
            newSubFileType: 1, width: 4, height: 4, bitsPerSample: [8, 8, 8], compression: 7, photometricInterpretation: 6,
            samplesPerPixel: 3, byteCount: 4,
            jpeg: MetadataInventory(xmpProperties: [.init(namespace: "http://ns.adobe.com/xap/1.0/", name: "CreateDate", value: "2026")]))
        #expect(DNGPreviewRules.problems(in: withXMP, jpeg: TestConfiguration.previewJPEG) == ["a JPEG XMP property CreateDate"])
        var appended = MetadataInventory()
        appended.append(inventory)
        #expect(appended.previews == inventory.previews)
    }
}

}

/// Makes the preview step's result from a closure, and records what it was given.
final class PreviewLog: @unchecked Sendable {
    private let lock = NSLock()
    private var files: [PhotoFile] = []

    private var jpegs: [DNGPreviewOptions.JPEG] = []

    func record(_ file: PhotoFile) {
        lock.withLock { files.append(file) }
    }

    func record(_ jpeg: DNGPreviewOptions.JPEG) {
        lock.withLock { jpegs.append(jpeg) }
    }

    var recorded: [PhotoFile] { lock.withLock { files } }

    /// The preview sizes the preview step was asked for, in order.
    var sizes: [DNGPreviewOptions.JPEG] { lock.withLock { jpegs } }
}

/// A developer that also gives the DNG its preview, as `RAWDeveloper` does.
struct PreviewingDeveloper: PhotoDeveloping, DNGPreviewing {
    var base = FakeDeveloper()
    /// What the preview step returns for the DNG it is given.
    var makes: @Sendable (PhotoFile) -> PhotoFile? = { _ in PhotoFile(format: .raw, data: CleanFiles.dng(for: DNGPreviewTests.Save.allowlist)) }
    let log = PreviewLog()

    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        try await base.develop(raw, to: format, metadata: metadata)
    }

    func addingPreview(to dng: PhotoFile, jpeg: DNGPreviewOptions.JPEG) -> PhotoFile? {
        log.record(dng)
        log.record(jpeg)
        return makes(dng)
    }
}

/// Signs a DNG by rebuilding it with the store tag, keeping whether it held a preview, and fails
/// for the files chosen.
struct PreviewSigner: PhotoSigning {
    struct Failure: Error {}
    /// Whether a DNG that holds a preview fails to sign.
    var failsWithPreview = false
    /// Whether every file fails to sign.
    var failsAlways = false
    let log = PreviewLog()

    func sign(_ file: PhotoFile) async throws -> PhotoFile {
        log.record(file)
        let hasPreview = !MetadataFileReader.read(file.data, format: file.format).inventory.previews.isEmpty
        if failsAlways || (failsWithPreview && hasPreview) { throw Failure() }
        guard file.format == .raw else { return try await FakeSigner().sign(file) }
        let root = CleanFiles.tiff(for: DNGPreviewTests.Save.allowlist, includePreview: hasPreview)
        root.entries.append((0xCD41, .bytes(Array("c2pa".utf8))))
        return PhotoFile(format: .raw, data: Data(TIFFBuilder.build(root)))
    }
}

/// Rejects every DNG without a preview, to reach the save's last fallback.
struct PreviewOnlyReader: MetadataReading {
    func readBack(_ file: PhotoFile) throws(CaptureError) -> MetadataReadBack {
        let result = MetadataFileReader.read(file.data, format: file.format)
        if file.format == .raw && result.inventory.previews.isEmpty { throw .metadataNotAllowed }
        return MetadataReadBack(file: result, imageIOKeys: [])
    }
}

extension DNGPreviewTests {
/// The save: the preview's place in the order, and every way it falls back.
struct Save {
    static let allowlist = MetadataPlan(appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false)

    /// A captured RAW whose DNG is the camera's: no preview.
    static func rawPhoto() -> CapturedPhoto {
        CapturedPhoto(
            data: Data(TIFFBuilder.build(CleanFiles.tiff(for: allowlist, includePreview: false))),
            format: .bayerRAW(pixelFormat: "bgg4"), lensID: "wide", dimensions: PhotoDimensions(width: 4, height: 3),
            exposureDuration: nil, iso: nil, rawImageData: Data(CleanFiles.rawImageData), isProcessedByChoice: false, mayMergeFrames: false)
    }

    static func saver(
        developer: PreviewingDeveloper = PreviewingDeveloper(), signer: (any PhotoSigning)? = nil,
        reader: any MetadataReading = BytesReader(), library: FakeLibrary,
        dngPreview: DNGPreviewOptions = TestConfiguration.dngPreview
    ) -> PhotoSaver {
        PhotoSaver(
            developer: developer, signer: signer, reader: reader, library: library, appVersion: "0.2.0",
            softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText,
            dngPreview: dngPreview, viewer: TestConfiguration.viewer)
    }

    static func hasPreview(_ file: PhotoFile?) -> Bool {
        file.map { !MetadataFileReader.read($0.data, format: $0.format).inventory.previews.isEmpty } == true
    }

    static var rawPlusHEIF: SaveSettings {
        var settings = SaveSettings()
        settings.setFormat(.raw, isSelected: true)
        settings.setFormat(.heif, isSelected: true)
        return settings
    }

    @Test func theDNGIsSavedWithItsPreviewAndTheHEIFWithout() async throws {
        let library = FakeLibrary()
        let developer = PreviewingDeveloper()
        let photo = Self.rawPhoto()
        let saved = try await Self.saver(developer: developer, library: library).save(photo, settings: Self.rawPlusHEIF)
        let files = await library.added.first?.map(\.primary) ?? []
        #expect(files.map(\.format) == [.raw, .heif])
        #expect(Self.hasPreview(files.first) && !Self.hasPreview(files.last))
        // The preview step got the camera's DNG and 1.1.0's size, and the RAW image data is
        // unchanged.
        #expect(developer.log.recorded.map(\.data) == [photo.data])
        #expect(developer.log.sizes == [TestConfiguration.previewJPEG])
        #expect(TestConfiguration.previewJPEG.longestSide == 1024 && TestConfiguration.previewJPEG.maximumByteCount == 300_000)
        #expect(MetadataFileReader.read(try #require(files.first).data, format: .raw).rawImageData == photo.rawImageData)
        let details = try #require(saved.details)
        #expect(details.rawFile?.preview == PhotoDetails.Preview(longestSide: 1024, byteCount: CleanFiles.previewJPEG().count))
        #expect(details.files.first { $0.format == .heif }?.preview == nil)
        #expect(saved.metadata[.raw]?.previews.count == 1)
        // The time the preview took is in the details, for device check 19.
        #expect(details.timings.preview != nil)
    }

    /// An app that passes `DNGPreviewOptions.none` saves the DNG as the camera wrote it: the
    /// preview step is never asked (decision 211, item A15).
    @Test func withNoPreviewTheDNGIsSavedAsTheCameraWroteIt() async throws {
        let library = FakeLibrary()
        let developer = PreviewingDeveloper()
        let photo = Self.rawPhoto()
        let saver = Self.saver(developer: developer, library: library, dngPreview: .none)
        #expect(saver.plan(for: MetadataSettings()).dngPreview == .none)
        let saved = try await saver.save(photo, settings: Self.rawPlusHEIF)
        #expect(developer.log.recorded.isEmpty)
        #expect(await library.added.first?.first?.primary.data == photo.data)
        #expect(saved.details?.rawFile?.preview == nil)
        #expect(saved.details?.timings.preview == nil)
    }

    /// With the person's Preview in RAW Files off, the DNG is saved as the camera wrote it too, and
    /// the read-back then takes no preview; the app's own options can only be turned off by it.
    @Test func withTheSwitchOffTheDNGIsSavedAsTheCameraWroteIt() async throws {
        let library = FakeLibrary()
        let developer = PreviewingDeveloper()
        let photo = Self.rawPhoto()
        let saver = Self.saver(developer: developer, library: library)
        var settings = Self.rawPlusHEIF
        #expect(saver.plan(for: settings.metadata).dngPreview == TestConfiguration.dngPreview)
        settings.metadata.writesRAWPreview = false
        let plan = saver.plan(for: settings.metadata)
        #expect(plan.dngPreview == .none && plan.allowlist(for: .raw, signed: false).dngPreview == .none)
        let saved = try await saver.save(photo, settings: settings)
        #expect(developer.log.recorded.isEmpty)
        #expect(await library.added.first?.first?.primary.data == photo.data)
        #expect(saved.details?.rawFile?.preview == nil)
        settings.metadata.writesRAWPreview = true
        #expect(Self.saver(library: library, dngPreview: .none).plan(for: settings.metadata).dngPreview == .none)
    }

    /// Another app's size reaches the preview step, and the read-back checks the preview against
    /// the same size: a preview larger than it is dropped, and the DNG saved without it.
    @Test func anotherSizeReachesTheWriterAndTheReadBack() async throws {
        let library = FakeLibrary()
        let developer = PreviewingDeveloper()
        let photo = Self.rawPhoto()
        let smaller = DNGPreviewOptions.jpeg(longestSide: 512, maximumByteCount: 100_000, qualities: [0.8, 0.6, 0.4])
        let saved = try await Self.saver(developer: developer, library: library, dngPreview: smaller)
            .save(photo, settings: Self.rawPlusHEIF)
        #expect(developer.log.sizes == [smaller.jpeg].compactMap { $0 })
        #expect(await library.added.first?.first?.primary.data == photo.data)
        #expect(saved.details?.rawFile?.preview == nil)
    }

    @Test func aPreviewThatCantBeMadeLeavesTheDNGAsTheCameraWroteIt() async throws {
        let library = FakeLibrary()
        let photo = Self.rawPhoto()
        let developer = PreviewingDeveloper(makes: { _ in nil })
        let saved = try await Self.saver(developer: developer, library: library).save(photo, settings: Self.rawPlusHEIF)
        #expect(await library.added.first?.first?.primary.data == photo.data)
        #expect(saved.details?.rawFile?.preview == nil)
    }

    /// Fail closed: a file with a preview that fails the read-back (a detail in the preview, or
    /// RAW data that changed) is never saved; the DNG is saved without the preview.
    @Test(arguments: [0, 1, 2])
    func aPreviewThatFailsTheReadBackIsDropped(kind: Int) async throws {
        let library = FakeLibrary()
        let photo = Self.rawPhoto()
        let developer = PreviewingDeveloper(makes: { _ in
            let root = CleanFiles.tiff(for: Self.allowlist, includePreview: false)
            switch kind {
            case 0:
                root.entries.append((0x014A, .directories([CleanFiles.previewDirectory(replacing: [(0x0132, .ascii("2026"))])])))
            case 1:
                root.entries.removeAll { $0.0 == 0x0111 }
                root.entries += [(0x0111, .blobs([[9]])), (0x014A, .directories([CleanFiles.previewDirectory()]))]
            default:
                root.entries.append((0x014A, .directories([CleanFiles.previewDirectory(), CleanFiles.previewDirectory()])))
            }
            return PhotoFile(format: .raw, data: Data(TIFFBuilder.build(root)))
        })
        let saved = try await Self.saver(developer: developer, library: library).save(photo, settings: Self.rawPlusHEIF)
        #expect(await library.added.first?.first?.primary.data == photo.data)
        #expect(saved.details?.rawFile?.preview == nil)
        #expect(saved.formats == [.raw, .heif])
    }

    /// The order: the preview, then the read-back, then the signature over the file with the
    /// preview, then the signed file's read-back. A signed DNG holds the preview.
    @Test func thePreviewIsInTheFileBeforeItIsSigned() async throws {
        let library = FakeLibrary()
        let signer = PreviewSigner()
        let saved = try await Self.saver(signer: signer, library: library).save(
            Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(saved.signature == .signed)
        let signedRAW = signer.log.recorded.first { $0.format == .raw }
        #expect(Self.hasPreview(signedRAW))
        let savedRAW = try #require(await library.added.first?.first?.primary)
        #expect(Self.hasPreview(savedRAW))
        #expect(MetadataFileReader.read(savedRAW.data, format: .raw).inventory.tags.contains { $0.tag == 0xCD41 })
    }

    /// A preview never costs a signature: a DNG that can be signed only without its preview is
    /// saved signed, without it.
    @Test func aDNGThatSignsOnlyWithoutThePreviewIsSavedSignedWithoutIt() async throws {
        let library = FakeLibrary()
        let signer = PreviewSigner(failsWithPreview: true)
        let saved = try await Self.saver(signer: signer, library: library).save(
            Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(saved.signature == .signed)
        let raw = try #require(await library.added.first?.first?.primary)
        #expect(!Self.hasPreview(raw))
        #expect(MetadataFileReader.read(raw.data, format: .raw).inventory.tags.contains { $0.tag == 0xCD41 })
        #expect(saved.details?.rawFile?.preview == nil)
    }

    /// When signing fails with and without the preview, or the file without it fails the
    /// read-back, the DNG is saved unsigned with its preview, and the status says why.
    @Test func whenNoSignatureCanBeMadeTheDNGKeepsItsPreview() async throws {
        let library = FakeLibrary()
        let saved = try await Self.saver(signer: PreviewSigner(failsAlways: true), library: library).save(
            Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(saved.signature == .unsigned(.failed))
        #expect(Self.hasPreview(await library.added.first?.first?.primary))
        let onlyWithPreview = FakeLibrary()
        let second = try await Self.saver(
            signer: PreviewSigner(failsWithPreview: true), reader: PreviewOnlyReader(), library: onlyWithPreview
        ).save(Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(second.signature == .unsigned(.failed))
        #expect(Self.hasPreview(await onlyWithPreview.added.first?.first?.primary))
        // A signed file that fails its read-back is a failed signature too, and the retry
        // without the preview fails the same way.
        let broken = FakeLibrary()
        let third = try await Self.saver(signer: FakeSigner(breaksFiles: [.raw]), library: broken).save(
            Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(third.signature == .unsigned(.signedFileFailedCheck))
        #expect(Self.hasPreview(await broken.added.first?.first?.primary))
    }

    @Test func withSigningOffOrNoSignerThePreviewIsKept() async throws {
        let off = FakeLibrary()
        let saved = try await Self.saver(signer: PreviewSigner(), library: off).save(Self.rawPhoto(), settings: Self.rawPlusHEIF)
        #expect(saved.signature == .unsigned(.turnedOff))
        #expect(Self.hasPreview(await off.added.first?.first?.primary))
        let none = FakeLibrary()
        let unsigned = try await Self.saver(library: none).save(Self.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(unsigned.signature == .unsigned(.unavailable))
        #expect(Self.hasPreview(await none.added.first?.first?.primary))
    }

    /// HEIF and JPEG files are unchanged, and a photo without a DNG, or a processed fallback,
    /// gets no preview.
    @Test func onlyADNGGetsAPreview() async throws {
        let developer = PreviewingDeveloper()
        var heifOnly = SaveSettings()
        heifOnly.setFormat(.heif, isSelected: true)
        heifOnly.setFormat(.raw, isSelected: false)
        let library = FakeLibrary()
        _ = try await Self.saver(developer: developer, library: library).save(Self.rawPhoto(), settings: heifOnly)
        #expect(developer.log.recorded.isEmpty)
        #expect(await library.added.first?.first?.primary.format == .heif)
        #expect(SaveTimings().preview == nil && SaveTimings(preview: .zero).preview == .zero)
        let fallback = CapturedPhoto(
            data: CleanFiles.jpeg(for: MetadataPlan(appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .jpeg, signed: false)),
            format: .processedFallback(.jpeg), lensID: "front", dimensions: PhotoDimensions(width: 4, height: 3),
            exposureDuration: nil, iso: nil, isProcessedByChoice: false, mayMergeFrames: false)
        _ = try await Self.saver(developer: developer, library: FakeLibrary()).save(fallback, settings: Self.rawPlusHEIF)
        #expect(developer.log.recorded.isEmpty)
    }

    /// Every frame of a burst or bracket is a photo of its own, saved the same way, so each DNG
    /// holds its preview.
    @Test func everyFrameOfASeriesHoldsAPreview() async throws {
        let library = FakeLibrary()
        let developer = PreviewingDeveloper()
        let saver = Self.saver(developer: developer, library: library)
        for _ in 0..<3 {
            _ = try await saver.save(Self.rawPhoto(), settings: Self.rawPlusHEIF)
        }
        let added = await library.added
        #expect(added.count == 3)
        #expect(added.allSatisfy { Self.hasPreview($0.first?.primary) })
        #expect(developer.log.recorded.count == 3)
    }
}
}
