import AVFoundation
import NopeCore
import os

// Hardware adapter: every call here needs a camera, so this file is listed in
// scripts/coverage-exclusions.txt and verified on a device (docs/TESTING.md, "On-device checks").
// Decisions are made in tested files: LensCatalog (which cameras), CapturePolicy (which
// switches, and whether a delivered photo is one unprocessed Bayer frame), PhotoSettingsFactory
// (which photo settings), CaptureReadiness (when to capture) and PreviewFrameRate (the
// viewfinder's rate).

extension AVFoundationCaptureBackend {
    /// Creates the backend for the device's cameras, with the system permission prompt.
    ///
    /// - Parameters:
    ///   - brand: The app's brand; its `NopeBrand.logSubsystem` names the capture's logs,
    ///     signposts and queues.
    ///   - capture: The app's capture options, the same value as its
    ///     `NopeConfiguration.capture` (decision 211). Required: the package has no default.
    ///   - makeRenderer: Makes the renderer of a look, which every frame of a video with one goes
    ///     through while it is recorded (`NopeDevelop`'s `MovieLookRenderer`), or `nil`, the default,
    ///     in an app that applies none: a recording with a look then doesn't start.
    public init(brand: NopeBrand, capture: CaptureOptions, makeRenderer: (@Sendable (CopyLook) -> MovieFrameRenderer)? = nil) {
        self.init(
            hardware: SystemCaptureHardware(brand: brand, makeRenderer: makeRenderer), authorization: SystemCameraAuthorization(), capture: capture)
    }

    /// Creates the backend for the device's cameras in an app that adds photo formats of its own
    /// (`AddedPhotoFormat`), with the system permission prompt.
    ///
    /// Stability: stable since 1.3.
    ///
    /// The backend is the same as ``init(brand:capture:makeRenderer:)`` makes, and takes the
    /// package's own formats the same way. In addition each lens lists the formats the step
    /// offers with its camera (`Lens.addedFormats`), and a photo the app chose one of them for
    /// (`CameraIntent.setAddedFormat`) is taken with the step.
    ///
    /// - Parameters:
    ///   - brand: The app's brand; its `NopeBrand.logSubsystem` names the capture's logs,
    ///     signposts and queues.
    ///   - capture: The app's capture options, the same value as its
    ///     `NopeConfiguration.capture` (decision 211).
    ///   - addedFormats: The app's capture step for the formats it adds.
    ///   - makeRenderer: Makes the renderer of a look, or `nil`, the default, as in
    ///     ``init(brand:capture:makeRenderer:)``.
    public init(
        brand: NopeBrand, capture: CaptureOptions, addedFormats: any AddedPhotoCapturing,
        makeRenderer: (@Sendable (CopyLook) -> MovieFrameRenderer)? = nil
    ) {
        self.init(
            hardware: SystemCaptureHardware(brand: brand, makeRenderer: makeRenderer, addedFormats: addedFormats),
            authorization: SystemCameraAuthorization(), capture: capture)
    }
}

