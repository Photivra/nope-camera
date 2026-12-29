import AVFoundation
@_spi(NopeInternals) import NopeCore
import os

// Hardware adapter: every call here needs a camera, so this file is listed in
// scripts/coverage-exclusions.txt and verified on a device (docs/TESTING.md, "On-device checks").
// Decisions are made in tested files: LumaSampler (which pixels), FrameAnalysis (histogram,
// clipping, peaking, zebras and false color; ExposureBands), LiveUpdateRate and RateLimiter (how often).

extension SystemCaptureHardware: LiveViewHardware {
    /// The analyses of live frames, while analysis is on.
    var frameAnalyses: AsyncStream<FrameAnalysis> { live.frameAnalyses }

    /// The live readout's values, while they are on.
    var statsReadings: AsyncStream<CameraStatsReading> { live.statsReadings }

    /// Adds, changes or removes the analysis video output, on the session queue.
    ///
    /// - Parameter needs: What to measure; empty removes the output.
    func setFrameAnalysis(_ needs: LiveAnalysisNeeds) async {
        await live.setNeeds(needs)
    }

    /// Starts or stops observing the camera for the live readout, on the session queue.
    ///
    /// - Parameter enabled: Whether to send values.
    func setStatsReadingsEnabled(_ enabled: Bool) async {
        await live.setStatsEnabled(enabled)
    }
}

/// The live view of ``SystemCaptureHardware``: a low-rate frame analysis for the histogram, focus
/// peaking, zebras and false color (issues #47, #51 and #207), and the live readout's values
/// (issue #52).
///
/// - **Frame analysis.** An `AVCaptureVideoDataOutput` is in the session only while the histogram,
///   focus peaking, zebras or false color is shown, or while a viewfinder draws the frames itself
///   (``PreviewFrameFeed``, the color table mode of issue #350); both share this one output. All four read the same sampled grid, at the
///   same rate: zebras and false color add no frames and no second output. With the `.photo` preset it delivers preview-sized frames
///   ("it is assumed that video data output buffers are being delivered as a preview proxy",
///   `AVCaptureVideoDataOutput.h`, `automaticallyConfiguresOutputBufferDimensions`). Late frames
///   are dropped, every frame between two analyses is returned at once, and an analysis reads
///   only about 160 × 120 pixels (``LumaSampler``), at most four a second (`LiveUpdateRate`).
///   In Video the output stays in the session, so that turning an aid on or off can't end a
///   recording, and its connection is off while no frame is needed (``LiveVideoOutputRule``); the
///   frames are a whole division of the recording's size (``LiveVideoFrameSize``) and hold the Log
///   signal while the camera records Log (an assumption until device check VS1).
///   No frame is stored. The photo output and its settings are not touched, so what is captured
///   doesn't change; a device check confirms it (docs/TESTING.md).
/// - **Live readout.** Built from the camera readings' own key-value observations
///   (``SystemCaptureHardware``, at most four a second), only while the readout is shown; no second
///   set of observations and no video.
///
/// `@unchecked Sendable`: every mutable property is confined to the session `queue`, and the
/// video delegate keeps its own state behind a lock.
final class SystemLiveView: @unchecked Sendable {
    /// The analyses of live frames.
    let frameAnalyses: AsyncStream<FrameAnalysis>

    /// The live readout's values.
    let statsReadings: AsyncStream<CameraStatsReading>

    /// Feeds ``statsReadings``.
    private let statsContinuation: AsyncStream<CameraStatsReading>.Continuation

    /// The capture session, owned by ``SystemCaptureHardware``.
    private let session: AVCaptureSession

    /// The photo output, read for the readout's processing switches and readiness only.
    private let photoOutput: AVCapturePhotoOutput

    /// The session queue every session call runs on.
    private let queue: DispatchQueue

    /// The video output the analysis reads, in the session only while analysis is on.
    private let videoOutput = AVCaptureVideoDataOutput()

    /// Receives the video frames and analyzes some of them.
    private let delegate: FrameAnalysisDelegate

    /// The queue video frames arrive on, apart from the session queue so a slow analysis never
    /// delays a capture.
    private let videoQueue: DispatchQueue

