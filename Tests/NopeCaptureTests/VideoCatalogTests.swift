import AVFoundation
@_spi(NopeInternals) import NopeCore
import Testing

@testable import NopeCapture

/// A camera format for the tests: 4K, 10-bit 4:2:2, Log and standard range, 1 to 60 fps.
func videoFormat(
    _ index: Int = 0, width: Int = 3840, height: Int = 2160, pixels: String = VideoCatalog.tenBit422,
    rates: [ClosedRange<Double>] = [1...60], curves: Set<VideoFormat.LogCurve> = [.appleLog], standard: Bool = true,
    stabilization: Set<VideoStabilization> = [.standard], binned: Bool = false, view: Double = 70, iso: ClosedRange<Double> = 50...3000,
    exposure: ClosedRange<Double> = 0.0001...1, support: FormatExposureSupport = exposureSupport()
) -> CameraVideoFormat {
    CameraVideoFormat(
        index: index, dimensions: PhotoDimensions(width: width, height: height), pixelFormat: pixels,
        frameRateRanges: rates, logCurves: curves, supportsStandardRange: standard, stabilization: stabilization,
        isBinned: binned, fieldOfViewDegrees: view, isoRange: iso, exposureDurationRange: exposure,
        exposureSupport: support)
}

/// What a format of a camera with a variable aperture supports: every priority mode, unless told
/// otherwise.
func exposureSupport(
    _ aperture: ApertureRange? = ApertureRange(minimumFNumber: 1.5, maximumFNumber: 4, recommendedStops: [1.5, 2, 2.8, 4]),
    shutter: Bool = true, iso: Bool = true, priority: Bool = true
) -> FormatExposureSupport {
    FormatExposureSupport(
        aperture: aperture, supportsShutterPriority: shutter, supportsISOPriority: iso, supportsAperturePriority: priority)
}

/// The plan for settings on one camera.
func videoPlan(
    _ formats: [CameraVideoFormat], settings: VideoSettings = .neutral, hasDrive: Bool = false, microphone: Bool = true,
    dataRate: HEVCDataRate = .system
) throws -> VideoPlan {
    let app = VideoOptions(
        offeredFormats: Set(VideoFormat.allCases), preferredFormats: [.appleLogProRes, .standard],
        hevcDataRate: dataRate, clipNames: ClipNamePattern(reelDigits: 3, takePrefix: "T", goodTakeSuffix: "_G"))
    return try #require(
        VideoPlan(
            settings: settings, options: VideoCatalog.options(from: formats), app: app, hasDrive: hasDrive,
            microphoneIsAllowed: microphone))
}

/// Which formats a camera's own formats make, and which one records a plan (issue #22).
struct VideoCatalogTests {
    // MARK: - What is offered

    @Test func aCameraWithLogOffersEachCodecThatFits() {
        let options = VideoCatalog.options(from: [videoFormat()])
        // Every ProRes 422 codec, in Log and in standard colors, each with fast 4K on a drive only;
        // HEVC isn't recorded from a 4:2:2 format; Apple Log 2 and RAW aren't there.
        let proRes = (VideoFormat.formats(with: .appleLog) + VideoFormat.formats(with: .standard)).filter { $0 != .standard }
        #expect(proRes.count == 8)
        #expect(options.map(\.format) == proRes.flatMap { [$0, $0] })
        #expect(options.allSatisfy { $0.resolution == .uhd4K && $0.stabilization == [.standard: $0.frameRates] })
        #expect(options.allSatisfy { $0.isoRange == 50...3000 && $0.exposureDurationRange == 0.0001...1 })
    }

    @Test func fast4KProResNeedsADrive() {
        let options = VideoCatalog.options(from: [videoFormat()]).filter { $0.format == .appleLogProRes }
        #expect(options.map(\.storageNeed) == [.externalDrive, .any])
        #expect(options.map(\.frameRates) == [[.fps23_98, 24, 25, .fps29_97, 30, 48, 50, .fps59_94, 60], [.fps23_98, 24, 25, .fps29_97, 30]])
    }

    @Test(arguments: [
        (.standard, .openGate, 60, true), (.standard, .uhd4K, 120, true),
        (.proResRAW, .uhd4K, 24, false), (.proResRAWHQ, .hd1080, 24, false), (.standardProResProxy, .uhd4K, 60, false),
        (.appleLogProResLT, .uhd4K, 24, true), (.standardProRes422, .openGate, 24, false), (.appleLogProRes, .openGate, 24, false), (.appleLogProRes, .uhd4K, 30, true),
        (.appleLogProRes, .uhd4K, 48, false), (.appleLog2ProRes, .hd1080, 240, true),
        (.appleLogProRes, .uhd4K, .fps29_97, true), (.appleLogProRes, .uhd4K, .fps59_94, false),
    ] as [(VideoFormat, VideoResolution, VideoFrameRate, Bool)])
    func storageFollowsTheFormatSizeAndRate(_ format: VideoFormat, _ size: VideoResolution, _ rate: VideoFrameRate, _ inside: Bool) {
        #expect(VideoCatalog.canRecordInside(format, at: size, rate: rate) == inside)
    }

    /// A 128 GB model records ProRes inside in 1080p up to 30 fps only (Apple, TN3104); HEVC is as
    /// everywhere.
    @Test(arguments: [
        (.appleLogProRes, .uhd4K, 24, false), (.standardProResProxy, .uhd4K, 30, false), (.appleLog2ProRes422, .hd1080, 30, true),
        (.appleLogProResLT, .hd1080, 60, false), (.standardProRes, .openGate, 24, false), (.standard, .uhd4K, 60, true),
        (.proResRAWHQ, .hd1080, 24, false),
    ] as [(VideoFormat, VideoResolution, VideoFrameRate, Bool)])
    func littleStorageRecordsOnlySmallProResInside(_ format: VideoFormat, _ size: VideoResolution, _ rate: VideoFrameRate, _ inside: Bool) {
        #expect(VideoCatalog.canRecordInside(format, at: size, rate: rate, hasSmallStorage: true) == inside)
    }