/// The AVFoundation implementation of ``CaptureHardware``: one `AVCaptureSession` with one
/// camera input and one photo output, configured on a private serial queue.
///
/// It owns the app's only capture session: lens switches replace the camera input inside one
/// configuration transaction on the same session, and ``stop()`` tears the session down in a
/// fixed order before anything else may configure it (docs/TESTING.md, "Black frames": after
/// the earlier Debug tag check built its own session per lens, the camera service delivered
/// blank frames to every app session until the phone was restarted).
///
/// Setup order: the `.photo` preset, camera input and photo output are committed first, so
/// the camera's active format is the photo format; then the output's processing switches and
/// an explicit `maxPhotoDimensions` from that format are committed before `startRunning()`, as
/// `AVCapturePhotoOutput.h` recommends for settings that reconfigure the pipeline; then the
/// photo settings are prepared (`setPreparedPhotoSettingsArray`), because RAW captures need
/// extra buffers; and each capture waits for `captureReadiness` to be `.ready`.
///
/// `@unchecked Sendable`: every mutable property and every session call is confined to
/// `queue`.
final class SystemCaptureHardware: CaptureHardware, @unchecked Sendable {
    /// The physical camera types the app uses, with the iPhone Duo front camera types from iOS
    /// 27.1 on, where they exist (``CameraDeviceDescription/DeviceType/discoveryTypes(includesDuoTypes:)``).
    /// Virtual multi-camera devices are never used.
    private static var physicalDeviceTypes: [AVCaptureDevice.DeviceType] {
        if #available(iOS 27.1, *) {
            return CameraDeviceDescription.DeviceType.discoveryTypes(includesDuoTypes: true)
        }
        return CameraDeviceDescription.DeviceType.discoveryTypes(includesDuoTypes: false)
    }

    /// The longest wait for the photo output to become ready, in seconds. A tool setting: the
    /// output accepts requests when not ready, just more slowly.
    private static let readinessTimeoutSeconds = 2.0

    /// How often to check readiness, in seconds.
    private static let readinessPollSeconds = 0.02

    /// The longest wait for `setPreparedPhotoSettingsArray` to finish, in seconds. Preparing is
    /// optional (`AVCapturePhotoOutput.h`), so configuration continues after it.
    private static let prepareTimeoutSeconds = 5.0

    /// Interruptions, heat changes and runtime errors.
    let events: AsyncStream<CaptureEvent>

    /// The session, for the app's preview layer.
    let previewSource: any CameraPreviewSource

    /// The same preview source, typed, for its rotation.
    private let preview: CaptureSessionPreviewSource

    /// The live view: the low-rate frame analysis and the live readout (``SystemLiveView``).
    let live: SystemLiveView

    /// The movie output, the microphone and the video formats (``SystemVideo``).
    private let video: SystemVideo

    /// The capture button's pickers (``SystemCaptureControls``).
    let buttonControls: SystemCaptureControls

    /// Feeds ``events``.
    private let continuation: AsyncStream<CaptureEvent>.Continuation

    /// What the camera is using now, while readings are on.
    let exposureReadings: AsyncStream<ExposureReading>

    /// Feeds ``exposureReadings``.
    private let readingsContinuation: AsyncStream<ExposureReading>.Continuation

    /// Whether readings are on. Queue-confined.
    private var readingsEnabled = false

    /// The key-value observations of the attached camera while readings are on. Queue-confined.
    private var readingObservations: [NSKeyValueObservation] = []

    /// Limits readings to four a second. Touched from key-value observation callbacks, which
    /// may arrive on any thread, so it is locked.
    private let throttle = OSAllocatedUnfairLock(initialState: ReadingThrottle())

    /// The capture session.
    private let session = AVCaptureSession()

    /// The photo output.
    private let photoOutput = AVCapturePhotoOutput()

    /// The serial queue every session call runs on, because `startRunning()` blocks. Labelled
    /// `<subsystem>.capture`.
    private let queue: DispatchQueue

    /// The current camera input. Queue-confined.
    private var currentInput: AVCaptureDeviceInput?

    /// The photo output's `maxPhotoDimensions` as last applied. Queue-confined.
    private var appliedMaxDimensions: PhotoDimensions?

    /// Delegates of captures in progress, keyed by settings `uniqueID`; the photo output keeps
    /// only a weak reference to its delegate. Queue-confined.
    private var captureDelegates: [Int64: any AVCapturePhotoCaptureDelegate] = [:]

    /// Photo requests held until the request in flight ends, where a RAW request may not overlap
    /// another (``CapturePolicy/mayStartCapture(inFlight:responsiveCaptureOn:plan:)``). Queue-confined.
    private var heldCaptures = HeldCaptures()

    /// Notification observer tokens, removed on deinit.
    private var observers: [any NSObjectProtocol] = []

    /// Observes `isTorchAvailable` of the camera whose torch is on, or `nil` while the light is
    /// off. Queue-confined.
    private var torchObservation: NSKeyValueObservation?

    /// Logs failures without values (AGENTS.md, "Logs mark every value private").
    private let logger: Logger

    /// Marks each stage of a capture for Instruments' Points of Interest (docs/TESTING.md,
    /// "Capture timing"; plan 3.56 and device checks 28 and 39). Privacy: a signpost records only
    /// a stage's name and time, and whether zero shutter lag was on, under the app's subsystem, on
    /// the device; no photo data, metadata or setting value. Nothing leaves the device unless the
    /// person records it with Instruments.
    private let signposter: OSSignposter

    /// The cameras whose zero shutter lag is off for as long as the app runs (design 37.4,
    /// rule 3). Queue-confined.
    private var zeroShutterLagRefusals = ZeroShutterLagRefusals()

    /// The switches of the session as configured, which a comparison shot puts back after its one
    /// processed photo; `nil` with no camera attached. Queue-confined.
    private var sessionSwitches: ProcessingSwitches?

    /// Whether automatic white balance is measured once and held, for ProRes RAW. Queue-confined.
    private var whiteBalanceHold = WhiteBalanceHold()

    /// The controls the attached camera has, or `nil` since it was configured. Queue-confined.
    private var appliedControls: DeviceControls?

    /// The viewfinder rate the model asked for (``setPreviewRate(_:)``). Queue-confined.
    private var requestedPreviewRate: PreviewRate = .full

    /// The viewfinder rate applied to the attached camera. Queue-confined.
    private var appliedPreviewRate: PreviewRate = .full

    /// The attached camera's default shortest frame duration, in seconds, read while the full rate
    /// is applied; `nil` when the camera reported none. Queue-confined.
    private var defaultMinFrameDuration: Double?

    /// Observes whether the attached camera is adjusting exposure or focus, while the lower rate is
    /// asked for. Queue-confined.
    private var adjustingObservations: [NSKeyValueObservation] = []

    /// The app's capture step for the photo formats it adds (``AddedPhotoCapturing``), or `nil`
    /// in an app that adds none. Called only on `queue`.
    private let addedCapture: (any AddedPhotoCapturing)?

    /// Creates the hardware adapter and starts observing interruptions, runtime errors and the
    /// thermal state.
    ///
    /// - Parameters:
    ///   - brand: The app's brand: the subsystem of the logs and signposts, and the prefix of the
    ///     queues' labels.
    ///   - makeRenderer: Makes the renderer of a look, or `nil` in an app that applies none.
    ///   - addedFormats: The app's capture step for the photo formats it adds, or `nil`, the
    ///     default, in an app that adds none.
    init(
        brand: NopeBrand, makeRenderer: (@Sendable (CopyLook) -> MovieFrameRenderer)?,
        addedFormats: (any AddedPhotoCapturing)? = nil
    ) {
        addedCapture = addedFormats
        queue = DispatchQueue(label: brand.label("capture"))
        logger = Logger(subsystem: brand.logSubsystem, category: "Capture")
        signposter = OSSignposter(subsystem: brand.logSubsystem, category: .pointsOfInterest)
        (events, continuation) = AsyncStream.makeStream(of: CaptureEvent.self)
        (exposureReadings, readingsContinuation) = AsyncStream.makeStream(of: ExposureReading.self)
        preview = CaptureSessionPreviewSource(session: session)
        previewSource = preview
        live = SystemLiveView(
            session: session, photoOutput: photoOutput, queue: queue, rotation: preview.rotation,
            analysisQueueLabel: brand.label("live-analysis"), frameFeed: preview.frameFeed)
        video = SystemVideo(
            session: session, queue: queue, rotation: preview.rotation, continuation: continuation,
            soundQueueLabel: brand.label("sound"), framesQueueLabel: brand.label("frames"), makeRenderer: makeRenderer,
            logger: logger)
        buttonControls = SystemCaptureControls(session: session, queue: queue)
        observeNotifications()
        continuation.yield(.heat(HeatLevel(ProcessInfo.processInfo.thermalState)))
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
        readingObservations.forEach { $0.invalidate() }
        adjustingObservations.forEach { $0.invalidate() }
        torchObservation?.invalidate()
        continuation.finish()
        readingsContinuation.finish()
    }

    // MARK: - CaptureHardware

    /// Lists the physical cameras, attaching each one to read its photo format and RAW formats.
    func discoverCameras() async -> [CameraDeviceDescription] {
        await perform {
            AVCaptureDevice.DiscoverySession(
                deviceTypes: Self.physicalDeviceTypes, mediaType: .video, position: .unspecified
            ).devices.compactMap(self.describe)
        }
    }

    /// Lists the rear virtual cameras (triple, dual wide, dual) and reads, for each, its
    /// constituents' `uniqueID`s and `virtualDeviceSwitchOverVideoZoomFactors`. Only these values
    /// are read: a virtual device is never attached to the session, opened or captured with,
    /// because it can fuse frames (AGENTS.md, "Honesty").
    func discoverVirtualCameras() async -> [VirtualCameraDescription] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera], mediaType: .video,
            position: .back
        ).devices.map { device in
            VirtualCameraDescription(
                constituentIDs: device.constituentDevices.map(\.uniqueID),
                switchOverZoomFactors: device.virtualDeviceSwitchOverVideoZoomFactors.map(\.doubleValue))
        }
    }

    /// Whether the photo output lets the app take a photo without the shutter sound
    /// (`AVCapturePhotoOutput.isShutterSoundSuppressionSupported`, issue #128), read on `queue`.
    /// Apple's header says it "returns NO in jurisdictions where shutter sound production cannot
    /// be disabled"; it doesn't say whether the output must be in a session first, so call it
    /// after ``discoverCameras()``, which attaches the output. `NopeCore` publishes it as
    /// `DeviceCapabilities.allowsSilentCapture`.
    ///
    /// - Returns: The output's answer.
    func shutterSoundSuppressionSupported() async -> Bool {
        await perform { self.photoOutput.isShutterSoundSuppressionSupported }
    }

    /// Configures, starts and prepares the session for one camera.
    func configure(_ configuration: SessionConfiguration) async throws(CaptureError) {
        let result: Result<Void, CaptureError> = await withCheckedContinuation { continuation in
            queue.async {
                // Before the session is set up, so no frame is cropped by it (AGENTS.md, rule 3).
                AVCaptureDevice.turnCenterStageOff()
                do throws(CaptureError) {
                    try self.apply(configuration)
                } catch {
                    continuation.resume(returning: .failure(error))
                    return
                }
                self.prepare(configuration.photoSettings) { continuation.resume(returning: .success(())) }
            }
        }
        try result.get()
    }

    /// Stops the session and tears it down, strictly in order, on `queue`.
    ///
    /// 1. `stopRunning()`, which "is synchronous and blocks until the receiver has completely
    ///    stopped running" (`AVCaptureSession.h`), so nothing below overlaps a running session.
    /// 2. The camera input and the photo output are removed in one configuration transaction.
    ///
    /// The method returns only after both steps, because the caller awaits `perform`. The next
    /// ``configure(_:)`` re-adds the input and output with the full setup order. This is the
    /// only way a session is taken down: the app never creates a second session, and never
    /// starts one while another is still stopping (docs/TESTING.md, "Black frames").
    func stop() async {
        await perform { self.tearDown() }
    }

    /// Waits until the output is ready, then takes one photo.
    func capture(_ plan: PhotoSettingsPlan, metadata: MetadataPlan) async throws(CaptureError) -> HardwarePhoto {
        try await waitUntilReady()
        let result: Result<HardwarePhoto, CaptureError> = await withCheckedContinuation { continuation in
            queue.async { self.startCapture(plan, metadata: metadata) { continuation.resume(returning: $0) } }
        }
        return try result.get()
    }

    /// Sets exposure, focus, white balance and metering on the attached camera, on `queue`.
    func apply(_ controls: DeviceControls) async throws(CaptureError) {
        let result: Result<Void, CaptureError> = await perform { self.applyControls(controls) }
        try result.get()
    }

    /// Locks focus at a lens position on `queue` and waits for the system's handler, which runs
    /// when the position has been applied (AVCaptureDevice.h,
    /// `setFocusModeLocked(lensPosition:completionHandler:)`); then reads `lensPosition` back on
    /// `queue`. Guarded by `isLockingFocusWithCustomLensPositionSupported`.
    func setFocus(lensPosition: Double) async throws(CaptureError) -> Double {
        let result: Result<Double, CaptureError> = await withCheckedContinuation { continuation in
            queue.async {
                guard let device = self.currentInput?.device else {
                    continuation.resume(returning: .failure(.notRunning))
                    return
                }
                guard device.isLockingFocusWithCustomLensPositionSupported, (try? device.lockForConfiguration()) != nil
                else {
                    continuation.resume(returning: .failure(.configurationFailed))
                    return
                }
                device.setFocusModeLocked(lensPosition: Float(min(max(lensPosition, 0), 1))) { _ in
                    // The handler runs on an arbitrary queue; the device is read on `queue`.
                    self.queue.async {
                        let reported = self.currentInput?.device.lensPosition ?? Float(lensPosition)
                        continuation.resume(returning: .success(Double(reported)))
                    }
                }
                device.unlockForConfiguration()
            }
        }
        return try result.get()
    }

    /// Reads `grayWorldDeviceWhiteBalanceGains` once, on `queue`, and converts it with the camera's
    /// own `temperatureAndTintValues(for:)`.
    ///
    /// Apple documents the gains as those for a neutral white point, assuming a neutral subject, for
    /// example a gray card, that fills the center 50% of the frame, and names
    /// `setWhiteBalanceModeLocked(with:completionHandler:)` to apply them; they can be read in any
    /// white balance mode (developer.apple.com/documentation/avfoundation/avcapturedevice/
    /// grayworlddevicewhitebalancegains). The gains are read once and that reading is the one
    /// converted, because the camera's values change between two reads. Guarded by
    /// `isLockingWhiteBalanceWithCustomDeviceGainsSupported`, as setting the result is.
    func measureWhiteBalance() async throws(CaptureError) -> MeasuredWhiteBalance {
        let result: Result<MeasuredWhiteBalance, CaptureError> = await perform {
            guard let device = self.currentInput?.device else { return .failure(.notRunning) }
            guard device.isLockingWhiteBalanceWithCustomDeviceGainsSupported else { return .failure(.configurationFailed) }
            let neutral = device.grayWorldDeviceWhiteBalanceGains
            let gains = WhiteBalanceGains(
                red: Double(neutral.redGain), green: Double(neutral.greenGain), blue: Double(neutral.blueGain))
            let measured = gains.measurement(maximum: Double(device.maxWhiteBalanceGain)) { accepted in
                let values = device.temperatureAndTintValues(
                    for: AVCaptureDevice.WhiteBalanceGains(
                        redGain: Float(accepted.red), greenGain: Float(accepted.green), blueGain: Float(accepted.blue)))
                return WhiteBalance(temperature: Double(values.temperature), tint: Double(values.tint))
            }
            return measured.map { .success($0) } ?? .failure(.configurationFailed)
        }
        return try result.get()
    }

    /// Reads whether the camera is adjusting exposure or white balance, on `queue`.
    func isAdjusting() async -> Bool {
        await perform {
            self.currentInput.map { $0.device.isAdjustingExposure || $0.device.isAdjustingWhiteBalance } ?? false
        }
    }

    /// Starts or stops the readings, on `queue`.
    func setReadingsEnabled(_ enabled: Bool) async {
        await perform {
            self.readingsEnabled = enabled
            self.observeReadings()
        }
    }

    /// Waits until the output is ready, then takes a manual exposure bracket.
    func captureBracket(
        _ plan: PhotoSettingsPlan, frames: [BracketFrame], metadata: MetadataPlan
    ) async throws(CaptureError)
        -> [HardwarePhoto]
    {
        try await waitUntilReady()
        let result: Result<[HardwarePhoto], CaptureError> = await withCheckedContinuation { continuation in
            queue.async {
                guard
                    let device = CapturePolicy.cameraToCapture(
                        self.currentInput?.device, id: \.uniqueID, isRunning: self.session.isRunning, plan: plan)
                else {
                    continuation.resume(returning: .failure(.notRunning))
                    return
                }
                let settings = PhotoSettingsFactory.makeBracketSettings(
                    for: plan, frames: frames, maxPhotoDimensions: self.appliedMaxDimensions,
                    shutterSoundSuppressionSupported: self.photoOutput.isShutterSoundSuppressionSupported,
                    lensStabilizationSupported: self.photoOutput.isLensStabilizationDuringBracketedCaptureSupported)
                self.startCapture(
                    settings, device: device, plan: plan, bracketFrameCount: frames.count, metadata: metadata
                ) {
                    continuation.resume(returning: $0)
                }
            }
        }
        return try result.get()
    }

    /// Turns the attached camera's torch on at a level, or off, on `queue`.
    func setTorch(level: Double?) async -> TorchStatus {
        await perform { self.switchTorch(level: level) }
    }

    /// Waits until the photo output is ready for a request (``CaptureReadiness``), inside a
    /// "Capture readiness" signpost interval.
    ///
    /// With responsive capture on, this is what lets the next request start while the previous
    /// photo is still processed: Apple: "Capturing only when the output is ready limits the
    /// number of requests inflight to minimize shutter lag while maintaining the fastest shot to
    /// shot time" (`AVCapturePhotoOutput.captureReadiness`).
    ///
    /// - Throws: `CaptureError.notRunning` as soon as the session isn't running.
    private func waitUntilReady() async throws(CaptureError) {
        let state = signposter.beginInterval("Capture readiness")
        defer { signposter.endInterval("Capture readiness", state) }
        _ = try await CaptureReadiness.waitUntilReady(
            timeout: Self.readinessTimeoutSeconds, interval: Self.readinessPollSeconds
        ) {
            await self.perform { CaptureReadiness(self.photoOutput.captureReadiness) }
        }
    }

    // MARK: - Queue-confined work

    /// Switches the attached camera's torch. Call only on `queue`.
    ///
    /// A level the device can't give right now (it is too hot) fails with
    /// `AVErrorTorchLevelUnavailable` (`AVCaptureDevice.h`, `setTorchModeOn(level:)`); the light
    /// is then left off and reported unavailable, rather than silently brighter or dimmer.
    ///
    /// Without an attached camera that has a torch (during discovery, which attaches each
    /// camera in turn, or between a teardown and the next attach), a request for the light
    /// can't be applied yet: it is answered `.pending`, not `.off`, and `LightModel` applies it
    /// after the start (issue #75).
    ///
    /// - Parameter level: The brightness, from just above 0 to 1, or `nil` for off.
    /// - Returns: The light's state afterwards.
    private func switchTorch(level: Double?) -> TorchStatus {
        guard let device = currentInput?.device, device.hasTorch else { return level == nil ? .off : .pending }
        guard let level else {
            turnTorchOff(device)
            return .off
        }
        guard device.isTorchAvailable, device.isTorchModeSupported(.on) else { return .unavailable }
        do {
            try device.lockForConfiguration()
        } catch {
            logger.error("Capture: the camera could not be locked for the torch")
            return .unavailable
        }
        defer { device.unlockForConfiguration() }
        do {
            try device.setTorchModeOn(level: Float(LightModel.clampedTorchLevel(level)))
        } catch {
            logger.error("Capture: the torch level was not available")
            device.torchMode = .off
            return .unavailable
        }
        observeTorchAvailability(of: device)
        return .on(level: LightModel.clampedTorchLevel(level))
    }

    /// Turns a camera's torch off, if it is on, and stops observing its availability. Called
    /// before the camera leaves the session, so the light never stays on without a session
    /// (AGENTS.md, "Battery"). Call only on `queue`.
    ///
    /// - Parameter device: The camera.
    private func turnTorchOff(_ device: AVCaptureDevice) {
        torchObservation?.invalidate()
        torchObservation = nil
        guard device.hasTorch, device.torchMode != .off, (try? device.lockForConfiguration()) != nil else { return }
        device.torchMode = .off
        device.unlockForConfiguration()
    }

    /// Reports `CaptureEvent.torchUnavailable` when the system makes the torch unavailable
    /// while it is on, for example because the device is too hot (`isTorchAvailable` is
    /// key-value observable). Call only on `queue`.
    ///
    /// - Parameter device: The camera whose torch is on.
    private func observeTorchAvailability(of device: AVCaptureDevice) {
        let continuation = continuation
        torchObservation?.invalidate()
        torchObservation = device.observe(\.isTorchAvailable) { device, _ in
            if !device.isTorchAvailable { continuation.yield(.torchUnavailable) }
        }
    }

    /// Stops the session, waits for it to stop, then removes every input and output. Call only
    /// on `queue`.
    private func tearDown() {
        if let device = currentInput?.device { turnTorchOff(device) }
        if session.isRunning { session.stopRunning() }
        session.beginConfiguration()
        session.inputs.forEach(session.removeInput)
        session.outputs.forEach(session.removeOutput)
        session.commitConfiguration()
        currentInput = nil
        appliedMaxDimensions = nil
        observeReadings()
        live.cameraDidChange(nil)
        video.sessionWasTornDown()
        sessionSwitches = nil
        requestedPreviewRate = .full
        applyPreviewRate()
        observeAdjusting()
        // With no camera attached, each held request ends with `notRunning` and none hangs.
        runHeldCaptures()
    }

    /// Runs every held photo request again, oldest first: when a request in flight has ended, and
    /// on teardown. Call only on `queue`.
    private func runHeldCaptures() {
        heldCaptures.takeAll().forEach { $0() }
    }

    /// Runs work on `queue` and returns its result.
    ///
    /// - Parameter work: The work, which may call the session.
    private func perform<Value: Sendable>(_ work: @escaping @Sendable () -> Value) async -> Value {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: work()) }
        }
    }

    /// Attaches a camera with the `.photo` preset and the photo output, Apple ProRAW off.
    /// Does nothing if the camera is already attached.
    ///
    /// - Parameter device: The camera.
    /// - Returns: `false` if the session refused the camera or the output.
    private func attach(_ device: AVCaptureDevice) -> Bool {
        if currentInput?.device.uniqueID == device.uniqueID, session.outputs.contains(photoOutput), !video.isInSession {
            return true
        }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        // Back from Video: the camera is added anew below, which returns it to its photo format.
        video.detach()
        live.leaveVideo()
        if session.canSetSessionPreset(.photo) { session.sessionPreset = .photo }
        if let currentInput {
            turnTorchOff(currentInput.device)
            session.removeInput(currentInput)
            self.currentInput = nil
        }
        guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
            return false
        }
        session.addInput(input)
        currentInput = input
        preview.rotation.turnNewConnection(in: session, for: device.uniqueID)
        observeReadings()
        live.cameraDidChange(device)
        if !session.outputs.contains(photoOutput) {
            guard session.canAddOutput(photoOutput) else { return false }
            session.addOutput(photoOutput)
        }
        // ProRAW is demosaiced and may be multi-frame; only Bayer RAW is listed (AGENTS.md).
        photoOutput.isAppleProRAWEnabled = false
        return true
    }

    /// Describes one camera after attaching it. Returns `nil` for virtual devices and cameras
    /// the session refuses.
    ///
    /// - Parameter device: A camera from the discovery session.
    private func describe(_ device: AVCaptureDevice) -> CameraDeviceDescription? {
        guard !device.isVirtualDevice, attach(device) else { return nil }
        let format = device.activeFormat
        return CameraDeviceDescription(
            uniqueID: device.uniqueID,
            deviceType: .init(device.deviceType),
            position: .init(device.position),
            isVirtual: device.isVirtualDevice,
            rawPixelFormats: photoOutput.availableRawPhotoPixelFormatTypes.map {
                .init(code: $0, isBayer: AVCapturePhotoOutput.isBayerRAWPixelFormat($0))
            },
            supportsHEVC: photoOutput.availablePhotoCodecTypes.contains(.hevc),
            isoRange: Double(format.minISO)...Double(max(format.minISO, format.maxISO)),
            exposureDurationRange: format.minExposureDuration.seconds...max(
                format.minExposureDuration.seconds, format.maxExposureDuration.seconds),
            aperture: format.exposureSupport(lensAperture: Double(device.lensAperture)).aperture
                ?? .fixed(Double(device.lensAperture)),
            maxBracketedPhotoCount: photoOutput.maxBracketedCapturePhotoCount,
            photoDimensions: format.supportedMaxPhotoDimensions.map {
                PhotoDimensions(width: Int($0.width), height: Int($0.height))
            },
            fieldOfViewDegrees: Double(format.videoFieldOfView),
            canTurnOffDistortionCorrection: device.isGeometricDistortionCorrectionSupported,
            manualControls: Self.manualSupport(of: device),
            // Read with this camera attached: the list is "for the current capture session
            // configuration" (`AVCapturePhotoOutput.supportedFlashModes`).
            flashModes: device.hasFlash ? photoOutput.supportedFlashModes.compactMap(FlashMode.init) : [],
            hasTorch: device.hasTorch && device.isTorchModeSupported(.on),
            minimumFocusDistance: device.minimumFocusDistance,
            // Read with this camera attached, as the flash modes: the photo output answers for
            // its current configuration. A device check confirms it per lens (docs/TESTING.md, S1).
            reportsStabilization: photoOutput.isLensStabilizationDuringBracketedCaptureSupported,
            reportsFlicker: Self.reportsFlicker(device),
            displayVideoZoomFactorMultiplier: Double(device.displayVideoZoomFactorMultiplier),
            // Read with this camera attached, as the package's own formats are.
            addedFormats: addedCapture?.formats(of: photoOutput, camera: device) ?? []
        )
    }

    /// The camera's answers about manual control, for its active (photo) format.
    ///
    /// - Parameter device: An attached camera.
    private static func manualSupport(of device: AVCaptureDevice) -> ManualControlSupport {
        let support = device.activeFormat.exposureSupport(lensAperture: Double(device.lensAperture))
        let exposureRegion = device.isExposureRectOfInterestSupported
        return ManualControlSupport(
            customExposure: device.isExposureModeSupported(.custom),
            continuousAutoExposure: device.isExposureModeSupported(.continuousAutoExposure),
            lockedExposure: device.isExposureModeSupported(.locked),
            shutterPriority: support.supportsShutterPriority,
            isoPriority: support.supportsISOPriority,
            aperturePriority: support.supportsAperturePriority,
            exposureBiasRange: Double(device.minExposureTargetBias)...Double(
                max(device.minExposureTargetBias, device.maxExposureTargetBias)),
            continuousAutoFocus: device.isFocusModeSupported(.continuousAutoFocus),
            lockedFocus: device.isFocusModeSupported(.locked),
            lensPositionFocus: device.isLockingFocusWithCustomLensPositionSupported,
            customWhiteBalance: device.isLockingWhiteBalanceWithCustomDeviceGainsSupported,
            exposureRegion: exposureRegion,
            focusPoint: device.isFocusPointOfInterestSupported && device.isFocusModeSupported(.autoFocus),
            exposurePoint: device.isExposurePointOfInterestSupported && device.isExposureModeSupported(.autoExpose),
            focusRangeRestriction: device.isAutoFocusRangeRestrictionSupported,
            smoothFocus: device.isSmoothAutoFocusSupported)
    }

    /// Applies controls to the attached camera. Call only on `queue`.
    ///
    /// Every value was checked against the lens in `NopeCore`; each is limited again to the
    /// active format's own range here, because an out-of-range value raises an Objective-C
    /// exception (`AVCaptureDevice.h`), and a priority combination is set only when the format
    /// reports it supported.
    ///
    /// - Parameter controls: The controls.
    /// - Returns: `.notRunning` without a camera, `.configurationFailed` if it can't be locked.
    private func applyControls(_ controls: DeviceControls) -> Result<Void, CaptureError> {
        guard let device = currentInput?.device else { return .failure(.notRunning) }
        do {
            try device.lockForConfiguration()
        } catch {
            logger.error("Capture: the camera could not be locked for manual controls")
            return .failure(.configurationFailed)
        }
        defer { device.unlockForConfiguration() }
        let applied = appliedControls
        appliedControls = controls
        if let applied, applied != controls, controls.differsOnlyInHold(from: applied) {
            applyHold(controls, wasHoldingExposure: applied.holdsExposure, to: device)
            return .success(())
        }
        let point = controls.pointOfInterest
        applyMetering(controls.metering, spot: controls.meteringSpot, to: device)
        // In Center, a tapped point replaces the metering region. In Spot and Whole Frame there is
        // no point to set (`exposurePoint`, issues #243 and #307): setting one would return the
        // region just set to its default size (AVCaptureDevice.h, exposureRectOfInterest).
        if let exposurePoint = controls.exposurePoint, device.isExposurePointOfInterestSupported {
            device.exposurePointOfInterest = CGPoint(x: exposurePoint.x, y: exposurePoint.y)
        }
        // Face detection is set before the exposure and focus modes, which apply it
        // (AVCaptureDevice.h, faceDrivenAutoExposureEnabled and faceDrivenAutoFocusEnabled).
        applyFaceDetection(controls.followsFaces, to: device)
        applyExposure(controls, to: device)
        applyFocusAids(controls, to: device)
        device.setSmoothAutoFocus(controls.smoothsFocus)
        applyFocus(controls.focus, locksAtPoint: point.map { $0.focuses && $0.locks } ?? false, to: device)
        // Following a tapped point ends when the scene changes; a lock doesn't
        // (AVCaptureDevice.subjectAreaDidChangeNotification).
        device.isSubjectAreaChangeMonitoringEnabled = point.map { !$0.locks } ?? false
        applyWhiteBalance(controls, to: device)
        return .success(())
    }

    /// Holds the exposure and the white balance for a recording, or returns them to automatic, and
    /// touches nothing else: focus isn't measured again, and a lock at a point stays. Call only on
    /// `queue`, with the camera locked.
    ///
    /// - Parameters:
    ///   - controls: The controls.
    ///   - wasHoldingExposure: Whether the exposure was held before.
    ///   - device: The camera.
    private func applyHold(_ controls: DeviceControls, wasHoldingExposure: Bool, to device: AVCaptureDevice) {
        if controls.holdsExposure != wasHoldingExposure { applyExposure(controls, to: device) }
        applyWhiteBalance(controls, to: device)
    }

    /// Sets the exposure, held where a recording holds it, and the longest shutter auto exposure may
    /// use. Call only on `queue`, with the camera locked.
    ///
    /// The longest shutter waits until a hold ends: a shorter one would change the held exposure.
    ///
    /// - Parameters:
    ///   - controls: The controls.
    ///   - device: The camera.
    private func applyExposure(_ controls: DeviceControls, to device: AVCaptureDevice) {
        let locksAtPoint = controls.pointOfInterest.map { $0.exposes && $0.locks } ?? false
        applyExposure(controls.heldExposure, locksAtPoint: locksAtPoint, to: device)
        guard controls.holdsExposure else {
            applyLongestAutoExposure(controls.longestAutoExposure, to: device)
            return
        }
        // The bias changes a locked exposure too (AVCaptureDevice, exposureTargetBias).
        if case .automatic(let compensation) = controls.exposure { setBias(compensation, on: device) }
    }

    /// Sets the metering region. Call only on `queue`, with the camera locked.
    ///
    /// - Parameters:
    ///   - metering: The metering mode.
    ///   - spot: Where Spot meters, in the camera's coordinates, or `nil` for the middle.
    ///   - device: The camera.
    private func applyMetering(_ metering: MeteringMode, spot: FramePoint?, to device: AVCaptureDevice) {
        if device.isExposureRectOfInterestSupported {
            let minimum = device.minExposureRectOfInterestSize
            if let region = MeteringRegion.region(
                for: metering, minimumWidth: Double(minimum.width), minimumHeight: Double(minimum.height),
                spot: spot ?? .center)
            {
                device.exposureRectOfInterest = CGRect(
                    x: region.x, y: region.y, width: region.width, height: region.height)
                return
            }
        }
        // Setting the point resets the region to its default size (AVCaptureDevice.h).
        if device.isExposurePointOfInterestSupported {
            device.exposurePointOfInterest = CGPoint(x: 0.5, y: 0.5)
        }
    }

    /// Sets the exposure. Call only on `queue`, with the camera locked.
    ///
    /// - Parameters:
    ///   - exposure: The exposure.
    ///   - device: The camera.
    ///   - locksAtPoint: Whether auto exposure adjusts once at the tapped point and then locks
    ///     (`.autoExpose`), for AE/AF lock.
    private func applyExposure(_ exposure: DeviceControls.Exposure, locksAtPoint: Bool, to device: AVCaptureDevice) {
        switch exposure {
        case .automatic(let compensation):
            if locksAtPoint, device.isExposureModeSupported(.autoExpose) {
                device.exposureMode = .autoExpose
            } else if device.isExposureModeSupported(.continuousAutoExposure) {
                // Setting the mode also applies a new point of interest (AVCaptureDevice.h).
                device.exposureMode = .continuousAutoExposure
            }
            setBias(compensation, on: device)
        case .locked:
            if device.isExposureModeSupported(.locked) { device.exposureMode = .locked }
        case .custom(let iso, let duration, let aperture, let compensation):
            guard device.isExposureModeSupported(.custom) else { return }
            let format = device.activeFormat
            if #available(iOS 27.0, *) {
                let isoValue = Self.iso(iso, format: format)
                let durationValue = Self.duration(duration, format: format)
                let apertureValue = Self.aperture(aperture, format: format)
                guard format.supportsExposureModeCustom(lensAperture: apertureValue, duration: durationValue, iso: isoValue)
                else {
                    logger.error("Capture: the camera does not support this exposure combination")
                    return
                }
                device.setExposureModeCustom(
                    lensAperture: apertureValue, duration: durationValue, iso: isoValue, completionHandler: nil)
                setBias(compensation, on: device)
            } else if let fixed = OlderSystemFallbacks.customExposure(iso: iso, duration: duration) {
                // Before iOS 27 only fixed ISO and duration exist; NopeCore asks for nothing else.
                device.setExposureModeCustom(
                    duration: Self.duration(.value(fixed.seconds), format: format),
                    iso: Self.iso(.value(fixed.iso), format: format), completionHandler: nil)
            }
        }
    }

    /// Sets the longest shutter auto exposure may use (full auto's fast shutter rule), limited to
    /// the format's range, or the device's default with `kCMTimeInvalid` (AVCaptureDevice.h,
    /// `activeMaxExposureDuration`). Call only on `queue`, with the camera locked.
    ///
    /// - Parameters:
    ///   - seconds: The longest shutter, or `nil` for the default.
    ///   - device: The camera.
    private func applyLongestAutoExposure(_ seconds: Double?, to device: AVCaptureDevice) {
        guard let seconds else {
            device.activeMaxExposureDuration = .invalid
            return
        }
        let format = device.activeFormat
        let time = CMTime(seconds: seconds, preferredTimescale: PhotoSettingsFactory.durationTimescale)
        device.activeMaxExposureDuration = CMTimeClampToRange(
            time, range: CMTimeRange(start: format.minExposureDuration, end: format.maxExposureDuration))
    }

    /// Sets the autofocus range restriction and the focus point before the focus mode, which
    /// applies them (AVCaptureDevice.h: setting either alone "does not initiate a focus
    /// operation"). Call only on `queue`, with the camera locked.
    ///
    /// - Parameters:
    ///   - controls: The controls.
    ///   - device: The camera.
    private func applyFocusAids(_ controls: DeviceControls, to device: AVCaptureDevice) {
        if device.isAutoFocusRangeRestrictionSupported {
            device.autoFocusRangeRestriction = controls.nearFocusLimit ? .near : controls.farFocusLimit ? .far : .none
        }
        guard device.isFocusPointOfInterestSupported else { return }
        if let point = controls.pointOfInterest, point.focuses {
            device.focusPointOfInterest = CGPoint(x: point.point.x, y: point.point.y)
        } else {
            device.focusPointOfInterest = CGPoint(x: 0.5, y: 0.5)
        }
    }

    /// Lets detected faces steer autofocus and auto exposure (the system's automatic choice), or
    /// turns that off. Call only on `queue`, with the camera locked.
    ///
    /// AVFoundation raises an exception when either is set on a camera without autofocus or
    /// auto exposure, or while its "automatically adjusts" property is on (AVCaptureDevice.h), so
    /// each is set only where the camera supports the continuous mode, and the automatic
    /// property is turned off before the value is set.
    ///
    /// - Parameters:
    ///   - followsFaces: Whether faces steer autofocus and auto exposure.
    ///   - device: The camera.
    private func applyFaceDetection(_ followsFaces: Bool, to device: AVCaptureDevice) {
        if device.isFocusModeSupported(.continuousAutoFocus) {
            device.automaticallyAdjustsFaceDrivenAutoFocusEnabled = followsFaces
            if !followsFaces { device.isFaceDrivenAutoFocusEnabled = false }
        }
        if device.isExposureModeSupported(.continuousAutoExposure) {
            device.automaticallyAdjustsFaceDrivenAutoExposureEnabled = followsFaces
            if !followsFaces { device.isFaceDrivenAutoExposureEnabled = false }
        }
    }

    /// Sets the exposure bias, limited to the camera's range.
    ///
    /// - Parameters:
    ///   - compensation: The bias, in EV.
    ///   - device: The camera, locked.
    private func setBias(_ compensation: Double, on device: AVCaptureDevice) {
        let bias = min(max(Float(compensation), device.minExposureTargetBias), device.maxExposureTargetBias)
        device.setExposureTargetBias(bias, completionHandler: nil)
    }

    /// The ISO argument for a parameter, limited to the format's range.
    ///
    /// - Parameters:
    ///   - parameter: The ISO parameter.
    ///   - format: The active format.
    private static func iso(_ parameter: DeviceControls.Parameter, format: AVCaptureDevice.Format) -> Float {
        switch parameter {
        case .value(let iso): return min(max(Float(iso), format.minISO), format.maxISO)
        case .current: return AVCaptureDevice.currentISO
        case .auto:
            if #available(iOS 27.0, *) { return AVCaptureDevice.autoISO }
            return iso(OlderSystemFallbacks.parameter(.auto), format: format)
        }
    }

    /// The duration argument for a parameter, limited to the format's range.
    ///
    /// - Parameters:
    ///   - parameter: The duration parameter, in seconds.
    ///   - format: The active format.
    private static func duration(_ parameter: DeviceControls.Parameter, format: AVCaptureDevice.Format) -> CMTime {
        switch parameter {
        case .value(let seconds):
            let time = CMTime(seconds: seconds, preferredTimescale: PhotoSettingsFactory.durationTimescale)
            return CMTimeClampToRange(
                time, range: CMTimeRange(start: format.minExposureDuration, end: format.maxExposureDuration))
        case .current: return AVCaptureDevice.currentExposureDuration
        case .auto:
            if #available(iOS 27.0, *) { return AVCaptureDevice.autoExposureDuration }
            return duration(OlderSystemFallbacks.parameter(.auto), format: format)
        }
    }

    /// The aperture argument for a parameter, limited to the format's range (iOS 27).
    ///
    /// - Parameters:
    ///   - parameter: The aperture parameter, as an f-number.
    ///   - format: The active format.
    @available(iOS 27.0, *)
    private static func aperture(_ parameter: DeviceControls.Parameter, format: AVCaptureDevice.Format) -> Float {
        switch parameter {
        case .value(let fNumber): min(max(Float(fNumber), format.minLensAperture), format.maxLensAperture)
        case .current: AVCaptureDevice.currentLensAperture
        case .auto: AVCaptureDevice.autoLensAperture
        }
    }

    /// Sets the focus. Call only on `queue`, with the camera locked.
    ///
    /// - Parameters:
    ///   - focus: The focus.
    ///   - device: The camera.
    ///   - locksAtPoint: Whether autofocus scans once at the tapped point and then locks
    ///     (`.autoFocus`), for AE/AF lock.
    private func applyFocus(_ focus: DeviceControls.Focus, locksAtPoint: Bool, to device: AVCaptureDevice) {
        switch focus {
        case .automatic:
            if locksAtPoint, device.isFocusModeSupported(.autoFocus) {
                device.focusMode = .autoFocus
            } else if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
        case .locked:
            if device.isFocusModeSupported(.locked) { device.focusMode = .locked }
        case .lensPosition(let position):
            guard device.isLockingFocusWithCustomLensPositionSupported else { return }
            device.setFocusModeLocked(lensPosition: Float(min(max(position, 0), 1)), completionHandler: nil)
        }
    }

    /// Sets the white balance. Call only on `queue`, with the camera locked.
    ///
    /// - Parameters:
    ///   - controls: The controls: the white balance, and whether a recording holds it.
    ///   - device: The camera.
    private func applyWhiteBalance(_ controls: DeviceControls, to device: AVCaptureDevice) {
        let step = whiteBalanceHold.step(for: controls.whiteBalance, isLocked: controls.holdsWhiteBalance)
        switch step {
        case .keep:
            break
        case .lock:
            guard device.isWhiteBalanceModeSupported(.locked) else { return }
            device.setWhiteBalanceModeLocked(with: AVCaptureDevice.currentWhiteBalanceGains, completionHandler: nil)
        case .follow, .measure:
            if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                device.whiteBalanceMode = .continuousAutoWhiteBalance
            }
            guard case .measure(let number) = step else { return }
            queue.asyncAfter(deadline: .now() + WhiteBalanceHold.measuringSeconds) { [weak self] in
                self?.holdMeasuredWhiteBalance(number)
            }
        case .set(let balance):
            guard device.isLockingWhiteBalanceWithCustomDeviceGainsSupported else { return }
            let gains = device.deviceWhiteBalanceGains(
                for: AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(
                    temperature: Float(balance.temperature), tint: Float(balance.tint)))
            let limited = WhiteBalanceGains(
                red: Double(gains.redGain), green: Double(gains.greenGain), blue: Double(gains.blueGain)
            ).limited(toMaximum: Double(device.maxWhiteBalanceGain))
            device.setWhiteBalanceModeLocked(
                with: AVCaptureDevice.WhiteBalanceGains(
                    redGain: Float(limited.red), greenGain: Float(limited.green), blueGain: Float(limited.blue)),
                completionHandler: nil)
        }
    }

    /// Keeps the white balance the camera found, once it was measured (``WhiteBalanceHold``). Call only on
    /// `queue`.
    ///
    /// `AVCaptureDevice.currentWhiteBalanceGains` is the one value every camera that can lock its white
    /// balance takes (`AVCaptureDevice.h`, `setWhiteBalanceModeLockedWithDeviceWhiteBalanceGains`).
    ///
    /// - Parameter number: The measurement that ends, or `nil` for the one under way.
    private func holdMeasuredWhiteBalance(_ number: Int? = nil) {
        guard whiteBalanceHold.ends(number), let device = currentInput?.device, device.isWhiteBalanceModeSupported(.locked) else {
            return
        }
        do {
            try device.lockForConfiguration()
        } catch {
            logger.error("Capture: the white balance could not be held")
            return
        }
        defer { device.unlockForConfiguration() }
        device.setWhiteBalanceModeLocked(with: AVCaptureDevice.currentWhiteBalanceGains, completionHandler: nil)
    }

    /// Observes the attached camera while readings are on, and stops observing otherwise. Call
    /// only on `queue`.
    ///
    /// The exposure offset changes as the meter updates, the lens position as the lens moves,
    /// and whether autofocus is searching as it starts and stops; any of them triggers a reading
    /// of every value, sent at most four times a second (``ReadingThrottle``). A change held
    /// back by the throttle schedules one more reading at the end of the interval, so the last
    /// values are sent once things settle. Nothing is observed while readings are off.
    private func observeReadings() {
        readingObservations.forEach { $0.invalidate() }
        readingObservations = []
        // A new throttle: a reading scheduled for the camera observed before is not sent.
        throttle.withLock { $0 = ReadingThrottle() }
        guard readingsEnabled, let device = currentInput?.device else { return }
        let send: @Sendable (AVCaptureDevice) -> Void = { [readingsContinuation, live] device in
            readingsContinuation.yield(Self.reading(of: device))
            // The live camera readout is built from the same observations, not a second set.
            live.readingDidArrive(from: device)
        }
        let changed: @Sendable (AVCaptureDevice) -> Void = { [weak self, throttle, queue] device in
            switch throttle.withLock({ $0.decide(at: ProcessInfo.processInfo.systemUptime) }) {
            case .send:
                send(device)
            case .later(let delay, let ticket):
                // On `queue`, where the attached camera is read: its values then are sent.
                queue.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard throttle.withLock({ $0.sendsLater(ticket, at: ProcessInfo.processInfo.systemUptime) }),
                        let device = self?.currentInput?.device
                    else { return }
                    send(device)
                }
            case .drop:
                break
            }
        }
        readingObservations = [
            device.observe(\.exposureTargetOffset, options: [.initial]) { device, _ in changed(device) },
            device.observe(\.lensPosition) { device, _ in changed(device) },
            // Key-value observable (AVCaptureDevice, `isAdjustingFocus`): the start and end of a
            // search arrive even while the lens position and meter hold still.
            device.observe(\.isAdjustingFocus) { device, _ in changed(device) },
        ]
        if #available(iOS 27.0, *) {
            // Key-value observable (AVCaptureDevice.h, `activeExposureSignals`): flickering light is
            // found, or gone, while the meter holds still.
            readingObservations.append(device.observe(\.activeExposureSignals) { device, _ in changed(device) })
        }
    }

    /// What a camera is using now.
    ///
    /// - Parameter device: The camera.
    /// - Returns: The reading.
    private static func reading(of device: AVCaptureDevice) -> ExposureReading {
        // Read once: the camera may change its gains at any moment.
        let current = device.deviceWhiteBalanceGains
        let gains = WhiteBalanceGains(
            red: Double(current.redGain), green: Double(current.greenGain), blue: Double(current.blueGain))
        let whiteBalance = gains.whiteBalance(maximum: Double(device.maxWhiteBalanceGain)) { checked in
            let values = device.temperatureAndTintValues(
                for: AVCaptureDevice.WhiteBalanceGains(
                    redGain: Float(checked.red), greenGain: Float(checked.green), blueGain: Float(checked.blue)))
            return WhiteBalance(temperature: Double(values.temperature), tint: Double(values.tint))
        }
        return ExposureReading(
            iso: Double(device.iso), exposureDuration: device.exposureDuration.seconds,
            exposureOffset: Double(device.exposureTargetOffset), lensPosition: Double(device.lensPosition),
            aperture: Double(device.lensAperture), whiteBalance: whiteBalance,
            isAdjustingFocus: device.isAdjustingFocus, longestAutoShutter: longestAutoShutter(of: device),
            findsFlicker: findsFlicker(device))
    }

    /// Whether the camera finds artificial light that flickers now (`activeExposureSignals`, iOS 27).
    /// iOS 26 doesn't say.
    ///
    /// - Parameter device: The camera.
    private static func findsFlicker(_ device: AVCaptureDevice) -> Bool {
        guard #available(iOS 27.0, *) else { return false }
        return device.activeExposureSignals.contains(.flicker)
    }

    /// Whether the camera can say so (`supportedExposureSignals`, iOS 27).
    ///
    /// - Parameter device: The camera.
    private static func reportsFlicker(_ device: AVCaptureDevice) -> Bool {
        guard #available(iOS 27.0, *) else { return false }
        return device.supportedExposureSignals.contains(.flicker)
    }

    /// The longest shutter auto exposure may use now (`activeMaxExposureDuration`), or `nil` when
    /// the value isn't a positive time.
    ///
    /// - Parameter device: The camera.
    /// - Returns: The duration, in seconds, or `nil`.
    private static func longestAutoShutter(of device: AVCaptureDevice) -> Double? {
        let longest = device.activeMaxExposureDuration
        return longest.isValid && longest.seconds > 0 ? longest.seconds : nil
    }

    /// Applies a configuration: attaches the camera, commits the photo output's switches and
    /// photo size, locks the camera's zoom and distortion correction, and starts the session.
    ///
    /// - Parameter configuration: What to apply.
    /// - Throws: `CaptureError.configurationFailed` on any refusal, or if the session neither
    ///   runs nor is interrupted after `startRunning()`.
    private func apply(_ configuration: SessionConfiguration) throws(CaptureError) {
        guard let device = AVCaptureDevice(uniqueID: configuration.deviceID), attach(device) else {
            logger.error("Capture: the camera could not be attached")
            throw .configurationFailed
        }
        followRotation(of: device)
        let switches = configuration.switches
        session.beginConfiguration()
        photoOutput.isAppleProRAWEnabled = switches.appleProRAW && photoOutput.isAppleProRAWSupported
        photoOutput.maxPhotoQualityPrioritization = switches.qualityPrioritization
        applyZeroShutterLag(switches, cameraID: device.uniqueID)
        sessionSwitches = switches
        if photoOutput.isAutoDeferredPhotoDeliverySupported {
            photoOutput.isAutoDeferredPhotoDeliveryEnabled = switches.deferredDelivery
        }
        if photoOutput.isConstantColorSupported { photoOutput.isConstantColorEnabled = switches.constantColor }
        if photoOutput.isContentAwareDistortionCorrectionSupported {
            photoOutput.isContentAwareDistortionCorrectionEnabled = switches.contentAwareDistortionCorrection
        }
        let supported = device.activeFormat.supportedMaxPhotoDimensions
        if let chosen = supported.first(where: {
            Int($0.width) == configuration.maxPhotoDimensions?.width
                && Int($0.height) == configuration.maxPhotoDimensions?.height
        }) ?? supported.first {
            photoOutput.maxPhotoDimensions = chosen
            appliedMaxDimensions = PhotoDimensions(width: Int(chosen.width), height: Int(chosen.height))
        }
        // A format the app added: its own capture step sets the output up, after the package's
        // setup for a processed photo and inside the same transaction. The package's own formats
        // set every one of these switches again, above, the next time the camera is configured.
        let addedIsPrepared = configuration.added.map { added in
            addedCapture?.prepare(photoOutput, camera: device, for: added.format, size: added.size) ?? false
        }
        // The teardown removed every output; the live analysis output comes back if it is on.
        live.updateVideoOutput()
        session.commitConfiguration()
        guard addedIsPrepared != false else {
            logger.error("Capture: the photo output could not be prepared for an added format")
            throw .configurationFailed
        }
        // Adding the camera input reset its frame rate to the format's default
        // (AVCaptureDevice.h, activeVideoMinFrameDuration); a newly configured camera starts at
        // the full rate.
        requestedPreviewRate = .full
        appliedPreviewRate = .full
        observeAdjusting()

        do {
            try device.lockForConfiguration()
        } catch {
            logger.error("Capture: the camera could not be locked for configuration")
            throw .configurationFailed
        }
        whiteBalanceHold.cameraChanged(isNeeded: false)
        appliedControls = nil
        // Bayer RAW requires a zoom factor of 1.0 (AVCapturePhotoOutput.h, "Bayer RAW rules").
        device.videoZoomFactor = CGFloat(switches.videoZoomFactor)
        if device.isGeometricDistortionCorrectionSupported {
            device.isGeometricDistortionCorrectionEnabled = switches.geometricDistortionCorrection
        }
        if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
        // Off until the controls are applied, whatever this camera was last used with.
        device.setSmoothAutoFocus(false)
        if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
        if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
            device.whiteBalanceMode = .continuousAutoWhiteBalance
        }
        device.unlockForConfiguration()

        if !session.isRunning { session.startRunning() }
        guard session.isRunning || session.isInterrupted else {
            logger.error("Capture: the session did not start")
            throw .configurationFailed
        }
    }

    /// Sets zero shutter lag, responsive capture and fast capture prioritization on the photo
    /// output, as ``CapturePolicy`` decides (design 37.4, rules 1 and 4; plan 3.56, part 1). Call
    /// only on `queue`, inside a configuration transaction.
    ///
    /// The order follows `AVCapturePhotoOutput.h`: fast capture prioritization needs responsive
    /// capture, which needs zero shutter lag, so turning off goes from the top and turning on
    /// from the bottom; responsive capture's support is read after zero shutter lag is set,
    /// because enabling it "may change" that support.
    ///
    /// - Parameters:
    ///   - switches: The session's switches.
    ///   - cameraID: The attached camera's `uniqueID`.
    private func applyZeroShutterLag(_ switches: ProcessingSwitches, cameraID: String) {
        // Fast capture prioritization can lower a photo's quality. It goes off first; it comes
        // back on last, only where the app's processed path asks for it (decision 211, item A4)
        // and the output supports it once responsive capture is set.
        if photoOutput.isFastCapturePrioritizationSupported {
            photoOutput.isFastCapturePrioritizationEnabled = false
        }
        photoOutput.isResponsiveCaptureEnabled = false
        let zeroShutterLag = CapturePolicy.zeroShutterLag(
            requested: switches.zeroShutterLag, supported: photoOutput.isZeroShutterLagSupported,
            refused: zeroShutterLagRefusals.isRefused(cameraID))
        photoOutput.isZeroShutterLagEnabled = zeroShutterLag
        photoOutput.isResponsiveCaptureEnabled = CapturePolicy.responsiveCapture(
            requested: switches.responsiveCapture, zeroShutterLagOn: zeroShutterLag,
            supported: photoOutput.isResponsiveCaptureSupported)
        if switches.fastCapturePrioritization && photoOutput.isFastCapturePrioritizationSupported {
            photoOutput.isFastCapturePrioritizationEnabled = true
        }
    }

    /// Turns zero shutter lag off for a camera whose photo was not one unprocessed Bayer frame,
    /// for as long as the app runs (design 37.4, rule 3). The refused photo itself already failed
    /// closed (``PhotoCaptureDelegate``). Call only on `queue`.
    ///
    /// - Parameter cameraID: The camera's `uniqueID`.
    private func refuseZeroShutterLag(for cameraID: String) {
        guard zeroShutterLagRefusals.refuse(cameraID) else { return }
        logger.error("Capture: a photo was not a single unprocessed frame; zero shutter lag is off for this camera")
        guard currentInput?.device.uniqueID == cameraID, photoOutput.isZeroShutterLagEnabled else { return }
        session.beginConfiguration()
        photoOutput.isResponsiveCaptureEnabled = false
        photoOutput.isZeroShutterLagEnabled = false
        session.commitConfiguration()
    }

    /// Applies the viewfinder rate to the attached camera (``PreviewFrameRate``). Call only on
    /// `queue`.
    ///
    /// The lower rate never applies to a photo: ``startCapture(_:device:plan:bracketFrameCount:metadata:completion:)``
    /// returns to the full rate before every capture. Where the format offers no slower rate, or
    /// the camera sets its own frame rate (`isAutoVideoFrameRateEnabled`, where setting one
    /// "throws an NSInvalidArgumentException"), the rate stays full.
    private func applyPreviewRate() {
        guard let device = currentInput?.device else {
            appliedPreviewRate = .full
            return
        }
        let rate = PreviewFrameRate.applied(
            requestedPreviewRate, isAdjusting: device.isAdjustingExposure || device.isAdjustingFocus,
            zeroShutterLagOn: photoOutput.isZeroShutterLagEnabled)
        guard rate != appliedPreviewRate else { return }
        guard !device.isAutoVideoFrameRateEnabled, (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        let format = device.activeFormat
        // At the full rate the camera reports the format's default, which may be slower than the
        // fastest rate the format supports; the lower rate is measured from that default.
        if appliedPreviewRate == .full {
            let current = device.activeVideoMinFrameDuration
            defaultMinFrameDuration = current.isValid && current.seconds > 0 ? current.seconds : nil
        }
        guard let defaultMinimum = defaultMinFrameDuration else {
            device.activeVideoMinFrameDuration = .invalid
            appliedPreviewRate = .full
            return
        }
        let seconds = PreviewFrameRate.minimumFrameDuration(
            for: rate, defaultMinimum: defaultMinimum, currentMaximum: device.activeVideoMaxFrameDuration.seconds,
            supportedRanges: format.videoSupportedFrameRateRanges.map { $0.minFrameDuration.seconds...$0.maxFrameDuration.seconds })
        device.activeVideoMinFrameDuration =
            seconds.map { CMTime(seconds: $0, preferredTimescale: PhotoSettingsFactory.durationTimescale) } ?? .invalid
        appliedPreviewRate = seconds == nil ? .full : .reduced
    }

    /// Follows whether the attached camera is adjusting exposure or focus, so the viewfinder goes
    /// back to the full rate as soon as something in the picture changes
    /// (``PreviewFrameRate/applied(_:isAdjusting:zeroShutterLagOn:)``). Observes only while the
    /// lower rate is asked for. Call only on `queue`.
    private func observeAdjusting() {
        adjustingObservations.forEach { $0.invalidate() }
        adjustingObservations = []
        guard requestedPreviewRate == .reduced, let device = currentInput?.device else { return }
        let changed: @Sendable () -> Void = { [weak self] in
            guard let self else { return }
            self.queue.async { self.applyPreviewRate() }
        }
        adjustingObservations = [
            device.observe(\.isAdjustingExposure, options: [.new]) { _, _ in changed() },
            device.observe(\.isAdjustingFocus, options: [.new]) { _, _ in changed() },
        ]
    }

    /// Prepares the photo output for a plan, then calls `done` once, when preparation finishes,
    /// immediately if the session isn't running (preparation waits for `startRunning()`), or
    /// after ``prepareTimeoutSeconds``.
    ///
    /// - Parameters:
    ///   - plan: The photo settings to prepare.
    ///   - done: Called once, on any queue.
    private func prepare(_ plan: PhotoSettingsPlan, done: @escaping @Sendable () -> Void) {
        guard session.isRunning else {
            done()
            return
        }
        let finished = OSAllocatedUnfairLock(initialState: false)
        let finishOnce: @Sendable () -> Void = {
            let first = finished.withLock { wasFinished in
                defer { wasFinished = true }
                return !wasFinished
            }
            if first { done() }
        }
        // Preparing takes no photo, so it never asks for silence: only a capture does.
        let settings = PhotoSettingsFactory.makeSettings(for: plan, maxPhotoDimensions: appliedMaxDimensions)
        photoOutput.setPreparedPhotoSettingsArray([settings]) { [logger] prepared, _ in
            if !prepared { logger.error("Capture: photo settings were not prepared") }
            finishOnce()
        }
        queue.asyncAfter(deadline: .now() + Self.prepareTimeoutSeconds, execute: finishOnce)
    }

    /// Starts one capture and reports its result.
    ///
    /// - Parameters:
    ///   - plan: The photo settings.
    ///   - metadata: The plan the file's metadata is built from.
    ///   - completion: Called once with the photo or the error.
    private func startCapture(
        _ plan: PhotoSettingsPlan, metadata: MetadataPlan, completion: @escaping @Sendable (Result<HardwarePhoto, CaptureError>) -> Void
    ) {
        // The attached camera must be the plan's: a lens change may have reconfigured the
        // session while this photo waited for the output (CapturePolicy.cameraToCapture).
        guard
            let device = CapturePolicy.cameraToCapture(currentInput?.device, id: \.uniqueID, isRunning: session.isRunning, plan: plan)
        else {
            completion(.failure(.notRunning))
            return
        }
        // Without responsive capture a second RAW request waits for the one in flight; it starts
        // when that one's delegate is removed (``runHeldCaptures()``).
        let isHeld = heldCaptures.hold(
            { self.startCapture(plan, metadata: metadata, completion: completion) }, inFlight: captureDelegates.count,
            responsiveCaptureOn: photoOutput.isResponsiveCaptureEnabled, plan: plan)
        guard !isHeld else { return }
        // Optical Stabilization: the camera holds the lens steady only for a bracket, so a photo that
        // asks is taken as a bracket of one frame at the exposure in use
        // (``PhotoSettingsFactory/stabilizedFrame(for:supported:maxBracketedPhotoCount:iso:exposureDuration:)``).
        if let frame = PhotoSettingsFactory.stabilizedFrame(
            for: plan, supported: photoOutput.isLensStabilizationDuringBracketedCaptureSupported,
            maxBracketedPhotoCount: photoOutput.maxBracketedCapturePhotoCount, iso: Double(device.iso),
            exposureDuration: device.exposureDuration.seconds)
        {
            let stabilized = PhotoSettingsFactory.makeBracketSettings(
                for: plan, frames: [frame], maxPhotoDimensions: appliedMaxDimensions,
                shutterSoundSuppressionSupported: photoOutput.isShutterSoundSuppressionSupported, lensStabilizationSupported: true)
            startCapture(stabilized, device: device, plan: plan, bracketFrameCount: 1, metadata: metadata) { result in
                completion(result.flatMap { photos in photos.first.map { .success($0) } ?? .failure(.captureFailed) })
            }
            return
        }
        let settings = PhotoSettingsFactory.makeSettings(
            for: plan, maxPhotoDimensions: appliedMaxDimensions,
            shutterSoundSuppressionSupported: photoOutput.isShutterSoundSuppressionSupported,
            redEyeReductionSupported: photoOutput.isAutoRedEyeReductionSupported)
        startCapture(settings, device: device, plan: plan, bracketFrameCount: nil, metadata: metadata) { result in
            completion(result.flatMap { photos in photos.first.map { .success($0) } ?? .failure(.captureFailed) })
        }
    }

    /// Starts a capture with prepared settings (one photo, or a bracket) and reports every photo
    /// it delivers. Call only on `queue`.
    ///
    /// Before the capture the viewfinder goes back to the full rate, so the lower rate never
    /// applies to a photo (plan 3.56, part 6: "never a silent change to a photo").
    ///
    /// - Parameters:
    ///   - settings: The photo or bracket settings.
    ///   - device: The attached camera.
    ///   - plan: The photo settings plan, which gives the file format.
    ///   - bracketFrameCount: The number of bracket frames, or `nil` for a single photo.
    ///   - metadata: The plan each file's metadata is built from.
    ///   - completion: Called once with the photos or the error.
    private func startCapture(
        _ settings: AVCapturePhotoSettings, device: AVCaptureDevice, plan: PhotoSettingsPlan, bracketFrameCount: Int?,
        metadata: MetadataPlan, completion: @escaping @Sendable (Result<[HardwarePhoto], CaptureError>) -> Void
    ) {
        requestedPreviewRate = .full
        applyPreviewRate()
        observeAdjusting()
        let id = settings.uniqueID
        let cameraID = device.uniqueID
        let continuation = continuation
        let signpost = signposter.beginInterval("Capture", id: signposter.makeSignpostID())
        let delegate = PhotoCaptureDelegate(
            exposureDuration: device.exposureDuration.seconds, iso: Double(device.iso), metadata: metadata,
            plan: plan, bracketFrameCount: bracketFrameCount,
            zeroShutterLagOn: photoOutput.isZeroShutterLagEnabled, exposureIsCustom: device.exposureMode == .custom,
            signpost: signpost, signposter: signposter, onExposureStarted: { continuation.yield(.exposureStarted) },
            onRefused: { self.queue.async { self.refuseZeroShutterLag(for: cameraID) } }
        ) { result in
            self.queue.async {
                self.captureDelegates[id] = nil
                self.runHeldCaptures()
            }
            completion(result)
        }
        captureDelegates[id] = delegate
        // Every photo, single or bracketed, gets the current capture angle.
        applyCaptureRotation()
        keepPhotosUnmirrored()
        photoOutput.capturePhoto(with: settings, delegate: delegate)
    }

    /// Points the preview rotation at the camera now in the session, on the main queue, in the
    /// order cameras are configured.
    ///
    /// - Parameter device: The attached camera.
    private func followRotation(of device: AVCaptureDevice) {
        let deviceID = device.uniqueID
        let rotation = preview.rotation
        DispatchQueue.main.async { MainActor.assumeIsolated { rotation.use(deviceID: deviceID) } }
    }

    /// Sets the photo output's rotation to the coordinator's capture angle, so the photo is
    /// upright. Privacy: the photo output records the angle as the Exif orientation and doesn't
    /// rotate pixels (`AVCaptureSession.h`, `videoRotationAngle`). The value reaches the saved
    /// DNG through `AVCapturePhoto.metadata`, which `MetadataPlan.properties(for:from:orientation:)`
    /// copies because Orientation is a locked item (docs/PRIVACY.md). Call only on `queue`.
    private func applyCaptureRotation() {
        guard let angle = preview.rotation.captureAngle, let connection = photoOutput.connection(with: .video),
            connection.isVideoRotationAngleSupported(angle)
        else { return }
        connection.videoRotationAngle = angle
    }

    /// Turns off the photo output's own mirroring, so every photo starts unmirrored and a
    /// front camera photo is mirrored only through its orientation value, when the person asks
    /// (`MetadataPlan.mirroredOrientation(_:)`, issue #45). The viewfinder's mirroring is
    /// separate (the preview layer's own connection) and unchanged.
    ///
    /// `AVCaptureSession.h` (`AVCaptureConnection`): `videoMirrored` can be set only when
    /// `automaticallyAdjustsVideoMirroring` is `NO`. Whether the system mirrors a front camera
    /// photo by default isn't documented, so the app sets it explicitly. Call only on `queue`.
    private func keepPhotosUnmirrored() {
        guard let connection = photoOutput.connection(with: .video), connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = false
    }

    /// Reports interruptions, their end, runtime errors and thermal state changes as events.
    private func observeNotifications() {
        let center = NotificationCenter.default
        let continuation = continuation
        observers = [
            center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: nil) {
                let raw = $0.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int
                let reason = raw.flatMap(AVCaptureSession.InterruptionReason.init(rawValue:))
                continuation.yield(.interrupted(InterruptionReason(reason)))
            },
            center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: nil) {
                _ in continuation.yield(.interruptionEnded)
            },
            center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: nil) { [logger] _ in
                // The error itself isn't logged: its text can hold a path.
                logger.error("Capture: the session reported a runtime error")
                continuation.yield(.failed)
            },
            center.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: nil) { _ in
                continuation.yield(.heat(HeatLevel(ProcessInfo.processInfo.thermalState)))
            },
            // Sent only while monitoring is on, which it is only while a tapped point is
            // followed (applyControls); the app uses one camera at a time.
            center.addObserver(forName: AVCaptureDevice.subjectAreaDidChangeNotification, object: nil, queue: nil) { _ in
                continuation.yield(.subjectAreaChanged)
            },
        ]
    }
}

