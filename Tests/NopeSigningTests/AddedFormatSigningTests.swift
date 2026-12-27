import Foundation
import NopeCore
import Testing

@testable import NopeSigning

/// What the signature says of a file in a format an app added (`AddedPhotoFormat`), and of a copy
/// developed from one: never "single frame" and never "RAW sensor data".
struct AddedFormatSigningTests {
    static let merged = AddedPhotoFormat(id: "merged-raw", container: .raw, mayMergeFrames: true)!
    static let single = AddedPhotoFormat(id: "single-heif", container: .heif, mayMergeFrames: false)!

    /// A file of one format, captured by the camera or developed by the package, marked or not.
    static func file(_ format: PhotoFormat, captured: Bool, in added: AddedPhotoFormat?) -> PhotoFile {
        PhotoFile(format: format, data: Data([1]), isProcessedByDevice: captured).inAddedFormat(added)
    }

    @Test(arguments: [
        (PhotoFormat.raw, true, SignableFile.addedFormatRAW), (.raw, false, .addedFormatRAW),
        (.heif, true, .addedFormatHEIF), (.jpeg, true, .addedFormatJPEG),
        (.heif, false, .developedFromAddedHEIF), (.jpeg, false, .developedFromAddedJPEG),
    ])
    func aMarkedFileIsNeverOneOfThePackagesOwnKinds(format: PhotoFormat, captured: Bool, kind: SignableFile) {
        let file = Self.file(format, captured: captured, in: Self.merged)
        #expect(SignableFile(file) == kind)
        #expect(kind.isOfAddedFormat)
        #expect(kind.format == format)
        #expect(!kind.isProcessedByChoice)
        // The same file without the mark is one of the package's own kinds.
        #expect(!SignableFile(Self.file(format, captured: captured, in: nil)).isOfAddedFormat)
    }

    @Test func theKindsSayWhoMadeTheFile() {
        let captured: Set<SignableFile> = [.addedFormatRAW, .addedFormatHEIF, .addedFormatJPEG]
        let developed: Set<SignableFile> = [.developedFromAddedHEIF, .developedFromAddedJPEG]
        for kind in SignableFile.allCases {
            #expect(kind.isOfAddedFormat == (captured.contains(kind) || developed.contains(kind)), "\(kind)")
            if captured.contains(kind) { #expect(kind.isProcessedByDevice, "\(kind)") }
            if developed.contains(kind) { #expect(!kind.isProcessedByDevice, "\(kind)") }
        }
        #expect(SignableFile.addedFormatRAW.mediaType == "image/x-adobe-dng")
        #expect(SignableFile.addedFormatHEIF.mediaType == "image/heic")
        #expect(SignableFile.developedFromAddedJPEG.mediaType == "image/jpeg")
    }

    /// Honesty: no sentence about an added format claims a single frame, RAW sensor data or little
    /// processing, with or without a stored picture style.
    @Test(arguments: SignableFile.allCases.filter(\.isOfAddedFormat), [false, true])
    func noSentenceClaimsWhatThePackageCannotKnow(kind: SignableFile, storesPictureStyle: Bool) {
        let text = ContentCredentialsManifest.description(of: kind, by: "Example Camera", storesPictureStyle: storesPictureStyle)
        for claim in ["single frame", "RAW", "as little processing", "Bayer", "LUT"] {
            #expect(!text.contains(claim), "\(kind): \(claim)")
        }
        #expect(text.contains("a format the app added"))
        #expect(text.contains("may have processed"))
        #expect(text.hasPrefix(kind.isProcessedByDevice ? "Captured by Example Camera" : "Developed by Example Camera"))
    }

    @Test func theSentencesAreWrittenOut() {
        #expect(
            ContentCredentialsManifest.addedFormatDescription(by: "Example Camera")
                == "Captured by Example Camera in a format the app added, which the device's camera may have processed.")
        #expect(
            ContentCredentialsManifest.developedFromAddedFormatDescription(by: "Example Camera")
                == "Developed by Example Camera on the device from a photo in a format the app added, which the device's camera may have processed.")
    }

    /// The source type follows what the app says of the format, for the captured file and for the
    /// copies developed from it.
    @Test func theSourceTypeFollowsTheFormat() {
        #expect(DigitalSourceType(Self.file(.raw, captured: true, in: Self.merged)) == .computationalCapture)
        #expect(DigitalSourceType(Self.file(.heif, captured: false, in: Self.merged)) == .computationalCapture)
        #expect(DigitalSourceType(Self.file(.heif, captured: true, in: Self.single)) == .digitalCapture)
        #expect(DigitalSourceType(Self.file(.jpeg, captured: false, in: Self.single)) == .digitalCapture)
        // The package's own files are as before.
        #expect(DigitalSourceType(Self.file(.raw, captured: false, in: nil)) == .digitalCapture)
        #expect(DigitalSourceType(PhotoFile(format: .heif, data: Data(), isProcessedByDevice: true, mayMergeFrames: true)) == .computationalCapture)
    }

    @Test func theManifestCarriesTheSentenceAndTheSourceType() throws {
        let file = Self.file(.raw, captured: true, in: Self.merged)
        let manifest = ContentCredentialsManifest(
            file: SignableFile(file), sourceType: DigitalSourceType(file),
            generator: ClaimGenerator(name: "Example Camera", version: "1.0.0"), instanceID: UUID())
        let json = manifest.json()
        #expect(json.contains(ContentCredentialsManifest.addedFormatDescription(by: "Example Camera")))
        #expect(json.contains(DigitalSourceType.computationalCapture.uri))
        #expect(!json.contains("single frame"))
    }
}
