import AVFoundation
import Testing

@testable import NopeCapture
@_spi(NopeInternals) import NopeCore

/// The data rate asked of the encoder.
struct VideoEncodingTests {
    private static var system: [String: Any] { [AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 50]] }

    @Test func aHigherRateReplacesIOSsOwn() throws {
        let raised = try #require(VideoEncoding.compression(bitsPerSecond: 100, system: Self.system))
        #expect(raised.count == 1 && raised[AVVideoAverageBitRateKey] as? Int == 100)
        #expect(VideoEncoding.compression(bitsPerSecond: 100, system: [:])?[AVVideoAverageBitRateKey] as? Int == 100)
    }

    @Test(arguments: [nil, 50, 20]) func iOSsOwnRateStaysWhereNoMoreIsAskedFor(_ rate: Int?) {
        #expect(VideoEncoding.compression(bitsPerSecond: rate, system: Self.system) == nil)
    }

    /// The system's settings are used where there are any; else the app names the codec, size and rate.
    @Test func hevcHasSettingsWithoutTheSystems() throws {
        let size = PhotoDimensions(width: 3840, height: 2160)
        #expect(VideoEncoding.hevcSettings(Self.system, dimensions: size, frameRate: 24).count == Self.system.count)
        let own = VideoEncoding.hevcSettings(nil, dimensions: size, frameRate: 24)
        #expect(own[AVVideoCodecKey] as? AVVideoCodecType == .hevc)
        let broadcast = VideoEncoding.hevcSettings(nil, dimensions: size, frameRate: .fps29_97)[AVVideoCompressionPropertiesKey]
        #expect((broadcast as? [String: Any])?[AVVideoExpectedSourceFrameRateKey] as? Int == 30, "a hint, in whole frames")
        #expect(own[AVVideoWidthKey] as? Int == 3840 && own[AVVideoHeightKey] as? Int == 2160)
        let compression = try #require(own[AVVideoCompressionPropertiesKey] as? [String: Any])
        #expect(compression[AVVideoExpectedSourceFrameRateKey] as? Int == 24)
    }

    @Test func framesAreNotReordered() throws {
        for settings in [Self.system, [:]] {
            let kept = VideoEncoding.withoutReordering(settings)
            let compression = try #require(kept[AVVideoCompressionPropertiesKey] as? [String: Any])
            #expect(compression[AVVideoAllowFrameReorderingKey] as? Bool == false)
            #expect((compression[AVVideoAverageBitRateKey] as? Int) == (settings.isEmpty ? nil : 50))
        }
    }
}
