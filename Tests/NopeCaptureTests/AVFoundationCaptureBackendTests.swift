import Foundation
@_spi(NopeInternals) import NopeCore
import Testing

@testable import NopeCapture

/// A fake camera that records configurations and returns scripted photos.
actor FakeHardware: CaptureHardware {
    nonisolated let events: AsyncStream<CaptureEvent>
    nonisolated let exposureReadings: AsyncStream<ExposureReading>
    nonisolated let readingContinuation: AsyncStream<ExposureReading>.Continuation
    nonisolated let previewSource: any CameraPreviewSource = SimulatedPreviewSource()
    nonisolated let continuation: AsyncStream<CaptureEvent>.Continuation
    let cameras: [CameraDeviceDescription]
    let virtualCameras: [VirtualCameraDescription]
    let configureError: CaptureError?
    let captureError: CaptureError?
    let pixelSample: [UInt8]?
    private(set) var configurations: [SessionConfiguration] = []
    private(set) var plans: [PhotoSettingsPlan] = []
    private(set) var metadataPlans: [MetadataPlan] = []
    private(set) var stopCount = 0
    private(set) var appliedControls: [DeviceControls] = []
    private(set) var readingSwitches: [Bool] = []
    private(set) var bracketFrames: [[BracketFrame]] = []
    var applyError: CaptureError?
    var bracketPhotoCount: Int?

    init(
        cameras: [CameraDeviceDescription], virtualCameras: [VirtualCameraDescription] = [],
        configureError: CaptureError? = nil, captureError: CaptureError? = nil, pixelSample: [UInt8]? = Array(0..<128)
    ) {
        self.cameras = cameras
        self.virtualCameras = virtualCameras
        self.pixelSample = pixelSample
        self.configureError = configureError
        self.captureError = captureError
        (events, continuation) = AsyncStream.makeStream(of: CaptureEvent.self)
        (exposureReadings, readingContinuation) = AsyncStream.makeStream(of: ExposureReading.self)
    }

    func setApplyError(_ error: CaptureError?) { applyError = error }

    var measuredWhiteBalance: MeasuredWhiteBalance?
    private(set) var measurementCount = 0

    func setMeasuredWhiteBalance(_ measured: MeasuredWhiteBalance?) { measuredWhiteBalance = measured }

    func measureWhiteBalance() async throws(CaptureError) -> MeasuredWhiteBalance {
        measurementCount += 1
        guard let measuredWhiteBalance else { throw .configurationFailed }
        return measuredWhiteBalance
    }
    func setBracketPhotoCount(_ count: Int?) { bracketPhotoCount = count }

    /// How many more questions are answered with "adjusting".
    var adjustingAnswers = 0
    private(set) var steadyQuestions = 0

    func setAdjustingAnswers(_ count: Int) { adjustingAnswers = count }

    func isAdjusting() async -> Bool {
        steadyQuestions += 1
        guard adjustingAnswers > 0 else { return false }
        adjustingAnswers -= 1
        return true
    }

    func apply(_ controls: DeviceControls) async throws(CaptureError) {
        appliedControls.append(controls)
        if let applyError { throw applyError }
    }

    func setReadingsEnabled(_ enabled: Bool) async { readingSwitches.append(enabled) }

    private(set) var focusPositions: [Double] = []

    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double {
        focusPositions.append(lensPosition)
        if let applyError { throw applyError }
        return lensPosition - 0.01
    }

    func captureBracket(_ plan: PhotoSettingsPlan, frames: [BracketFrame], metadata: MetadataPlan)
        async throws(CaptureError) -> [HardwarePhoto]
    {
        plans.append(plan)
        metadataPlans.append(metadata)
        bracketFrames.append(frames)
        if let captureError { throw captureError }
        return (0..<(bracketPhotoCount ?? frames.count)).map { index in
            HardwarePhoto(
                data: Data([UInt8(index)]), dimensions: PhotoDimensions(width: 4032, height: 3024),
                exposureDuration: frames[min(index, frames.count - 1)].exposureDuration,
                iso: frames[min(index, frames.count - 1)].iso, pixelSample: pixelSample, rawImageData: Data([7]), lensCorrections: Data([8]))
        }
    }

    func discoverCameras() async -> [CameraDeviceDescription] { cameras }
    func discoverVirtualCameras() async -> [VirtualCameraDescription] { virtualCameras }

    /// The photo output's answer for silent capture; `false` simulates a device where the system
    /// always plays the shutter sound (issue #128).
    private(set) var silentCaptureSupported = true
    func setSilentCaptureSupported(_ supported: Bool) { silentCaptureSupported = supported }
    func shutterSoundSuppressionSupported() async -> Bool { silentCaptureSupported }

    private(set) var torchRequests: [Double?] = []
    /// Whether a camera input is attached, as `SystemCaptureHardware`'s `currentInput`.
    private(set) var isInputAttached = false
    /// Whether the system allows the torch; `false` simulates a device too hot for it.
    private var torchAvailable = true
    /// Whether `configure(_:)` waits for `releaseConfigure()` before attaching the input.
    private var holdsConfigure = false
    /// The configure call waiting for `releaseConfigure()`, if any.
    private var heldConfigure: CheckedContinuation<Void, Never>?

    func setTorchAvailable(_ isAvailable: Bool) { torchAvailable = isAvailable }
    func holdConfigure() { holdsConfigure = true }
    var isConfigureHeld: Bool { heldConfigure != nil }
    func releaseConfigure() {
        holdsConfigure = false
        heldConfigure?.resume()
        heldConfigure = nil
    }

    /// Answers as `SystemCaptureHardware.switchTorch(level:)` does: without an attached input a
    /// request for the light is pending (issue #75).
    func setTorch(level: Double?) async -> TorchStatus {
        torchRequests.append(level)
        guard let level else { return .off }
        guard isInputAttached else { return .pending }
        return torchAvailable ? .on(level: level) : .unavailable
    }

    func configure(_ configuration: SessionConfiguration) async throws(CaptureError) {
        configurations.append(configuration)
        if holdsConfigure { await withCheckedContinuation { heldConfigure = $0 } }
        if let configureError { throw configureError }
        isInputAttached = true
    }

    func stop() async {
        stopCount += 1
        isInputAttached = false
    }

    func capture(_ plan: PhotoSettingsPlan, metadata: MetadataPlan) async throws(CaptureError) -> HardwarePhoto {
        plans.append(plan)
        metadataPlans.append(metadata)
        if let captureError { throw captureError }
        return HardwarePhoto(
            data: Data([0x49, 0x49]), dimensions: PhotoDimensions(width: 4032, height: 3024),
            exposureDuration: 1.0 / 30.0, iso: 400, pixelSample: pixelSample, rawImageData: Data([7]), lensCorrections: Data([8]))
    }
}