    /// The size of the device's storage decides it: under the threshold 4K ProRes is a drive's, and
    /// 1080p ProRes above 30 fps too. An unknown size counts as large.
    @Test func aSmallDeviceOffers4KProResOnADriveOnly() {
        let formats = [
            videoFormat(0), videoFormat(1, width: 1920, height: 1080), videoFormat(2, pixels: "420v"),
            videoFormat(3, width: 1920, height: 1080, pixels: "420v"),
        ]
        let small = VideoCatalog.options(from: formats, storageBytes: VideoCatalog.smallStorageBytes - 1)
        let log = small.filter { $0.format == .appleLogProRes }
        #expect(log.map(\.resolution) == [.uhd4K, .hd1080, .hd1080])
        #expect(log.map(\.storageNeed) == [.externalDrive, .externalDrive, .any])
        #expect(log.last?.frameRates == [.fps23_98, 24, 25, .fps29_97, 30])
        #expect(small.filter { $0.format == .standard }.map(\.storageNeed) == [.any, .any])
        for bytes in [VideoCatalog.smallStorageBytes, nil] {
            let large = VideoCatalog.options(from: formats, storageBytes: bytes).filter { $0.format == .appleLogProRes }
            #expect(large.map(\.storageNeed) == [.externalDrive, .any, .any], "\(String(describing: bytes))")
        }
    }

    /// An iPad's 256 GB model is its small one (Apple, iPad Pro technical specifications), so the
    /// threshold follows the hardware model: 4K ProRes is inside a 256 GB iPhone and not a 256 GB iPad.
    @Test(arguments: [
        ("iPad17,3", 256_000_000_000, true), ("iPad17,3", 512_000_000_000, false), ("iPad17,3", 400_000_000_000, false),
        ("iPhone19,2", 256_000_000_000, false), ("iPhone19,2", 128_000_000_000, true), ("arm64", 256_000_000_000, false),
    ] as [(String, Int64, Bool)])
    func anIPadCountsAsSmallBelow512GB(_ model: String, _ bytes: Int64, _ isSmall: Bool) {
        #expect((bytes < VideoCatalog.smallStorageBytes(for: model)) == isSmall)
        let options = VideoCatalog.options(from: [videoFormat(0)], storageBytes: bytes, model: model)
        let log4K = options.filter { $0.format == .appleLogProRes && $0.resolution == .uhd4K }
        #expect(log4K.allSatisfy { $0.storageNeed == .externalDrive } == isSmall)
        #expect(!log4K.isEmpty)
    }

    /// Apple names no ProRes above 30 fps for an iPad's own storage, so none is offered there, at any
    /// size; HEVC is as on an iPhone, and a drive takes the faster rates.
    @Test(arguments: [
        (.appleLogProRes, .hd1080, 30, true), (.appleLogProRes, .hd1080, 60, false), (.standardProResProxy, .hd1080, 120, false),
        (.appleLogProRes, .uhd4K, 30, true), (.appleLogProRes, .uhd4K, 60, false), (.standard, .uhd4K, 60, true),
        (.proResRAW, .hd1080, 24, false),
    ] as [(VideoFormat, VideoResolution, VideoFrameRate, Bool)])
    func anIPadRecordsProResInsideUpTo30(_ format: VideoFormat, _ size: VideoResolution, _ rate: VideoFrameRate, _ inside: Bool) {
        #expect(VideoCatalog.canRecordInside(format, at: size, rate: rate, isIPad: true) == inside)
    }

    /// The hardware model decides it in the options: 1080p ProRes at 60 fps is inside an iPhone and on a
    /// drive only for an iPad.
    @Test func anIPadsFasterProResIsOfferedToADrive() {
        let formats = [videoFormat(0, width: 1920, height: 1080)]
        let log = { (model: String) in
            VideoCatalog.options(from: formats, storageBytes: 1_000_000_000_000, model: model).filter { $0.format == .appleLogProRes }
        }
        #expect(log("iPhone19,2").map(\.storageNeed) == [.any])
        #expect(log("iPad17,3").map(\.storageNeed) == [.externalDrive, .any])
        #expect(log("iPad17,3").last?.frameRates.max() == 30)
    }

    @Test func proResRAWIsOnlyOnADrive() {
        let raw = videoFormat(width: 4224, height: 3024, pixels: "btp2", curves: [], standard: false)
        let options = VideoCatalog.options(from: [raw])
        #expect(options.map(\.format) == [.proResRAWHQ, .proResRAW])
        #expect(options.map(\.storageNeed) == [.externalDrive, .externalDrive])
        #expect(options.map(\.resolution) == [.openGate, .openGate])
    }

    /// Each codec is recorded from the pixels Apple names for it: both ProRes RAW codecs from the
    /// RAW format, every ProRes 422 codec from 10-bit 4:2:2, HEVC from 10 bits first.
    @Test(arguments: VideoFormat.allCases) func eachCodecHasItsPixels(_ format: VideoFormat) {
        let pixels = VideoCatalog.pixelFormats(for: format)
        if format.isRAW {
            #expect(pixels == ["btp2"])
        } else if format.codec.isProRes422 {
            #expect(pixels == ["x422"])
        } else {
            #expect(format == .standard && pixels == ["x420", "420v"])
        }
    }

