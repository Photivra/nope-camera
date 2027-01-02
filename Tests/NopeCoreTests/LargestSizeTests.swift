import Foundation
import Testing

@testable import NopeCore

/// An app that always records the largest size (``VideoOptions/recordsLargestSize``): the size
/// follows the format, the frame rate and the storage, and the person chooses none.
struct LargestSizeTests {
    /// An app like ``VideoFixture/app`` that leaves no size to choose.
    static let app = VideoOptions(
        offeredFormats: Set(VideoFormat.allCases), preferredFormats: [.appleLogProRes, .appleLogProRes422, .standard],
        hevcDataRate: .system, clipNames: VideoFixture.clipNames, recordsLargestSize: true)

    /// The sensor's whole readout, as iPhone 17 Pro reports it.
    static let openGate = PhotoDimensions(width: 4224, height: 3024)

    /// A lens with open gate up to 30 fps, 4K up to 120 and Full HD up to 240 in HEVC; in ProRes,
    /// open gate and 4K need a drive.
    static let options = [
        VideoFormatOption(format: .appleLogProRes422, resolution: .openGate, dimensions: openGate, frameRates: [24, 30]),
        VideoFixture.option(.appleLogProRes422, rates: [24, 30, 60, 120], levels: [.standard: [24, 30, 60]]),
        VideoFixture.option(.appleLogProRes422, .hd1080, rates: [30, 60, 120, 240]),
        VideoFormatOption(
            format: .appleLogProRes, resolution: .openGate, dimensions: openGate, frameRates: [24, 30], storageNeed: .externalDrive),
        VideoFixture.option(.appleLogProRes, rates: [24, 30, 60], storage: .externalDrive),
        VideoFixture.option(.appleLogProRes, .hd1080, rates: [24, 30, 60]),
    ]

    static func choices(hasDrive: Bool = false, _ change: (inout VideoSettings) -> Void = { _ in }) -> VideoChoices {
        VideoChoices(
            settings: VideoPlanTests.settings(change), options: options, app: app, hasDrive: hasDrive, microphoneIsAllowed: true)
    }