// MARK: - Video (issue #22)

extension SystemCaptureHardware: VideoHardware {
    /// Lists every physical camera's video formats. Attaches none.
    func videoFormats() async -> [String: [CameraVideoFormat]] {
        await perform {
            let devices = AVCaptureDevice.DiscoverySession(
                deviceTypes: Self.physicalDeviceTypes, mediaType: .video, position: .unspecified
            ).devices.filter { !$0.isVirtualDevice }
            return Dictionary(
                devices.map { ($0.uniqueID, SystemVideo.formats(of: $0)) }, uniquingKeysWith: { first, _ in first })
        }
    }

    /// The formats each camera was found not to write, as the session last found them.
    func unwrittenVideoFormats() async -> [String: Set<VideoFormat>] {
        await perform { self.video.unwrittenFormats }
    }

    /// The size of the volume the app's own files are on. Privacy: read to check that a recording can
    /// be written there (AGENTS.md, "Nothing in the app or its files can track the user"); it is
    /// compared with one threshold and kept nowhere.
    func deviceStorageBytes() async -> Int64? {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        return (try? home.resourceValues(forKeys: [.volumeTotalCapacityKey]))?.volumeTotalCapacity.map { Int64($0) }
    }

    /// Reads the microphone access without asking.
    func microphoneAccess() async -> MicrophoneAccess {
        MicrophoneAccess(AVCaptureDevice.authorizationStatus(for: .audio))
    }

