import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Builds opcode lists (DNG 1.7, chapter 7): always big-endian, whatever the file's byte order.
enum OpcodeLists {
    /// A 32-bit number.
    static func number(_ value: UInt32) -> [UInt8] {
        [UInt8(value >> 24), UInt8(value >> 16 & 0xFF), UInt8(value >> 8 & 0xFF), UInt8(value & 0xFF)]
    }

    /// One opcode: its ID, DNG 1.3.0.0, the optional flag, the parameters' size and the parameters.
    static func opcode(_ id: UInt32, _ parameters: [UInt8], size: UInt32? = nil) -> [UInt8] {
        number(id) + [1, 3, 0, 0] + number(1) + number(size ?? UInt32(parameters.count)) + parameters
    }

    /// `FixVignetteRadial`: five coefficients and the center, each a DOUBLE.
    static func vignette(byteCount: Int = 56) -> [UInt8] {
        opcode(3, (0..<byteCount).map { UInt8($0 & 0x7F) })
    }

    /// `GainMap`: the area and planes it covers, its points, spacing and origin, the map's planes
    /// (as many as it covers, or `maps`), and one FLOAT per point and map plane, or `gains` of them.
    static func gainMap(
        rows: UInt32 = 3, columns: UInt32 = 4, planes: UInt32 = 1, maps: UInt32? = nil, gains: Int? = nil
    ) -> [UInt8] {
        let maps = maps ?? planes
        let count = gains ?? Int(rows) * Int(columns) * Int(maps)
        let zeros = [UInt8](repeating: 0, count: 32)
        return opcode(
            9, zeros[..<20] + number(planes) + zeros[..<8] + number(rows) + number(columns) + zeros + number(maps)
                + [[UInt8]](repeating: [0x3F, 0x80, 0, 0], count: count).flatMap { $0 })
    }

    /// A list of these opcodes, stating how many there are, or `count`.
    static func list(_ opcodes: [UInt8]..., count: UInt32? = nil) -> Data {
        Data(number(count ?? UInt32(opcodes.count)) + opcodes.flatMap { $0 })
    }
}

/// A developer that places the instructions, as `RAWDeveloper` does.
struct LensCorrectionDeveloper: PhotoDeveloping, DNGLensCorrectionWriting {
    var base = FakeDeveloper()
    /// What the step returns, instead of the DNG with the instructions.
    var makes: (@Sendable (Data) -> PhotoFile?)?
    /// The files it was given, in order.
    let log = PreviewLog()

    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        try await base.develop(raw, to: format, metadata: metadata)
    }

    func addingLensCorrections(_ instructions: Data, to dng: PhotoFile) -> PhotoFile? {
        log.record(dng)
        return makes.map { $0(instructions) } ?? DNGLensCorrectionsTests.dng(instructions)
    }
}

/// Signs a DNG by rebuilding it with the store tag and the instructions it held.
struct LensCorrectionSigner: PhotoSigning {
    /// The files it was given, in order.
    let log = PreviewLog()

    func sign(_ file: PhotoFile) async throws -> PhotoFile {
        log.record(file)
        guard file.format == .raw else { return try await FakeSigner().sign(file) }
        return DNGLensCorrectionsTests.dng(MetadataFileReader.read(file.data, format: .raw).lensCorrections, signed: true)
    }
}

/// The camera's lens correction instructions (`OpcodeList3`): which lists are allowed, how they are
/// read back, and saving a DNG with them.
struct DNGLensCorrectionsTests {
    static let vignette = OpcodeLists.list(OpcodeLists.vignette())

    // MARK: The lists

