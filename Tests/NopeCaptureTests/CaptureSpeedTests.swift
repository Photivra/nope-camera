import AVFoundation
@_spi(NopeInternals) import NopeCore
import Testing

@testable import NopeCapture

/// Zero shutter lag and overlapping requests (issue #179; plan 3.56, part 1; design 37.4).
struct ZeroShutterLagRuleTests {
    static let rawPlan = PhotoSettingsPlan(rawPixelFormat: 0x6267_6734, processedFormat: nil, switches: .leastProcessing)
    static let fallbackPlan = PhotoSettingsPlan(rawPixelFormat: nil, processedFormat: .heif, switches: .leastProcessing)

    /// The Bayer RAW session differs from the least-processing switches only in zero shutter lag
    /// and responsive capture; nothing that changes a photo is turned on.
    @Test func theBayerRAWSessionAsksOnlyForTheTimingSwitches() {
        let session = ProcessingSwitches.bayerRAWSession
        #expect(session.zeroShutterLag)
        #expect(session.responsiveCapture)
        #expect(!session.fastCapturePrioritization)
        let least = ProcessingSwitches.leastProcessing
        #expect(session.qualityPrioritization == least.qualityPrioritization)
        #expect(session.appleProRAW == least.appleProRAW)
        #expect(session.deferredDelivery == least.deferredDelivery)
        #expect(session.constantColor == least.constantColor)
        #expect(session.contentAwareDistortionCorrection == least.contentAwareDistortionCorrection)
        #expect(session.geometricDistortionCorrection == least.geometricDistortionCorrection)
        #expect(session.videoZoomFactor == least.videoZoomFactor)
        #expect(session.flashMode == least.flashMode)
        // A flash mode change keeps every timing switch.
        #expect(session.withFlashMode(.on).zeroShutterLag)
        #expect(!session.withFlashMode(.on).fastCapturePrioritization)
    }

    /// Rule 1: on only when asked for, supported, and not refused for the camera.
    @Test(arguments: [false, true], [false, true])
    func zeroShutterLagNeedsEveryCondition(supported: Bool, refused: Bool) {
        #expect(CapturePolicy.zeroShutterLag(requested: true, supported: supported, refused: refused) == (supported && !refused))
        #expect(!CapturePolicy.zeroShutterLag(requested: false, supported: supported, refused: refused))
    }

