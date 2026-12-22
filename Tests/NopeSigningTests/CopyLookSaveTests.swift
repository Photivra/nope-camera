import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import Testing

@_spi(NopeInternals) @testable import NopeCore
@testable import NopeDevelop
@testable import NopeSigning

/// A renderer standing in for `CoreImageRAWRenderer` with a copy's look: the fixture's flat image,
/// given the look by ``NopeDevelop/CopyLookFilter``, as the real renderer gives it to the decoded
/// DNG.
struct LookFixtureRenderer: RAWRendering {
    func render(_ dng: Data, rendering: CopyRendering) throws(CaptureError) -> RenderedRAW {
        guard let source = CGImageSourceCreateWithData(dng as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
            let image = CompatibilityRun.image(),
            let space = CGColorSpace(name: CGColorSpace.displayP3),
            let looked = CopyLookFilter.render(CIImage(cgImage: image), look: rendering.look, colorSpace: space)
        else { throw .developmentFailed }
        return RenderedRAW(image: looked, properties: properties)
    }
}

extension SavePipelineTests {
/// The metadata test of issue #358: with the largest look an app may give (a 64-point curve, a
/// 65 × 65 × 65 table, a 255-byte profile name and the largest DNG look table size), the real save
/// pipeline writes exactly the tags it writes with no look, in every format and with every
/// optional item on, the RAW image data is the camera's byte for byte, and no file carries the
/// profile name.
@Suite(.timeLimit(.minutes(2)))
struct CopyLookSaveTests {
    /// The largest look the package accepts.
    static func largestLook() throws -> CopyLook {
        let curve = try ToneCurve(points: (0..<64).map { index in
            let x = Double(index) / 63
            return ToneCurve.Point(input: x, output: index == 63 ? 1 : x * x)
        })
        let size = ColorLookupTable.sizeRange.upperBound
        var entries: [ColorLookupTable.Color] = []
        entries.reserveCapacity(size * size * size)
        let last = Float(size - 1)
        for blue in 0..<size { for green in 0..<size { for red in 0..<size {
            // Swaps red and blue, so the look visibly changes the copy.
            entries.append(.init(red: Float(blue) / last, green: Float(green) / last, blue: Float(red) / last))
        } } }
        return CopyLook(
            toneCurve: curve, colorTable: try ColorLookupTable(size: size, entries: entries), colorTableSpace: .displayP3,
            profileName: try ProfileName(Self.longestName),
            dngLookTableSize: try DNGLookTableSize(
                hue: DNGLookTableSize.hueRange.upperBound, saturation: DNGLookTableSize.saturationRange.upperBound,
                value: DNGLookTableSize.valueRange.upperBound))
    }

    /// A profile name of the largest allowed length, 255 bytes.
    static let longestName = String(repeating: "Q", count: ProfileName.maximumByteCount)

    /// Saves one RAW photo as DNG, HEIF and JPEG, unsigned, with every optional item on.
    ///
    /// - Parameter look: The app's look, which the developer gives the copies.
    /// - Returns: The photo the camera returned, and the saved files by format.
    static func save(with look: CopyLook) async throws -> (photo: CapturedPhoto, files: [PhotoFormat: PhotoFile]) {
        let compatibilityCase = CompatibilityCase(name: "largest-look", metadata: CompatibilityCase.unsignedAllOn)
        let library = RecordingLibrary()
        let saver = PhotoSaver(
            developer: PreviewingFixtureDeveloper(developer: RAWDeveloper(renderer: LookFixtureRenderer(), appRendering: CopyRendering(toneCurveAmount: 0, look: look))), signer: nil,
            reader: ImageIOReadBack(), library: library, appVersion: CompatibilityRun.appVersion,
            softwareName: TestBrand.softwareName, metadataPolicy: .documented, metadataText: TestConfiguration.metadataText,
            dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        var settings = SaveSettings()
        for format in PhotoFormat.allCases { settings.setFormat(format, isSelected: true) }
        settings.metadata = compatibilityCase.metadata
        let photo = try CompatibilityRun.capturedPhoto(for: compatibilityCase)
        _ = try await saver.save(photo, settings: settings)
        return (photo, Dictionary(uniqueKeysWithValues: library.files.map { ($0.format, $0) }))
    }

    @Test func theLargestLookChangesOnlyTheCopiesPixels() async throws {
        let plain = try await Self.save(with: .none)
        let looked = try await Self.save(with: try Self.largestLook())
        #expect(Set(looked.files.keys) == [.raw, .heif, .jpeg])
        #expect(Set(plain.files.keys) == Set(looked.files.keys))

        // The DNG: the same file, and its RAW image data is the camera's.
        let dng = try #require(looked.files[.raw])
        #expect(dng.data == plain.files[.raw]?.data)
        #expect(MetadataFileReader.rawImageData(ofDNG: dng.data) == looked.photo.rawImageData)

        let name = Data(Self.longestName.utf8)
        for format in PhotoFormat.allCases {
            let file = try #require(looked.files[format])
            let before = try #require(plain.files[format])
            // Exactly the same tags, with the same values.
            let tags = MetadataFileReader.read(file.data, format: format).inventory.tags
            let beforeTags = MetadataFileReader.read(before.data, format: format).inventory.tags
            #expect(tags == beforeTags, "\(format)")
            let properties = try CompatibilityRun.imageIOProperties(of: file.data)
            let beforeProperties = try CompatibilityRun.imageIOProperties(of: before.data)
            #expect(NSDictionary(dictionary: properties).isEqual(to: beforeProperties), "\(format)")
            // Nothing outside the allowlist.
            let readBack = try ImageIOReadBack().readBack(file)
            let plan = MetadataPlan(
                settings: CompatibilityCase.unsignedAllOn,
                appVersion: CompatibilityRun.appVersion, softwareName: TestBrand.softwareName, policy: .documented,
                metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
            #expect(
                MetadataVerifier.violations(
                    in: readBack, allowlist: plan.allowlist(for: format, signed: false),
                    expectedRawImageData: format == .raw ? looked.photo.rawImageData : nil
                ).isEmpty, "\(format)")
            // The profile's name is in no file.
            #expect(file.data.range(of: name) == nil, "\(format)")
        }
        // The copies' pixels changed.
        #expect(looked.files[.heif]?.data != plain.files[.heif]?.data)
        #expect(looked.files[.jpeg]?.data != plain.files[.jpeg]?.data)
    }
}
}

extension CompatibilityCase {
    /// Every optional item on, unsigned.
    static var unsignedAllOn: MetadataSettings {
        var settings = allOn
        settings.signsPhotos = false
        return settings
    }
}
