import Foundation
import Testing

@testable import NopeCore

/// The formats, sizes and options video is recorded in (issue #22).
struct VideoFormatTests {
    @Test func eachFormatHasItsCurveAndCodec() {
        let proRes: [VideoFormat.Codec] = [.proRes422HQ, .proRes422, .proRes422LT, .proRes422Proxy]
        var curves: [VideoFormat.LogCurve?] = [nil, nil]
        curves += Array(repeating: .appleLog2, count: 4)
        curves += Array(repeating: .appleLog, count: 4)
        curves += Array(repeating: nil, count: 5)
        #expect(VideoFormat.allCases.map(\.logCurve) == curves)
        var codecs: [VideoFormat.Codec] = [.proResRAWHQ, .proResRAW]
        for _ in 0..<3 { codecs += proRes }
        codecs.append(.hevc)
        #expect(VideoFormat.allCases.map(\.codec) == codecs)
        var pictures: [VideoFormat.Picture] = [.raw, .raw]
        pictures += Array(repeating: .appleLog2, count: 4)
        pictures += Array(repeating: .appleLog, count: 4)
        pictures += Array(repeating: .standard, count: 5)
        #expect(VideoFormat.allCases.map(\.picture) == pictures)
        #expect(VideoFormat.allCases.filter(\.isRAW) == [.proResRAWHQ, .proResRAW])
    }

    /// The codecs are of three kinds: ProRes RAW, ProRes 422 and HEVC.
    @Test func eachCodecIsOfOneKind() {
        #expect(VideoFormat.Codec.allCases.filter(\.isRAW) == [.proResRAWHQ, .proResRAW])
        #expect(VideoFormat.Codec.allCases.filter(\.isProRes422) == [.proRes422HQ, .proRes422, .proRes422LT, .proRes422Proxy])
        #expect(!VideoFormat.Codec.hevc.isRAW && !VideoFormat.Codec.hevc.isProRes422)
    }

    /// The formats of one picture, the least compressed first.
    @Test func eachPictureHasItsFormats() {
        #expect(VideoFormat.formats(with: .raw) == [.proResRAWHQ, .proResRAW])
        #expect(VideoFormat.formats(with: .appleLog2) == [.appleLog2ProRes, .appleLog2ProRes422, .appleLog2ProResLT, .appleLog2ProResProxy])
        #expect(VideoFormat.formats(with: .appleLog) == [.appleLogProRes, .appleLogProRes422, .appleLogProResLT, .appleLogProResProxy])
        #expect(
            VideoFormat.formats(with: .standard)
                == [.standardProRes, .standardProRes422, .standardProResLT, .standardProResProxy, .standard])
        #expect(VideoFormat.Picture.allCases.flatMap(VideoFormat.formats(with:)) == VideoFormat.allCases)
    }

    /// What is recorded when a format can't be: the same picture's next codec, then its earlier ones
    /// from the nearest, then the more processed pictures. Never a less processed picture.
    @Test func aFormatsSubstitutesStayNearIt() {
        let afterLog422: [VideoFormat] = [
            .appleLogProResLT, .appleLogProResProxy, .appleLogProRes, .standardProRes, .standardProRes422, .standardProResLT,
            .standardProResProxy, .standard,
        ]
        #expect(VideoFormat.appleLogProRes422.substitutes == afterLog422)
        #expect(VideoFormat.proResRAWHQ.substitutes == Array(VideoFormat.allCases.dropFirst()))
        let afterProxy: [VideoFormat] = [.appleLog2ProResLT, .appleLog2ProRes422, .appleLog2ProRes, .appleLogProRes]
        #expect(Array(VideoFormat.appleLog2ProResProxy.substitutes.prefix(4)) == afterProxy)
        let afterStandard: [VideoFormat] = [.standardProResProxy, .standardProResLT, .standardProRes422, .standardProRes]
        #expect(VideoFormat.standard.substitutes == afterStandard)
        for format in VideoFormat.allCases {
            #expect(!format.substitutes.contains(format) && Set(format.substitutes).count == format.substitutes.count)
        }
    }

    /// Log and RAW video never take a picture style (decisions V9 and V10); standard video does in
    /// every codec (the maintainer's decision of 2026-12-28).
    @Test func onlyStandardVideoTakesPictureStyles() {
        #expect(VideoFormat.allCases.filter(\.takesPictureStyles) == VideoFormat.formats(with: .standard))
    }

    /// Stored in settings and presets, so they never change.
    @Test func theStoredNamesStay() {
        #expect(
            VideoFormat.allCases.map(\.rawValue) == [
                "proResRAWHQ", "proResRAW", "appleLog2ProRes", "appleLog2ProRes422", "appleLog2ProResLT", "appleLog2ProResProxy",
                "appleLogProRes", "appleLogProRes422", "appleLogProResLT", "appleLogProResProxy", "standardProRes",
                "standardProRes422", "standardProResLT", "standardProResProxy", "standard",
            ])
        // Apple Log in HEVC is gone: a stored choice of it reads as no choice.
        #expect(VideoFormat(rawValue: "appleLogHEVC") == nil && VideoFormat(rawValue: "appleLog2HEVC") == nil)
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