    /// Responsive capture only with zero shutter lag on (AVCapturePhotoOutput.h).
    @Test(arguments: [false, true], [false, true])
    func responsiveCaptureFollowsZeroShutterLag(zeroShutterLagOn: Bool, supported: Bool) {
        #expect(
            CapturePolicy.responsiveCapture(requested: true, zeroShutterLagOn: zeroShutterLagOn, supported: supported)
                == (zeroShutterLagOn && supported))
        #expect(!CapturePolicy.responsiveCapture(requested: false, zeroShutterLagOn: true, supported: true))
    }

    /// The comparison shot's second photo is processed by the phone and may be made from several
    /// frames, so its switches never ask for zero shutter lag or responsive capture, whatever the
    /// output supports (design 37.4: off wherever iOS would merge or process frames).
    @Test func theComparisonPhotoNeverAsksForZeroShutterLag() {
        let phone = ProcessingSwitches.phoneProcessing
        #expect(!phone.zeroShutterLag)
        #expect(!phone.responsiveCapture)
        #expect(!phone.fastCapturePrioritization)
        let zeroShutterLag = CapturePolicy.zeroShutterLag(requested: phone.zeroShutterLag, supported: true, refused: false)
        #expect(!zeroShutterLag)
        #expect(
            !CapturePolicy.responsiveCapture(
                requested: phone.responsiveCapture, zeroShutterLagOn: zeroShutterLag, supported: true))
    }

    /// Rule 2, for the signposts: only an ordinary RAW photo with the output's zero shutter lag on.
    @Test func zeroShutterLagMayApplyOnlyToAnOrdinaryRAWPhoto() {
        func applies(
            enabled: Bool = true, plan: PhotoSettingsPlan = Self.rawPlan, bracket: Bool = false, custom: Bool = false,
            flash: Bool = false
        ) -> Bool {
            CapturePolicy.zeroShutterLagMayApply(
                outputEnabled: enabled, plan: plan, isBracketFrame: bracket, exposureIsCustom: custom, flashFired: flash)
        }
        #expect(applies())
        #expect(!applies(enabled: false))
        #expect(!applies(plan: Self.fallbackPlan))
        #expect(!applies(bracket: true))
        #expect(!applies(custom: true))
        #expect(!applies(flash: true))
    }

    /// Rule 3: a single, unprocessed Bayer RAW photo is accepted.
    @Test func aSingleBayerFrameIsAccepted() {
        #expect(CapturePolicy.isSingleUnprocessedFrame(DeliveredPhotoReport(), plan: Self.rawPlan, bracketFrameCount: nil))
    }

    /// Rule 3, the processed image: no rule reads the resolved sizes. An iPhone 16 Pro Max
    /// resolves a RAW-only request's `photoDimensions` to the RAW's own size, not 0 × 0 as
    /// `AVCapturePhotoOutput.h` says (debug tag check, 2026-12-07), and the report built from
    /// such a device is accepted. A processed companion is a photo of its own, so the request's
    /// `expectedPhotoCount` is 2 and every photo of it is refused, the RAW and the companion; a
    /// processed or ProRAW photo itself is refused by `isRAW` and `isBayerRAW`.
    @Test func aProcessedCompanionIsRefusedByTheCountAndProRAWByItsFormat() {
        // The values the iPhone 16 Pro Max reported for every RAW photo on every lens.
        let device = DeliveredPhotoReport(
            isRAW: true, isBayerRAW: true, hasDeferredProxy: false, virtualDeviceFusion: false,
            contentAwareDistortionCorrection: false, fastCapturePrioritization: false, expectedPhotoCount: 1,
            sequenceCount: 0)
        #expect(CapturePolicy.isSingleUnprocessedFrame(device, plan: Self.rawPlan, bracketFrameCount: nil))
        // RAW plus a processed companion: two photos for the request. The RAW is refused by the
        // count, and so is the companion, which isn't a RAW photo either.
        let rawWithCompanion = DeliveredPhotoReport(expectedPhotoCount: 2)
        let companion = DeliveredPhotoReport(isRAW: false, isBayerRAW: false, expectedPhotoCount: 2)
        #expect(!CapturePolicy.isSingleUnprocessedFrame(rawWithCompanion, plan: Self.rawPlan, bracketFrameCount: nil))
        #expect(!CapturePolicy.isSingleUnprocessedFrame(companion, plan: Self.rawPlan, bracketFrameCount: nil))
        // A processed photo delivered alone, and Apple ProRAW (a RAW photo whose buffer isn't Bayer).
        let processed = DeliveredPhotoReport(isRAW: false, isBayerRAW: false)
        let proRAW = DeliveredPhotoReport(isRAW: true, isBayerRAW: false)
        #expect(!CapturePolicy.isSingleUnprocessedFrame(processed, plan: Self.rawPlan, bracketFrameCount: nil))
        #expect(!CapturePolicy.isSingleUnprocessedFrame(proRAW, plan: Self.rawPlan, bracketFrameCount: nil))
    }

    /// Rule 3: anything else from a RAW plan is refused, one condition at a time.
    @Test(arguments: [
        DeliveredPhotoReport(isRAW: false),
        DeliveredPhotoReport(isBayerRAW: false),
        DeliveredPhotoReport(hasDeferredProxy: true),
        DeliveredPhotoReport(virtualDeviceFusion: true),
        DeliveredPhotoReport(contentAwareDistortionCorrection: true),
        DeliveredPhotoReport(fastCapturePrioritization: true),
        DeliveredPhotoReport(expectedPhotoCount: 2),
        DeliveredPhotoReport(expectedPhotoCount: 0),
        DeliveredPhotoReport(sequenceCount: 1),
    ])
    func anythingElseFromARAWPlanIsRefused(report: DeliveredPhotoReport) {
        #expect(!CapturePolicy.isSingleUnprocessedFrame(report, plan: Self.rawPlan, bracketFrameCount: nil))
    }

    /// Rule 3 for brackets: each frame is its own single frame, with its place in the bracket.
    @Test func eachBracketFrameIsItsOwnSingleFrame() {
        let plan = Self.rawPlan
        for place in 1...3 {
            let frame = DeliveredPhotoReport(expectedPhotoCount: 3, sequenceCount: place)
            #expect(CapturePolicy.isSingleUnprocessedFrame(frame, plan: plan, bracketFrameCount: 3))
        }
        #expect(!CapturePolicy.isSingleUnprocessedFrame(DeliveredPhotoReport(expectedPhotoCount: 3), plan: plan, bracketFrameCount: 3))
        #expect(
            !CapturePolicy.isSingleUnprocessedFrame(
                DeliveredPhotoReport(expectedPhotoCount: 3, sequenceCount: 4), plan: plan, bracketFrameCount: 3))
        #expect(
            !CapturePolicy.isSingleUnprocessedFrame(
                DeliveredPhotoReport(expectedPhotoCount: 4, sequenceCount: 1), plan: plan, bracketFrameCount: 3))
        // A bracket of no frames accepts nothing.
        #expect(
            !CapturePolicy.isSingleUnprocessedFrame(
                DeliveredPhotoReport(expectedPhotoCount: 1, sequenceCount: 1), plan: plan, bracketFrameCount: 0))
    }

    /// The processed fallback is the phone's own file and isn't checked here.
    @Test func theFallbackIsNotChecked() {
        #expect(
            CapturePolicy.isSingleUnprocessedFrame(
                DeliveredPhotoReport(isRAW: false, isBayerRAW: false), plan: Self.fallbackPlan,
                bracketFrameCount: nil))
    }

    /// A refused camera stays refused; only the first refusal turns the session's switch off.
    @Test func refusalsAreRememberedPerCamera() {
        var refusals = ZeroShutterLagRefusals()
        #expect(!refusals.isRefused("wide"))
        let first = refusals.refuse("wide")
        let second = refusals.refuse("wide")
        #expect(first)
        #expect(!second)
        #expect(refusals.isRefused("wide"))
        #expect(!refusals.isRefused("tele"))
        #expect(refusals.cameraIDs == ["wide"])
        #expect(!CapturePolicy.zeroShutterLag(requested: true, supported: true, refused: refusals.isRefused("wide")))
        #expect(CapturePolicy.zeroShutterLag(requested: true, supported: true, refused: refusals.isRefused("tele")))
    }

    /// Prepared settings are reused: every photo's settings ask for the same format, size and
    /// prioritization as the settings the session prepared (AVCapturePhotoOutput.h,
    /// setPreparedPhotoSettingsArray), whatever the flash and silence, so no capture allocates
    /// just in time.
    @Test(arguments: [FlashMode.off, .on, .auto], [false, true])
    func eachPhotoMatchesThePreparedSettings(flash: FlashMode, silent: Bool) throws {
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
        let configuration = try #require(CapturePolicy.sessionConfiguration(for: CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable), options: TestConfiguration.capture))
        let size = PhotoDimensions(width: 4032, height: 3024)
        let prepared = PhotoSettingsFactory.makeSettings(for: configuration.photoSettings, maxPhotoDimensions: size)
        let plan = CapturePolicy.photoSettings(configuration.photoSettings, flashMode: flash).askingForSilence(silent)
        let photo = PhotoSettingsFactory.makeSettings(for: plan, maxPhotoDimensions: size, shutterSoundSuppressionSupported: true)
        #expect(photo.rawPhotoPixelFormatType == prepared.rawPhotoPixelFormatType)
        #expect(photo.rawFileType == prepared.rawFileType)
        #expect(photo.processedFileType == prepared.processedFileType)
        #expect(photo.maxPhotoDimensions.width == prepared.maxPhotoDimensions.width)
        #expect(photo.maxPhotoDimensions.height == prepared.maxPhotoDimensions.height)
        #expect(photo.photoQualityPrioritization == prepared.photoQualityPrioritization)
        #expect(photo.uniqueID != prepared.uniqueID)
    }
}

