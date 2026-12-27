import Foundation
import Testing

@testable import NopeCore

/// A developer that places the instructions, as `RAWDeveloper` does, and records the DNG and the
/// options of each development.
struct SourceRecordingDeveloper: PhotoDeveloping, DNGLensCorrectionWriting {
    /// What the step returns, instead of the DNG with the instructions.
    var makes: (@Sendable (Data) -> PhotoFile?)?
    /// The DNGs it was asked to add instructions to, in order.
    let asked = PreviewLog()
    /// The DNGs it developed from, in order.
    let sources = PreviewLog()
    /// The lens correction choice of each development, in order.
    let choices = ChoiceLog()

    func develop(_ raw: PhotoFile, to format: PhotoFormat, metadata: MetadataPlan)
        async throws(CaptureError) -> PhotoFile
    {
        try await develop(raw, to: format, options: DevelopedFileOptions(), metadata: metadata)
    }

    func develop(
        _ raw: PhotoFile, to format: PhotoFormat, options: DevelopedFileOptions, metadata: MetadataPlan
    ) async throws(CaptureError) -> PhotoFile {
        sources.record(raw)
        choices.record(options.lensCorrection)
        return try await FakeDeveloper().develop(raw, to: format, metadata: metadata)
    }

    func addingLensCorrections(_ instructions: Data, to dng: PhotoFile) -> PhotoFile? {
        asked.record(dng)
        return makes.map { $0(instructions) } ?? DNGLensCorrectionsTests.dng(instructions)
    }
}

/// The lens correction choices a developer was given.
final class ChoiceLog: @unchecked Sendable {
    private let lock = NSLock()
    private var choices: [Bool?] = []

    func record(_ choice: Bool?) {
        lock.withLock { choices.append(choice) }
    }

    var recorded: [Bool?] { lock.withLock { choices } }
}

/// The person's choice of lens correction for the HEIF and JPEG copies
/// (`DevelopedFileOptions.lensCorrection`): how it is stored, and what the saver develops from.
struct CopyLensCorrectionTests {
    /// Saves a photo as RAW, HEIF and JPEG and returns the files the library was given.
    static func save(
        _ photo: CapturedPhoto, developer: any PhotoDeveloping, lensCorrection: Bool?,
        metadata: MetadataSettings = DNGLensCorrectionsTests.metadata()
    ) async throws -> [PhotoFile] {
        let library = FakeLibrary()
        let saver = PhotoSaver(
            developer: developer, signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0",
            softwareName: TestBrand.softwareName, metadataPolicy: .documented,
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
            viewer: TestConfiguration.viewer)
        var settings = SaveSettings()
        for format in PhotoFormat.allCases { settings.setFormat(format, isSelected: true) }
        settings.metadata = metadata
        settings.fileOptions.lensCorrection = lensCorrection
        _ = try await saver.save(photo, settings: settings)
        return await library.added.first?.map(\.primary) ?? []
    }

    /// No choice by default, so the app's own value decides; a choice is not a default.
    @Test func thereIsNoChoiceByDefault() {
        var options = DevelopedFileOptions()
        #expect(options.lensCorrection == nil && options.isDefault)
        options.lensCorrection = true
        #expect(options.lensCorrection == true && !options.isDefault)
        options.lensCorrection = false
        #expect(options.lensCorrection == false && !options.isDefault)
        options.lensCorrection = nil
        #expect(options.isDefault)
    }