    /// What the analysis is asked for. Queue-confined.
    private var needs: LiveAnalysisNeeds = []

    /// The feed of frames to a viewfinder that draws the picture itself.
    private let frameFeed: PreviewFrameFeed

    /// The attached camera, or `nil`. Queue-confined.
    private var device: AVCaptureDevice?

    /// How the frames are asked for while the camera is configured for video, or `nil` in Photo,
    /// where iOS chooses a preview size. Queue-confined.
    private var videoDelivery: LiveVideoDelivery?

    /// `false` once the camera didn't run in ProRes RAW beside the frames; they are then left out in RAW
    /// until the app is started again. Queue-confined.
    private var rawRunsWithFrames = true

    /// What the frames hold, which decides their pixel format. Queue-confined.
    private var signal = HistogramSignal.preview

    /// Whether the readout is on. Read from key-value observation callbacks, which may arrive on
    /// any thread, so it is locked.
    private let statsEnabled = OSAllocatedUnfairLock(initialState: false)

    /// Creates the live view for a session.
    ///
    /// - Parameters:
    ///   - session: The capture session.
    ///   - photoOutput: The photo output.
    ///   - queue: The session queue.
    ///   - rotation: The viewfinder's rotation, which the analysis follows.
    ///   - analysisQueueLabel: The label of the queue video frames arrive on, under the app's
    ///     subsystem.
    ///   - frameFeed: The preview handle's feed of frames to a viewfinder that draws the picture
    ///     itself; while it wants frames, the video output stays in the session.
    init(
        session: AVCaptureSession, photoOutput: AVCapturePhotoOutput, queue: DispatchQueue, rotation: PreviewRotation,
        analysisQueueLabel: String, frameFeed: PreviewFrameFeed
    ) {
        videoQueue = DispatchQueue(label: analysisQueueLabel)
        self.session = session
        self.photoOutput = photoOutput
        self.queue = queue
        let (analyses, analysesContinuation) = AsyncStream.makeStream(
            of: FrameAnalysis.self, bufferingPolicy: .bufferingNewest(1))
        frameAnalyses = analyses
        (statsReadings, statsContinuation) = AsyncStream.makeStream(
            of: CameraStatsReading.self, bufferingPolicy: .bufferingNewest(1))
        self.frameFeed = frameFeed
        delegate = FrameAnalysisDelegate(continuation: analysesContinuation, rotation: rotation, frameFeed: frameFeed)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        applyFrameSettings()
        videoOutput.setSampleBufferDelegate(delegate, queue: videoQueue)
        frameFeed.listen { [weak self] _ in await self?.framesWantedChanged() }
    }