    @Test func theSizeIsTheLargestThatHasTheFrameRate() throws {
        let sizes = try [VideoFrameRate(24), 30, 60, 120, 240].map { rate in
            try #require(
                Self.choices {
                    $0.format = .appleLogProRes422
                    $0.frameRate = rate
                }.plan
            ).option.resolution
        }
        #expect(sizes == [.openGate, .openGate, .uhd4K, .uhd4K, .hd1080])
    }

    /// Slow motion never needs another size chosen; it is said when a fast rate has a smaller one.
    @Test func slowMotionSaysWhenItsSizeIsSmaller() {
        #expect(Self.choices { $0.format = .appleLogProRes422 }.slowMotion == .offered(inSmallerSize: true))
        #expect(Self.choices { $0.format = .appleLogProRes }.slowMotion == .inFormat(.appleLogProRes422))
        func only(_ rates: [VideoFrameRate]) -> VideoChoices.SlowMotion? {
            VideoChoices(
                settings: .neutral, options: [VideoFixture.option(.standard, rates: rates)], app: Self.app, hasDrive: false,
                microphoneIsAllowed: true).slowMotion
        }
        #expect(only([30, 120]) == .offered(inSmallerSize: false))
        #expect(only([120]) == .offered(inSmallerSize: false))
        #expect(only([30, 60]) == .notOnThisLens)
    }

    @Test func aStoredSizeIsNotRead() throws {
        let plan = try #require(
            Self.choices {
                $0.format = .appleLogProRes422
                $0.resolution = .hd1080
            }.plan)
        #expect(plan.option.resolution == .openGate)
        #expect(plan.frameRate == 30)
    }

    @Test func theSizeIsTheLargestTheStorageCanTake() throws {
        let inside = try #require(Self.choices { $0.format = .appleLogProRes }.plan)
        #expect(inside.option.resolution == .hd1080, "ProRes 422 HQ without a drive")
        #expect(try #require(Self.choices(hasDrive: true).plan).option.resolution == .openGate)
        #expect(try #require(Self.choices(hasDrive: true) { $0.frameRate = 60 }.plan).option.resolution == .uhd4K)
    }

    /// The maintainer's decision of 2026-12-28: the largest size wins. A preferred format that the
    /// storage records only in a smaller size than another format is passed over without a choice.
    @Test func withoutAChoiceTheFormatIsTheBestThatGivesUpNoSize() throws {
        let inside = try #require(Self.choices().plan)
        #expect(inside.option.format == .appleLogProRes422, "ProRes 422 HQ is Full HD without a drive")
        #expect(inside.option.resolution == .openGate)
        #expect(!inside.replacesChosenFormat)
        #expect(try #require(Self.choices(hasDrive: true).plan).option.format == .appleLogProRes, "the same size: the best")
        let fast = try #require(Self.choices(hasDrive: true) { $0.frameRate = 120 }.plan)
        #expect(fast.option.format == .appleLogProRes422, "ProRes 422 HQ has no 120 fps: the rate comes first")
        #expect(fast.frameRate == 120)
    }

    /// The maintainer's decision of 2026-12-29: without a drive only HEVC has open gate, and its extra
    /// height is no reason to start in HEVC where a preferred format has 4K. Chosen, HEVC still has it.
    @Test func openGateDoesNotPassOverAPreferredFormatIn4K() throws {
        let hevc = VideoFormatOption(format: .standard, resolution: .openGate, dimensions: Self.openGate, frameRates: [30])
        let options = [VideoFixture.option(.appleLogProRes, rates: [30]), hevc, VideoFixture.option(.standard, rates: [30, 60])]
        let plan = { (options: [VideoFormatOption], change: (inout VideoSettings) -> Void) in
            VideoPlan(
                settings: VideoPlanTests.settings(change), options: options, app: Self.app, hasDrive: false,
                microphoneIsAllowed: true)
        }
        let first = try #require(plan(options) { $0.frameRate = 30 })
        #expect(first.option.format == .appleLogProRes && first.option.resolution == .uhd4K)
        #expect(try #require(plan(options) { $0.frameRate = 60 }).option.format == .standard, "the rate still comes first")
        let small = [VideoFixture.option(.appleLogProRes, .hd1080, rates: [30]), hevc]
        #expect(try #require(plan(small) { $0.frameRate = 30 }).option.format == .standard, "Full HD is still passed over")
        let chosen = try #require(plan(options) { $0.format = .standard })
        #expect(chosen.option.resolution == .openGate)
    }

    /// A format the person chose stays, whatever its size, and so does an app that leaves the size to them.
    @Test func aChosenFormatIsKeptInItsSmallerSize() throws {
        let chosen = try #require(Self.choices { $0.format = .appleLogProRes }.plan)
        #expect(chosen.option.format == .appleLogProRes)
        #expect(!chosen.replacesChosenFormat)
        let plan = try #require(
            VideoPlan(
                settings: VideoPlanTests.settings { _ in }, options: Self.options, app: VideoFixture.app, hasDrive: false,
                microphoneIsAllowed: true))
        #expect(plan.option.format == .appleLogProRes, "an app with a Resolution setting starts in its preferred format")
    }

    /// The rate comes first, then the stabilization asked for, then the number of pixels.
    @Test func theFormatsOfTheLargestSizeAreThoseThatGiveUpNothing() {
        let largest = { (rate: VideoFrameRate, level: VideoStabilization, sizes: [VideoFormatOption]) -> Set<VideoFormat> in
            VideoPlan.formatsOfTheLargestSize(in: sizes, at: rate, stabilized: level)
        }
        let inside = Self.options.filter { $0.storageNeed == .any }
        #expect(largest(30, .off, inside) == [.appleLogProRes422])
        #expect(largest(30, .off, Self.options) == [.appleLogProRes, .appleLogProRes422])
        #expect(largest(60, .off, Self.options) == [.appleLogProRes, .appleLogProRes422])
        #expect(largest(240, .off, Self.options) == [.appleLogProRes422])
        let steadied = [
            VideoFixture.option(.standard, .hd1080, rates: [30], levels: [.standard: [30]]),
            VideoFixture.option(.standardProRes, rates: [30]),
        ]
        #expect(largest(30, .standard, steadied) == [.standard], "a level asked for is not given up for a larger size")
        #expect(largest(30, .off, steadied) == [.standardProRes])
        #expect(largest(30, .off, []).isEmpty)
        #expect(largest(30, .off, [VideoFixture.option(.standard, rates: [])]).isEmpty, "a size with no frame rate")
    }

    @Test func everyRateOfTheFormatIsListedAndNoSize() {
        let log = Self.choices { $0.format = .appleLogProRes422 }
        #expect(log.frameRates == [24, 30, 60, 120, 240], "of every size, rising, each once")
        #expect(log.resolutions.isEmpty, "there is none to choose")
        #expect(Self.choices { $0.format = .appleLogProRes }.frameRates == [24, 30, 60])
    }

    @Test func aRateSaysWhichSizeItIsRecordedIn() {
        let log = Self.choices { $0.format = .appleLogProRes422 }
        #expect(log.frameRates.map(log.resolution(at:)) == [.openGate, .openGate, .uhd4K, .uhd4K, .hd1080])
        #expect(log.resolution(at: 25) == nil, "not a rate of the lens")
        #expect(Self.choices { $0.format = .appleLogProRes }.resolution(at: 60) == .hd1080)
        #expect(Self.choices(hasDrive: true).resolution(at: 60) == .uhd4K)
    }

    /// A rate no size has is replaced by the nearest of any size, then the size follows.
    @Test func aRateTheFormatLacksBecomesTheNearestOfAnySize() throws {
        let plan = try #require(
            Self.choices {
                $0.format = .appleLogProRes422
                $0.frameRate = 200
            }.plan)
        #expect(plan.frameRate == 240)
        #expect(plan.option.resolution == .hd1080)
    }

    /// Open gate has no stabilization here, 4K has Standard up to 60 fps: a level asked for is kept,
    /// in the largest size that has it.
    @Test func aStabilizationLevelIsNotGivenUpForALargerSize() throws {
        let log = { (rate: VideoFrameRate, level: VideoStabilization) in
            Self.choices {
                $0.format = .appleLogProRes422
                $0.frameRate = rate
                $0.stabilization = level
            }
        }
        #expect(log(30, .off).stabilizationLevels == [.standard], "of any size at the rate")
        #expect(try #require(log(30, .off).plan).option.resolution == .openGate)
        let steadied = try #require(log(30, .cinematic).plan)
        #expect(steadied.option.resolution == .uhd4K, "the largest with the strongest weaker level")
        #expect(steadied.stabilization == .standard)
        #expect(log(30, .standard).resolution(at: 30) == .uhd4K)
        #expect(log(30, .standard).resolution(at: 120) == .uhd4K, "no size steadies 120 fps: the largest")
        #expect(log(120, .standard).stabilizationLevels.isEmpty)
        #expect(try #require(log(120, .standard).plan).stabilization == .off)
    }

    /// A time-lapse is recorded at its playback rate, in the largest size that has it.
    @Test func aTimeLapseHasTheLargestSizeOfItsPlaybackRate() throws {
        let plan = try #require(
            Self.choices {
                $0.format = .appleLogProRes422
                $0.frameRate = 240
                $0.isTimeLapse = true
                $0.timeLapsePlaybackRate = 30
            }.plan)
        #expect(plan.timeLapse != nil)
        #expect(plan.option.resolution == .openGate)
    }

    @Test func withNothingToRecordThereIsNoPlan() {
        let choices = VideoChoices(
            settings: .neutral, options: [VideoFixture.option(.proResRAW, storage: .externalDrive)], app: Self.app,
            hasDrive: false, microphoneIsAllowed: true)
        #expect(choices.plan == nil && choices.frameRates.isEmpty && choices.resolutions.isEmpty)
        #expect(choices.resolution(at: 30) == nil)
    }

    @MainActor @Test func anAppThatLeavesTheSizeToThePersonSaysNoSizeForARate() {
        #expect(!VideoFixture.app.recordsLargestSize)
        #expect(VideoChoicesTests.choices { $0.format = .appleLogProRes422 }.resolution(at: 30) == nil)
    }
}