    /// Asks for the microphone. Side effect: shows the system prompt the first time, with the
    /// localized `NSMicrophoneUsageDescription`.
    func requestMicrophoneAccess() async -> MicrophoneAccess {
        _ = await AVCaptureDevice.requestAccess(for: .audio)
        return await microphoneAccess()
    }

    /// Configures and starts the session for video, on `queue`.
    func configureVideo(
        _ configuration: VideoSessionConfiguration, photoSwitches: ProcessingSwitches
    ) async throws(CaptureError) -> VideoPhotoOffer? {
        let result: Result<VideoPhotoOffer?, CaptureError> = await perform {
            do throws(CaptureError) {
                return .success(try self.applyVideo(configuration, photoSwitches: photoSwitches))
            } catch {
                return .failure(error)
            }
        }
        return try result.get()
    }

    /// Starts recording; returns once the output reports that it writes the file.
    ///
    /// - Parameters:
    ///   - metadata: The items to write into the file.
    ///   - file: Where to write, or `nil` for a new temporary file.
    ///   - readableWhileLocked: Whether that temporary file can be opened while the device is locked.
    ///   - look: The look to record through, or `nil` for none.
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {
        let error: RecordingError? = await withCheckedContinuation { continuation in
            queue.async {
                self.holdMeasuredWhiteBalance()
                self.video.start(metadata: metadata, to: file, readableWhileLocked: readableWhileLocked, look: look) {
                    continuation.resume(returning: $0)
                }
            }
        }
        if let error { throw error }
    }

