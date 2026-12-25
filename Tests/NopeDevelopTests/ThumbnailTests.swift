import CoreGraphics
import Foundation
import ImageIO
import NopeCore
import Testing

@_spi(NopeInternals) @testable import NopeDevelop

/// The last-photo thumbnail (issue #36) and the size and depth the read-back reports for the
/// details (issue #53).
extension ImageIOTests {
    struct ThumbnailTests {
        /// Encodes the test image, turned by an orientation tag when given.
        static func encoded(_ format: PhotoFormat, orientation: Int = 1) throws -> Data {
            let settings = try #require(EncodingSettings(format: format))
            return try PhotoEncoder.encode(
                try testImage(width: 320, height: 240), settings: settings,
                properties: MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).properties(for: format, from: [:], orientation: orientation))
        }

        @Test(arguments: [PhotoFormat.heif, .jpeg])
        func aThumbnailIsSmallAndUpright(format: PhotoFormat) throws {
            let thumbnailer = ImageIOThumbnailer(maximumPixelSize: TestConfiguration.viewer.thumbnailPixelSize)
            #expect(thumbnailer.maximumPixelSize == 156)
            let thumbnail = try #require(thumbnailer.thumbnail(of: PhotoFile(format: format, data: try Self.encoded(format))))
            #expect(thumbnail.width == 156)
            // 240 × 156 / 320 = 117; the HEIF encoder may round the decoded size by a pixel.
            #expect(abs(thumbnail.height - 117) <= 1, "\(thumbnail.height)")
            #expect(thumbnail.rgba.count == thumbnail.width * thumbnail.height * 4)
            // Orientation 6 (turned 90 degrees clockwise) makes the thumbnail portrait.
            let turned = try #require(
                thumbnailer.thumbnail(of: PhotoFile(format: format, data: try Self.encoded(format, orientation: 6))))
            #expect(turned.width < turned.height)
            // The fill color survives: the test image is opaque.
            #expect(thumbnail.rgba[3] == 255)
        }

        @Test func aSmallerSizeCanBeAskedFor() throws {
            let thumbnail = try #require(
                ImageIOThumbnailer(maximumPixelSize: 40).thumbnail(of: PhotoFile(format: .jpeg, data: try Self.encoded(.jpeg))))
            #expect(thumbnail.width == 40 && thumbnail.height == 30)
        }

        /// A video's first frame becomes the viewer's preview at its own size (issue #22).
        @Test func aPreviewOfAVideosFirstFrame() throws {
            let previewer = ImageIOPreviewer(maximumPixelSize: 3072, quality: TestConfiguration.viewer.previewQuality)
            let pixels = Data((0..<(32 * 18)).flatMap { _ in [UInt8(200), 40, 40, 255] })
            let frame = try #require(PhotoThumbnail(width: 32, height: 18, rgba: pixels))
            let preview = try #require(previewer.preview(of: frame))
            #expect(preview.width == 32 && preview.height == 18)
            let decoded = try #require(previewer.decode(preview, maximumPixelSize: nil))
            #expect(decoded.width == 32 && decoded.height == 18)
            // A JPEG, so close to the color, not equal to it.
            #expect(abs(Int(decoded.rgba[0]) - 200) < 12)
        }

        /// A JPEG's sides are 16-bit numbers, so a wider picture can't be encoded and has no preview.
        @Test func aPictureTooWideForAJPEGHasNoPreview() throws {
            let previewer = ImageIOPreviewer(maximumPixelSize: 3072, quality: TestConfiguration.viewer.previewQuality)
            let width = 70_000
            let wide = try #require(
                PhotoThumbnail(width: width, height: 1, rgba: Data(repeating: 255, count: width * PhotoThumbnail.bytesPerPixel)))
            #expect(previewer.preview(of: wide) == nil)
        }

        /// A DNG's embedded preview is never taken for the photo: on iOS, ImageIO gives the preview
        /// whatever the size asked for, so a larger picture is decoded from the RAW, upright. The
        /// preview is one flat red, the RAW isn't.
        @Test(arguments: [(1, false), (3, false), (1, true)])
        func aDNGLargerThanItsPreviewIsDecodedFromTheRAW(orientation: Int, bigEndian: Bool) throws {
            let plain = PreviewTestDNG.make(bigEndian: bigEndian, orientation: orientation)
            let red = try PhotoEncoder.encode(
                try PreviewTestDNG.redImage(width: 64, height: 64), typeIdentifier: ImageIOPreviewer.jpegType, options: [:])
            let dng = try DNGPreviewLayout.insert(jpeg: red, width: 64, height: 64, into: plain)
            let picture = try #require(ImageIOThumbnailer.pixels(of: dng, maximumPixelSize: 200))
            #expect(picture.width == 200 && picture.height == 200)
            let original = try #require(ImageIOThumbnailer.pixels(of: plain, maximumPixelSize: 200))
            let difference = zip(picture.rgba, original.rgba).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
            #expect(difference / picture.rgba.count < 8, "\(difference / picture.rgba.count)")
        }

        /// Asked for more than the RAW has, the picture has the RAW's size; a TIFF that isn't a DNG
        /// keeps what ImageIO gives.
        @Test func aPictureIsNeverEnlarged() throws {
            #expect(ImageIOThumbnailer.drawnImage(of: PreviewTestDNG.make(), maximumPixelSize: 4000)?.width == 256)
            let tiff = try PhotoEncoder.encode(
                try PreviewTestDNG.redImage(width: 40, height: 30), typeIdentifier: "public.tiff", options: [:])
            #expect(ImageIOThumbnailer.drawnImage(of: tiff, maximumPixelSize: 80)?.width == 40)
        }

        /// The Last Photo viewer's preview of a 12-megapixel photo, as the app wires it: a
        /// 3072 × 2304 JPEG with no metadata from the photo, decoded upright to sRGB pixels at its
        /// own size or smaller.
        @Test(arguments: [PhotoFormat.heif, .jpeg])
        func aPreviewOfATwelveMegapixelPhoto(format: PhotoFormat) throws {
            let settings = try #require(EncodingSettings(format: format))
            let data = try PhotoEncoder.encode(
                try testImage(width: 4032, height: 3024), settings: settings,
                properties: MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).properties(for: format, from: [:], orientation: 6))
            let previewer = ImageIOPreviewer(
                maximumPixelSize: TestConfiguration.viewer.previewMaximumPixelSize,
                quality: TestConfiguration.viewer.previewQuality)
            let preview = try #require(previewer.preview(of: PhotoFile(format: format, data: data), maximumPixelSize: 3072))
            // Orientation 6 turns the photo upright: portrait.
            #expect(preview.height == 3072)
            #expect(abs(preview.width - 2304) <= 1, "\(preview.width)")
            // A JPEG with nothing from the photo: the encoder writes only the image's own size and
            // color space (EXIF ColorSpace and pixel dimensions, mirrored in XMP), and no GPS,
            // TIFF, dates or device.
            let source = try #require(CGImageSourceCreateWithData(preview.data as CFData, nil))
            #expect(CGImageSourceGetType(source) as String? == "public.jpeg")
            let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any])
            #expect(properties[kCGImagePropertyGPSDictionary as String] == nil)
            #expect(properties[kCGImagePropertyTIFFDictionary as String] == nil)
            let exif = properties[kCGImagePropertyExifDictionary as String] as? [String: Any] ?? [:]
            let ownSize: Set<String> = ["ColorSpace", "PixelXDimension", "PixelYDimension"]
            #expect(Set(exif.keys).isSubset(of: ownSize), "\(exif.keys.sorted())")
            let xmp = CGImageSourceCopyMetadataAtIndex(source, 0, nil).flatMap(CGImageMetadataCopyTags) as? [CGImageMetadataTag] ?? []
            let xmpNames = Set(xmp.compactMap { CGImageMetadataTagCopyName($0) as String? })
            #expect(xmpNames.isSubset(of: ownSize), "\(xmpNames.sorted())")
            // Decoded at its own size, or smaller when asked; never larger.
            let full = try #require(previewer.decode(preview, maximumPixelSize: nil))
            #expect(full.width == preview.width && full.height == preview.height)
            #expect(full.rgba.count == full.width * full.height * PhotoThumbnail.bytesPerPixel)
            let small = try #require(previewer.decode(preview, maximumPixelSize: 1200))
            #expect(max(small.width, small.height) == 1200)
            let capped = try #require(previewer.decode(preview, maximumPixelSize: 9000))
            #expect(capped.height == preview.height)
        }

        @Test func anUnreadablePreviewIsNotDecoded() throws {
            let previewer = ImageIOPreviewer(maximumPixelSize: 64, quality: 0.9)
            #expect(previewer.maximumPixelSize == 64)
            #expect(previewer.quality == 0.9)
            #expect(previewer.preview(of: PhotoFile(format: .raw, data: Data([1, 2, 3])), maximumPixelSize: 64) == nil)
            let broken = try #require(PhotoPreview(width: 4, height: 3, data: Data([1, 2, 3])))
            #expect(previewer.decode(broken, maximumPixelSize: nil) == nil)
        }

        @Test func anUnreadableFileHasNoThumbnail() {
            #expect(ImageIOThumbnailer(maximumPixelSize: 156).thumbnail(of: PhotoFile(format: .raw, data: Data([1, 2, 3]))) == nil)
        }

        /// Another app's viewer limits (decision 211, item A16): the previewer makes its previews
        /// at that size and quality, never larger than its own size whatever is asked for, and a
        /// lower quality gives a smaller JPEG of the same picture.
        @Test func thePreviewFollowsTheAppsSizeAndQuality() throws {
            let second = TestConfiguration.secondViewer
            // A noisy picture, whose JPEG size depends on the quality (a flat one barely does).
            let noisy = try #require(DNGPreviewWriter.encoded(try PreviewTestDNG.noise(side: 320, seed: 5), qualities: TestConfiguration.previewJPEG.qualities, maximumByteCount: .max))
            let file = PhotoFile(format: .jpeg, data: noisy)
            let previewer = ImageIOPreviewer(maximumPixelSize: 160, quality: second.previewQuality)
            #expect(previewer.quality == 0.5)
            let preview = try #require(previewer.preview(of: file, maximumPixelSize: 3072))
            #expect(preview.width == 160 && preview.height == 160)
            let at110 = ImageIOPreviewer(maximumPixelSize: 160, quality: TestConfiguration.viewer.previewQuality)
            let sharper = try #require(at110.preview(of: file, maximumPixelSize: 3072))
            #expect(sharper.width == 160)
            #expect(preview.data.count < sharper.data.count, "\(preview.data.count) ≥ \(sharper.data.count)")
            let thumbnail = try #require(
                ImageIOThumbnailer(maximumPixelSize: second.thumbnailPixelSize).thumbnail(of: PhotoFile(format: .jpeg, data: try Self.encoded(.jpeg))))
            #expect(thumbnail.width == 64 && thumbnail.height == 48)
        }

        @Test(arguments: [(PhotoFormat.heif, 10), (.jpeg, 8)])
        func theReadBackReportsTheSizeAndDepth(format: PhotoFormat, depth: Int) throws {
            let readBack = try ImageIOReadBack().readBack(PhotoFile(format: format, data: try Self.encoded(format)))
            #expect(readBack.image == ImageProperties(pixelWidth: 320, pixelHeight: 240, depth: depth))
        }

        @Test func missingPropertiesAreNil() {
            #expect(ImageIOReadBack.imageProperties(of: [:]) == ImageProperties(pixelWidth: nil, pixelHeight: nil, depth: nil))
        }
    }
}
