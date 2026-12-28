import AVFoundation
@_spi(NopeInternals) @testable import NopeCore
import Testing

@testable import NopeCapture

/// The movie metadata AVFoundation writes and keeps (issue #22).
struct MovieMetadataMappingTests {
    /// The names in ``MovieMetadataField/catalog`` are AVFoundation's: a wrong one would remove an
    /// item the person keeps. Whether iOS writes them is device check VS1.
    @Test func everyKeyIsAVFoundations() {
        let constants: [AVMetadataIdentifier] = [
            .quickTimeMetadataLocationISO6709, .quickTimeMetadataCreationDate, .quickTimeMetadataMake, .quickTimeMetadataModel,
            .quickTimeMetadataSoftware, .quickTimeMetadataAuthor, .quickTimeMetadataCopyright, .quickTimeMetadataCameraLensModel,
            .quickTimeMetadataCameraFocalLength35mmEquivalent, .quickTimeMetadataCameraLensIrisFNumber,
            .quickTimeMetadataCameraFrameReadoutTime, .quickTimeMetadataCameraISOSensitivity,
            .quickTimeMetadataCameraShutterSpeedTime, .quickTimeMetadataCameraShutterSpeedAngle,
            .quickTimeMetadataCameraWhiteBalance, .quickTimeMetadataWhiteBalanceByCCTColorMatrices,
            .quickTimeMetadataWhiteBalanceByCCTWhiteBalanceFactors,
            .quickTimeMetadataFullFrameRatePlaybackIntent,
        ]
        let names = Set(constants.map { $0.rawValue.replacingOccurrences(of: "mdta/", with: "") })
        #expect(Set(MovieMetadataField.catalog.map(\.key)) == names)
    }

    /// The names of the log curves are the system's: with a wrong one, every Log recording would be refused.
    @Test func theLogCurvesNamesAreTheSystems() {
        #expect(VideoFormat.LogCurve.appleLog.movieName == kCVImageBufferLogTransferFunction_AppleLog as String)
        #expect(VideoFormat.LogCurve.appleLog2.movieName == kCVImageBufferLogTransferFunction_AppleLog2 as String)
    }

    /// A plan with these details on.
    static func rewrite(_ items: Set<MetadataItem>, timecode: MovieTimecode? = nil) -> MovieRewrite {
        var settings = MetadataSettings()
        for item in items { settings.set(item, isOn: true) }
        settings.ownerName = "Ann"
        let options = MovieMetadataOptions(
            policy: .documented, softwareName: "Example", appVersion: "1", systemVersion: "27", timecodeWithoutDate: .omitted)
        let plan = MovieMetadataPlan(
            settings: settings, options: options, codec: .hevc, startedAt: Date(timeIntervalSince1970: 0), timeZone: .gmt,
            location: nil)
        return MovieRewrite(keptKeys: plan.keptKeys, items: plan.items, timecode: timecode)
    }

    @Test func theAppsTextsBecomeItems() async throws {
        let items = MovieMetadataMapping.items([MovieMetadataItem(key: "com.apple.quicktime.author", text: "Ann")])
        #expect(items.map(\.identifier) == [.quickTimeMetadataAuthor])
        #expect(try await items[0].load(.stringValue) == "Ann")
        let intent = "com.apple.quicktime.full-frame-rate-playback-intent"
        let numbers = MovieMetadataMapping.items([MovieMetadataItem(key: intent, number: 0)])
        #expect(numbers.map(\.identifier) == [.quickTimeMetadataFullFrameRatePlaybackIntent])
        #expect(try await numbers[0].load(.numberValue) == 0)
        #expect(numbers[0].dataType == kCMMetadataBaseDataType_SInt32 as String)
    }

    /// Only iOS's own items whose switch is on are kept: not the app's, which are written anew, and
    /// not one in another key space.
    @Test func onlyAllowedItemsAreKept() {
        func item(_ key: String, _ space: AVMetadataKeySpace = .quickTimeMetadata) -> AVMetadataItem {
            let item = AVMutableMetadataItem()
            item.keySpace = space
            item.key = key as NSString
            item.value = "x" as NSString
            return item
        }
        let model = "com.apple.quicktime.model"
        let found = [item(model), item(model, .common), item("com.apple.quicktime.author"), item("com.apple.quicktime.content.identifier")]
        let rewrite = Self.rewrite([.cameraMakeAndModel, .nameAndCopyright])
        #expect(MovieMetadataMapping.kept(found, for: rewrite).map(\.identifier) == [.quickTimeMetadataModel])
        #expect(MovieMetadataMapping.kept(found, for: Self.rewrite([])).isEmpty)
    }

    /// One sample, four bytes, as long as the movie.
    @Test func aTimecodeIsOneSample() throws {
        let duration = CMTime(value: 90, timescale: 30)
        let sample = try #require(TimecodeSample.make(MovieTimecode(frameNumber: 258, frameRate: 30), duration: duration))
        #expect(sample.numSamples == 1 && sample.duration == duration && sample.presentationTimeStamp == .zero)
        let bytes = try sample.dataBuffer?.dataBytes()
        #expect(bytes.map(Array.init) == [0, 0, 1, 2])
        let format = try #require(sample.formatDescription)
        #expect(CMTimeCodeFormatDescriptionGetFrameQuanta(format) == 30)
        #expect(CMTimeCodeFormatDescriptionGetFrameDuration(format) == CMTime(value: 1, timescale: 30))
    }

    /// The numbers are counted, and each frame lasts its exact time; only 29.97 and 59.94 are flagged.
    @Test(arguments: [(.fps23_98, 24, false), (.fps29_97, 30, true), (.fps59_94, 60, true), (30, 30, false)] as [(VideoFrameRate, UInt32, Bool)])
    func aBroadcastRatesTimecodeSaysHowItCounts(rate: VideoFrameRate, quanta: UInt32, dropsNumbers: Bool) throws {
        let sample = try #require(TimecodeSample.make(MovieTimecode(frameNumber: 0, frameRate: rate), duration: .zero))
        let format = try #require(sample.formatDescription)
        #expect(CMTimeCodeFormatDescriptionGetFrameQuanta(format) == quanta)
        #expect(
            CMTimeCodeFormatDescriptionGetFrameDuration(format)
                == CMTime(value: CMTimeValue(rate.unitsPerFrame), timescale: CMTimeScale(rate.unitsPerSecond)))
        let flags = CMTimeCodeFormatDescriptionGetTimeCodeFlags(format)
        #expect((flags & kCMTimeCodeFlag_DropFrame != 0) == dropsNumbers && flags & kCMTimeCodeFlag_24HourMax != 0)
    }

    /// A rate that doesn't fit the sample description's one byte is refused. Core Media itself takes it.
    @Test func aTimecodeWhoseRateDoesNotFitIsNone() {
        #expect(TimecodeSample.make(MovieTimecode(frameNumber: 0, frameRate: 100_000), duration: .zero) == nil)
        #expect(TimecodeSample.make(MovieTimecode(frameNumber: 0, frameRate: 256), duration: .zero) == nil)
        #expect(TimecodeSample.make(MovieTimecode(frameNumber: 0, frameRate: 240), duration: .zero) != nil)
    }
}
