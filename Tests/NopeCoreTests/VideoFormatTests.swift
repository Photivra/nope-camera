import Foundation
import Testing

@testable import NopeCore

/// The formats, sizes and options video is recorded in (issue #22).
struct VideoFormatTests {
    @Test func eachFormatHasItsCurveAndCodec() {
        let curves: [VideoFormat.LogCurve?] = [nil, .appleLog2, .appleLog2, .appleLog, .appleLog, nil]
        let codecs: [VideoFormat.Codec] = [.proResRAW, .proRes422HQ, .hevc, .proRes422HQ, .hevc, .hevc]
        #expect(VideoFormat.allCases.map(\.logCurve) == curves)
        #expect(VideoFormat.allCases.map(\.codec) == codecs)
    }

    /// Log and RAW video never take a picture style (decisions V9 and V10).
    @Test func onlyStandardVideoTakesPictureStyles() {
        #expect(VideoFormat.allCases.filter(\.takesPictureStyles) == [.standard])
    }

    /// Stored in settings and presets, so they never change.
    @Test func theStoredNamesStay() {
        #expect(
            VideoFormat.allCases.map(\.rawValue) == [
                "proResRAW", "appleLog2ProRes", "appleLog2HEVC", "appleLogProRes", "appleLogHEVC", "standard",
            ])
        #expect(VideoResolution.allCases.map(\.rawValue) == ["openGate", "uhd4K", "hd1080"])
    }

    @Test(arguments: [
        (3840, 2160, VideoResolution?.some(.uhd4K)), (1920, 1080, .hd1080), (4224, 3024, .openGate), (4032, 3024, .openGate),
        (1440, 1080, nil), (1280, 720, nil), (4096, 2160, nil),
    ])
    func aSizeHasAName(width: Int, height: Int, expected: VideoResolution?) {
        #expect(VideoResolution(dimensions: PhotoDimensions(width: width, height: height)) == expected)
    }

    @Test func theRatesAreRisingAndOnceEach() {
        #expect(VideoFixture.option(.standard, rates: [60, 24, 60, 30]).frameRates == [24, 30, 60])
    }

    @Test func whatCantRecordIsLeftOut() {
        let capabilities = VideoCapabilities(options: [
            "wide": [VideoFixture.option(.standard), VideoFixture.option(.proResRAW, rates: [])],
            "tele": [VideoFixture.option(.standard, rates: [])], "front": [],
        ])
        #expect(capabilities.canRecord)
        #expect(capabilities.options.keys.sorted() == ["wide"])
        #expect(capabilities.formats(for: "wide") == [.standard])
        #expect(capabilities.options(for: "tele").isEmpty)
        #expect(!VideoCapabilities.none.canRecord)
    }

    @Test func theFormatsAreLeastProcessedFirstAndOnceEach() {
        let capabilities = VideoCapabilities(options: [
            "wide": [
                VideoFixture.option(.standard), VideoFixture.option(.proResRAW), VideoFixture.option(.standard, .hd1080),
            ]
        ])
        #expect(capabilities.formats(for: "wide") == [.proResRAW, .standard])
    }
}