/// A fake permission source.
struct FakeAuthorization: CameraAuthorizing {
    let current: CameraPermission
    let afterRequest: CameraPermission
    func currentPermission() async -> CameraPermission { current }
    func requestPermission() async -> CameraPermission { afterRequest }
}

struct AVFoundationCaptureBackendTests {
    static let cameras = [camera("wide", .wideAngle), camera("tele", .telephoto, raw: [], hevc: true)]

    static func makeBackend(_ hardware: FakeHardware) -> AVFoundationCaptureBackend {
        AVFoundationCaptureBackend(
            hardware: hardware, authorization: FakeAuthorization(current: .notDetermined, afterRequest: .authorized), capture: TestConfiguration.capture)
    }

    static func lens(_ backend: AVFoundationCaptureBackend, _ id: String) async throws -> Lens {
        try #require(await backend.deviceCapabilities().lens(withID: id))
    }

    @Test func permissionComesFromTheAuthorization() async {
        let backend = Self.makeBackend(FakeHardware(cameras: []))
        #expect(await backend.currentPermission() == .notDetermined)
        #expect(await backend.requestPermission() == .authorized)
    }

    @Test func passesThroughEventsAndPreview() async {
        let hardware = FakeHardware(cameras: [])
        let backend = Self.makeBackend(hardware)
        #expect(backend.previewSource is SimulatedPreviewSource)
        hardware.continuation.yield(.heat(.fair))
        hardware.continuation.finish()
        var received: [CaptureEvent] = []
        for await event in backend.events { received.append(event) }
        #expect(received == [.heat(.fair)])
    }

    @Test func capabilitiesComeFromTheCatalog() async {
        let backend = Self.makeBackend(FakeHardware(cameras: Self.cameras))
        let capabilities = await backend.deviceCapabilities()
        #expect(capabilities.lenses.map(\.id) == ["wide", "tele"])
        #expect(capabilities.lens(withID: "tele")?.supportsBayerRAW == false)
    }