/// A fake camera that records the viewfinder rates it is asked for.
actor FakePreviewRateHardware: CaptureHardware, PreviewRateHardware {
    nonisolated let events: AsyncStream<CaptureEvent>
    nonisolated let exposureReadings: AsyncStream<ExposureReading>
    nonisolated let previewSource: any CameraPreviewSource = SimulatedPreviewSource()
    private(set) var rates: [PreviewRate] = []

    init() {
        (events, _) = AsyncStream.makeStream(of: CaptureEvent.self)
        (exposureReadings, _) = AsyncStream.makeStream(of: ExposureReading.self)
    }

    func setPreviewRate(_ rate: PreviewRate) async { rates.append(rate) }

    func discoverCameras() async -> [CameraDeviceDescription] { [] }
    func shutterSoundSuppressionSupported() async -> Bool { false }
    func configure(_ configuration: SessionConfiguration) async throws(CaptureError) {}
    func stop() async {}
    func capture(_ plan: PhotoSettingsPlan, metadata: MetadataPlan) async throws(CaptureError) -> HardwarePhoto {
        throw .captureFailed
    }
    func apply(_ controls: DeviceControls) async throws(CaptureError) {}
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double { lensPosition }
    func setReadingsEnabled(_ enabled: Bool) async {}
    func setTorch(level: Double?) async -> TorchStatus { .off }
    func captureBracket(_ plan: PhotoSettingsPlan, frames: [BracketFrame], metadata: MetadataPlan)
        async throws(CaptureError) -> [HardwarePhoto]
    { [] }
}