    /// Log is recorded in ProRes only: a camera whose Log format isn't 4:2:2 offers no Log.
    @Test func logIsNotOfferedFromOtherPixels() {
        let options = VideoCatalog.options(from: [videoFormat(pixels: VideoCatalog.tenBit420)])
        #expect(options.map(\.format) == [.standard])
    }

    // MARK: - What the camera was found not to write

    /// The formats of the configured picture whose codec the output doesn't list. HEVC is never one.
    @Test func aCodecTheOutputDoesNotListIsUnwritten() {
        #expect(VideoCatalog.unwrittenFormats(with: .appleLog, from: "x422", listed: [.proRes422HQ, .proRes422]) == [.appleLogProResLT, .appleLogProResProxy])
        #expect(VideoCatalog.unwrittenFormats(with: .standard, from: "x422", listed: []) == [.standardProRes, .standardProRes422, .standardProResLT, .standardProResProxy])
        #expect(VideoCatalog.unwrittenFormats(with: .raw, from: "btp2", listed: [.proResRAW]) == [.proResRAWHQ])
        #expect(VideoCatalog.unwrittenFormats(with: .appleLog2, from: "x422", listed: Set(VideoFormat.Codec.allCases)).isEmpty)
    }

    /// A newer finding replaces the one for the same picture and keeps the others.
    @Test func theNewestFindingReplacesThePicturesOwn() {
        let known: Set<VideoFormat> = [.appleLogProResProxy, .standardProResLT]
        #expect(
            VideoCatalog.unwrittenFormats(known, afterConfiguring: .appleLog, from: "x422", listed: [.proRes422HQ, .proRes422LT, .proRes422Proxy])
                == [.appleLogProRes422, .standardProResLT])
        #expect(
            VideoCatalog.unwrittenFormats(known, afterConfiguring: .standard, from: "x422", listed: Set(VideoFormat.Codec.allCases))
                == [.appleLogProResProxy])
    }

    /// While HEVC is recorded from 4:2:0 pixels the output lists no ProRes. That says nothing of the
    /// formats recorded from 4:2:2, so they stay as they were found.
    @Test(arguments: ["420v", "x420"]) func theListOfOtherPixelsSaysNothingOfProRes(_ pixels: String) {
        #expect(VideoCatalog.unwrittenFormats(with: .standard, from: pixels, listed: [.hevc]).isEmpty)
        #expect(VideoCatalog.unwrittenFormats([], afterConfiguring: .standard, from: pixels, listed: [.hevc]).isEmpty)
        let known: Set<VideoFormat> = [.standardProResLT, .appleLogProResProxy]
        #expect(VideoCatalog.unwrittenFormats(known, afterConfiguring: .standard, from: pixels, listed: [.hevc]) == known)
    }

    @Test func aFormatWithoutAStandardRangeIsNotStandardVideo() {
        let hdrOnly = videoFormat(pixels: VideoCatalog.tenBit420, curves: [], standard: false)
        #expect(VideoCatalog.options(from: [hdrOnly]).isEmpty)
    }

    /// A camera whose 10-bit formats have no standard colors, or that has none at all, records
    /// standard video in 8 bits. Log never falls back to them.
    @Test func standardVideoTakesEightBitsWhereTenAreNotOffered() throws {
        let formats = [
            videoFormat(0, pixels: "420v"), videoFormat(1, pixels: "x420", curves: [], standard: false),
        ]
        #expect(VideoCatalog.options(from: formats).map(\.format) == [.standard])
        #expect(VideoCatalog.format(for: try videoPlan(formats), from: formats)?.index == 0)
        let both = [videoFormat(0, pixels: "420v"), videoFormat(1, pixels: "x420", curves: [])]
        #expect(VideoCatalog.format(for: try videoPlan(both), from: both)?.index == 1, "10 bits come first")
    }

    @Test func aFormatOfAnotherPixelTypeSizeOrRateIsNotOffered() {
        #expect(VideoCatalog.options(from: [videoFormat(pixels: "420f")]).isEmpty)
        #expect(VideoCatalog.options(from: [videoFormat(width: 1280, height: 720)]).isEmpty)
        #expect(VideoCatalog.options(from: [videoFormat(rates: [1...10])]).isEmpty)
        // A camera that has only the whole rate isn't asked for the one beside it.
        #expect(VideoCatalog.options(from: [videoFormat(rates: [30...30])]).allSatisfy { $0.frameRates == [30] })
        #expect(VideoCatalog.options(from: []).isEmpty)
    }

    /// Open gate covers several sizes. An option names one of them, so it offers only what the
    /// formats of that size take, and every rate it offers has a format to record with.
    @Test func anOpenGateOptionOffersOnlyItsOwnSize() throws {
        let small = videoFormat(0, width: 4032, height: 3024, pixels: "x420", rates: [1...30], iso: 50...3000)
        let large = videoFormat(1, width: 5712, height: 4284, pixels: "x420", rates: [1...60], stabilization: [], iso: 100...2000)
        let option = try #require(VideoCatalog.options(from: [small, large]).first { $0.format == .standard })
        #expect(option.dimensions == small.dimensions && option.frameRates == [.fps23_98, 24, 25, .fps29_97, 30])
        #expect(option.stabilization == [.standard: option.frameRates] && option.isoRange == 50...3000)
        for rate in option.frameRates {
            var settings = VideoSettings.neutral
            settings.format = .standard
            settings.frameRate = rate
            let plan = try videoPlan([small, large], settings: settings)
            #expect(plan.frameRate == rate && VideoCatalog.format(for: plan, from: [small, large]) == small)
        }
    }

    /// An option made of two camera formats promises only what both take.
    @Test func anOptionOfTwoFormatsHasWhatBothHave() {
        let formats = [
            videoFormat(0, pixels: "x420", rates: [1...30], curves: [], iso: 30...2000, exposure: 0.001...1),
            videoFormat(
                1, pixels: "x420", rates: [1...60], curves: [], stabilization: [], iso: 50...3000, exposure: 0.0001...0.5),
        ]
        let options = VideoCatalog.options(from: formats)
        #expect(options.map(\.frameRates) == [[.fps23_98, 24, 25, .fps29_97, 30, 48, 50, .fps59_94, 60]])
        #expect(options[0].isoRange == 50...2000)
        #expect(options[0].exposureDurationRange == 0.001...0.5)
        #expect(options[0].stabilization == [.standard: [.fps23_98, 24, 25, .fps29_97, 30]], "the rates of the format that has it")
    }

    /// The aperture and the priority modes come from the format, as ISO and the exposure times do.
    @Test func anOptionHasItsFormatsAperturesAndPriorityModes() {
        let support = exposureSupport(.fixed(1.5), iso: false, priority: false)
        let options = VideoCatalog.options(from: [videoFormat(support: support)])
        #expect(!options.isEmpty && options.allSatisfy { $0.exposureSupport == support })
    }

    @Test func formatsShareTheAperturesAndPriorityModesAllHave() {
        let narrow = exposureSupport(
            ApertureRange(minimumFNumber: 1.8, maximumFNumber: 4, recommendedStops: [1.8, 2.8, 4]), shutter: false)
        let shared = VideoCatalog.common([exposureSupport(), narrow])
        #expect(shared.aperture == ApertureRange(minimumFNumber: 1.8, maximumFNumber: 4, recommendedStops: [2.8, 4]))
        #expect(!shared.supportsShutterPriority && shared.supportsISOPriority && shared.supportsAperturePriority)
        let without = VideoCatalog.common([exposureSupport(iso: false), exposureSupport(priority: false)])
        #expect(without.supportsShutterPriority && !without.supportsISOPriority && !without.supportsAperturePriority)
    }

    @Test func aperturesWithoutASharedStopOfferTheirEnds() {
        let wide = ApertureRange(minimumFNumber: 1.5, maximumFNumber: 3, recommendedStops: [1.5, 2.5])
        let narrow = ApertureRange(minimumFNumber: 2, maximumFNumber: 4, recommendedStops: [2, 4])
        #expect(
            VideoCatalog.common([wide, narrow])
                == ApertureRange(minimumFNumber: 2, maximumFNumber: 3, recommendedStops: [2, 3]))
        #expect(VideoCatalog.common([wide, .fixed(2)]) == .fixed(2))
        #expect(VideoCatalog.common([.fixed(1.5), .fixed(2)]) == nil)
        #expect(VideoCatalog.common([exposureSupport(nil)]).aperture == nil)
    }

    @Test func rangesWithNothingInCommonGiveNone() {
        #expect(VideoCatalog.common([1...2, 3...4]) == nil)
        #expect(VideoCatalog.common([ClosedRange<Double>]()) == nil)
        #expect(VideoCatalog.common([1...3, 2...4]) == 2...3)
    }

    // MARK: - Which format records

    @Test func hevcTakesTheTenBit420FormatFirst() throws {
        var settings = VideoSettings.neutral
        settings.format = .standard
        let formats = [videoFormat(0), videoFormat(1, pixels: VideoCatalog.tenBit420)]
        #expect(VideoCatalog.format(for: try videoPlan(formats, settings: settings), from: formats)?.index == 1)
    }

    /// A rate only a 4:2:0 format has is recorded from it, not from a 4:2:2 format of the same rate,
    /// from which the output writes no HEVC; one that only a 4:2:2 format has isn't offered in HEVC.
    @Test func hevcIsNeverRecordedFrom422() throws {
        var settings = VideoSettings.neutral
        settings.format = .standard
        settings.frameRate = 48
        let formats = [videoFormat(0, rates: [1...120]), videoFormat(1, pixels: VideoCatalog.eightBit420, rates: [1...60])]
        #expect(VideoCatalog.format(for: try videoPlan(formats, settings: settings), from: formats)?.index == 1)
        let option = try #require(VideoCatalog.options(from: formats).first { $0.format == .standard })
        #expect(option.frameRates.max() == 60)
        #expect(VideoCatalog.options(from: [formats[0]]).allSatisfy { $0.format != .standard })
    }

    @Test func aFormatThatJoinsNoPixelsComesBeforeAWiderOne() throws {
        let formats = [
            videoFormat(0, binned: true, view: 90), videoFormat(1, view: 60), videoFormat(2, view: 70),
        ]
        #expect(VideoCatalog.format(for: try videoPlan(formats), from: formats)?.index == 2)
        let joined = [videoFormat(0, binned: true, view: 60), videoFormat(1, binned: true, view: 90)]
        #expect(VideoCatalog.format(for: try videoPlan(joined), from: joined)?.index == 1)
    }

    @Test func theFormatHasTheRateTheSizeAndTheStabilizationAskedFor() throws {
        var settings = VideoSettings.neutral
        settings.format = .standard
        settings.frameRate = 60
        settings.stabilization = .standard
        let formats = [
            videoFormat(0, pixels: "x420", rates: [1...30]), videoFormat(1, width: 1920, height: 1080, pixels: "x420"),
            videoFormat(2, pixels: "x420"),
        ]
        let plan = try videoPlan(formats, settings: settings)
        #expect(VideoCatalog.format(for: plan, from: formats)?.index == 2)
        let unsteady = [videoFormat(0, pixels: "x420", stabilization: [])]
        #expect(VideoCatalog.format(for: plan, from: unsteady) == nil)
        #expect(VideoCatalog.format(for: plan, from: []) == nil)
    }

    /// Each rate has the levels of the formats that record it, and the level picks the one that has it.
    @Test func eachRateOffersItsFormatsLevels() throws {
        let formats = [
            videoFormat(0, pixels: "x420", rates: [1...60], view: 70),
            videoFormat(1, pixels: "x420", rates: [1...30], stabilization: [.standard, .cinematic, .cinematicExtended], view: 60),
        ]
        let option = try #require(VideoCatalog.options(from: formats).first { $0.format == .standard })
        #expect(option.stabilizationLevels(at: 30) == [.standard, .cinematic, .cinematicExtended])
        #expect(option.stabilizationLevels(at: 60) == [.standard])
        let index = { (level: VideoStabilization) in
            var settings = VideoSettings.neutral
            settings.format = .standard
            settings.stabilization = level
            return VideoCatalog.format(for: try videoPlan(formats, settings: settings), from: formats)?.index
        }
        #expect(try index(.off) == 0 && index(.standard) == 0, "the widest view")
        #expect(try index(.cinematicExtended) == 1)
    }

    /// Stabilization never costs bits or joined pixels: a level that only such a format has isn't offered.
    @Test func aLevelOfALesserFormatIsNotOffered() throws {
        let formats = [
            videoFormat(0, pixels: "x420", curves: [], stabilization: []),
            videoFormat(1, pixels: "x420", curves: [], stabilization: [.cinematic], binned: true),
            videoFormat(2, pixels: "420v", curves: [], stabilization: [.cinematicExtended]),
        ]
        #expect(VideoCatalog.options(from: formats).allSatisfy { $0.stabilization.isEmpty })
        #expect(VideoCatalog.candidates(for: .standard, rate: 30, from: formats).map(\.index) == [0])
        #expect(VideoCatalog.candidates(for: .standard, rate: 30, from: [formats[1]]).map(\.index) == [1])
    }
}