    /// Asks the recording to end, on `queue`.
    func stopRecording() async {
        await perform { self.video.stop() }
    }

    /// Pauses the recording, on `queue`.
    func pauseRecording() async {
        await perform { self.video.pause() }
    }

    /// Goes on with the paused recording, on `queue`.
    func resumeRecording() async {
        await perform { self.video.resume() }
    }

    /// Reads Pro Video Storage.
    func reservedVideoStorage() async -> ReservedVideoStorage? {
        SystemVideo.reservedStorage()
    }

    /// Asks iOS to fill Pro Video Storage up again. How it went is read afterwards, not here.
    func fillReservedVideoStorage() async {
        guard #available(iOS 27.0, *), let storage = AVProVideoStorage.shared else { return }
        await withCheckedContinuation { continuation in
            storage.replenishCapacity { _, _ in continuation.resume() }
        }
    }

    /// Opens Pro Video Storage in iOS Settings.
    func openReservedVideoStorageSettings() async {
        guard #available(iOS 27.0, *) else { return }
        await MainActor.run { AVProVideoStorage.shared?.openSettings() }
    }

    /// Applies a video configuration: attaches the camera, commits its video format, then sets the
    /// movie output's codec and starts the session. Call only on `queue`.
    ///
    /// The photo output stays in the session only while photos are asked for (docs/plans/1.3.0.md,
    /// group VQ). A recording comes first: where the camera can't run both, the photo output leaves.
    ///
    /// - Parameters:
    ///   - configuration: What to apply.
    ///   - photoSwitches: The processing switches of the photo output.
    /// - Returns: What the photo output gives, or `nil` when it left.
    /// - Throws: `CaptureError.configurationFailed` on any refusal.
    private func applyVideo(
        _ configuration: VideoSessionConfiguration, photoSwitches: ProcessingSwitches
    ) throws(CaptureError) -> VideoPhotoOffer? {
        guard let device = AVCaptureDevice(uniqueID: configuration.deviceID), attach(device) else {
            logger.error("Capture: the camera could not be attached")
            throw .configurationFailed
        }
        followRotation(of: device)
        requestedPreviewRate = .full
        appliedPreviewRate = .full
        observeAdjusting()
        sessionSwitches = nil
        session.beginConfiguration()
        if configuration.photos == .off { session.removeOutput(photoOutput) }
        appliedMaxDimensions = nil
        do throws(CaptureError) {
            try video.attach(configuration, device: device)
        } catch {
            session.commitConfiguration()
            throw error
        }
        live.enterVideo(device, signal: configuration.format.liveSignal, isRAW: configuration.format.isRAW)
        live.updateVideoOutput()
        session.commitConfiguration()
        do throws(CaptureError) {
            // More than 1 and the session can't run (AVCaptureSession.hardwareCost).
            if session.outputs.contains(photoOutput), session.hardwareCost > 1 { throw .configurationFailed }
            try video.prepareOutput(configuration)
        } catch {
            guard session.outputs.contains(photoOutput) else { throw error }
            logger.error("Video: no photos beside this recording")
            session.beginConfiguration()
            session.removeOutput(photoOutput)
            session.commitConfiguration()
            try video.prepareOutput(configuration)
        }
        if !session.isRunning { session.startRunning() }
        if !session.isRunning, !session.isInterrupted, live.leaveOutOfRAW() {
            logger.error("Video: the camera does not run in RAW beside the live frames, which are left out")
            session.startRunning()
        }
        guard session.isRunning || session.isInterrupted else {
            logger.error("Capture: the session did not start")
            throw .configurationFailed
        }
        whiteBalanceHold.cameraChanged(isNeeded: configuration.format.isRAW)
        appliedControls = nil
        if whiteBalanceHold.isNeeded, (try? device.lockForConfiguration()) != nil {
            applyWhiteBalance(DeviceControls.automatic, to: device)
            device.unlockForConfiguration()
        }
        return photoOffer(photoSwitches, device: device)
    }

