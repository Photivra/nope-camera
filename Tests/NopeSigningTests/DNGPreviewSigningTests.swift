import CoreGraphics
import Foundation
@_spi(NopeInternals) import NopeCore
import Testing

@testable import NopeDevelop
@testable import NopeSigning

/// A DNG with its preview for file browsers (issue #131) is signed like any DNG: the signature's
/// slot is made in the file with the preview, so the signature covers it, the signed file still
/// holds the preview and the camera's RAW data, and a change to one byte of the preview stops it
/// verifying.
@Suite(.timeLimit(.minutes(1)))
struct DNGPreviewSigningTests {
    let signer = ContentCredentialsSigner(
        keyProvider: SimulatorSoftwareKeyProvider(), generator: ClaimGenerator(name: TestBrand.signerName, version: "0.1.0"), certificateName: TestBrand.certificateName)

    /// The synthetic DNG with a 512 × 384 preview placed by the app's writer.
    static func previewedDNG() throws -> Data {
        let writer = DNGPreviewWriter(picture: { _, _ in CompatibilityRun.previewPicture(side: 512) })
        return try #require(writer.addingPreview(to: PhotoFile(format: .raw, data: SyntheticPhotos.dng()), jpeg: TestConfiguration.previewJPEG)).data
    }

    @Test func aSignedDNGWithItsPreviewVerifies() async throws {
        let previewed = try Self.previewedDNG()
        let signed = try await signer.signData(previewed, as: .singleFrameRAW)
        let report = Report(try validate(signed, as: .singleFrameRAW))
        #expect(report.state == "Valid")
        #expect(report.codes("success").contains("assertion.dataHash.match"))
        #expect(report.codes("failure") == ["signingCredential.untrusted"])
        #expect(ImageIOType.read(signed) == ImageIOType(type: "com.adobe.raw-image", count: 1))
        // The slot moved the preview with everything after IFD0's new entry: it is still whole.
        let readBack = MetadataFileReader.read(signed, format: .raw)
        #expect(readBack.inventory.problems.isEmpty)
        let preview = try #require(readBack.inventory.previews.first)
        #expect(DNGPreviewRules.problems(in: preview, jpeg: TestConfiguration.previewJPEG).isEmpty, "\(DNGPreviewRules.problems(in: preview, jpeg: TestConfiguration.previewJPEG))")
        #expect(readBack.rawImageData == MetadataFileReader.rawImageData(ofDNG: SyntheticPhotos.dng()))
        #expect(readBack.inventory.tags.contains { $0.directory == .primary && $0.tag == 0xCD41 })
    }

    @Test func aChangeToThePreviewStopsTheSignatureVerifying() async throws {
        let previewed = try Self.previewedDNG()
        let signed = try await signer.signData(previewed, as: .singleFrameRAW)
        let preview = try #require(MetadataFileReader.read(signed, format: .raw).inventory.previews.first)
        // The preview's JPEG ends just before the signature's store; find it by its own bytes.
        let jpeg = previewed.suffix(preview.byteCount)
        let range = try #require(signed.range(of: jpeg))
        let index = range.lowerBound - signed.startIndex + preview.byteCount / 2
        let report = Report(try validate(flippingBit(of: signed, at: index), as: .singleFrameRAW))
        #expect(report.state == "Invalid")
        #expect(report.codes("failure").contains("assertion.dataHash.mismatch"))
    }
}