/// A fake camera that records what video asks of it.
actor FakeVideoHardware: CaptureHardware, VideoHardware, SoundHardware {
    static let soundEvent = SoundEvent.levels(SoundLevels(peaks: [-20], isClipping: false))
    nonisolated let soundEvents = AsyncStream<SoundEvent> {
        $0.yield(FakeVideoHardware.soundEvent)
        $0.finish()
    }
    nonisolated let events = AsyncStream<CaptureEvent> { $0.finish() }
    nonisolated let exposureReadings = AsyncStream<ExposureReading> { $0.finish() }
    nonisolated let previewSource: any CameraPreviewSource = SimulatedPreviewSource()
    let formats: [String: [CameraVideoFormat]]
    /// What the cameras were found not to write.
    let unwritten: [String: Set<VideoFormat>]
    /// The size of the device's storage.
    let storageBytes: Int64?
    let configureError: CaptureError?
    let recordingError: RecordingError?
    private(set) var configurations: [VideoSessionConfiguration] = []
    private(set) var starts = 0
    private(set) var stops = 0
    private(set) var soundControls: [SoundControls] = []
    private(set) var searches = 0
    private(set) var recordingMetadata: [MovieMetadataItem] = []
    private(set) var recordingFile: URL?
    private(set) var isReadableWhileLocked: Bool?
    private(set) var recordingLook: RecordingLook?
    /// What the photo output gives beside a recording.
    private let photoOffer: VideoPhotoOffer?
    private(set) var photoSwitches: ProcessingSwitches?
    private(set) var photoPlans: [PhotoSettingsPlan] = []
    private(set) var reservedCalls: [String] = []
    private(set) var pauseCalls: [String] = []

    init(
        formats: [String: [CameraVideoFormat]] = ["wide": [videoFormat(), videoFormat(1, pixels: "420v")]], configureError: CaptureError? = nil,
        recordingError: RecordingError? = nil, photoOffer: VideoPhotoOffer? = nil, unwritten: [String: Set<VideoFormat>] = [:],
        storageBytes: Int64? = nil
    ) {
        self.photoOffer = photoOffer
        self.unwritten = unwritten
        self.storageBytes = storageBytes
        self.formats = formats
        self.configureError = configureError
        self.recordingError = recordingError
    }

    func videoFormats() async -> [String: [CameraVideoFormat]] { formats }
    func unwrittenVideoFormats() async -> [String: Set<VideoFormat>] { unwritten }
    func deviceStorageBytes() async -> Int64? { storageBytes }
    func microphoneAccess() async -> MicrophoneAccess { .notDetermined }
    func requestMicrophoneAccess() async -> MicrophoneAccess { .allowed }
    func configureVideo(
        _ configuration: VideoSessionConfiguration, photoSwitches: ProcessingSwitches
    ) async throws(CaptureError) -> VideoPhotoOffer? {
        configurations.append(configuration)
        self.photoSwitches = photoSwitches
        if let configureError { throw configureError }
        return photoOffer
    }
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {
        starts += 1
        recordingLook = look
        recordingMetadata = metadata
        recordingFile = file
        isReadableWhileLocked = readableWhileLocked
        if let recordingError { throw recordingError }
    }
    func stopRecording() async { stops += 1 }
    func pauseRecording() async { pauseCalls.append("pause") }
    func resumeRecording() async { pauseCalls.append("resume") }
    func reservedVideoStorage() async -> ReservedVideoStorage? {
        ReservedVideoStorage(capacityBytes: 20, remainingBytes: 10)
    }
    func fillReservedVideoStorage() async { reservedCalls.append("fill") }
    func openReservedVideoStorageSettings() async { reservedCalls.append("settings") }
    func applySound(_ controls: SoundControls) async { soundControls.append(controls) }
    func findMicrophones() async { searches += 1 }

    func discoverCameras() async -> [CameraDeviceDescription] { [camera("wide", .wideAngle)] }
    func shutterSoundSuppressionSupported() async -> Bool { true }
    func configure(_ configuration: SessionConfiguration) async throws(CaptureError) {}
    func stop() async {}
    func capture(_ plan: PhotoSettingsPlan, metadata: MetadataPlan) async throws(CaptureError) -> HardwarePhoto {
        photoPlans.append(plan)
        guard photoOffer != nil else { throw .captureFailed }
        return HardwarePhoto(
            data: Data([1]), dimensions: PhotoDimensions(width: 4, height: 3), exposureDuration: 0.01, iso: 100, pixelSample: nil)
    }
    func apply(_ controls: DeviceControls) async throws(CaptureError) {}
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double { lensPosition }
    func setReadingsEnabled(_ enabled: Bool) async {}
    func setTorch(level: Double?) async -> TorchStatus { .on(level: level ?? 0) }
    func captureBracket(_ plan: PhotoSettingsPlan, frames: [BracketFrame], metadata: MetadataPlan)
        async throws(CaptureError) -> [HardwarePhoto]
    { [] }
}

