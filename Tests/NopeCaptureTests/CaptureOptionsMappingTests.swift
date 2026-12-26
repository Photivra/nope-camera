import AVFoundation
import NopeCore
import Testing

@testable import NopeCapture

/// The app's capture options through `CapturePolicy.sessionConfiguration(for:options:)` and
/// `PhotoSettingsFactory` (decision 211, items A1 to A6, A8 and A11): each field at each value,
/// with every switch of the result asserted, the 1.1.0 values pinned against the written-out
/// switches, and what a Bayer RAW photo keeps whatever the processed path says (section 2.2, B1).
struct CaptureOptionsMappingTests {
    static let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
    static let tele = Lens(id: "tele", kind: .telephoto, bayerRAWFormat: nil, processedFallback: .heif)

    /// Options with the processed path and the RAW session given, and 1.1.0's other values.
    ///
    /// - Parameters:
    ///   - raw: The RAW session's switches, or 1.1.0's.
    ///   - processed: The processed path's switches, or 1.1.0's.
    ///   - stabilizesBrackets: Whether brackets are stabilized.
    ///   - preference: The capture preference.
    static func options(
        raw: RAWSessionOptions = TestConfiguration.capture.raw,
        processed: ProcessedCaptureOptions = TestConfiguration.capture.processed, stabilizesBrackets: Bool = false,
        preference: CapturePreference = .bayerRAWWhereAvailable
    ) -> CaptureOptions {
        CaptureOptions(
            raw: raw, processed: processed, stabilizesBrackets: stabilizesBrackets, preferredBayerFormats: [],
            processedContainer: .heifWhereAvailable, preference: preference, frontLenses: .everyChoice)
    }

    /// Processed options with one field changed from 1.1.0's.
    static func processed(
        quality: CaptureQuality = .speed, zeroShutterLag: Bool = false, responsiveCapture: Bool = false,
        fast: Bool = false, constantColor: Bool = false, contentAware: Bool = false,
        compression: CompressionQuality = .systemDefault
    ) -> ProcessedCaptureOptions {
        ProcessedCaptureOptions(
            qualityPrioritization: quality, zeroShutterLag: zeroShutterLag, responsiveCapture: responsiveCapture,
            fastCapturePrioritization: fast, constantColor: constantColor, contentAwareDistortionCorrection: contentAware,
            compressionQuality: compression)!
    }

