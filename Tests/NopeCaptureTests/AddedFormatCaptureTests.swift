import AVFoundation
import Foundation
import NopeCore
import Testing

@testable import NopeCapture

/// A fake camera that can also take a photo in a format the app added: every other call goes to a
/// ``FakeHardware``.
actor FakeAddedFormatHardware: CaptureHardware, ComparisonHardware, AddedFormatHardware {
    nonisolated let camera: FakeHardware
    nonisolated var events: AsyncStream<CaptureEvent> { camera.events }
    nonisolated var exposureReadings: AsyncStream<ExposureReading> { camera.exposureReadings }
    nonisolated var previewSource: any CameraPreviewSource { camera.previewSource }
    let addedError: CaptureError?
    /// Each photo asked for: the format and size, and the plan with the photo's flash and silence.
    private(set) var addedCaptures: [(added: AddedFormatSession, plan: PhotoSettingsPlan)] = []
    private(set) var comparisonCount = 0

    /// The bytes of every photo in an added format.
    static let file = Data("added format".utf8)

    init(cameras: [CameraDeviceDescription], addedError: CaptureError? = nil) {
        camera = FakeHardware(cameras: cameras)
        self.addedError = addedError
    }

    func discoverCameras() async -> [CameraDeviceDescription] { await camera.discoverCameras() }
    func shutterSoundSuppressionSupported() async -> Bool { await camera.shutterSoundSuppressionSupported() }
    func configure(_ configuration: SessionConfiguration) async throws(CaptureError) { try await camera.configure(configuration) }
    func stop() async { await camera.stop() }
    func capture(_ plan: PhotoSettingsPlan, metadata: MetadataPlan) async throws(CaptureError) -> HardwarePhoto {
        try await camera.capture(plan, metadata: metadata)
    }
    func apply(_ controls: DeviceControls) async throws(CaptureError) { try await camera.apply(controls) }
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double {
        try await camera.setFocus(lensPosition: lensPosition)
    }
    func setReadingsEnabled(_ enabled: Bool) async { await camera.setReadingsEnabled(enabled) }
    func captureBracket(_ plan: PhotoSettingsPlan, frames: [BracketFrame], metadata: MetadataPlan)
        async throws(CaptureError) -> [HardwarePhoto]
    {
        try await camera.captureBracket(plan, frames: frames, metadata: metadata)
    }
    func setTorch(level: Double?) async -> TorchStatus { await camera.setTorch(level: level) }

    func captureComparison(_ plan: PhotoSettingsPlan, restoring sessionPlan: PhotoSettingsPlan)
        async throws(CaptureError) -> HardwarePhoto
    {
        comparisonCount += 1
        return HardwarePhoto(
            data: Data(), dimensions: PhotoDimensions(width: 4032, height: 3024), exposureDuration: nil, iso: nil,
            pixelSample: nil)
    }

    func captureAdded(_ added: AddedFormatSession, plan: PhotoSettingsPlan, metadata: MetadataPlan)
        async throws(CaptureError) -> HardwarePhoto
    {
        addedCaptures.append((added, plan))
        if let addedError { throw addedError }
        return HardwarePhoto(
            data: Self.file, dimensions: added.size ?? PhotoDimensions(width: 4032, height: 3024),
            exposureDuration: 1.0 / 60.0, iso: 200, pixelSample: nil)
    }
}

/// A photo format an app adds (`AddedPhotoFormat`) in the capture module: which lenses list it,
/// how the session is configured for it, and that its photo is taken with the app's capture step
/// and labeled as what it is.
struct AddedFormatCaptureTests {
    static let small = PhotoDimensions(width: 4032, height: 3024)
    static let large = PhotoDimensions(width: 8064, height: 6048)
    static let merged = AddedPhotoFormat(id: "merged-raw", container: .raw, mayMergeFrames: true, sizes: [small, large])!
    static let single = AddedPhotoFormat(id: "single-jpeg", container: .jpeg, mayMergeFrames: false)!

    /// A camera whose capture step offers these formats.
    static func camera(_ id: String, formats: [AddedPhotoFormat], distortionSwitch: Bool = false) -> CameraDeviceDescription {
        CameraDeviceDescription(
            uniqueID: id, deviceType: .wideAngle, position: .back, isVirtual: false,
            rawPixelFormats: [.init(code: 0x6267_6734, isBayer: true)], supportsHEVC: true, isoRange: 50...12800,
            exposureDurationRange: 0.000014...1, aperture: .fixed(1.78), maxBracketedPhotoCount: 8,
            photoDimensions: [large, small], fieldOfViewDegrees: 70, canTurnOffDistortionCorrection: distortionSwitch,
            addedFormats: formats)
    }