    /// Adds or removes the video output after a viewfinder's frame handler was set or removed,
    /// on `queue`.
    func framesWantedChanged() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async {
                self.needsDidChange()
                continuation.resume()
            }
        }
    }

    /// Follows a change of what the frames are needed for. In Video only the output's connection is
    /// turned on or off, with no session transaction, so a recording goes on
    /// (``LiveVideoOutputRule/belongsInSession(isNeeded:hasCamera:isVideo:)``). Call only on `queue`.
    private func needsDidChange() {
        guard device != nil else { return }
        guard videoDelivery == nil else {
            updateConnection()
            return
        }
        session.beginConfiguration()
        updateVideoOutput()
        session.commitConfiguration()
    }

    deinit {
        delegate.finish()
        statsContinuation.finish()
    }

    /// Asks the analysis for something else, adding or removing the video output, on `queue`.
    ///
    /// - Parameter needs: What to measure.
    func setNeeds(_ needs: LiveAnalysisNeeds) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async {
                self.needs = needs
                self.delegate.update(needs: needs)
                self.needsDidChange()
                continuation.resume()
            }
        }
    }

    /// Whether the frames are needed now.
    private var needsFrames: Bool {
        LiveVideoOutputRule.isNeeded(needs: needs, wantsFrames: frameFeed.wantsFrames, hasCamera: device != nil)
    }

    /// Turns the flow of frames on while they are needed, and off otherwise. Call only on `queue`.
    private func updateConnection() {
        guard let connection = videoOutput.connection(with: .video), connection.isEnabled != needsFrames else { return }
        connection.isEnabled = needsFrames
    }

    /// Asks for the frames' pixel format (``LiveFrameFormat``) and, in Video, for their size
    /// (``videoDelivery``).
    private func applyFrameSettings() {
        var settings: [String: Any] = [:]
        if let format = LiveFrameFormat.wanted(for: signal, offered: videoOutput.availableVideoPixelFormatTypes) {
            settings[kCVPixelBufferPixelFormatTypeKey as String] = format
        }
        if case .sized(let size) = videoDelivery {
            settings[kCVPixelBufferWidthKey as String] = size.width
            settings[kCVPixelBufferHeightKey as String] = size.height
        }
        videoOutput.videoSettings = settings
    }

    /// Prepares the video output for a camera whose video format was just set. The output is taken
    /// out first, because its frames' size must match the format's aspect ratio; ``updateVideoOutput()``
    /// puts it back. Call only on `queue`, inside a configuration transaction.
    ///
    /// - Parameters:
    ///   - device: The attached camera.
    ///   - signal: What the frames hold (`VideoFormat.liveSignal`), which false color's bands follow.
    ///   - isRAW: Whether the camera records ProRes RAW, beside which iOS scales no frame
    ///     (``LiveVideoDelivery``).
    func enterVideo(_ device: AVCaptureDevice, signal: HistogramSignal, isRAW: Bool) {
        self.signal = signal
        delegate.update(signal: signal)
        if session.outputs.contains(videoOutput) { session.removeOutput(videoOutput) }
        let size = CMVideoFormatDescriptionGetDimensions(device.activeFormat.formatDescription)
        videoDelivery = .delivery(
            isRAW: isRAW, size: PhotoDimensions(width: Int(size.width), height: Int(size.height)),
            rawRunsWithFrames: rawRunsWithFrames)
        videoOutput.automaticallyConfiguresOutputBufferDimensions = false
        videoOutput.deliversPreviewSizedOutputBuffers = videoDelivery == .previewSized
        // RAW must not be asked for the last format's size as the output is added.
        if isRAW { videoOutput.videoSettings = [:] }
    }

    /// Takes the video output out of the session when the camera doesn't run in ProRes RAW beside it, so
    /// that the recording comes first. The histogram, focus peaking, zebras, false color and a color
    /// table then get no frames. Call only on `queue`, outside a configuration transaction.
    ///
    /// - Returns: Whether the output was taken out: only then is starting again worth a try.
    func leaveOutOfRAW() -> Bool {
        guard videoDelivery == .previewSized else { return false }
        rawRunsWithFrames = false
        videoDelivery = .leftOut
        session.beginConfiguration()
        updateVideoOutput()
        session.commitConfiguration()
        return true
    }

    /// Returns the video output to iOS's preview size, before the camera or its format changes; the
    /// output is out of the session until ``updateVideoOutput()``. Does nothing in Photo. Call only on
    /// `queue`, inside a configuration transaction.
    func leaveVideo() {
        guard videoDelivery != nil else { return }
        if session.outputs.contains(videoOutput) { session.removeOutput(videoOutput) }
        videoDelivery = nil
        signal = .preview
        delegate.update(signal: signal)
        applyFrameSettings()
        videoOutput.automaticallyConfiguresOutputBufferDimensions = true
    }

    /// Adds the video output while analysis is on or a viewfinder wants frames, and a camera is
    /// attached, and removes it otherwise; in Video it stays, with its frames off while they aren't
    /// needed (``LiveVideoOutputRule``). Call only on `queue`, inside a configuration transaction.
    func updateVideoOutput() {
        let isAttached = session.outputs.contains(videoOutput)
        let belongs = LiveVideoOutputRule.belongsInSession(
            isNeeded: needsFrames, hasCamera: device != nil, delivery: videoDelivery)
        if belongs && !isAttached {
            guard session.canAddOutput(videoOutput) else { return }
            session.addOutput(videoOutput)
            // The analysis turns and mirrors its small grid itself, to match the viewfinder; a
            // viewfinder that draws the frames turns and mirrors them the same way (PreviewFrame).
            if let connection = videoOutput.connection(with: .video), connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
            // The formats offered depend on the camera's format, so they are read again.
            if videoDelivery != nil { applyFrameSettings() }
        } else if !belongs && isAttached {
            session.removeOutput(videoOutput)
        }
        updateConnection()
    }

    /// Follows a newly attached camera, or none. Call only on `queue`.
    ///
    /// - Parameter device: The attached camera, or `nil` after the teardown.
    func cameraDidChange(_ device: AVCaptureDevice?) {
        self.device = device
        delegate.update(mirrored: device?.position == .front)
    }

    /// Starts or stops the readout.
    ///
    /// - Parameter enabled: Whether to send values.
    func setStatsEnabled(_ enabled: Bool) async {
        statsEnabled.withLock { $0 = enabled }
    }

    /// Sends the readout's values for a camera reading, while the readout is on. Called from the
    /// camera readings' key-value observation, after their throttle.
    ///
    /// - Parameter device: The attached camera.
    func readingDidArrive(from device: AVCaptureDevice) {
        guard statsEnabled.withLock({ $0 }) else { return }
        statsContinuation.yield(Self.reading(of: device, photoOutput: photoOutput))
    }

    /// Everything the readout shows that the camera and the photo output report now.
    ///
    /// - Parameters:
    ///   - device: The attached camera.
    ///   - photoOutput: The photo output.
    private static func reading(of device: AVCaptureDevice, photoOutput: AVCapturePhotoOutput) -> CameraStatsReading {
        let gains = device.deviceWhiteBalanceGains
        let maximum = device.maxWhiteBalanceGain
        // Converting gains outside 1...maxWhiteBalanceGain raises an exception (AVCaptureDevice.h).
        let inRange = [gains.redGain, gains.greenGain, gains.blueGain].allSatisfy { $0 >= 1 && $0 <= maximum }
        var whiteBalance: WhiteBalance?
        if inRange {
            let values = device.temperatureAndTintValues(for: gains)
            whiteBalance = WhiteBalance(temperature: Double(values.temperature), tint: Double(values.tint))
        }
        return CameraStatsReading(
            iso: Double(device.iso), exposureDuration: device.exposureDuration.seconds,
            exposureBias: Double(device.exposureTargetBias), exposureOffset: Double(device.exposureTargetOffset),
            aperture: Double(device.lensAperture), exposureMode: exposureMode(device.exposureMode),
            lensPosition: Double(device.lensPosition), focusMode: focusMode(device.focusMode),
            isAdjustingFocus: device.isAdjustingFocus,
            focusRange: device.isAutoFocusRangeRestrictionSupported ? focusRange(device.autoFocusRangeRestriction) : nil,
            whiteBalance: whiteBalance,
            gains: WhiteBalanceGainsReading(
                red: Double(gains.redGain), green: Double(gains.greenGain), blue: Double(gains.blueGain)),
            whiteBalanceMode: device.whiteBalanceMode == .locked ? .locked : .auto,
            zoomFactor: Double(device.videoZoomFactor), processingOn: processingOn(device: device, photoOutput: photoOutput),
            isReadyToCapture: photoOutput.captureReadiness == .ready,
            systemPressure: pressure(device.systemPressureState.level),
            isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
            torchLevel: device.hasTorch ? Double(device.torchLevel) : nil)
    }

    /// The processing features that are on, as the camera and the photo output report them.
    ///
    /// - Parameters:
    ///   - device: The attached camera.
    ///   - photoOutput: The photo output.
    private static func processingOn(device: AVCaptureDevice, photoOutput: AVCapturePhotoOutput) -> Set<ProcessingFeature> {
        var on: Set<ProcessingFeature> = []
        if photoOutput.maxPhotoQualityPrioritization != .speed { on.insert(.qualityPrioritization) }
        if photoOutput.isAppleProRAWEnabled { on.insert(.appleProRAW) }
        if photoOutput.isZeroShutterLagEnabled { on.insert(.zeroShutterLag) }
        if photoOutput.isResponsiveCaptureEnabled { on.insert(.responsiveCapture) }
        if photoOutput.isAutoDeferredPhotoDeliveryEnabled { on.insert(.deferredDelivery) }
        if photoOutput.isConstantColorEnabled { on.insert(.constantColor) }
        if photoOutput.isContentAwareDistortionCorrectionEnabled { on.insert(.contentAwareDistortionCorrection) }
        if device.isGeometricDistortionCorrectionEnabled { on.insert(.geometricDistortionCorrection) }
        return on
    }

    /// Converts the exposure mode.
    ///
    /// - Parameter mode: The camera's mode.
    private static func exposureMode(_ mode: AVCaptureDevice.ExposureMode) -> ExposureModeReading {
        switch mode {
        case .locked: .locked
        case .custom: .custom
        default: .auto
        }
    }

    /// Converts the focus mode.
    ///
    /// - Parameter mode: The camera's mode.
    private static func focusMode(_ mode: AVCaptureDevice.FocusMode) -> FocusModeReading {
        switch mode {
        case .locked: .locked
        case .autoFocus: .auto
        default: .continuousAuto
        }
    }

    /// Converts the autofocus range restriction.
    ///
    /// - Parameter restriction: The camera's restriction.
    private static func focusRange(_ restriction: AVCaptureDevice.AutoFocusRangeRestriction) -> FocusRangeReading {
        switch restriction {
        case .near: .near
        case .far: .far
        default: .none
        }
    }

    /// Converts the system pressure level. A level added in a later iOS reads as serious.
    ///
    /// - Parameter level: The camera's pressure level.
    private static func pressure(_ level: AVCaptureDevice.SystemPressureState.Level) -> SystemPressureReading {
        switch level {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        case .shutdown: .shutdown
        default: .serious
        }
    }
}