    @Test func lensNamesComeFromTheSystemsVirtualCameras() async throws {
        // iPhone 16 Pro Max: the field of view alone gives 0.6; the dual wide camera's
        // switch-over factor gives the system's name, 0.5.
        let cameras = [camera("wide", .wideAngle, fieldOfView: 74.6), camera("ultra", .ultraWide, fieldOfView: 106.2)]
        let named = Self.makeBackend(
            FakeHardware(cameras: cameras, virtualCameras: [virtualCamera(["ultra", "wide"], [2])]))
        #expect(try await Self.lens(named, "ultra").magnification == 0.5)
        let unnamed = Self.makeBackend(FakeHardware(cameras: cameras))
        #expect(try await Self.lens(unnamed, "ultra").magnification == 0.6)
    }

    @Test func hardwareWithoutVirtualCamerasReportsNone() async {
        // A hardware that doesn't list virtual cameras gets the protocol's default: none.
        #expect(await FakeLiveHardware().discoverVirtualCameras().isEmpty)
    }

    @Test func startConfiguresTheHardware() async throws {
        let hardware = FakeHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        let wide = try await Self.lens(backend, "wide")
        try await backend.startSession(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        #expect(await hardware.configurations == [CapturePolicy.sessionConfiguration(for: CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable), options: TestConfiguration.capture)])
    }

    @Test func startRejectsUnknownLensesAndInvalidFormats() async {
        let hardware = FakeHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        _ = await backend.deviceCapabilities()
        let unknown = Lens(id: "missing", kind: .wide, bayerRAWFormat: "bgg4")
        let invalid = Lens(id: "wide", kind: .wide, bayerRAWFormat: "invalid")
        for lens in [unknown, invalid] {
            await #expect(throws: CaptureError.configurationFailed) {
                try await backend.startSession(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable))
            }
        }
        #expect(await hardware.configurations.isEmpty)
    }

    @Test func startReportsHardwareFailure() async throws {
        let hardware = FakeHardware(cameras: Self.cameras, configureError: .configurationFailed)
        let backend = Self.makeBackend(hardware)
        let wide = try await Self.lens(backend, "wide")
        await #expect(throws: CaptureError.configurationFailed) {
            try await backend.startSession(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        }
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        }
    }

    @Test func captureReturnsThePhotoInMemory() async throws {
        let hardware = FakeHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        let tele = try await Self.lens(backend, "tele")
        var settings = MetadataSettings()
        settings.set(.location, isOn: true)
        let plan = MetadataPlan(settings: settings, appVersion: "0.2.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        let request = CaptureRequest(lens: tele, metadata: plan, preference: .bayerRAWWhereAvailable)
        try await backend.startSession(CaptureRequest(lens: tele, preference: .bayerRAWWhereAvailable))
        let photo = try await backend.capturePhoto(request)
        #expect(photo.data == Data([0x49, 0x49]))
        #expect(photo.rawImageData == Data([7]))
        #expect(photo.lensCorrections == Data([8]))
        #expect(await hardware.metadataPlans == [plan])
        #expect(photo.format == .processedFallback(.heif))
        #expect(photo.lensID == "tele")
        #expect(photo.dimensions == PhotoDimensions(width: 4032, height: 3024))
        #expect(photo.exposureDuration == 1.0 / 30.0)
        #expect(photo.iso == 400)
        // The plan names the camera it was made for, which the hardware checks (issue #96).
        #expect(await hardware.plans == [CapturePolicy.photoSettings(for: .processedFallback(.heif), options: TestConfiguration.capture)?.forCamera("tele")])
    }

    @Test func captureNeedsAMatchingRunningSession() async throws {
        let hardware = FakeHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        let wide = try await Self.lens(backend, "wide")
        let tele = try await Self.lens(backend, "tele")
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        }
        try await backend.startSession(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: tele, preference: .bayerRAWWhereAvailable))
        }
        await backend.stopSession()
        #expect(await hardware.stopCount == 1)
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        }
        #expect(await hardware.plans.isEmpty)
    }

    /// A photo is taken only when its request asks for the photo size the session was started
    /// with; a request that differs fails rather than reconfiguring the camera between the
    /// viewfinder and the photo. `CameraModel` builds every request with the started size.
    @Test func captureNeedsTheSessionsPhotoSize() async throws {
        let hardware = FakeHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        let tele = try await Self.lens(backend, "tele")
        let large = try #require(tele.photoSizeChoices.last)
        #expect(large != tele.defaultPhotoSize)
        try await backend.startSession(CaptureRequest(lens: tele, photoSize: large, preference: .bayerRAWWhereAvailable))
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: tele, preference: .bayerRAWWhereAvailable))
        }
        await #expect(throws: CaptureError.notRunning) {
            try await backend.captureBracket(CaptureRequest(lens: tele, preference: .bayerRAWWhereAvailable), frames: [BracketFrame(iso: 100, exposureDuration: 0.01)])
        }
        #expect(await hardware.plans.isEmpty)
        _ = try await backend.capturePhoto(CaptureRequest(lens: tele, photoSize: large, preference: .bayerRAWWhereAvailable))
        #expect(await hardware.plans.count == 1)
        #expect(await hardware.configurations.map(\.maxPhotoDimensions) == [large])
    }

    @Test func captureReportsHardwareFailure() async throws {
        let hardware = FakeHardware(cameras: Self.cameras, captureError: .captureFailed)
        let backend = Self.makeBackend(hardware)
        let wide = try await Self.lens(backend, "wide")
        try await backend.startSession(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        await #expect(throws: CaptureError.captureFailed) {
            try await backend.capturePhoto(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        }
    }

    @Test func blankPhotoIsRejected() async throws {
        let hardware = FakeHardware(cameras: Self.cameras, pixelSample: Array(repeating: 0, count: 128))
        let backend = Self.makeBackend(hardware)
        let wide = try await Self.lens(backend, "wide")
        try await backend.startSession(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        await #expect(throws: CaptureError.blankPicture) {
            try await backend.capturePhoto(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        }
    }

    @Test func photoWithoutAPixelBufferIsKept() async throws {
        let hardware = FakeHardware(cameras: Self.cameras, pixelSample: nil)
        let backend = Self.makeBackend(hardware)
        let tele = try await Self.lens(backend, "tele")
        try await backend.startSession(CaptureRequest(lens: tele, preference: .bayerRAWWhereAvailable))
        let photo = try await backend.capturePhoto(CaptureRequest(lens: tele, preference: .bayerRAWWhereAvailable))
        #expect(photo.lensID == "tele")
    }

    @Test func explicitProcessedFormatOnARAWLensIsConfigured() async throws {
        let hardware = FakeHardware(cameras: Self.cameras)
        let backend = Self.makeBackend(hardware)
        let wide = try await Self.lens(backend, "wide")
        let request = CaptureRequest(lens: wide, format: .processedFallback(.heif))
        try await backend.startSession(request)
        let photo = try await backend.capturePhoto(request)
        #expect(photo.format == .processedFallback(.heif))
        #expect(await hardware.plans == [CapturePolicy.photoSettings(for: .processedFallback(.heif), options: TestConfiguration.capture)?.forCamera("wide")])
        await #expect(throws: CaptureError.notRunning) {
            try await backend.capturePhoto(CaptureRequest(lens: wide, preference: .bayerRAWWhereAvailable))
        }
    }
}