    @Test func knownCorrectionsAreAllowed() {
        #expect(Self.vignette.count == 76)
        #expect(DNGLensCorrections.isAllowed(Self.vignette))
        #expect(DNGLensCorrections.isAllowed(OpcodeLists.list(OpcodeLists.gainMap())))
        #expect(DNGLensCorrections.isAllowed(OpcodeLists.list(OpcodeLists.vignette(), OpcodeLists.gainMap())))
        #expect(DNGLensCorrections.isAllowed(OpcodeLists.list(OpcodeLists.gainMap(planes: 3))))
        let large = OpcodeLists.list(OpcodeLists.gainMap(rows: 191, columns: 195))
        #expect(large.count == 149_076)
        #expect(DNGLensCorrections.isAllowed(large))
    }

    /// The system gives no usable picture of a RAW whose gain map has fewer maps than color planes.
    @Test func aGainMapNeedsAMapForEachOfOneOrThreePlanes() {
        for planes in UInt32(0)...4 {
            for maps in UInt32(0)...4 {
                let list = OpcodeLists.list(OpcodeLists.gainMap(planes: planes, maps: maps))
                let expected = planes == maps && (planes == 1 || planes == 3)
                #expect(DNGLensCorrections.isAllowed(list) == expected, "\(planes) planes, \(maps) maps")
            }
        }
    }

    @Test func everyOtherOpcodeIsRefused() {
        for id in Array(UInt32(0)...15) + [UInt32.max] where id != 3 && id != 9 {
            let other = OpcodeLists.opcode(id, [UInt8](repeating: 0, count: 56))
            #expect(!DNGLensCorrections.isAllowed(OpcodeLists.list(other)), "\(id)")
            #expect(!DNGLensCorrections.isAllowed(OpcodeLists.list(OpcodeLists.vignette(), other)), "\(id)")
        }
    }

    @Test func aListThatIsntExactlyItsOpcodesIsRefused() {
        let vignette = OpcodeLists.vignette()
        let map = OpcodeLists.gainMap()
        let refused: [Data] = [
            Data(), OpcodeLists.list(), OpcodeLists.list(vignette, count: 0), OpcodeLists.list(vignette, count: 2),
            OpcodeLists.list(vignette, count: .max), OpcodeLists.list(vignette, vignette, count: 1),
            OpcodeLists.list(vignette) + [0],
            OpcodeLists.list(OpcodeLists.vignette(byteCount: 48)), OpcodeLists.list(OpcodeLists.vignette(byteCount: 64)),
            OpcodeLists.list(OpcodeLists.opcode(3, [], size: 56)), OpcodeLists.list(OpcodeLists.opcode(3, [], size: .max)),
            OpcodeLists.list(OpcodeLists.gainMap(gains: 11)), OpcodeLists.list(OpcodeLists.gainMap(gains: 13)),
            OpcodeLists.list(OpcodeLists.opcode(9, [0, 0, 0])),
            OpcodeLists.list(OpcodeLists.gainMap(rows: .max, gains: 1)),
            OpcodeLists.list(OpcodeLists.gainMap(rows: 4_194_304, columns: 4_194_304, gains: 1)),
            OpcodeLists.list(OpcodeLists.gainMap(rows: 4_194_304, columns: 4_194_304, planes: 3, gains: 1)),
        ]
        for (index, list) in refused.enumerated() {
            #expect(!DNGLensCorrections.isAllowed(list), "list \(index)")
        }
        let both = OpcodeLists.list(vignette, map)
        for length in 0..<both.count {
            #expect(!DNGLensCorrections.isAllowed(both.prefix(length)), "\(length) bytes")
        }
    }

    @Test func aListOverTheLimitIsRefused() {
        let count = DNGLensCorrections.maximumByteCount / 72
        func list(_ count: Int) -> Data {
            Data(OpcodeLists.number(UInt32(count)) + [[UInt8]](repeating: OpcodeLists.vignette(), count: count).flatMap { $0 })
        }
        #expect(DNGLensCorrections.isAllowed(list(count)))
        #expect(!DNGLensCorrections.isAllowed(list(count + 1)))
    }