    static let cameras = [camera("wide", formats: [merged, single], distortionSwitch: true)]

    static func makeBackend(_ hardware: any CaptureHardware) -> AVFoundationCaptureBackend {
        AVFoundationCaptureBackend(
            hardware: hardware, authorization: FakeAuthorization(current: .authorized, afterRequest: .authorized),
            capture: TestConfiguration.capture)
    }

    static func request(
        _ lens: Lens, _ choice: AddedFormatChoice?, flash: FlashMode = .off, silent: Bool = true, correctsDistortion: Bool = false
    ) -> CaptureRequest {
        CaptureRequest(
            lens: lens, flashMode: flash, silent: silent, correctsDistortion: correctsDistortion,
            preference: .bayerRAWWhereAvailable, addedFormat: choice)
    }

    // MARK: - The lens

    @Test func aLensListsTheFormatsOfItsCamerasStepOnce() {
        let again = AddedPhotoFormat(id: "merged-raw", container: .heif, mayMergeFrames: false)!
        let lenses = LensCatalog.lenses(
            from: [Self.camera("wide", formats: [Self.merged, again, Self.single]), NopeCaptureTests.camera("tele", .telephoto)],
            options: TestConfiguration.capture)
        #expect(lenses.first { $0.id == "wide" }?.addedFormats == [Self.merged, Self.single])
        #expect(lenses.first { $0.id == "tele" }?.addedFormats == [])
        #expect(NopeCaptureTests.camera("tele", .telephoto).addedFormats.isEmpty)
    }

    // MARK: - The session