    /// Makes the photo output ready for photos beside a recording, once the session runs in its video
    /// format, and reads what it gives. Call only on `queue`.
    ///
    /// The size is the smallest the video's format has, as for photos (``CapturePolicy``).
    ///
    /// - Parameters:
    ///   - switches: The processing switches.
    ///   - device: The attached camera.
    /// - Returns: What it gives, or `nil` when it isn't in the session or gets no picture.
    private func photoOffer(_ switches: ProcessingSwitches, device: AVCaptureDevice) -> VideoPhotoOffer? {
        guard session.outputs.contains(photoOutput), let connection = photoOutput.connection(with: .video), connection.isActive
        else { return nil }
        session.beginConfiguration()
        photoOutput.isAppleProRAWEnabled = false
        photoOutput.maxPhotoQualityPrioritization = switches.qualityPrioritization
        // Each builds on the next (``applyZeroShutterLag(_:cameraID:)``): turned off from the top.
        if photoOutput.isFastCapturePrioritizationSupported { photoOutput.isFastCapturePrioritizationEnabled = false }
        photoOutput.isResponsiveCaptureEnabled = false
        photoOutput.isZeroShutterLagEnabled = false
        if photoOutput.isAutoDeferredPhotoDeliverySupported { photoOutput.isAutoDeferredPhotoDeliveryEnabled = false }
        if photoOutput.isConstantColorSupported { photoOutput.isConstantColorEnabled = switches.constantColor }
        if photoOutput.isContentAwareDistortionCorrectionSupported {
            photoOutput.isContentAwareDistortionCorrectionEnabled = switches.contentAwareDistortionCorrection
        }
        if let size = device.activeFormat.supportedMaxPhotoDimensions.first {
            photoOutput.maxPhotoDimensions = size
            appliedMaxDimensions = PhotoDimensions(width: Int(size.width), height: Int(size.height))
        }
        session.commitConfiguration()
        let formats = photoOutput.availableRawPhotoPixelFormatTypes
        return VideoPhotoOffer(
            rawPixelFormats: formats, bayerPixelFormats: Set(formats.filter(AVCapturePhotoOutput.isBayerRAWPixelFormat)),
            hasHEIF: photoOutput.availablePhotoCodecTypes.contains(.hevc))
    }
}