struct PictureCheckTests {
    @Test func offsetsSpreadOverTheWholeBuffer() {
        let offsets = PictureCheck.sampleOffsets(byteCount: 6400)
        #expect(offsets.count == 2 * PictureCheck.samplePlaces)
        #expect(offsets.first == 0)
        #expect(offsets[1] == 1)
        #expect(offsets.last == 6301)
        #expect(offsets == offsets.sorted())
        #expect(Set(offsets).count == offsets.count)
    }

    @Test func offsetsStayInsideSmallBuffers() {
        #expect(PictureCheck.sampleOffsets(byteCount: 0).isEmpty)
        #expect(PictureCheck.sampleOffsets(byteCount: -4).isEmpty)
        #expect(PictureCheck.sampleOffsets(byteCount: 1) == [0])
        #expect(PictureCheck.sampleOffsets(byteCount: 3) == [0, 1, 2])
        #expect(PictureCheck.sampleOffsets(byteCount: 100).allSatisfy { $0 < 100 })
    }

    @Test func constantFillsAreBlank() {
        #expect(PictureCheck.isBlank(Array(repeating: 0, count: 128)))
        #expect(PictureCheck.isBlank(Array(repeating: 0x10, count: PictureCheck.minimumSampleCount)))
    }

    @Test func noiseIsAPicture() {
        var almostZero = [UInt8](repeating: 0, count: 128)
        almostZero[77] = 1
        #expect(!PictureCheck.isBlank(almostZero))
        #expect(!PictureCheck.isBlank(Array(0..<128)))
    }