/// The viewfinder rate (plan 3.56, part 6).
struct PreviewFrameRateTests {
    static let authorization = FakeAuthorization(current: .authorized, afterRequest: .authorized)

    @Test func theRateStaysFullWhileTheCameraAdjusts() {
        #expect(PreviewFrameRate.applied(.reduced, isAdjusting: false, zeroShutterLagOn: false) == .reduced)
        #expect(PreviewFrameRate.applied(.reduced, isAdjusting: true, zeroShutterLagOn: false) == .full)
        #expect(PreviewFrameRate.applied(.full, isAdjusting: false, zeroShutterLagOn: false) == .full)
        #expect(PreviewFrameRate.applied(.full, isAdjusting: true, zeroShutterLagOn: false) == .full)
        // Zero shutter lag keeps the full rate until device check 28 (plan 3.56, part 6).
        #expect(PreviewFrameRate.applied(.reduced, isAdjusting: false, zeroShutterLagOn: true) == .full)
        #expect(PreviewFrameRate.applied(.full, isAdjusting: false, zeroShutterLagOn: true) == .full)
    }

    static let thirtieth = 1.0 / 30

    /// The shortest frame duration for the lower rate, with the default at 1/30 s.
    static func reduced(maximum: Double = 1, ranges: [ClosedRange<Double>]) -> Double? {
        PreviewFrameRate.minimumFrameDuration(
            for: .reduced, defaultMinimum: thirtieth, currentMaximum: maximum, supportedRanges: ranges)
    }

    @Test func theFullRateIsTheFormatsDefault() {
        let ranges: [ClosedRange<Double>] = [Self.thirtieth...1]
        let duration = PreviewFrameRate.minimumFrameDuration(
            for: .full, defaultMinimum: Self.thirtieth, currentMaximum: 1, supportedRanges: ranges)
        #expect(duration == nil)
    }

    @Test func theLowerRateHalvesTheDefaultRate() {
        let duration = Self.reduced(ranges: [Self.thirtieth...1]) ?? 0
        #expect(abs(duration - 1.0 / 15) < 1e-9)
    }

    /// The shortest duration may not pass the camera's longest one, nor leave the supported
    /// ranges; where nothing slower fits, the rate stays full.
    @Test func theLowerRateFitsTheCameraAndTheFormat() {
        // Capped by the camera's longest frame duration.
        let capped = Self.reduced(maximum: 1.0 / 20, ranges: [Self.thirtieth...1]) ?? 0
        #expect(abs(capped - 1.0 / 20) < 1e-9)
        // Shortened to the longest supported duration below the target.
        let low: ClosedRange<Double> = (1.0 / 60)...(1.0 / 24)
        let high: ClosedRange<Double> = (1.0 / 10)...1
        let fitted = Self.reduced(ranges: [low, high]) ?? 0
        #expect(abs(fitted - 1.0 / 24) < 1e-9)
        // Nothing slower than the default fits.
        #expect(Self.reduced(ranges: [Self.thirtieth...Self.thirtieth]) == nil)
        #expect(Self.reduced(maximum: Self.thirtieth, ranges: [Self.thirtieth...1]) == nil)
        #expect(Self.reduced(ranges: []) == nil)
    }

    @Test func theBackendPassesTheRateToTheHardware() async {
        let hardware = FakePreviewRateHardware()
        let backend = AVFoundationCaptureBackend(hardware: hardware, authorization: Self.authorization, capture: TestConfiguration.capture)
        await backend.setPreviewRate(.reduced)
        await backend.setPreviewRate(.full)
        #expect(await hardware.rates == [.reduced, .full])
    }

    @Test func hardwareWithoutARateIgnoresIt() async {
        let backend = AVFoundationCaptureBackend(hardware: FakeLiveHardware(), authorization: Self.authorization, capture: TestConfiguration.capture)
        #expect(backend.previewRateHardware == nil)
        await backend.setPreviewRate(.reduced)
    }
}