/// The backend's video calls (issue #22).
struct VideoBackendTests {
    static func backend(_ hardware: any CaptureHardware) -> AVFoundationCaptureBackend {
        AVFoundationCaptureBackend(
            hardware: hardware, authorization: FakeAuthorization(current: .authorized, afterRequest: .authorized),
            capture: TestConfiguration.capture)
    }

    static func request(
        _ lens: Lens, plan: VideoPlan, correctsDistortion: Bool = false, lookUse: RecordingLookUse = .off
    ) -> VideoRequest {
        VideoRequest(
            lens: lens, plan: plan, correctsDistortion: correctsDistortion, keepsLensCorrectionData: true, microphoneID: "mic",
            microphoneDirection: .front, lookUse: lookUse)
    }

    @Test func capabilitiesAreOfTheLensesTheAppOffers() async {
        let hardware = FakeVideoHardware(
            formats: ["wide": [videoFormat(), videoFormat(1, pixels: "420v")], "hidden": [videoFormat()]])
        let backend = Self.backend(hardware)
        #expect(await backend.videoCapabilities() == .none)
        _ = await backend.deviceCapabilities()
        let capabilities = await backend.videoCapabilities()
        #expect(Array(capabilities.options.keys) == ["wide"])
        #expect(capabilities.formats(for: "wide") == VideoFormat.formats(with: .appleLog) + VideoFormat.formats(with: .standard))
    }