// MARK: - Sound (docs/plans/1.3.0.md, groups VA and VI)

extension SystemCaptureHardware: SoundHardware {
    /// The levels, and the changes of the microphone and headphones.
    var soundEvents: AsyncStream<SoundEvent> { video.sound.events }

    /// Applies the gain and the monitoring, on `queue`.
    func applySound(_ controls: SoundControls) async {
        await perform { self.video.sound.apply(controls) }
    }

    /// Lists every microphone as a status event, on `queue`.
    func findMicrophones() async {
        await perform { self.video.sound.findMicrophones() }
    }
}

/// Receives one capture's callbacks (one photo, or every frame of a bracket) and reports the photo once the capture finishes.
///
/// `@unchecked Sendable`: AVFoundation calls the delegate methods one after another for a
/// capture, and `result` is only touched in them.
final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    /// The camera's exposure duration just before the capture, in seconds.
    private let exposureDuration: Double
    /// The camera's ISO just before the capture.
    private let iso: Double
    /// The plan the file's metadata is built from.
    private let metadata: MetadataPlan
    /// The photo's plan, which gives the file's format and what each photo must be.
    private let plan: PhotoSettingsPlan
    /// The number of bracket frames, or `nil` for a single photo.
    private let bracketFrameCount: Int?
    /// Whether the output's zero shutter lag was on when the capture was asked for.
    private let zeroShutterLagOn: Bool
    /// Whether the camera's exposure was custom (manual) when the capture was asked for.
    private let exposureIsCustom: Bool
    /// The capture's "Capture" signpost interval.
    private let signpost: OSSignpostIntervalState
    /// The signposter the capture's interval belongs to, which marks each stage.
    private let signposter: OSSignposter
    /// Called for each photo when its exposure starts.
    private let onExposureStarted: @Sendable () -> Void
    /// Called once, at the end, if any photo was not one unprocessed Bayer frame.
    private let onRefused: @Sendable () -> Void
    /// Called once with the result.
    private let completion: @Sendable (Result<[HardwarePhoto], CaptureError>) -> Void
    /// The photos delivered so far: one, or one per bracket frame.
    private var photos: [HardwarePhoto] = []
    /// Whether any photo failed.
    private var failed = false
    /// Whether any photo was refused by ``CapturePolicy/isSingleUnprocessedFrame(_:plan:bracketFrameCount:)``.
    private var refused = false
    /// Whether zero shutter lag may have chosen any photo's frame, for the signpost.
    private var zeroShutterLagMayHaveApplied = false

    /// Creates a delegate for one capture.
    ///
    /// - Parameters:
    ///   - exposureDuration: The exposure duration before the capture, in seconds.
    ///   - iso: The ISO before the capture.
    ///   - metadata: The plan the file's metadata is built from.
    ///   - plan: The photo's plan.
    ///   - bracketFrameCount: The number of bracket frames, or `nil` for a single photo.
    ///   - zeroShutterLagOn: The output's `isZeroShutterLagEnabled` at the request.
    ///   - exposureIsCustom: Whether the exposure mode was custom at the request.
    ///   - signpost: The capture's signpost interval, ended when the capture finishes.
    ///   - signposter: The signposter the interval belongs to, which marks each stage.
    ///   - onExposureStarted: Called for each photo when its exposure starts.
    ///   - onRefused: Called once if any photo was refused.
    ///   - completion: Called once with the result.
    init(
        exposureDuration: Double, iso: Double, metadata: MetadataPlan, plan: PhotoSettingsPlan, bracketFrameCount: Int?,
        zeroShutterLagOn: Bool, exposureIsCustom: Bool, signpost: OSSignpostIntervalState, signposter: OSSignposter,
        onExposureStarted: @escaping @Sendable () -> Void, onRefused: @escaping @Sendable () -> Void,
        completion: @escaping @Sendable (Result<[HardwarePhoto], CaptureError>) -> Void
    ) {
        self.exposureDuration = exposureDuration
        self.iso = iso
        self.metadata = metadata
        self.plan = plan
        self.bracketFrameCount = bracketFrameCount
        self.zeroShutterLagOn = zeroShutterLagOn
        self.exposureIsCustom = exposureIsCustom
        self.signpost = signpost
        self.signposter = signposter
        self.onExposureStarted = onExposureStarted
        self.onRefused = onRefused
        self.completion = completion
    }

    /// The format of the file, which chooses its allowlist.
    private var format: PhotoFormat { CapturePolicy.fileFormat(of: plan) }

    /// Reports that a photo's exposure started: the system's own "will capture" moment, sent once
    /// for each photo, a bracket's frames included (`CaptureEvent.exposureStarted`, issue #129).
    func photoOutput(_ output: AVCapturePhotoOutput, willCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        signposter.emitEvent("Exposure started")
        onExposureStarted()
    }

    /// Writes the photo's file with metadata built from the allowlist, keeps the reference RAW
    /// image data, or records the failure.
    ///
    /// Privacy rule: the file is flattened with ``MetadataCustomizer``, so its metadata is the
    /// dictionary `MetadataPlan` built from the allowlist, never the system's full metadata
    /// with known tags deleted (AGENTS.md, "Build metadata from the allowlist"). For RAW, the
    /// system's own DNG is flattened too, only to copy its RAW image data as the reference the
    /// read-back compares with; that DNG is dropped at once. The bytes stay in memory. A bracket
    /// frame reports the exposure it was asked for; a single photo the exposure read before the
    /// capture.
    ///
    /// Before anything is written, the photo must be what was asked for: one unmerged,
    /// unprocessed Bayer RAW frame for a RAW plan (``CapturePolicy/isSingleUnprocessedFrame(_:plan:bracketFrameCount:)``,
    /// design 37.4, rule 3). A photo that isn't is dropped, the capture fails closed, and zero
    /// shutter lag is turned off for the camera (`onRefused`).
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        signposter.emitEvent("Photo delivered")
        guard error == nil else {
            failed = true
            return
        }
        let resolved = photo.resolvedSettings
        guard CapturePolicy.isSingleUnprocessedFrame(Self.report(of: photo), plan: plan, bracketFrameCount: bracketFrameCount)
        else {
            failed = true
            refused = true
            return
        }
        if CapturePolicy.zeroShutterLagMayApply(
            outputEnabled: zeroShutterLagOn, plan: plan, isBracketFrame: bracketFrameCount != nil,
            exposureIsCustom: exposureIsCustom, flashFired: resolved.isFlashEnabled)
        {
            zeroShutterLagMayHaveApplied = true
        }
        let customizer = MetadataCustomizer(properties: metadata.properties(for: format, from: photo.metadata))
        let fileState = signposter.beginInterval("File with metadata")
        let file = photo.fileDataRepresentation(with: customizer)
        signposter.endInterval("File with metadata", fileState)
        guard let data = file else {
            failed = true
            return
        }
        let referenceState = signposter.beginInterval("Reference RAW data")
        let systemDNG = photo.isRawPhoto ? photo.fileDataRepresentation().map { MetadataFileReader.read($0, format: .raw) } : nil
        signposter.endInterval("Reference RAW data", referenceState)
        let clippingState = signposter.beginInterval("RAW clipping")
        let rawClipping = systemDNG.map { dng in
            photo.pixelBuffer.map { Self.clipping(of: $0, dng: dng.inventory) } ?? .notMeasured(.noSamples)
        }
        signposter.endInterval("RAW clipping", clippingState)
        let size = photo.isRawPhoto ? photo.resolvedSettings.rawPhotoDimensions : photo.resolvedSettings.photoDimensions
        let frame = photo.bracketSettings as? AVCaptureManualExposureBracketedStillImageSettings
        photos.append(
            HardwarePhoto(
                data: data, dimensions: PhotoDimensions(width: Int(size.width), height: Int(size.height)),
                exposureDuration: frame.map { $0.exposureDuration.seconds } ?? exposureDuration,
                iso: frame.map { Double($0.iso) } ?? iso, pixelSample: photo.pixelBuffer.flatMap(Self.sample),
                rawImageData: systemDNG?.rawImageData, lensCorrections: systemDNG?.lensCorrections, rawClipping: rawClipping))
    }

    /// What the camera reported for a photo, as plain values for ``CapturePolicy``.
    ///
    /// - Parameter photo: The delivered photo.
    /// - Returns: The report.
    private static func report(of photo: AVCapturePhoto) -> DeliveredPhotoReport {
        let resolved = photo.resolvedSettings
        let isBayer = photo.pixelBuffer.map {
            AVCapturePhotoOutput.isBayerRAWPixelFormat(CVPixelBufferGetPixelFormatType($0))
        } ?? false
        return DeliveredPhotoReport(
            isRAW: photo.isRawPhoto, isBayerRAW: isBayer,
            hasDeferredProxy: resolved.deferredPhotoProxyDimensions.width > 0
                || resolved.deferredPhotoProxyDimensions.height > 0,
            virtualDeviceFusion: resolved.isVirtualDeviceFusionEnabled,
            contentAwareDistortionCorrection: resolved.isContentAwareDistortionCorrectionEnabled,
            fastCapturePrioritization: resolved.isFastCapturePrioritizationEnabled,
            expectedPhotoCount: resolved.expectedPhotoCount, sequenceCount: photo.sequenceCount)
    }

    /// Counts the clipped photosites of a RAW photo's sensor buffer (``RAWClippingMeter``),
    /// against the levels of the camera's own DNG of the same photo.
    ///
    /// Reads every 16-bit sample of the active area once, row by row, from the locked buffer;
    /// a multi-plane buffer, or one whose rows are shorter than its width of 16-bit samples, isn't
    /// read. Privacy: only the counts are kept; the samples are never copied, stored or logged.
    ///
    /// - Parameters:
    ///   - pixelBuffer: The photo's pixel buffer (`AVCapturePhoto.pixelBuffer`), the Bayer RAW
    ///     samples of a RAW photo.
    ///   - dng: The read-back of the camera's DNG.
    /// - Returns: The clipping, or why it wasn't measured.
    private static func clipping(of pixelBuffer: CVPixelBuffer, dng: MetadataInventory) -> RAWClippingResult {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard !CVPixelBufferIsPlanar(pixelBuffer), width * 2 <= bytesPerRow, let base = CVPixelBufferGetBaseAddress(pixelBuffer)
        else { return .notMeasured(.unsupportedLayout) }
        let pattern = (CVBufferCopyAttachment(pixelBuffer, kCVPixelBufferVersatileBayerKey_BayerPattern, nil) as? NSNumber)?.intValue
        return RAWClippingMeter.measure(
            pixelFormat: CVPixelBufferGetPixelFormatType(pixelBuffer), versatileBayerPattern: pattern, width: width,
            height: height, dng: dng
        ) { row, column in
            // The meter reads only rows below height and columns below width, and each row
            // holds width 16-bit samples (checked above), so each read is in bounds.
            UInt16(littleEndian: base.loadUnaligned(fromByteOffset: row * bytesPerRow + column * 2, as: UInt16.self))
        }
    }

    /// Reads the bytes at ``PictureCheck/sampleOffsets(byteCount:)`` from the buffer's first
    /// plane (the whole buffer for RAW), for the blank-picture check. `AVCapturePhoto.pixelBuffer`
    /// holds the RAW samples of a RAW photo and is `nil` for a compressed one.
    ///
    /// Privacy: the 128 bytes stay in memory for one comparison and are never stored or logged.
    ///
    /// - Parameter pixelBuffer: The photo's pixel buffer.
    /// - Returns: The sampled bytes, or `nil` if the buffer has no base address.
    private static func sample(_ pixelBuffer: CVPixelBuffer) -> [UInt8]? {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        let isPlanar = CVPixelBufferIsPlanar(pixelBuffer)
        let base = isPlanar ? CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) : CVPixelBufferGetBaseAddress(pixelBuffer)
        guard let base else { return nil }
        let byteCount =
            isPlanar
            ? CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0) * CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
            : CVPixelBufferGetBytesPerRow(pixelBuffer) * CVPixelBufferGetHeight(pixelBuffer)
        // Every offset is below byteCount (PictureCheck, tested), so each read is in bounds.
        return PictureCheck.sampleOffsets(byteCount: byteCount).map { base.load(fromByteOffset: $0, as: UInt8.self) }
    }

    /// Reports the result when the whole capture has finished: every photo, or a failure if any
    /// photo failed or none arrived.
    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: (any Error)?
    ) {
        // Two fixed messages, so the signpost carries no value (scripts/check-security.sh).
        if zeroShutterLagMayHaveApplied {
            signposter.endInterval("Capture", signpost, "zero shutter lag on")
        } else {
            signposter.endInterval("Capture", signpost, "zero shutter lag off")
        }
        if refused { onRefused() }
        completion(error == nil && !failed && !photos.isEmpty ? .success(photos) : .failure(.captureFailed))
    }
}

