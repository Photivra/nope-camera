import AVFoundation
import Testing

@testable import NopeCapture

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
}