    @Test func unknownOrTooSmallIsAPicture() {
        #expect(!PictureCheck.isBlank(nil))
        #expect(!PictureCheck.isBlank([]))
        #expect(!PictureCheck.isBlank(Array(repeating: 0, count: PictureCheck.minimumSampleCount - 1)))
    }
}

struct ManualCaptureBackendTests {
    static let manualCamera = CameraDeviceDescription(
        uniqueID: "wide", deviceType: .wideAngle, position: .back, isVirtual: false,
        rawPixelFormats: [.init(code: 0x6267_6734, isBayer: true)], supportsHEVC: true, isoRange: 50...6400,
        exposureDurationRange: 0.0001...1, aperture: .fixed(1.8), maxBracketedPhotoCount: 3,
        photoDimensions: [PhotoDimensions(width: 4032, height: 3024)], fieldOfViewDegrees: 70)

    static let frames = [
        BracketFrame(iso: 100, exposureDuration: 0.005), BracketFrame(iso: 100, exposureDuration: 0.01),
        BracketFrame(iso: 100, exposureDuration: 0.02),
    ]

    func started(_ hardware: FakeHardware) async throws -> (AVFoundationCaptureBackend, CaptureRequest) {
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        let lens = try await AVFoundationCaptureBackendTests.lens(backend, "wide")
        let request = CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable)
        try await backend.startSession(request)
        return (backend, request)
    }

    @Test func controlsNeedARunningSession() async throws {
        let hardware = FakeHardware(cameras: [Self.manualCamera])
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        await #expect(throws: CaptureError.notRunning) { try await backend.applyControls(.automatic) }
        let (running, _) = try await started(hardware)
        try await running.applyControls(.automatic)
        #expect(await hardware.appliedControls == [.automatic])
        await hardware.setApplyError(.configurationFailed)
        await #expect(throws: CaptureError.configurationFailed) { try await running.applyControls(.automatic) }
    }

    @Test func focusForABracketNeedsARunningSessionAndReportsTheLensPosition() async throws {
        let hardware = FakeHardware(cameras: [Self.manualCamera])
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        await #expect(throws: CaptureError.notRunning) { _ = try await backend.setFocus(lensPosition: 0.5) }
        let (running, _) = try await started(hardware)
        let reported = try await running.setFocus(lensPosition: 0.5)
        #expect(abs(reported - 0.49) < 1e-9)
        #expect(await hardware.focusPositions == [0.5])
        await hardware.setApplyError(.configurationFailed)
        await #expect(throws: CaptureError.configurationFailed) { _ = try await running.setFocus(lensPosition: 0.2) }
    }

    @Test func aWhiteBalanceMeasurementNeedsARunningSessionAndPassesThrough() async throws {
        let hardware = FakeHardware(cameras: [Self.manualCamera])
        let measured = MeasuredWhiteBalance(temperature: 3100, tint: 8, isAtCameraLimit: true)
        await hardware.setMeasuredWhiteBalance(measured)
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        await #expect(throws: CaptureError.notRunning) { _ = try await backend.measureWhiteBalance() }
        #expect(await hardware.measurementCount == 0)
        let (running, _) = try await started(hardware)
        #expect(try await running.measureWhiteBalance() == measured)
        #expect(await hardware.appliedControls.isEmpty, "measuring sets nothing")
        await hardware.setMeasuredWhiteBalance(nil)
        await #expect(throws: CaptureError.configurationFailed) { _ = try await running.measureWhiteBalance() }
        // A hardware without its own measurement gets the protocol's default: none.
        await #expect(throws: CaptureError.configurationFailed) { _ = try await FakeLiveHardware().measureWhiteBalance() }
    }

    @Test func waitingForASteadyCameraEnds() async throws {
        let hardware = FakeHardware(cameras: [Self.manualCamera])
        await AVFoundationCaptureBackendTests.makeBackend(hardware).waitUntilSteady(atMost: .seconds(1))
        #expect(await hardware.steadyQuestions == 0, "no camera runs")
        let (backend, _) = try await started(hardware)
        await backend.waitUntilSteady(atMost: .seconds(1))
        #expect(await hardware.steadyQuestions == 1, "it was steady")
        await hardware.setAdjustingAnswers(2)
        await backend.waitUntilSteady(atMost: .seconds(1))
        #expect(await hardware.steadyQuestions == 4, "asked until it is")
        await hardware.setAdjustingAnswers(100)
        await backend.waitUntilSteady(atMost: AVFoundationCaptureBackend.steadyCheckInterval * 3)
        #expect(await hardware.steadyQuestions == 7, "the longest wait")
        await backend.waitUntilSteady(atMost: .zero)
        #expect(await hardware.steadyQuestions == 7, "no wait")
        #expect(await hardware.appliedControls.isEmpty, "waiting sets nothing")
        // A hardware that doesn't say gets the protocol's default.
        #expect(await FakeLiveHardware().isAdjusting() == false)
    }

    @Test func readingsPassThrough() async {
        let hardware = FakeHardware(cameras: [])
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        await backend.setExposureReadingsEnabled(true)
        #expect(await hardware.readingSwitches == [true])
        let reading = ExposureReading(
            iso: 100, exposureDuration: 0.01, exposureOffset: 0, lensPosition: 0.5, aperture: 1.8, whiteBalance: nil)
        hardware.readingContinuation.yield(reading)
        hardware.readingContinuation.finish()
        var received: [ExposureReading] = []
        for await value in backend.exposureReadings { received.append(value) }
        #expect(received == [reading])
    }

    @Test func bracketReturnsOnePhotoPerFrame() async throws {
        let hardware = FakeHardware(cameras: [Self.manualCamera])
        let (backend, request) = try await started(hardware)
        let photos = try await backend.captureBracket(request, frames: Self.frames)
        #expect(photos.map(\.exposureDuration) == [0.005, 0.01, 0.02])
        #expect(photos.allSatisfy { $0.lensID == "wide" && $0.format == request.format })
        #expect(photos.allSatisfy { $0.rawImageData == Data([7]) })
        #expect(photos.allSatisfy { $0.lensCorrections == Data([8]) })
        #expect(await hardware.metadataPlans == [request.metadata])
        #expect(await hardware.bracketFrames == [Self.frames])
    }

    @Test func bracketChecksTheSessionAndFrameCount() async throws {
        let hardware = FakeHardware(cameras: [Self.manualCamera])
        let backend = AVFoundationCaptureBackendTests.makeBackend(hardware)
        let lens = try await AVFoundationCaptureBackendTests.lens(backend, "wide")
        await #expect(throws: CaptureError.notRunning) {
            try await backend.captureBracket(CaptureRequest(lens: lens, preference: .bayerRAWWhereAvailable), frames: Self.frames)
        }
        let (running, request) = try await started(hardware)
        let other = CaptureRequest(lens: lens, format: .processedFallback(.heif))
        await #expect(throws: CaptureError.notRunning) { try await running.captureBracket(other, frames: Self.frames) }
        await #expect(throws: CaptureError.captureFailed) { try await running.captureBracket(request, frames: []) }
        await #expect(throws: CaptureError.captureFailed) {
            try await running.captureBracket(request, frames: Self.frames + Self.frames)
        }
        await hardware.setBracketPhotoCount(2)
        await #expect(throws: CaptureError.captureFailed) { try await running.captureBracket(request, frames: Self.frames) }
    }

    @Test func blankOrFailedBracketsAreDropped() async throws {
        let blank = FakeHardware(cameras: [Self.manualCamera], pixelSample: Array(repeating: 0, count: 128))
        let (backend, request) = try await started(blank)
        await #expect(throws: CaptureError.blankPicture) { try await backend.captureBracket(request, frames: Self.frames) }
        let failing = FakeHardware(cameras: [Self.manualCamera], captureError: .captureFailed)
        let (failingBackend, failingRequest) = try await started(failing)
        await #expect(throws: CaptureError.captureFailed) {
            try await failingBackend.captureBracket(failingRequest, frames: Self.frames)
        }
    }
}