    /// Random damage never crashes the check, and what it still allows is as long as its opcodes say.
    @Test func damagedListsNeverCrashTheCheck() {
        var generator = SeededGenerator(seed: 3)
        let seed = [UInt8](OpcodeLists.list(OpcodeLists.vignette(), OpcodeLists.gainMap()))
        for _ in 0..<5000 {
            var bytes = seed
            for _ in 0..<Int.random(in: 1...4, using: &generator) {
                let position = Int.random(in: 0..<bytes.count, using: &generator)
                switch Int.random(in: 0..<4, using: &generator) {
                case 0: bytes[position] = UInt8.random(in: 0...255, using: &generator)
                case 1: bytes[position] = 0xFF
                case 2: bytes.removeSubrange(max(position, 1)...)
                default: bytes.insert(UInt8.random(in: 0...255, using: &generator), at: position)
                }
            }
            if DNGLensCorrections.isAllowed(Data(bytes)) { #expect(bytes.count == seed.count || bytes.count == 76) }
        }
    }

    // MARK: The read-back

    @Test(arguments: [false, true])
    func theReaderReturnsOnlyTheMainDirectorysOneList(bigEndian: Bool) {
        let list = [UInt8](Self.vignette)
        func read(_ entries: [(UInt16, TIFFBuilder.Value)]) -> Data? {
            MetadataFileReader.read(
                Data(TIFFBuilder.build(TIFFBuilder.Directory(entries), bigEndian: bigEndian)), format: .raw
            ).lensCorrections
        }
        let value = TIFFBuilder.Value.raw(type: 7, count: 76, bytes: list)
        #expect(read([(0xC74E, value)]) == Self.vignette)
        #expect(read([(0x0100, .long([4]))]) == nil)
        #expect(read([(0xC74E, value), (0xC74E, value)]) == nil)
        #expect(read([(0xC74E, .raw(type: 1, count: 76, bytes: list))]) == nil)
        #expect(read([(0x8769, .directories([TIFFBuilder.Directory([(0xC74E, value)])]))]) == nil)
        #expect(read([(0xC74E, .raw(type: 7, count: 99_999, bytes: list))]) == nil)
    }

    // MARK: The save

    /// Metadata settings with only Lens Correction Instructions on, or nothing.
    static func metadata(isOn: Bool = true, signs: Bool = false) -> MetadataSettings {
        var settings = MetadataSettings()
        settings.set(.lensCorrections, isOn: isOn)
        settings.signsPhotos = signs
        return settings
    }

    /// A DNG as the camera writes it, without instructions, or with these.
    static func dng(_ instructions: Data?, signed: Bool = false, rawImageData: [UInt8]? = nil) -> PhotoFile {
        let plan = MetadataPlan(
            settings: metadata(), appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        let root = CleanFiles.tiff(for: plan.allowlist(for: .raw, signed: false), includePreview: false)
        root.entries.removeAll { [0xC740, 0xC741, 0xC74E].contains($0.0) }
        if let instructions {
            root.entries.append((0xC74E, .raw(type: 7, count: UInt32(instructions.count), bytes: [UInt8](instructions))))
        }
        if signed { root.entries.append((0xCD41, .bytes(Array("c2pa".utf8)))) }
        if let rawImageData {
            root.entries.removeAll { $0.0 == 0x0111 }
            root.entries.append((0x0111, .blobs([rawImageData])))
        }
        return PhotoFile(format: .raw, data: Data(TIFFBuilder.build(root)))
    }

    static func photo(_ instructions: Data?) -> CapturedPhoto {
        CapturedPhoto(
            data: dng(nil).data, format: .bayerRAW(pixelFormat: "bgg4"), lensID: "wide",
            dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: nil, iso: nil,
            rawImageData: Data(CleanFiles.rawImageData), lensCorrections: instructions, isProcessedByChoice: false,
            mayMergeFrames: false)
    }

    /// Saves a photo and returns the files the library was given.
    static func save(
        _ photo: CapturedPhoto, developer: any PhotoDeveloping, signer: (any PhotoSigning)? = nil,
        metadata: MetadataSettings = metadata(), formats: Set<PhotoFormat> = [.raw]
    ) async throws -> [PhotoFile] {
        let library = FakeLibrary()
        let saver = PhotoSaver(
            developer: developer, signer: signer, reader: BytesReader(), library: library, appVersion: "0.2.0",
            softwareName: TestBrand.softwareName, metadataPolicy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
            viewer: TestConfiguration.viewer)
        var settings = SaveSettings()
        for format in PhotoFormat.allCases { settings.setFormat(format, isSelected: formats.contains(format)) }
        settings.metadata = metadata
        _ = try await saver.save(photo, settings: settings)
        return await library.added.first?.map(\.primary) ?? []
    }

    /// The DNG holds exactly the camera's bytes and RAW data; the HEIF beside it is not asked for.
    @Test func theDNGHoldsTheCamerasInstructions() async throws {
        let developer = LensCorrectionDeveloper()
        let photo = Self.photo(Self.vignette)
        let files = try await Self.save(photo, developer: developer, formats: [.raw, .heif])
        #expect(files.map(\.format) == [.raw, .heif])
        let read = try #require(files.first.map { MetadataFileReader.read($0.data, format: .raw) })
        #expect(read.lensCorrections == Self.vignette)
        #expect(read.rawImageData == photo.rawImageData)
        #expect(developer.log.recorded == [PhotoFile(format: .raw, data: photo.data)])
    }

    /// The signature covers them: the signer gets the file that already holds them.
    @Test func theSignerGetsTheFileWithTheInstructions() async throws {
        let signer = LensCorrectionSigner()
        let files = try await Self.save(
            Self.photo(Self.vignette), developer: LensCorrectionDeveloper(), signer: signer,
            metadata: Self.metadata(signs: true))
        #expect(signer.log.recorded.map { MetadataFileReader.read($0.data, format: .raw).lensCorrections } == [Self.vignette])
        let read = try #require(files.first.map { MetadataFileReader.read($0.data, format: .raw) })
        #expect(read.lensCorrections == Self.vignette)
        #expect(read.inventory.tags.contains { $0.tag == 0xCD41 })
    }

    /// With the switch off, without instructions, with a list that isn't allowed (ID 5), or with a
    /// developer that places none, the DNG is the camera's byte for byte, and nothing was placed.
    @Test func otherwiseTheDNGIsTheCameras() async throws {
        let developer = LensCorrectionDeveloper()
        let refused = OpcodeLists.list(OpcodeLists.opcode(5, [UInt8](repeating: 0, count: 56)))
        let cases: [(Data?, Bool, any PhotoDeveloping)] = [
            (Self.vignette, false, developer), (nil, true, developer), (refused, true, developer),
            (Self.vignette, true, FakeDeveloper()),
        ]
        for (index, (instructions, isOn, developer)) in cases.enumerated() {
            let photo = Self.photo(instructions)
            let files = try await Self.save(photo, developer: developer, metadata: Self.metadata(isOn: isOn))
            #expect(files.map(\.data) == [photo.data], "case \(index)")
        }
        #expect(developer.log.recorded.isEmpty)
    }

    /// Fail closed: instructions that can't be placed, that come with changed RAW data, or that read
    /// back different are left out, and the DNG is the camera's.
    @Test(arguments: [0, 1, 2])
    func instructionsThatFailAreLeftOut(kind: Int) async throws {
        let developer = LensCorrectionDeveloper(makes: { instructions in
            switch kind {
            case 0: nil
            case 1: Self.dng(instructions, rawImageData: [9])
            default: Self.dng(instructions.dropLast() + [0xFF])
            }
        })
        let photo = Self.photo(Self.vignette)
        let files = try await Self.save(photo, developer: developer)
        #expect(files.map(\.data) == [photo.data])
        #expect(developer.log.recorded.count == 1)
    }
}