    /// A format a camera was found not to write is offered no longer; another camera's finding changes nothing.
    @Test func aFormatTheCameraDoesNotWriteIsNotOffered() async {
        let hardware = FakeVideoHardware(
            unwritten: ["wide": [.appleLogProResLT, .appleLogProResProxy, .standardProRes], "other": [.standard]])
        let backend = Self.backend(hardware)
        _ = await backend.deviceCapabilities()
        let capabilities = await backend.videoCapabilities()
        #expect(
            capabilities.formats(for: "wide")
                == [.appleLogProRes, .appleLogProRes422, .standardProRes422, .standardProResLT, .standardProResProxy, .standard])
    }

    /// The size of the device's storage reaches the catalog.
    @Test func aSmallDevicesCapabilitiesKeep4KProResForADrive() async {
        let hardware = FakeVideoHardware(storageBytes: 128_000_000_000)
        let backend = Self.backend(hardware)
        _ = await backend.deviceCapabilities()
        let options = await backend.videoCapabilities().options(for: "wide")
        #expect(options.filter { $0.format.codec.isProRes422 }.allSatisfy { $0.storageNeed == .externalDrive })
        #expect(options.filter { $0.format == .standard }.map(\.storageNeed) == [.any])
    }

    @Test func theMicrophoneIsTheHardwares() async {
        let backend = Self.backend(FakeVideoHardware())
        #expect(await backend.microphoneAccess() == .notDetermined)
        #expect(await backend.requestMicrophoneAccess() == .allowed)
    }

    @Test func hardwareWithoutVideoCantRecord() async throws {
        let backend = Self.backend(FakeHardware(cameras: [camera("wide", .wideAngle)]))
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        #expect(await backend.videoCapabilities() == .none)
        #expect(await backend.microphoneAccess() == .denied)
        #expect(await backend.requestMicrophoneAccess() == .denied)
        let plan = try videoPlan([videoFormat()])
        await #expect(throws: CaptureError.configurationFailed) {
            try await backend.startVideoSession(Self.request(lens, plan: plan))
        }
        await #expect(throws: RecordingError.notRunning) { try await backend.startRecording(metadata: [], to: nil, readableWhileLocked: false, look: nil) }
        await backend.pauseRecording()
        await backend.resumeRecording()
        await backend.stopRecording()
        #expect(await backend.reservedVideoStorage() == nil)
        await backend.fillReservedVideoStorage()
        await backend.openReservedVideoStorageSettings()
    }

    /// Pro Video Storage is the hardware's.
    @Test func theReservedStorageIsTheHardwares() async {
        let hardware = FakeVideoHardware()
        let backend = Self.backend(hardware)
        #expect(await backend.reservedVideoStorage() == ReservedVideoStorage(capacityBytes: 20, remainingBytes: 10))
        await backend.fillReservedVideoStorage()
        await backend.openReservedVideoStorageSettings()
        #expect(await hardware.reservedCalls == ["fill", "settings"])
    }

    @Test func theSessionIsConfiguredWithThePlan() async throws {
        let formats = [videoFormat(3, pixels: "x420"), videoFormat(7)]
        let hardware = FakeVideoHardware(formats: ["wide": formats])
        let backend = Self.backend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        var settings = VideoSettings.neutral
        settings.stabilization = .standard
        settings.recordsUncompressedSound = true
        settings.usesSystemSoundProcessing = true
        settings.reducesLowLightNoise = true
        settings.frameRate = 24
        try await backend.startVideoSession(Self.request(lens, plan: try videoPlan(formats, settings: settings), correctsDistortion: true))
        let configuration = try #require(await hardware.configurations.last)
        #expect(configuration.deviceID == "wide")
        #expect(configuration.formatIndex == 7 && configuration.pixelFormat == "x422")
        #expect(configuration.format == .appleLogProRes)
        #expect(configuration.frameRate == 24)
        #expect(configuration.timeLapse == nil)
        #expect(configuration.stabilization == .standard)
        #expect(configuration.correctsDistortion)
        #expect(configuration.soundChannels == .stereo)
        #expect(configuration.recordsUncompressedSound)
        #expect(configuration.usesSystemSoundProcessing && configuration.reducesLowLightNoise)
        #expect(configuration.microphoneID == "mic" && configuration.microphoneDirection == .front)
    }

    /// A time-lapse runs the camera near the playback rate and attaches no microphone (V17, V36).
    @Test func aTimeLapseIsConfiguredWithoutSound() async throws {
        let hardware = FakeVideoHardware()
        let backend = Self.backend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        var settings = VideoSettings.neutral
        settings.isTimeLapse = true
        settings.frameRate = 60
        settings.timeLapsePlaybackRate = 25
        try await backend.startVideoSession(Self.request(lens, plan: try videoPlan([videoFormat()], settings: settings)))
        let configuration = try #require(await hardware.configurations.last)
        #expect(configuration.timeLapse == TimeLapse(interval: 2, playbackRate: 25))
        #expect(configuration.frameRate == 25)
        #expect(configuration.soundChannels == nil && !configuration.recordsUncompressedSound)
        // Nothing is asked for that the settings don't ask for.
        #expect(!configuration.usesSystemSoundProcessing && !configuration.reducesLowLightNoise)
    }

    /// Which outputs make the files, and that a camera ready for other files records none of them.
    @Test func theOutputsFollowTheLook() throws {
        let formats = [videoFormat(pixels: "x420", curves: [])]
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: nil)
        func configuration(_ use: RecordingLookUse, isTimeLapse: Bool = false) throws -> VideoSessionConfiguration {
            var settings = VideoSettings.neutral
            settings.isTimeLapse = isTimeLapse
            let request = Self.request(lens, plan: try videoPlan(formats, settings: settings), lookUse: use)
            return try #require(VideoSessionConfiguration(request, formats: formats))
        }
        let looks = [
            nil, RecordingLook(look: .none, keepsUnmodified: false, unmodifiedFile: nil),
            RecordingLook(look: .none, keepsUnmodified: true, unmodifiedFile: nil),
        ]
        for (index, use) in RecordingLookUse.allCases.enumerated() {
            let video = try configuration(use)
            #expect(video.lookUse == use && video.usesMovieOutput == (use != .alone) && video.usesFrames == (use != .off))
            #expect(looks.map(video.canRecord) == looks.indices.map { $0 == index })
            let timeLapse = try configuration(use, isTimeLapse: true)
            #expect(timeLapse.lookUse == .off && !timeLapse.usesMovieOutput && timeLapse.usesFrames)
            #expect(looks.allSatisfy(timeLapse.canRecord))
        }
    }

    /// Above 30 frames a second the app writes the unmodified file beside the look's itself, and only then.
    @Test func theAppWritesTheUnmodifiedFileOfAFastVideo() throws {
        let formats = [videoFormat(pixels: "x420", curves: [])]
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: nil)
        for rate in [30, 60] as [VideoFrameRate] {
            for use in RecordingLookUse.allCases {
                var settings = VideoSettings.neutral
                settings.frameRate = rate
                let request = Self.request(lens, plan: try videoPlan(formats, settings: settings), lookUse: use)
                let video = try #require(VideoSessionConfiguration(request, formats: formats))
                try #require(video.frameRate == rate)
                #expect(video.writesUnmodifiedFrames == (rate == 60 && use == .besideUnmodified))
                #expect(video.usesMovieOutput == (use == .off || (use == .besideUnmodified && rate == 30)))
                #expect(video.usesFrames == (use != .off))
            }
        }
    }

    /// Without a look the movie output writes every format itself; a time-lapse is written from frames.
    @Test(arguments: [VideoFormat.appleLogProRes, .appleLogProResProxy, .standardProResLT, .standard])
    func everyFormatIsWrittenByTheMovieOutput(format: VideoFormat) throws {
        let formats = [videoFormat(), videoFormat(1, pixels: "420v")]
        var settings = VideoSettings.neutral
        settings.format = format
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: nil)
        let video = try #require(
            VideoSessionConfiguration(Self.request(lens, plan: try videoPlan(formats, settings: settings)), formats: formats))
        #expect(video.format == format && video.dimensions == formats[0].dimensions)
        #expect(!video.usesFrames && video.usesMovieOutput)
        #expect(video.canRecord(nil))
        settings.isTimeLapse = true
        let timeLapse = try #require(
            VideoSessionConfiguration(Self.request(lens, plan: try videoPlan(formats, settings: settings)), formats: formats))
        #expect(timeLapse.usesFrames && !timeLapse.usesMovieOutput)
    }

    /// The plan's data rate reaches the time-lapse's encoder, which takes it (V43).
    @Test func aTimeLapseIsEncodedAtThePlansDataRate() async throws {
        let formats = [videoFormat(pixels: "x420", curves: [])]
        let hardware = FakeVideoHardware(formats: ["wide": formats])
        let backend = Self.backend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        var settings = VideoSettings.neutral
        settings.isTimeLapse = true
        settings.timeLapsePlaybackRate = 25
        let plan = try videoPlan(formats, settings: settings, dataRate: .high)
        try await backend.startVideoSession(Self.request(lens, plan: plan))
        let configuration = try #require(await hardware.configurations.last)
        #expect(plan.bitsPerSecond == 100_000_000 && configuration.bitsPerSecond == plan.bitsPerSecond)

        let recommended: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: 3840, AVVideoHeightKey: 2160,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 50_000_000],
        ]
        let encoder = TimeLapseWriter.videoSettings(
            recommended, codec: configuration.format.codec, timeLapse: try #require(configuration.timeLapse),
            bitsPerSecond: configuration.bitsPerSecond)
        let compression = try #require(encoder[AVVideoCompressionPropertiesKey] as? [String: Any])
        #expect(compression[AVVideoAverageBitRateKey] as? Int == 100_000_000)
        let url = TimeLapseWriterTests.newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try #require(TimeLapseWriterTests.writer(url, settings: encoder))
        #expect(await TimeLapseWriterTests.finish(writer) == .failure(.recordingFailed), "no frame was written")
    }

    /// Slow motion is one of the camera's own rates (V16), and so is a broadcast rate.
    @Test(arguments: [120, 240, .fps23_98, .fps29_97] as [VideoFrameRate]) func aRateIsConfiguredAsItIs(_ rate: VideoFrameRate) async throws {
        let format = videoFormat(pixels: VideoCatalog.tenBit420, rates: [1...240], curves: [])
        let hardware = FakeVideoHardware(formats: ["wide": [format]])
        let backend = Self.backend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        var settings = VideoSettings.neutral
        settings.frameRate = rate
        try await backend.startVideoSession(Self.request(lens, plan: try videoPlan([format], settings: settings)))
        #expect(await hardware.configurations.last?.frameRate == rate)
        #expect(await hardware.configurations.last?.soundChannels == .stereo)
    }

    @Test func noMicrophoneIsAttachedWithoutSound() async throws {
        let hardware = FakeVideoHardware()
        let backend = Self.backend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        try await backend.startVideoSession(Self.request(lens, plan: try videoPlan([videoFormat()], microphone: false)))
        #expect(await hardware.configurations.last?.soundChannels == nil)
    }

    @Test func recordingNeedsARunningVideoSession() async throws {
        let hardware = FakeVideoHardware()
        let backend = Self.backend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        await #expect(throws: RecordingError.notRunning) { try await backend.startRecording(metadata: [], to: nil, readableWhileLocked: false, look: nil) }
        let request = Self.request(lens, plan: try videoPlan([videoFormat()]))
        try await backend.startVideoSession(request)
        let items = [MovieMetadataItem(key: "com.apple.quicktime.author", text: "Ann")]
        let file = URL(fileURLWithPath: "/drive/IMG_0001.MOV")
        let look = RecordingLook(look: .none, keepsUnmodified: false, unmodifiedFile: nil)
        try await backend.startRecording(metadata: items, to: file, readableWhileLocked: true, look: look)
        #expect(await hardware.recordingMetadata == items)
        #expect(await hardware.recordingFile == file)
        #expect(await hardware.isReadableWhileLocked == true)
        #expect(await hardware.recordingLook == look)
        #expect(backend.pausesRecordings)
        await backend.pauseRecording()
        await backend.resumeRecording()
        #expect(await hardware.pauseCalls == ["pause", "resume"])
        await backend.stopRecording()
        #expect(await hardware.starts == 1)
        #expect(await hardware.stops == 1)
        // The manual controls and the light work in Video; a photo doesn't.
        #expect(await backend.setTorch(level: 0.5) == .on(level: 0.5))
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable))
        }
        await backend.stopSession()
        await #expect(throws: RecordingError.notRunning) { try await backend.startRecording(metadata: [], to: nil, readableWhileLocked: false, look: nil) }
        // Back in Photo, nothing records.
        try await backend.startVideoSession(request)
        try await backend.startSession(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable))
        await #expect(throws: RecordingError.notRunning) { try await backend.startRecording(metadata: [], to: nil, readableWhileLocked: false, look: nil) }
    }

    @Test func theHardwaresErrorsAreReported() async throws {
        let plan = try videoPlan([videoFormat()])
        let refusing = Self.backend(FakeVideoHardware(configureError: .configurationFailed))
        let lens = try #require(await refusing.deviceCapabilities().lens(withID: "wide"))
        await #expect(throws: CaptureError.configurationFailed) {
            try await refusing.startVideoSession(Self.request(lens, plan: plan))
        }
        await #expect(throws: RecordingError.notRunning) { try await refusing.startRecording(metadata: [], to: nil, readableWhileLocked: false, look: nil) }
        let full = Self.backend(FakeVideoHardware(recordingError: .storageFull))
        _ = await full.deviceCapabilities()
        try await full.startVideoSession(Self.request(lens, plan: plan))
        await #expect(throws: RecordingError.storageFull) { try await full.startRecording(metadata: [], to: nil, readableWhileLocked: false, look: nil) }
    }

    @Test func aLensOrPlanTheCameraDoesntHaveIsRefused() async throws {
        let plan = try videoPlan([videoFormat()])
        let backend = Self.backend(FakeVideoHardware(formats: ["wide": [videoFormat(pixels: "420v")]]))
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        let unknown = Lens(id: "missing", kind: .wide, bayerRAWFormat: nil)
        for lens in [lens, unknown] {
            await #expect(throws: CaptureError.configurationFailed) {
                try await backend.startVideoSession(Self.request(lens, plan: plan))
            }
        }
        let empty = Self.backend(FakeVideoHardware(formats: [:]))
        _ = await empty.deviceCapabilities()
        await #expect(throws: CaptureError.configurationFailed) {
            try await empty.startVideoSession(Self.request(lens, plan: plan))
        }
    }
}
