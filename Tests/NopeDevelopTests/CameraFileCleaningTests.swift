import Foundation
import ImageIO
@_spi(NopeInternals) @testable import NopeCore
import Testing

@testable import NopeDevelop

/// Keeps the files it is given.
private actor KeepingLibrary: PhotoLibrary {
    private(set) var files: [PhotoFile] = []

    func add(_ assets: [PhotoLibraryAsset]) async throws(CaptureError) {
        files += assets.map(\.primary)
    }
}

/// A JPEG or HEIF as the camera writes it on a lens without RAW, with an entry the switches leave out, goes
/// through the real copy writer and read-back and is saved without that entry.
extension ImageIOTests {
    struct CameraFileCleaningTests {
        /// The application segment an iPad (9th generation, iPadOS 27.3.1) writes and no list names, with
        /// made-up contents.
        static let unknownSegment: [UInt8] = [0xFF, 0xEA, 0x00, 0x08] + Array("TEST".utf8) + [0, 1]

        /// The documented policy with the app's own choice for an entry no list names: it is kept and marked
        /// (`MetadataConfig.unrecognizedEntries`).
        static let policy: MetadataPolicy = {
            var policy = MetadataPolicy.documented
            policy.unrecognizedEntries = .kept
            return policy
        }()

        static func plan(_ settings: MetadataSettings) -> MetadataPlan {
            MetadataPlan(
                settings: settings, appVersion: "1.3.0", softwareName: TestBrand.softwareName, policy: policy,
                metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        }

        /// The fewest details' file, with a location if given, and `SceneCaptureType`, which the exposure
        /// switch leaves out.
        static func cameraFile(_ format: PhotoFormat, location: PhotoLocation? = nil) throws -> PhotoFile {
            var settings = MetadataSettings()
            settings.set(.location, isOn: location != nil)
            var written = plan(settings)
            written.location = location
            var properties = written.properties(for: format, from: DetailFreeCopyTests.source, orientation: 6)
            var exif = properties["{Exif}"] as? [String: Any] ?? [:]
            exif["SceneCaptureType"] = 0
            properties["{Exif}"] = exif
            var data = try PhotoEncoder.encode(
                try testImage(), settings: try #require(EncodingSettings(format: format)), properties: properties)
            if format == .jpeg { data.insert(contentsOf: unknownSegment, at: data.startIndex + 2) }
            return PhotoFile(format: format, data: data, isProcessedByDevice: true)
        }

        @Test(arguments: [PhotoFormat.jpeg, .heif], [nil, PhotoLocation(latitude: -33.5, longitude: 151.25, altitude: -4)])
        func anEntryTheSwitchesLeaveOutIsRemovedAndThePhotoSaved(format: PhotoFormat, location: PhotoLocation?) async throws {
            let camera = try Self.cameraFile(format, location: location)
            var settings = SaveSettings()
            settings.metadata.set(.location, isOn: location != nil)
            settings.metadata.signsPhotos = false
            let plan = Self.plan(settings.metadata)
            let refused = MetadataVerifier.blocking(
                in: try ImageIOReadBack().readBack(camera), allowlist: plan.allowlist(for: format, signed: false),
                expectedRawImageData: nil)
            #expect(refused.contains(.unexpectedTag(MetadataAllowlist.TagID(.exif, 0xA406))), "\(refused)")

            let library = KeepingLibrary()
            let saver = PhotoSaver(
                developer: RAWDeveloper(renderer: FakeRenderer(image: nil, properties: [:])), signer: nil,
                reader: ImageIOReadBack(), library: library,
                appVersion: "1.3.0", softwareName: TestBrand.softwareName, metadataPolicy: Self.policy,
                metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview,
                viewer: TestConfiguration.viewer)
            let photo = CapturedPhoto(
                data: camera.data, format: .processedFallback(format == .heif ? .heif : .jpeg), lensID: "wide",
                dimensions: PhotoDimensions(width: 32, height: 24), exposureDuration: nil, iso: nil,
                isProcessedByChoice: false, mayMergeFrames: false)
            _ = try await saver.save(photo, settings: settings)

            let saved = try #require(await library.files.first)
            let inventory = try ImageIOReadBack().readBack(saved).file.inventory
            #expect(!inventory.tags.contains { $0.directory == .exif && $0.tag == 0xA406 })
            #expect(ShareWithoutDetails.imageDataMatches(saved: camera, copy: saved))

            // The location is the camera file's with its switch on, and absent with it off.
            let source = try #require(CGImageSourceCreateWithData(saved.data as CFData, nil))
            let gps = (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any])?["{GPS}"] as? [String: Any]
            #expect((gps != nil) == (location != nil))
            guard let location, let gps else { return }
            #expect(gps["LatitudeRef"] as? String == "S" && gps["LongitudeRef"] as? String == "E")
            #expect(abs((gps["Latitude"] as? Double ?? 0) - abs(location.latitude)) < 0.000_1)
            #expect(abs((gps["Longitude"] as? Double ?? 0) - location.longitude) < 0.000_1)
            #expect(gps["AltitudeRef"] as? Int == 1 && abs((gps["Altitude"] as? Double ?? 0) - 4) < 0.000_1)
        }
    }
}