    /// The session configuration for a lens and options.
    static func session(_ lens: Lens, _ options: CaptureOptions) throws -> SessionConfiguration {
        try #require(
            CapturePolicy.sessionConfiguration(
                for: CaptureRequest(lens: lens, preference: options.preference), options: options))
    }

    /// Every switch a Bayer RAW photo or session keeps whatever the app's processed path says.
    static func expectBayerRAWRules(_ switches: ProcessingSwitches) {
        #expect(switches.qualityPrioritization == .speed)
        #expect(!switches.appleProRAW)
        #expect(!switches.fastCapturePrioritization)
        #expect(!switches.deferredDelivery)
        #expect(!switches.constantColor)
        #expect(!switches.contentAwareDistortionCorrection)
        #expect(!switches.geometricDistortionCorrection)
        #expect(switches.videoZoomFactor == 1.0)
        #expect(switches.flashMode == .off)
        #expect(switches.processedCompressionQuality == nil)
    }

    // MARK: - Pinned to 1.1.0

    /// With 1.1.0's options the switches are exactly 1.1.0's, written out: the processed path and
    /// every photo `leastProcessing`, a Bayer RAW session `bayerRAWSession`.
    @Test func the110OptionsGive110sSwitches() throws {
        let options = TestConfiguration.capture
        #expect(ProcessingSwitches.processed(options) == .leastProcessing)
        #expect(ProcessingSwitches.bayerRAWPhoto(options) == .leastProcessing)
        #expect(ProcessingSwitches.bayerRAWSession(options) == .bayerRAWSession)
        let raw = try Self.session(Self.wide, options)
        #expect(raw.switches == .bayerRAWSession)
        #expect(raw.photoSettings.switches == .leastProcessing)
        let processed = try Self.session(Self.tele, options)
        #expect(processed.switches == .leastProcessing)
        #expect(processed.photoSettings.switches == .leastProcessing)
    }

    // MARK: - A1: quality prioritization

    @Test(arguments: CaptureQuality.allCases)
    func theQualityReachesOnlyTheProcessedPath(quality: CaptureQuality) throws {
        let expected: AVCapturePhotoOutput.QualityPrioritization = switch quality {
        case .speed: .speed
        case .balanced: .balanced
        case .quality: .quality
        }
        #expect(quality.photoQualityPrioritization == expected)
        let options = Self.options(processed: Self.processed(quality: quality))
        let processed = try Self.session(Self.tele, options)
        #expect(processed.switches == ProcessingSwitches.processed(options))
        #expect(processed.switches.qualityPrioritization == expected)
        #expect(processed.photoSettings.switches.qualityPrioritization == expected)
        let settings = PhotoSettingsFactory.makeSettings(for: processed.photoSettings, maxPhotoDimensions: nil)
        #expect(settings.photoQualityPrioritization == expected)
        // A Bayer RAW photo is at `.speed` whatever the processed path says (B1).
        let raw = try Self.session(Self.wide, options)
        Self.expectBayerRAWRules(raw.switches)
        Self.expectBayerRAWRules(raw.photoSettings.switches)
        #expect(PhotoSettingsFactory.makeSettings(for: raw.photoSettings, maxPhotoDimensions: nil).photoQualityPrioritization == .speed)
    }

    // MARK: - A2 and A3: zero shutter lag and responsive capture

    @Test(arguments: [(false, false), (true, false), (true, true)])
    func theRAWSessionsZeroShutterLagAndResponsiveCapture(zeroShutterLag: Bool, responsiveCapture: Bool) throws {
        let raw = try #require(RAWSessionOptions(zeroShutterLag: zeroShutterLag, responsiveCapture: responsiveCapture))
        let options = Self.options(raw: raw)
        let session = try Self.session(Self.wide, options)
        #expect(session.switches.zeroShutterLag == zeroShutterLag)
        #expect(session.switches.responsiveCapture == responsiveCapture)
        Self.expectBayerRAWRules(session.switches)
        // Every photo asks for neither; the processed path keeps its own.
        #expect(!session.photoSettings.switches.zeroShutterLag)
        #expect(!session.photoSettings.switches.responsiveCapture)
        #expect(try Self.session(Self.tele, options).switches == .leastProcessing)
    }

    @Test(arguments: [(false, false), (true, false), (true, true)])
    func theProcessedPathsZeroShutterLagAndResponsiveCapture(zeroShutterLag: Bool, responsiveCapture: Bool) throws {
        let options = Self.options(
            processed: Self.processed(zeroShutterLag: zeroShutterLag, responsiveCapture: responsiveCapture))
        let session = try Self.session(Self.tele, options)
        #expect(session.switches.zeroShutterLag == zeroShutterLag)
        #expect(session.switches.responsiveCapture == responsiveCapture)
        #expect(session.switches.qualityPrioritization == .speed)
        #expect(!session.switches.fastCapturePrioritization)
        #expect(!session.switches.constantColor)
        #expect(!session.switches.contentAwareDistortionCorrection)
        #expect(!session.switches.appleProRAW)
        #expect(!session.switches.deferredDelivery)
        #expect(session.switches.videoZoomFactor == 1.0)
        // The RAW session keeps its own.
        #expect(try Self.session(Self.wide, options).switches == .bayerRAWSession)
    }

    // MARK: - A4, A5 and A6: fast capture, constant color, content-aware correction

    @Test(arguments: [false, true])
    func fastCapturePrioritizationIsOnlyOnTheProcessedPath(isOn: Bool) throws {
        let options = Self.options(
            processed: Self.processed(zeroShutterLag: true, responsiveCapture: true, fast: isOn))
        #expect(try Self.session(Self.tele, options).switches.fastCapturePrioritization == isOn)
        let raw = try Self.session(Self.wide, options)
        Self.expectBayerRAWRules(raw.switches)
        Self.expectBayerRAWRules(raw.photoSettings.switches)
    }

    @Test(arguments: [false, true])
    func constantColorIsOnlyOnTheProcessedPath(isOn: Bool) throws {
        let options = Self.options(processed: Self.processed(constantColor: isOn))
        let processed = try Self.session(Self.tele, options)
        #expect(processed.switches.constantColor == isOn)
        #expect(PhotoSettingsFactory.makeSettings(for: processed.photoSettings, maxPhotoDimensions: nil).isConstantColorEnabled == isOn)
        let raw = try Self.session(Self.wide, options)
        Self.expectBayerRAWRules(raw.switches)
        #expect(!PhotoSettingsFactory.makeSettings(for: raw.photoSettings, maxPhotoDimensions: nil).isConstantColorEnabled)
    }

    @Test(arguments: [false, true])
    func contentAwareCorrectionIsOnlyOnTheProcessedPath(isOn: Bool) throws {
        let options = Self.options(processed: Self.processed(contentAware: isOn))
        let processed = try Self.session(Self.tele, options)
        #expect(processed.switches.contentAwareDistortionCorrection == isOn)
        let settings = PhotoSettingsFactory.makeSettings(for: processed.photoSettings, maxPhotoDimensions: nil)
        #expect(settings.isAutoContentAwareDistortionCorrectionEnabled == isOn)
        let raw = try Self.session(Self.wide, options)
        Self.expectBayerRAWRules(raw.photoSettings.switches)
        #expect(!PhotoSettingsFactory.makeSettings(for: raw.photoSettings, maxPhotoDimensions: nil).isAutoContentAwareDistortionCorrectionEnabled)
    }

    // MARK: - The processed photo's compression (the maintainer's decision of 2026-12-19)

    /// The `AVVideoQualityKey` of a processed photo, or `nil`, read back from its settings.
    static func quality(of settings: AVCapturePhotoSettings) -> Double? {
        let compression = settings.format?[AVVideoCompressionPropertiesKey] as? [String: Any]
        return compression?[AVVideoQualityKey] as? Double
    }

    /// The app's compression reaches the processed path's session and every processed photo,
    /// single and bracketed, as `AVVideoQualityKey` in the format's compression properties; the
    /// camera's own (no key) for `.systemDefault`. A Bayer RAW photo never has one: it has no
    /// processed format.
    @Test(arguments: CompressionQuality.allCases)
    func theCompressionReachesOnlyTheProcessedPhoto(compression: CompressionQuality) throws {
        let options = Self.options(processed: Self.processed(compression: compression))
        let processed = try Self.session(Self.tele, options)
        #expect(processed.switches.processedCompressionQuality == compression.lossyCompressionQuality)
        #expect(processed.photoSettings.switches.processedCompressionQuality == compression.lossyCompressionQuality)
        let flashed = CapturePolicy.photoSettings(processed.photoSettings, flashMode: .on)
        #expect(flashed.switches.processedCompressionQuality == compression.lossyCompressionQuality)
        let single = PhotoSettingsFactory.makeSettings(for: flashed, maxPhotoDimensions: nil)
        #expect(Self.quality(of: single) == compression.lossyCompressionQuality)
        #expect(single.format?[AVVideoCodecKey] as? AVVideoCodecType == .hevc)
        let bracket = PhotoSettingsFactory.makeBracketSettings(
            for: processed.photoSettings, frames: [BracketFrame(iso: 100, exposureDuration: 0.01)],
            maxPhotoDimensions: nil, lensStabilizationSupported: false)
        #expect(Self.quality(of: bracket) == compression.lossyCompressionQuality)
        let raw = try Self.session(Self.wide, options)
        Self.expectBayerRAWRules(raw.switches)
        Self.expectBayerRAWRules(raw.photoSettings.switches)
        #expect(Self.quality(of: PhotoSettingsFactory.makeSettings(for: raw.photoSettings, maxPhotoDimensions: nil)) == nil)
    }

    /// The format dictionary: the codec alone without a quality, as before; with one, the codec
    /// and a compression properties dictionary holding only `AVVideoQualityKey`, as
    /// `AVCapturePhotoOutput.h` documents.
    @Test(arguments: [ProcessedFallback.heif, .jpeg], [nil, 1.0, 0.7])
    func theFormatHoldsTheCodecAndAtMostTheQuality(format: ProcessedFallback, quality: Double?) {
        let dictionary = PhotoSettingsFactory.format(for: format, quality: quality)
        #expect(dictionary[AVVideoCodecKey] as? AVVideoCodecType == PhotoSettingsFactory.codec(for: format))
        let compression = dictionary[AVVideoCompressionPropertiesKey] as? [String: Any]
        if let quality {
            #expect(dictionary.count == 2)
            #expect(compression?.count == 1)
            #expect(compression?[AVVideoQualityKey] as? Double == quality)
        } else {
            #expect(dictionary.count == 1)
            #expect(compression == nil)
        }
    }

    /// The comparison's second photo, never saved, keeps the camera's own compression.
    @Test func theComparisonPhotoPassesNoQuality() {
        #expect(ProcessingSwitches.phoneProcessing.processedCompressionQuality == nil)
    }

    // MARK: - A8: bracket stabilization

    /// A bracket is stabilized only when the options ask and the output supports it, on both
    /// paths; otherwise it keeps the default, off.
    @Test(arguments: [false, true], [false, true])
    func aBracketIsStabilizedOnlyWhereAskedAndSupported(asks: Bool, supported: Bool) throws {
        let options = Self.options(stabilizesBrackets: asks)
        let frames = [BracketFrame(iso: 100, exposureDuration: 0.01)]
        for lens in [Self.wide, Self.tele] {
            let session = try Self.session(lens, options)
            #expect(session.switches.stabilizesBrackets == asks)
            #expect(session.photoSettings.switches.stabilizesBrackets == asks)
            #expect(CapturePolicy.photoSettings(session.photoSettings, flashMode: .on).switches.stabilizesBrackets == asks)
            #expect(PhotoSettingsFactory.stabilizesBracket(session.photoSettings, supported: supported) == (asks && supported))
            let settings = PhotoSettingsFactory.makeBracketSettings(
                for: session.photoSettings, frames: frames, maxPhotoDimensions: nil, lensStabilizationSupported: supported)
            #expect(settings.isLensStabilizationEnabled == (asks && supported))
        }
    }

    // MARK: - A11: the capture preference

    /// With processed always a lens with Bayer RAW is configured as a lens without it: one
    /// processed photo with the processed path's switches. With RAW where available it captures
    /// RAW. A lens without Bayer RAW is the same either way.
    @Test func processedAlwaysMakesARAWLensBehaveAsOneWithoutRAW() throws {
        let processedOptions = Self.options(processed: Self.processed(quality: .balanced), preference: .processedAlways)
        let chosen = try Self.session(Self.wide, processedOptions)
        #expect(chosen.photoSettings.rawPixelFormat == nil)
        #expect(chosen.photoSettings.processedFormat == .heif)
        #expect(chosen.switches == ProcessingSwitches.processed(processedOptions))
        #expect(chosen.switches.qualityPrioritization == .balanced)
        let withoutRAW = try Self.session(Self.tele, processedOptions)
        #expect(withoutRAW.photoSettings.rawPixelFormat == nil)
        #expect(withoutRAW.switches == chosen.switches)

        let rawOptions = Self.options(processed: Self.processed(quality: .balanced), preference: .bayerRAWWhereAvailable)
        let raw = try Self.session(Self.wide, rawOptions)
        #expect(raw.photoSettings.rawPixelFormat == 0x6267_6734)
        #expect(raw.switches == .bayerRAWSession)
        #expect(try Self.session(Self.tele, rawOptions).switches == chosen.switches)
    }

    /// The backend reports the preference it was made with, and a processed photo from a lens
    /// with Bayer RAW comes back marked as processed by choice; with RAW where available the
    /// same lens gives Bayer RAW, and nothing is processed by choice.
    @Test(arguments: CapturePreference.allCases)
    func theBackendFollowsItsPreference(preference: CapturePreference) async throws {
        let hardware = FakeHardware(cameras: AVFoundationCaptureBackendTests.cameras)
        let backend = AVFoundationCaptureBackend(
            hardware: hardware, authorization: FakeAuthorization(current: .authorized, afterRequest: .authorized),
            capture: Self.options(preference: preference))
        #expect(backend.capturePreference == preference)
        #expect(backend.capture.preference == preference)
        for id in ["wide", "tele"] {
            let lens = try #require(await backend.deviceCapabilities().lens(withID: id))
            let request = CaptureRequest(lens: lens, preference: backend.capturePreference)
            try await backend.startSession(request)
            let photo = try await backend.capturePhoto(request)
            #expect(photo.isProcessedByChoice == (preference == .processedAlways && id == "wide"))
            #expect(photo.format.isBayerRAW == (preference == .bayerRAWWhereAvailable && id == "wide"))
            let bracket = try await backend.captureBracket(request, frames: [BracketFrame(iso: 100, exposureDuration: 0.01)])
            #expect(bracket.map(\.isProcessedByChoice) == [photo.isProcessedByChoice])
        }
    }
}