    /// The choice is stored with the other file options, and options stored before it existed
    /// still decode, without a choice.
    @Test func theChoiceIsStoredAndOlderOptionsStillDecode() throws {
        var options = DevelopedFileOptions()
        options.lensCorrection = true
        let stored = try JSONEncoder().encode(options)
        #expect(try JSONDecoder().decode(DevelopedFileOptions.self, from: stored) == options)

        let older = Data(#"{"heifQuality":"systemDefault","jpegQuality":"maximum","heifBitDepth":10,"colorSpace":"sRGB"}"#.utf8)
        let decoded = try JSONDecoder().decode(DevelopedFileOptions.self, from: older)
        #expect(decoded.lensCorrection == nil && decoded.colorSpace == .sRGB)

        var settings = SaveSettings()
        settings.fileOptions.lensCorrection = false
        let saved = try JSONDecoder().decode(SaveSettings.self, from: JSONEncoder().encode(settings))
        #expect(saved.fileOptions.lensCorrection == false)
    }

    /// With the choice on, both copies are developed from the DNG with the camera's instructions,
    /// and the developer is told the choice. The saved RAW holds none, as its own detail is off.
    @Test func theCopiesAreDevelopedFromTheDNGWithTheInstructions() async throws {
        let developer = SourceRecordingDeveloper()
        let photo = DNGLensCorrectionsTests.photo(DNGLensCorrectionsTests.vignette)
        let metadata = DNGLensCorrectionsTests.metadata(isOn: false)
        let files = try await Self.save(photo, developer: developer, lensCorrection: true, metadata: metadata)
        #expect(files.map(\.format) == [.raw, .heif, .jpeg])
        let withInstructions = DNGLensCorrectionsTests.dng(DNGLensCorrectionsTests.vignette)
        #expect(developer.asked.recorded == [PhotoFile(format: .raw, data: photo.data)])
        #expect(developer.sources.recorded == [withInstructions, withInstructions])
        #expect(developer.choices.recorded == [true, true])
        // Privacy: the DNG with the instructions is only developed from, never saved.
        let saved = try #require(files.first)
        #expect(saved.data == photo.data)
        #expect(MetadataFileReader.read(saved.data, format: .raw).lensCorrections == nil)
    }

    /// Without the choice, or with it off, the copies come from the DNG as captured and nothing
    /// is added to it.
    @Test(arguments: [nil, false] as [Bool?])
    func withoutTheChoiceTheCopiesComeFromTheCapturedDNG(choice: Bool?) async throws {
        let developer = SourceRecordingDeveloper()
        let photo = DNGLensCorrectionsTests.photo(DNGLensCorrectionsTests.vignette)
        let metadata = DNGLensCorrectionsTests.metadata(isOn: false)
        _ = try await Self.save(photo, developer: developer, lensCorrection: choice, metadata: metadata)
        let captured = PhotoFile(format: .raw, data: photo.data)
        #expect(developer.asked.recorded.isEmpty)
        #expect(developer.sources.recorded == [captured, captured])
        #expect(developer.choices.recorded == [choice, choice])
    }

    /// The copies come from the captured DNG when the camera gave no instructions, when the list
    /// holds anything but known corrections, when the developer can't add them, and with a
    /// developer that has no such step. The photo is saved either way.
    @Test func theCopiesComeFromTheCapturedDNGWhenTheInstructionsCannotBeUsed() async throws {
        let captured = PhotoFile(format: .raw, data: DNGLensCorrectionsTests.photo(nil).data)
        let metadata = DNGLensCorrectionsTests.metadata(isOn: false)

        let none = SourceRecordingDeveloper()
        _ = try await Self.save(DNGLensCorrectionsTests.photo(nil), developer: none, lensCorrection: true, metadata: metadata)
        #expect(none.asked.recorded.isEmpty && none.sources.recorded == [captured, captured])

        let unknown = SourceRecordingDeveloper()
        let other = OpcodeLists.list(OpcodeLists.opcode(1, [UInt8](repeating: 0, count: 56)))
        _ = try await Self.save(DNGLensCorrectionsTests.photo(other), developer: unknown, lensCorrection: true, metadata: metadata)
        #expect(unknown.asked.recorded.isEmpty && unknown.sources.recorded == [captured, captured])

        var refusing = SourceRecordingDeveloper()
        refusing.makes = { _ in nil }
        let photo = DNGLensCorrectionsTests.photo(DNGLensCorrectionsTests.vignette)
        _ = try await Self.save(photo, developer: refusing, lensCorrection: true, metadata: metadata)
        #expect(refusing.asked.recorded == [captured] && refusing.sources.recorded == [captured, captured])

        let files = try await Self.save(photo, developer: FakeDeveloper(), lensCorrection: true, metadata: metadata)
        #expect(files.map(\.format) == [.raw, .heif, .jpeg])
    }
}