/// Supplies the metadata a photo's file is written with.
///
/// `AVCapturePhotoOutput.h` documents `replacementMetadata(for:)`: "To replace metadata, pass a
/// replacement dictionary", and the dictionary takes keys from `ImageIO/CGImageProperties.h`.
/// The dictionary is `MetadataPlan.properties(for:from:orientation:)`, built from the
/// allowlist. Whether AVFoundation adds anything beyond it is checked on every file by the
/// read-back, and on a device by the tag check (docs/TESTING.md).
final class MetadataCustomizer: NSObject, AVCapturePhotoFileDataRepresentationCustomizer {
    /// The replacement metadata. Built once and never mutated.
    private let properties: [String: Any]

    /// Creates a customizer.
    ///
    /// - Parameter properties: The metadata to write.
    init(properties: [String: Any]) {
        self.properties = properties
    }

    /// Returns the allowlisted metadata, which replaces the photo's own.
    func replacementMetadata(for photo: AVCapturePhoto) -> [String: Any]? {
        properties
    }
}

// MARK: - Comparison shot (issue #55)

extension SystemCaptureHardware: ComparisonHardware {
    /// Waits until the output is ready, raises its maximum prioritization for one `.quality`
    /// photo with zero shutter lag and responsive capture off, takes it, then sets the session's
    /// own switches back and prepares the session's own photo settings again, all on `queue`,
    /// before returning.
    func captureComparison(_ plan: PhotoSettingsPlan, restoring sessionPlan: PhotoSettingsPlan)
        async throws(CaptureError) -> HardwarePhoto
    {
        try await waitUntilReady()
        let result: Result<HardwarePhoto, CaptureError> = await withCheckedContinuation { continuation in
            queue.async {
                guard
                    CapturePolicy.cameraToCapture(
                        self.currentInput?.device, id: \.uniqueID, isRunning: self.session.isRunning, plan: plan) != nil
                else {
                    continuation.resume(returning: .failure(.notRunning))
                    return
                }
                self.requestedPreviewRate = .full
                self.applyPreviewRate()
                self.observeAdjusting()
                self.setPhotoPipeline(plan.switches)
                let settings = PhotoSettingsFactory.makeSettings(
                    for: plan, maxPhotoDimensions: self.appliedMaxDimensions,
                    shutterSoundSuppressionSupported: self.photoOutput.isShutterSoundSuppressionSupported)
                let id = settings.uniqueID
                let delegate = ComparisonCaptureDelegate { result in
                    self.queue.async {
                        self.captureDelegates[id] = nil
                        // The app's next photo needs the session exactly as it was.
                        self.setPhotoPipeline(self.sessionSwitches ?? sessionPlan.switches)
                        self.prepare(sessionPlan) { continuation.resume(returning: result) }
                        self.runHeldCaptures()
                    }
                }
                self.captureDelegates[id] = delegate
                self.applyCaptureRotation()
                self.keepPhotosUnmirrored()
                self.photoOutput.capturePhoto(with: settings, delegate: delegate)
            }
        }
        return try result.get()
    }

    /// Sets the photo output's maximum prioritization, zero shutter lag and responsive capture
    /// in one configuration transaction, as `AVCapturePhotoOutput.h` asks for settings that
    /// reconfigure the pipeline. Does nothing when nothing would change. Call only on `queue`.
    ///
    /// The comparison photo is processed by the phone and may be made from several frames, so
    /// zero shutter lag and responsive capture are off for it (``ProcessingSwitches/phoneProcessing``;
    /// design 37.4: off wherever iOS would merge or process frames), and come back with the
    /// session's own switches afterwards, by the same rule as when the camera was configured.
    ///
    /// - Parameter switches: The switches to apply: the comparison photo's, or the session's.
    private func setPhotoPipeline(_ switches: ProcessingSwitches) {
        let cameraID = currentInput?.device.uniqueID
        let zeroShutterLag = CapturePolicy.zeroShutterLag(
            requested: switches.zeroShutterLag && cameraID != nil, supported: photoOutput.isZeroShutterLagSupported,
            refused: cameraID.map(zeroShutterLagRefusals.isRefused) ?? true)
        guard
            photoOutput.maxPhotoQualityPrioritization != switches.qualityPrioritization
                || photoOutput.isZeroShutterLagEnabled != zeroShutterLag
        else { return }
        session.beginConfiguration()
        photoOutput.maxPhotoQualityPrioritization = switches.qualityPrioritization
        if let cameraID {
            applyZeroShutterLag(switches, cameraID: cameraID)
        } else {
            photoOutput.isResponsiveCaptureEnabled = false
            photoOutput.isZeroShutterLagEnabled = false
        }
        session.commitConfiguration()
    }
}

/// Receives the comparison shot's second photo and reports it once the capture finishes.
///
/// Privacy: this file keeps the system's own metadata (`fileDataRepresentation()` without a
/// customizer), on purpose: the compare view shows what the phone's version carries by default.
/// It is never saved, signed, written to disk or logged (issue #55). The app's own photos are
/// written by ``PhotoCaptureDelegate`` with the allowlist.
///
/// `@unchecked Sendable`: AVFoundation calls the delegate methods one after another for a
/// capture, and `photo` is only touched in them.
final class ComparisonCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    /// Called once with the result.
    private let completion: @Sendable (Result<HardwarePhoto, CaptureError>) -> Void
    /// The photo, once delivered.
    private var photo: HardwarePhoto?

    /// Creates a delegate for one capture.
    ///
    /// - Parameter completion: Called once with the result.
    init(completion: @escaping @Sendable (Result<HardwarePhoto, CaptureError>) -> Void) {
        self.completion = completion
    }

    /// Keeps the photo's file in memory.
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        guard error == nil, let data = photo.fileDataRepresentation() else { return }
        let size = photo.resolvedSettings.photoDimensions
        self.photo = HardwarePhoto(
            data: data, dimensions: PhotoDimensions(width: Int(size.width), height: Int(size.height)),
            exposureDuration: nil, iso: nil, pixelSample: nil)
    }

    /// Reports the photo, or a failure if the capture failed or no file arrived.
    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: (any Error)?
    ) {
        guard error == nil, let photo else {
            completion(.failure(.captureFailed))
            return
        }
        completion(.success(photo))
    }
}

// MARK: - Photo formats the app added

extension SystemCaptureHardware: AddedFormatHardware {
    /// Waits until the output is ready, then takes one photo with the app's capture step, on
    /// `queue`. The package sets the flash mode and the shutter sound on the step's settings,
    /// turns the photo upright and reports the start of the exposure, as for its own photos.
    func captureAdded(_ added: AddedFormatSession, plan: PhotoSettingsPlan, metadata: MetadataPlan)
        async throws(CaptureError) -> HardwarePhoto
    {
        try await waitUntilReady()
        let result: Result<HardwarePhoto, CaptureError> = await withCheckedContinuation { continuation in
            queue.async {
                guard
                    let device = CapturePolicy.cameraToCapture(
                        self.currentInput?.device, id: \.uniqueID, isRunning: self.session.isRunning, plan: plan)
                else {
                    continuation.resume(returning: .failure(.notRunning))
                    return
                }
                guard
                    let step = self.addedCapture,
                    let settings = step.photoSettings(for: added.format, size: added.size, output: self.photoOutput)
                else {
                    continuation.resume(returning: .failure(.captureFailed))
                    return
                }
                // The request's flash and silence, set only where the output takes them: a mode
                // the output doesn't list raises an exception (`AVCapturePhotoSettings.h`).
                if self.photoOutput.supportedFlashModes.contains(plan.switches.flashMode) {
                    settings.flashMode = plan.switches.flashMode
                }
                if self.photoOutput.isShutterSoundSuppressionSupported {
                    settings.isShutterSoundSuppressionEnabled = plan.silent
                }
                self.requestedPreviewRate = .full
                self.applyPreviewRate()
                self.observeAdjusting()
                let id = settings.uniqueID
                let events = self.continuation
                let delegate = AddedPhotoCaptureDelegate(
                    step: step, format: added.format, metadata: metadata, exposureDuration: device.exposureDuration.seconds,
                    iso: Double(device.iso), onExposureStarted: { events.yield(.exposureStarted) }
                ) { result in
                    self.queue.async {
                        self.captureDelegates[id] = nil
                        self.runHeldCaptures()
                    }
                    continuation.resume(returning: result)
                }
                self.captureDelegates[id] = delegate
                self.applyCaptureRotation()
                self.keepPhotosUnmirrored()
                self.photoOutput.capturePhoto(with: settings, delegate: delegate)
            }
        }
        return try result.get()
    }
}

/// Receives a photo in a format the app added and hands it to the app's capture step for its
/// file.
///
/// Privacy: the file's metadata is the step's to build from the plan it is given
/// (``AddedPhotoCapturing/file(of:in:metadata:)``); the app's own file check passes or refuses
/// the file before `PhotoSaver` saves it. Nothing is written to disk or logged here.
///
/// `@unchecked Sendable`: AVFoundation calls the delegate methods one after another for a
/// capture, and `photo` is only touched in them.
final class AddedPhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    /// The app's capture step.
    private let step: any AddedPhotoCapturing
    /// The format the photo is taken in.
    private let format: AddedPhotoFormat
    /// The plan the file's metadata is built from.
    private let metadata: MetadataPlan
    /// The exposure duration read just before the capture, in seconds.
    private let exposureDuration: Double
    /// The ISO read just before the capture.
    private let iso: Double
    /// Called when the system starts the photo's exposure.
    private let onExposureStarted: @Sendable () -> Void
    /// Called once with the result.
    private let completion: @Sendable (Result<HardwarePhoto, CaptureError>) -> Void
    /// The photo, once delivered.
    private var photo: HardwarePhoto?

    /// Creates a delegate for one capture.
    ///
    /// - Parameters:
    ///   - step: The app's capture step.
    ///   - format: The format the photo is taken in.
    ///   - metadata: The plan the file's metadata is built from.
    ///   - exposureDuration: The exposure duration before the capture, in seconds.
    ///   - iso: The ISO before the capture.
    ///   - onExposureStarted: Called when the system starts the exposure.
    ///   - completion: Called once with the result.
    init(
        step: any AddedPhotoCapturing, format: AddedPhotoFormat, metadata: MetadataPlan, exposureDuration: Double,
        iso: Double, onExposureStarted: @escaping @Sendable () -> Void,
        completion: @escaping @Sendable (Result<HardwarePhoto, CaptureError>) -> Void
    ) {
        self.step = step
        self.format = format
        self.metadata = metadata
        self.exposureDuration = exposureDuration
        self.iso = iso
        self.onExposureStarted = onExposureStarted
        self.completion = completion
    }

    /// Reports that the photo's exposure started (`CaptureEvent.exposureStarted`, issue #129).
    func photoOutput(_ output: AVCapturePhotoOutput, willCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        onExposureStarted()
    }

    /// Keeps the file the app's step makes of the photo, in memory. A capture that delivers more
    /// than one photo keeps the first the step gives a file for.
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        guard error == nil, self.photo == nil, let data = step.file(of: photo, in: format, metadata: metadata) else { return }
        let size = photo.isRawPhoto ? photo.resolvedSettings.rawPhotoDimensions : photo.resolvedSettings.photoDimensions
        self.photo = HardwarePhoto(
            data: data, dimensions: PhotoDimensions(width: Int(size.width), height: Int(size.height)),
            exposureDuration: exposureDuration, iso: iso, pixelSample: nil)
    }

    /// Reports the photo, or a failure if the capture failed or the step gave no file.
    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: (any Error)?
    ) {
        guard error == nil, let photo else {
            completion(.failure(.captureFailed))
            return
        }
        completion(.success(photo))
    }
}

// MARK: - Viewfinder rate (plan 3.56, part 6)

extension SystemCaptureHardware: PreviewRateHardware {
    /// Asks for a viewfinder rate on `queue`, and follows the camera's adjusting while the lower
    /// rate is asked for.
    ///
    /// - Parameter rate: The rate.
    func setPreviewRate(_ rate: PreviewRate) async {
        await perform {
            self.requestedPreviewRate = rate
            self.observeAdjusting()
            self.applyPreviewRate()
        }
    }
}

// MARK: - Smooth autofocus

extension AVCaptureDevice {
    /// Makes autofocus move the lens more slowly, or as fast as the camera does by itself, where the
    /// camera can (`isSmoothAutoFocusEnabled`; turning it on elsewhere raises an exception). Set it
    /// before the focus mode. Call only with the camera locked for configuration.
    ///
    /// - Parameter isOn: Whether the lens moves more slowly.
    func setSmoothAutoFocus(_ isOn: Bool) {
        guard isSmoothAutoFocusSupported else { return }
        isSmoothAutoFocusEnabled = isOn
    }
}