    /// The camera is set up as for a processed photo at the lens's default size, never as Bayer
    /// RAW, with the distortion correction off whatever the request says; the format and its
    /// size are named for the app's step.
    @Test func theSessionIsSetUpAsProcessedAndNamesTheFormat() async throws {
        let lens = try #require(LensCatalog.lenses(from: Self.cameras, options: TestConfiguration.capture).first)
        let request = Self.request(lens, AddedFormatChoice(id: "merged-raw", size: Self.large), correctsDistortion: true)
        #expect(request.format == .added(Self.merged))
        let configuration = try #require(CapturePolicy.sessionConfiguration(for: request, options: TestConfiguration.capture))
        #expect(configuration.added == AddedFormatSession(format: Self.merged, size: Self.large))
        #expect(configuration.deviceID == "wide")
        #expect(configuration.maxPhotoDimensions == lens.defaultPhotoSize)
        #expect(configuration.photoSettings.rawPixelFormat == nil)
        #expect(configuration.photoSettings.processedFormat == .heif)
        #expect(configuration.photoSettings.deviceID == "wide")
        #expect(configuration.switches == ProcessingSwitches.processed(TestConfiguration.capture))
        #expect(!configuration.switches.geometricDistortionCorrection)
        #expect(!configuration.switches.appleProRAW)
        #expect(!CapturePolicy.correctsDistortion(for: request))

        // A format whose file is a JPEG prepares JPEG; no size leaves the size to the step.
        let jpeg = try #require(
            CapturePolicy.sessionConfiguration(
                for: Self.request(lens, AddedFormatChoice(id: "single-jpeg")), options: TestConfiguration.capture))
        #expect(jpeg.added == AddedFormatSession(format: Self.single, size: nil))
        #expect(jpeg.photoSettings.processedFormat == .jpeg)
        #expect(
            CapturePolicy.photoSettings(for: .added(Self.single), options: TestConfiguration.capture)?.processedFormat == .jpeg)

        // The package's own formats name none.
        let own = try #require(CapturePolicy.sessionConfiguration(for: Self.request(lens, nil), options: TestConfiguration.capture))
        #expect(own.added == nil)
        #expect(own.photoSettings.rawPixelFormat != nil)
        #expect(own != configuration)
    }

    @Test func aBackendWithoutACaptureStepDoesNotStartInAnAddedFormat() async throws {
        let hardware = FakeHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        #expect(backend.addedHardware == nil)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        await #expect(throws: CaptureError.configurationFailed) {
            try await backend.startSession(Self.request(lens, AddedFormatChoice(id: "merged-raw")))
        }
        #expect(await hardware.configurations.isEmpty)
        // Asked all the same, it takes no ordinary photo instead.
        let added = AddedFormatSession(format: Self.merged, size: nil)
        let request = Self.request(lens, AddedFormatChoice(id: "merged-raw"))
        let plan = try #require(CapturePolicy.photoSettings(for: request.format, options: TestConfiguration.capture))
        await #expect(throws: CaptureError.captureFailed) {
            try await backend.takeAddedPhoto(added, plan: plan, request: request)
        }
        #expect(await hardware.plans.isEmpty)
        // Its own formats start as before.
        try await backend.startSession(Self.request(lens, nil))
        #expect(await hardware.configurations.count == 1)
    }

    // MARK: - The photo

    @Test func aPhotoIsTakenWithTheAppsStepAndLabeledAsTheAddedFormat() async throws {
        let hardware = FakeAddedFormatHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        #expect(backend.addedHardware != nil)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        #expect(lens.addedFormats == [Self.merged, Self.single])
        let choice = AddedFormatChoice(id: "merged-raw", size: Self.large)
        try await backend.startSession(Self.request(lens, choice))
        #expect(await hardware.camera.configurations.first?.added == AddedFormatSession(format: Self.merged, size: Self.large))

        let photo = try await backend.capturePhoto(Self.request(lens, choice, flash: .on, silent: false))
        #expect(photo.format == .added(Self.merged))
        #expect(photo.data == FakeAddedFormatHardware.file)
        #expect(photo.lensID == "wide")
        #expect(photo.dimensions == Self.large)
        #expect(photo.exposureDuration == 1.0 / 60.0 && photo.iso == 200)
        // Nothing the package reads only of its own formats, and never Bayer RAW or by choice.
        #expect(photo.rawImageData == nil && photo.lensCorrections == nil && photo.rawClipping == nil)
        #expect(!photo.isProcessedByChoice)
        #expect(photo.mayMergeFrames)
        // The step's call got the photo's flash and silence; the package's own call took nothing.
        let captures = await hardware.addedCaptures
        #expect(captures.count == 1)
        #expect(captures.first?.added == AddedFormatSession(format: Self.merged, size: Self.large))
        #expect(captures.first?.plan.switches.flashMode == .on)
        #expect(captures.first?.plan.silent == false)
        #expect(captures.first?.plan.deviceID == "wide")
        #expect(await hardware.camera.plans.isEmpty)
    }

    @Test func aFormatFromOneFrameSaysSo() async throws {
        let hardware = FakeAddedFormatHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        let request = Self.request(lens, AddedFormatChoice(id: "single-jpeg"))
        try await backend.startSession(request)
        let photo = try await backend.capturePhoto(request)
        #expect(photo.format == .added(Self.single))
        #expect(!photo.mayMergeFrames)
    }

    /// The session must run in the format and size the photo asks for, as for the package's own.
    @Test func aPhotoInAnotherFormatOrSizeThanTheSessionsIsRefused() async throws {
        let hardware = FakeAddedFormatHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        try await backend.startSession(Self.request(lens, AddedFormatChoice(id: "merged-raw", size: Self.large)))
        for other in [AddedFormatChoice(id: "merged-raw", size: Self.small), AddedFormatChoice(id: "single-jpeg"), nil] {
            await #expect(throws: CaptureError.notRunning) { try await backend.capturePhoto(Self.request(lens, other)) }
        }
        try await backend.startSession(Self.request(lens, nil))
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(Self.request(lens, AddedFormatChoice(id: "merged-raw", size: Self.large)))
        }
        #expect(await hardware.addedCaptures.isEmpty)
    }

    @Test func theStepsFailureIsThePhotos() async throws {
        let hardware = FakeAddedFormatHardware(cameras: Self.cameras, addedError: .captureFailed)
        let backend = Self.makeBackend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        let request = Self.request(lens, AddedFormatChoice(id: "merged-raw"))
        try await backend.startSession(request)
        await #expect(throws: CaptureError.captureFailed) { try await backend.capturePhoto(request) }
    }

    /// The camera's bracket call and the comparison shot cover the package's own formats only.
    @Test func anAddedFormatTakesNoBracketAndNoComparisonShot() async throws {
        let hardware = FakeAddedFormatHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        let request = Self.request(lens, AddedFormatChoice(id: "merged-raw"))
        try await backend.startSession(request)
        await #expect(throws: CaptureError.captureFailed) {
            try await backend.captureBracket(request, frames: [BracketFrame(iso: 100, exposureDuration: 0.01)])
        }
        await #expect(throws: CaptureError.captureFailed) { try await backend.captureComparison(request) }
        #expect(await hardware.camera.bracketFrames.isEmpty)
        #expect(await hardware.comparisonCount == 0)
        // In the package's own format both work on the same hardware.
        let own = Self.request(lens, nil)
        try await backend.startSession(own)
        _ = try await backend.captureBracket(own, frames: [BracketFrame(iso: 100, exposureDuration: 0.01)])
        _ = try await backend.captureComparison(own)
        #expect(await hardware.comparisonCount == 1)
    }
}
