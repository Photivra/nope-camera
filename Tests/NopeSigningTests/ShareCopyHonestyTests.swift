import Foundation
import ImageIO
import Testing

@_spi(NopeInternals) @testable import NopeCore
@testable import NopeDevelop
@testable import NopeSigning

extension PreviewingFixtureDeveloper: DetailFreeCopying {
    func detailFreeCopy(of file: PhotoFile, plan: MetadataPlan) -> PhotoFile? {
        developer.detailFreeCopy(of: file, plan: plan)
    }
}

extension SavePipelineTests {
/// The honesty test of the copy without optional details (issue #132; docs/plans/1.1.0.md, 3.9),
/// with the real pipeline: files saved by `PhotoSaver` with `RAWDeveloper`, `ImageIOReadBack` and
/// `ContentCredentialsSigner` for the rows of the file compatibility matrix, then copied by
/// `DetailFreeCopyWriter` and checked by `PhotoSaver.detailFreeCopies(of:metadata:)`.
///
/// Every saved file must give a copy, and each copy must hold no optional detail and no
/// signature, open in ImageIO as its own type with one image, and carry the saved file's image
/// data byte for byte. As Saved shares the saved bytes themselves, which the state machine's
/// tests check (`ShareCopyTests`).
@Suite(.timeLimit(.minutes(2)))
struct ShareCopyHonestyTests {
    /// The rows that change what a file holds: each detail alone and all on, signed and not;
    /// every file option; Standard File Tags off; the processed fallbacks; the locations.
    static var cases: [CompatibilityCase] {
        CompatibilityCase.metadataClasses + CompatibilityCase.fileOptions + CompatibilityCase.standardTagsOff
            + CompatibilityCase.processedFallbacks + CompatibilityCase.locations
    }

    @Test(arguments: cases)
    func everySavedFileGivesACopyWithoutOptionalDetails(_ compatibilityCase: CompatibilityCase) async throws {
        let library = RecordingLibrary()
        let saver = PhotoSaver(
            developer: PreviewingFixtureDeveloper(),
            signer: ContentCredentialsSigner(
                keyProvider: SimulatorSoftwareKeyProvider(), generator: ClaimGenerator(name: TestBrand.signerName, version: CompatibilityRun.appVersion), certificateName: TestBrand.certificateName),
            reader: ImageIOReadBack(), library: library, appVersion: CompatibilityRun.appVersion, softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        var settings = SaveSettings()
        for format in PhotoFormat.allCases { settings.setFormat(format, isSelected: compatibilityCase.formats.contains(format)) }
        settings.metadata = compatibilityCase.metadata
        settings.developedLook = compatibilityCase.look
        settings.fileOptions = compatibilityCase.options
        settings.mirrorsFrontCamera = compatibilityCase.mirrored
        let saved = try await saver.save(try CompatibilityRun.capturedPhoto(for: compatibilityCase), settings: settings)
        let files = library.files
        #expect(saved.signature == (compatibilityCase.metadata.signsPhotos ? .signed : .unsigned(.turnedOff)))

        let outcome = saver.detailFreeCopies(of: files, metadata: compatibilityCase.metadata)
        guard case .copies(let copies) = outcome else {
            Issue.record("\(compatibilityCase.name): \(outcome)")
            return
        }
        #expect(copies.map(\.saved) == files)
        for copy in copies {
            let label = "\(compatibilityCase.name) \(copy.copy.format)"
            #expect(copy.copy.format == copy.saved.format, "\(label)")
            #expect(copy.copy.contentCredentials == nil, "\(label)")
            #expect(!ShareWithoutDetails.holdsAnOptionalDetail(copy.copyInventory, appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel), "\(label)")
            #expect(
                !copy.copyInventory.blocks.contains { $0.localizedCaseInsensitiveContains("c2pa") || $0.contains("APP11") },
                "\(label): \(copy.copyInventory.blocks)")
            #expect(ShareWithoutDetails.imageDataMatches(saved: copy.saved, copy: copy.copy), "\(label)")
            let source = try #require(CGImageSourceCreateWithData(copy.copy.data as CFData, nil), "\(label)")
            #expect(CGImageSourceGetCount(source) == 1, "\(label)")
            #expect(CGImageSourceGetType(source) as String? == Self.typeIdentifier(copy.copy.format), "\(label)")
            if compatibilityCase.location != nil || compatibilityCase.metadata.isOn(.location) {
                #expect(!ShareWithoutDetails.held(.location, in: [copy.copyInventory], appName: TestBrand.softwareName, genericCameraModel: TestConfiguration.metadataText.genericCameraModel), "\(label)")
            }
        }

        let summary = ShareWithoutDetails.summary(
            of: copies, savedSignature: saved.signature, name: ExportFileName.name(for: copies.map(\.copyInventory), neutral: false))
        #expect(!summary.name.isDated, "a copy never has a dated name")
        #expect(summary.savedWasSigned == compatibilityCase.metadata.signsPhotos)
    }

    /// The type identifier ImageIO reports for a format.
    static func typeIdentifier(_ format: PhotoFormat) -> String {
        switch format {
        case .raw: "com.adobe.raw-image"
        case .heif: "public.heic"
        case .jpeg: "public.jpeg"
        }
    }
}
}