/// Receives the analysis video output's frames, lets through a few a second, and analyzes them.
///
/// `@unchecked Sendable`: frames arrive one at a time on the video queue, and the state set from
/// the session queue is behind a lock.
final class FrameAnalysisDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// What the analysis needs, whether the viewfinder mirrors, what the frames hold, and when the
    /// last frame was let through.
    private struct State {
        /// What to measure.
        var needs: LiveAnalysisNeeds = []
        /// Whether the viewfinder mirrors the picture (the front camera).
        var mirrored = false
        /// What the frames hold.
        var signal = HistogramSignal.preview
        /// Limits the analyses.
        var limiter = RateLimiter()
    }

    /// The state, set from the session queue and read on the video queue.
    private let state = OSAllocatedUnfairLock(initialState: State())

    /// Feeds the analyses.
    private let continuation: AsyncStream<FrameAnalysis>.Continuation

    /// Gives every frame to a viewfinder that draws the picture itself, while it wants them.
    private let frameFeed: PreviewFrameFeed

    /// The viewfinder's rotation, whose angle the analysis follows.
    private let rotation: PreviewRotation

    /// Creates the delegate.
    ///
    /// - Parameters:
    ///   - continuation: Feeds the analyses.
    ///   - rotation: The viewfinder's rotation.
    ///   - frameFeed: The feed of frames to a viewfinder that draws the picture itself.
    init(continuation: AsyncStream<FrameAnalysis>.Continuation, rotation: PreviewRotation, frameFeed: PreviewFrameFeed) {
        self.continuation = continuation
        self.rotation = rotation
        self.frameFeed = frameFeed
    }

    /// Changes what is measured.
    ///
    /// - Parameter needs: What to measure.
    func update(needs: LiveAnalysisNeeds) {
        state.withLock { $0.needs = needs }
    }

    /// Changes whether the viewfinder mirrors the picture.
    ///
    /// - Parameter mirrored: Whether it mirrors.
    func update(mirrored: Bool) {
        state.withLock { $0.mirrored = mirrored }
    }

    /// Changes what the frames hold.
    ///
    /// - Parameter signal: The preview, or the Log signal while the camera records Log.
    func update(signal: HistogramSignal) {
        state.withLock { $0.signal = signal }
    }

    /// Ends the analyses.
    func finish() {
        continuation.finish()
    }

    /// Gives the frame to a viewfinder that wants it, then analyzes it if an analysis is due.
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        if frameFeed.wantsFrames, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) {
            let mirrored = state.withLock { $0.mirrored }
            frameFeed.deliver(
                PreviewFrame(
                    pixelBuffer: pixelBuffer, rotationAngle: Double(rotation.previewAngle ?? 0), isMirrored: mirrored,
                    captureAngle: rotation.captureAngle.map { Double($0) }, time: sampleBuffer.presentationTimeStamp))
        }
        let now = ProcessInfo.processInfo.systemUptime
        let interval = LiveUpdateRate.interval(
            isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
            heat: HeatLevel(ProcessInfo.processInfo.thermalState))
        let due = state.withLock { state -> State? in
            guard !state.needs.isEmpty, state.limiter.shouldPass(at: now, interval: interval) else { return nil }
            return state
        }
        guard let due, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        guard let frame = Self.sample(pixelBuffer, withColor: due.needs.needsColor) else { return }
        let quarterTurns = Int(((rotation.previewAngle ?? 0) / 90).rounded())
        continuation.yield(
            FrameAnalysis(
                frame: frame.oriented(quarterTurns: quarterTurns, mirrored: due.mirrored), needs: due.needs, signal: due.signal))
    }

    /// Samples the brightness plane of a frame, and its color plane while the RGB waveform or the
    /// vectorscope is shown (issue #417).
    ///
    /// Privacy rule: the pixels are read in place for this one analysis; nothing is copied
    /// whole, stored or logged.
    ///
    /// - Parameters:
    ///   - pixelBuffer: The frame.
    ///   - withColor: Whether to sample the frame's color too.
    /// - Returns: The sampled grid, or `nil` for a frame whose brightness can't be read
    ///   (``LumaFormat``). It holds no color for a frame without a color plane or one that names
    ///   no standard for its values (``YCbCrMatrix``).
    private static func sample(_ pixelBuffer: CVPixelBuffer, withColor: Bool) -> LumaFrame? {
        guard let format = LumaFormat(pixelFormat: CVPixelBufferGetPixelFormatType(pixelBuffer)) else { return nil }
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) else { return nil }
        let plane = LumaPlane(
            width: CVPixelBufferGetWidthOfPlane(pixelBuffer, 0), height: CVPixelBufferGetHeightOfPlane(pixelBuffer, 0),
            bytesPerRow: CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0), isVideoRange: format.isVideoRange,
            bytesPerSample: format.bytesPerSample
        ) { offset in
            // LumaSampler reads only offsets inside the plane (tested), so each read is in bounds.
            base.load(fromByteOffset: offset, as: UInt8.self)
        }
        return LumaSampler.sample(plane, chroma: withColor ? chromaPlane(of: pixelBuffer, format: format) : nil)
    }

    /// The color plane of a frame whose base address is locked.
    ///
    /// - Parameters:
    ///   - pixelBuffer: The frame, locked for reading.
    ///   - format: How the frame stores its values.
    /// - Returns: `nil` for a frame without a second plane, or one that names no standard the
    ///   scopes know.
    private static func chromaPlane(of pixelBuffer: CVPixelBuffer, format: LumaFormat) -> ChromaPlane? {
        guard CVPixelBufferGetPlaneCount(pixelBuffer) > 1, let base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 1),
            let matrix = YCbCrMatrix(attachment: CVBufferCopyAttachment(pixelBuffer, kCVImageBufferYCbCrMatrixKey, nil) as? String)
        else { return nil }
        return ChromaPlane(
            width: CVPixelBufferGetWidthOfPlane(pixelBuffer, 1), height: CVPixelBufferGetHeightOfPlane(pixelBuffer, 1),
            bytesPerRow: CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 1), isVideoRange: format.isVideoRange,
            bytesPerSample: format.bytesPerSample, matrix: matrix
        ) { offset in
            // LumaSampler reads only offsets inside the plane (tested), so each read is in bounds.
            base.load(fromByteOffset: offset, as: UInt8.self)
        }
    }
}
