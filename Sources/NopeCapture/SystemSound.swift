import AVFoundation
import NopeCore
import os

// Hardware adapter: every call here needs a microphone and an audio route, so this file is listed
// in scripts/coverage-exclusions.txt and verified on a device (docs/TESTING.md, "On-device checks").
// Decisions are made in tested files: SoundSessionRules (options, headphones, the list),
// SoundPeaks and SoundAccumulator (levels), SoundMonitorQueue (what is played) and SoundEncoding (how a
// file the app writes holds the sound).

/// The sound side of ``SystemVideo``: the app's audio session, the level meter's copy of the sound
/// and the headphones (docs/plans/1.3.0.md, groups VA and VI).
///
/// All of it exists only while a microphone is in the capture session. The sound is measured and
/// played, never kept, and no name or identifier of a microphone is logged or written to a file.
///
/// `@unchecked Sendable`: every mutable property is confined to the session `queue`; `SoundTap`
/// has a queue of its own.
final class SystemSound: @unchecked Sendable {
    /// The levels and the changes of the microphone and headphones.
    let events: AsyncStream<SoundEvent>

    /// Feeds ``events``.
    private let continuation: AsyncStream<SoundEvent>.Continuation

    /// The capture session, owned by ``SystemCaptureHardware``.
    private let session: AVCaptureSession

    /// The session queue.
    private let queue: DispatchQueue

    /// Logs failures without values.
    private let logger: Logger

    /// Receives the sound.
    private let output = AVCaptureAudioDataOutput()

    /// Measures and plays the sound.
    private let tap: SoundTap

    /// The queue the sound arrives on.
    private let soundQueue: DispatchQueue

    /// The app's audio session.
    private let audio = AVAudioSession.sharedInstance()

    /// Whether a microphone is in the capture session. Queue-confined.
    private var isAttached = false

    /// Whether the capture input supports stereo. Queue-confined.
    private var stereoIsSupported = false

    /// Whether a movie is being written, so the microphone must not change. Queue-confined.
    private var isRecording = false

    /// The chosen microphone, or `nil` for iOS's choice. Queue-confined.
    private var microphoneID: String?

    /// The built-in microphones' chosen direction, or `nil` for iOS's choice. Queue-confined.
    private var direction: MicrophoneDirection?

    /// The channels to record. Queue-confined.
    private var channels = VideoSettings.SoundChannels.mono

    /// Whether the camera in use faces the person holding the device. Queue-confined.
    private var usesFrontCamera = false

    /// Whether the app chose a data source, so that iOS's choice is given back later. Queue-confined.
    private var choseSource = false

    /// The data source the app set the stereo pattern on, and the pattern preferred before, which is
    /// given back for mono; `nil` while none is set. Queue-confined.
    private var stereoSource: (source: AVAudioSessionDataSourceDescription, pattern: AVAudioSession.PolarPattern?)?

    /// The options last set. Queue-confined.
    private var options: AVAudioSession.CategoryOptions?

    /// Whether the system's sound processing for video is asked for; the least processing until
    /// ``prepare(microphoneID:direction:channels:usesFrontCamera:rearAngle:systemProcessing:)`` says
    /// otherwise. Queue-confined.
    private var systemProcessing = false

    /// The mode last set. Queue-confined.
    private var mode: AVAudioSession.Mode?

    /// The inputs found by the last search. Queue-confined.
    private var found: [SoundPort] = []

    /// Whether uncompressed sound can be recorded, by the video formats set up so far. Queue-confined.
    private var uncompressedSound: [VideoFormat: Bool] = [:]

    /// The person's choices, or `nil` before the first. Queue-confined.
    private var controls: SoundControls?

    /// The gain each input had before the app changed it, by identifier. Queue-confined.
    private var originalGains: [String: Float] = [:]

    /// The audio session's notifications while a microphone is attached. Queue-confined.
    private var observers: [any NSObjectProtocol] = []

    /// Creates the sound side for a session.
    ///
    /// - Parameters:
    ///   - session: The capture session.
    ///   - queue: The session queue.
    ///   - soundQueueLabel: The label of the queue the sound arrives on.
    ///   - logger: The capture's log.
    init(session: AVCaptureSession, queue: DispatchQueue, soundQueueLabel: String, logger: Logger) {
        self.session = session
        self.queue = queue
        self.logger = logger
        (events, continuation) = AsyncStream.makeStream(of: SoundEvent.self)
        soundQueue = DispatchQueue(label: soundQueueLabel, qos: .userInitiated)
        tap = SoundTap(queue: soundQueue, continuation: continuation, logger: logger)
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
        continuation.finish()
    }

    // MARK: - The session

    /// Sets the audio session up for a microphone, before it is added to the capture session. Call
    /// only on `queue`.
    ///
    /// The capture session leaves the audio session alone from here on: its own configuration would
    /// undo the chosen microphone (`automaticallyConfiguresApplicationAudioSession`). A failure is
    /// logged and the recording goes on with what iOS gives.
    ///
    /// - Parameters:
    ///   - microphoneID: The chosen microphone, or `nil` for iOS's choice.
    ///   - direction: The built-in microphones' direction, or `nil` for iOS's choice, and in stereo
    ///     for the side of the camera in use.
    ///   - channels: The channels to record.
    ///   - usesFrontCamera: Whether the camera in use faces the person holding the device.
    ///   - rearAngle: How the device is held (``PreviewRotation/rearAngle``).
    ///   - systemProcessing: Whether the system processes the sound as for a video recording
    ///     (`VideoSettings.usesSystemSoundProcessing`); `false` asks for the least processing.
    func prepare(
        microphoneID: String?, direction: MicrophoneDirection?, channels: VideoSettings.SoundChannels, usesFrontCamera: Bool,
        rearAngle: Double?, systemProcessing: Bool
    ) {
        self.microphoneID = microphoneID
        self.direction = direction
        self.channels = channels
        self.usesFrontCamera = usesFrontCamera
        // A change sets the category again with the new mode (``setOptions(bluetoothMicrophone:)``).
        self.systemProcessing = systemProcessing
        session.automaticallyConfiguresApplicationAudioSession = false
        chooseMicrophone()
        turnStereo(rearAngle: rearAngle)
        attempt("the audio session was not activated") { try audio.setActive(true) }
        // The start and stop haptics are otherwise silenced while a microphone is used.
        attempt("haptics were not allowed") { try audio.setAllowHapticsAndSystemSoundsDuringRecording(true) }
    }

    /// Adds the level meter's output, inside a configuration transaction, once the microphone is in
    /// the session. Call only on `queue`. A recording without a meter is still a recording, so a
    /// refusal is only logged.
    ///
    /// - Parameter stereoIsSupported: Whether the capture input supports stereo.
    func attach(stereoIsSupported: Bool) {
        isAttached = true
        self.stereoIsSupported = stereoIsSupported
        // The capture input's stereo choice, made since `prepare`, may have changed it.
        chooseDirection()
        if !session.outputs.contains(output) {
            if session.canAddOutput(output) {
                session.addOutput(output)
                output.setSampleBufferDelegate(tap, queue: soundQueue)
            } else {
                log("the level meter was refused")
            }
        }
        observe()
        applyControls()
        report()
    }

    /// Removes the output, inside a configuration transaction, and gives the audio session back once
    /// the transaction is committed, so other apps' sound can go on. Call only on `queue`.
    func detach() {
        if session.outputs.contains(output) { session.removeOutput(output) }
        sessionWasTornDown()
    }

    /// Ends the sound after the output left the session. Call only on `queue`.
    func sessionWasTornDown() {
        guard isAttached || options != nil else { return }
        isAttached = false
        isRecording = false
        controls = nil
        found = []
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        output.setSampleBufferDelegate(nil, queue: nil)
        soundQueue.async { self.tap.stop() }
        queue.async {
            // A new microphone may have been added meanwhile.
            guard !self.isAttached else { return }
            self.options = nil
            self.mode = nil
            self.attempt("the audio session was not given back") {
                try self.audio.setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }

    /// Records whether a movie is being written. Call only on `queue`.
    ///
    /// - Parameter isRecording: `false` lets a microphone connected meanwhile be used.
    func recordingChanged(_ isRecording: Bool) {
        self.isRecording = isRecording
        if !isRecording, isAttached { chooseMicrophone() }
    }

    /// Sets left and right by the way the device is held as a recording starts, as the picture's
    /// rotation is, so that both stay as they are until its end. Call only on `queue`, before
    /// ``recordingChanged(_:)``.
    ///
    /// - Parameter rearAngle: How the device is held (``PreviewRotation/rearAngle``).
    func recordingWillStart(rearAngle: Double?) {
        if !isRecording { turnStereo(rearAngle: rearAngle) }
    }

    /// Tells iOS which way the device is held, which stereo from the built-in microphones needs
    /// (`AVAudioSession.setPreferredInputOrientation(_:)`). Call only on `queue`.
    ///
    /// - Parameter rearAngle: How the device is held.
    private func turnStereo(rearAngle: Double?) {
        let orientation = SoundSessionRules.stereoOrientation(rearAngle: rearAngle)
        guard stereoSource != nil, audio.preferredInputOrientation != orientation else { return }
        attempt("the stereo orientation was not set") { try audio.setPreferredInputOrientation(orientation) }
    }

    // MARK: - A file the app writes

    /// The settings to try, in order, for the sound of a movie the app writes itself. Call only on `queue`.
    ///
    /// - Parameter uncompressed: Whether to ask for Linear PCM first.
    /// - Returns: None when no sound arrives here.
    func writerSettings(uncompressed: Bool) -> [[String: Any]] {
        guard session.outputs.contains(output),
            let recommended = output.recommendedAudioSettingsForAssetWriter(writingTo: .mov)
        else { return [] }
        return SoundEncoding.writerAttempts(
            uncompressed: uncompressed, recommended: recommended, source: tap.format.withLock { $0 })
    }

    /// Whether a movie the app writes itself can hold the sound as Linear PCM. Call only on `queue`, once the
    /// session is set up for the video format, which the answer depends on.
    ///
    /// - Returns: `false` when no sound arrives here.
    func writesUncompressed() -> Bool {
        // Nothing is written there: a writer makes its file only when it starts.
        let nowhere = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).mov")
        guard session.outputs.contains(output),
            let recommended = output.recommendedAudioSettingsForAssetWriter(writingTo: .mov),
            let settings = SoundEncoding.uncompressedSettings(recommended: recommended, source: tap.format.withLock { $0 }),
            let writer = try? AVAssetWriter(outputURL: nowhere, fileType: .mov)
        else { return false }
        return writer.canApply(outputSettings: settings, forMediaType: .audio)
    }

    /// Reports whether uncompressed sound can be recorded in the video format just set up. Call only on
    /// `queue`.
    ///
    /// - Parameters:
    ///   - offersUncompressed: Whether it can.
    ///   - format: The video format.
    func report(offersUncompressed: Bool, in format: VideoFormat) {
        uncompressedSound[format] = offersUncompressed
        report()
    }

    /// Hands every buffer of sound to a movie the app writes itself, as the microphone gave it.
    ///
    /// - Parameter receive: Takes the sound, or `nil` when there is no such movie.
    func forward(_ receive: (@Sendable (CMSampleBuffer) -> Void)?) {
        soundQueue.async { self.tap.receive = receive }
    }

    // MARK: - The microphone

    /// Asks for the chosen microphone, or leaves the choice to iOS when there is none or it isn't
    /// connected. Call only on `queue`.
    private func chooseMicrophone() {
        if options == nil { setOptions(bluetoothMicrophone: false) }
        var port = input(microphoneID)
        if port == nil, microphoneID != nil {
            // iOS lists Bluetooth microphones only while they may record.
            setOptions(bluetoothMicrophone: true)
            port = input(microphoneID)
        }
        let kind = port.map { SoundPort(id: $0.uid, name: $0.portName, type: $0.portType).microphone.kind }
        setOptions(bluetoothMicrophone: kind == .bluetooth)
        attempt("the microphone was not chosen") { try audio.setPreferredInput(port) }
        chooseDirection()
    }

    /// The built-in input, when its direction is the person's to choose.
    private var directedInput: AVAudioSessionPortDescription? {
        let builtIn = audio.availableInputs?.first { $0.portType == .builtInMic }
        return SoundSessionRules.usesDirection(chosenID: microphoneID, builtInID: builtIn?.uid) ? builtIn : nil
    }

    /// An input's data sources, as plain values, in iOS's order.
    ///
    /// - Parameter input: The input, or `nil`.
    /// - Returns: None where iOS lists none.
    private static func sources(of input: AVAudioSessionPortDescription?) -> [SoundSource] {
        (input?.dataSources ?? []).map {
            SoundSource(orientation: $0.orientation, supportsStereo: $0.supportedPolarPatterns?.contains(.stereo) ?? false)
        }
    }

    /// Asks the built-in microphones to record from the chosen direction, or gives the choice back to
    /// iOS. For stereo it sets the source's stereo pattern first, and the camera's side counts where no
    /// direction is chosen (Apple, "Capturing stereo audio from built-in microphones"). Nothing is set
    /// while the choice was always iOS's. Call only on `queue`.
    private func chooseDirection() {
        let input = directedInput, sources = Self.sources(of: input)
        let stereo = SoundSessionRules.stereoSource(channels, direction: direction, usesFrontCamera: usesFrontCamera, in: sources)
        let source = (stereo ?? SoundSessionRules.source(for: direction, in: sources)).flatMap { input?.dataSources?[$0] }
        setStereo(on: stereo == nil ? nil : source)
        guard let input, source != nil || choseSource else { return }
        choseSource = source != nil
        guard input.preferredDataSource?.dataSourceID != source?.dataSourceID else { return }
        attempt("the microphone's direction was not chosen") { try input.setPreferredDataSource(source) }
    }

    /// Sets the stereo pattern on a data source, and gives another one its own pattern back. Call only
    /// on `queue`.
    ///
    /// - Parameter source: The data source, or `nil` for mono.
    private func setStereo(on source: AVAudioSessionDataSourceDescription?) {
        if let (old, pattern) = stereoSource, old.dataSourceID != source?.dataSourceID {
            attempt("the microphone's pattern was not given back") { try old.setPreferredPolarPattern(pattern) }
            stereoSource = nil
        }
        guard let source else { return }
        let pattern = source.preferredPolarPattern
        if stereoSource == nil { stereoSource = (source, pattern == .stereo ? nil : pattern) }
        guard pattern != .stereo else { return }
        attempt("stereo was not chosen") { try source.setPreferredPolarPattern(.stereo) }
    }

    /// Whether to ask the capture input for stereo. Call only on `queue`, after
    /// ``prepare(microphoneID:direction:channels:usesFrontCamera:rearAngle:systemProcessing:)``.
    ///
    /// - Parameter channels: The person's choice.
    /// - Returns: `false` where the chosen direction has none.
    func asksForStereo(_ channels: VideoSettings.SoundChannels) -> Bool {
        let sources = Self.sources(of: directedInput)
        return SoundSessionRules.asksForStereo(
            channels, source: SoundSessionRules.source(for: direction, in: sources).map { sources[$0] })
    }

    /// An available input.
    ///
    /// - Parameter id: Its identifier.
    /// - Returns: `nil` when it isn't available.
    private func input(_ id: String?) -> AVAudioSessionPortDescription? {
        audio.availableInputs?.first { $0.uid == id }
    }

    /// Sets the category and the mode for recording and monitoring, unless they are set already: setting them
    /// interrupts the sound for a moment.
    ///
    /// - Parameter bluetoothMicrophone: Whether a Bluetooth microphone may record.
    private func setOptions(bluetoothMicrophone: Bool) {
        let wanted = SoundSessionRules.options(bluetoothMicrophone: bluetoothMicrophone)
        let wantedMode = SoundSessionRules.mode(systemProcessing: systemProcessing)
        guard options != wanted || mode != wantedMode else { return }
        options = wanted
        mode = wantedMode
        // Honesty: the mode decides how much iOS processes the sound (``SoundSessionRules/mode(systemProcessing:)``).
        attempt("the audio category was refused") {
            try audio.setCategory(.playAndRecord, mode: wantedMode, options: wanted)
        }
    }

    /// Looks for every microphone and reports them. Call only on `queue`.
    func findMicrophones() {
        guard isAttached, !isRecording else { return }
        setOptions(bluetoothMicrophone: true)
        found = inputs()
        chooseMicrophone()
        report()
    }

    /// The available inputs, as plain values.
    private func inputs() -> [SoundPort] {
        (audio.availableInputs ?? []).map { SoundPort(id: $0.uid, name: $0.portName, type: $0.portType) }
    }

    // MARK: - Gain and headphones

    /// Applies the person's choices. Call only on `queue`.
    ///
    /// - Parameter controls: The choices.
    func apply(_ controls: SoundControls) {
        guard isAttached else { return }
        self.controls = controls
        applyControls()
        report()
    }

    /// Applies the last choices to the microphone and headphones in use.
    private func applyControls() {
        guard let controls else { return }
        if audio.isInputGainSettable, let id = audio.currentRoute.inputs.first?.uid {
            if let gain = controls.inputGain {
                if originalGains[id] == nil { originalGains[id] = audio.inputGain }
                attempt("the input gain was refused") { try audio.setInputGain(Float(gain)) }
            } else if let original = originalGains.removeValue(forKey: id) {
                attempt("the input gain was not restored") { try audio.setInputGain(original) }
            }
        }
        // Never to the speaker, which the microphones would record.
        let plays = controls.monitors && headphones != .none
        let volume = plays ? Float(controls.monitorVolume ?? 1) : nil
        soundQueue.async { self.tap.setMonitorVolume(volume) }
    }

    /// The headphones connected.
    private var headphones: Headphones {
        SoundSessionRules.headphones(audio.currentRoute.outputs.map(\.portType))
    }

    /// Reports the microphones, the gain and the headphones.
    private func report() {
        let input = audio.currentRoute.inputs.first
        continuation.yield(
            .status(
                SoundStatus(
                    microphones: SoundSessionRules.microphones(available: inputs(), found: found),
                    currentMicrophoneID: input?.uid,
                    inputGain: audio.isInputGainSettable ? Double(audio.inputGain) : nil, headphones: headphones,
                    supportsStereo: SoundSessionRules.supportsStereo(
                        input: input?.portType, modeIsSupported: stereoIsSupported),
                    directions: input?.portType == .builtInMic
                        ? SoundSessionRules.directions(Self.sources(of: directedInput)) : [],
                    uncompressedSound: uncompressedSound)))
    }

    // MARK: - Changes

    /// Observes the route and interruptions, once. Call only on `queue`.
    private func observe() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVAudioSession.routeChangeNotification, object: audio, queue: nil) { [weak self] note in
                let value = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                let reason = value.flatMap(AVAudioSession.RouteChangeReason.init)
                self?.onQueue { $0.routeChanged(reason) }
            },
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: audio, queue: nil) { [weak self] note in
                let value = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                guard value.flatMap(AVAudioSession.InterruptionType.init) == .ended else { return }
                self?.onQueue { sound in
                    sound.attempt("the audio session was not activated again") { try sound.audio.setActive(true) }
                    sound.routeChanged(nil)
                }
            },
        ]
    }

    /// Runs work on `queue`, unless the microphone is gone by then.
    ///
    /// - Parameter work: The work.
    private func onQueue(_ work: @escaping @Sendable (SystemSound) -> Void) {
        queue.async { if self.isAttached { work(self) } }
    }

    /// Follows a microphone or headphones that were connected or disconnected. The microphone isn't
    /// changed by the app during a recording. Call only on `queue`.
    ///
    /// - Parameter reason: Why the route changed.
    private func routeChanged(_ reason: AVAudioSession.RouteChangeReason?) {
        if reason == .oldDeviceUnavailable { found = [] }
        if reason == .newDeviceAvailable || reason == .oldDeviceUnavailable, !isRecording { chooseMicrophone() }
        // The engine is bound to the old route: it starts again with the next sound.
        soundQueue.async { self.tap.setMonitorVolume(nil) }
        applyControls()
        report()
    }

    // MARK: - Failures

    /// Runs a call of the audio session and logs a failure.
    ///
    /// - Parameters:
    ///   - failure: What failed: a fixed text, never a value.
    ///   - work: The call.
    private func attempt(_ failure: StaticString, _ work: () throws -> Void) {
        do { try work() } catch { log(failure) }
    }

    /// Logs a fixed text.
    ///
    /// - Parameter text: The text.
    private func log(_ text: StaticString) {
        let text = text.description
        logger.error("Sound: \(text, privacy: .private)")
    }
}

/// Measures the sound on its way to the movie, plays it to headphones, and hands it to a movie the app
/// writes itself. Nothing here changes it.
///
/// `@unchecked Sendable`: every mutable property is confined to `queue`, which the audio output
/// calls the delegate on.
private final class SoundTap: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// The queue the sound arrives on.
    private let queue: DispatchQueue

    /// Feeds the sound events.
    private let continuation: AsyncStream<SoundEvent>.Continuation

    /// Logs failures without values.
    private let logger: Logger

    /// Takes the sound for a movie the app writes itself, or `nil`. Set only on `queue`.
    var receive: (@Sendable (CMSampleBuffer) -> Void)?

    /// The format of the newest sound, or `nil` before the first. Read from any queue.
    let format = OSAllocatedUnfairLock<AudioStreamBasicDescription?>(initialState: nil)

    /// Collects the levels between two updates.
    private var accumulator = SoundAccumulator()

    /// The headphones' volume, or `nil` while nothing is played.
    private var volume: Float?

    /// The player, or `nil` until the first sound to play.
    private var player: SoundPlayer?

    /// Creates the tap.
    ///
    /// - Parameters:
    ///   - queue: The queue the sound arrives on.
    ///   - continuation: Where the levels are sent.
    ///   - logger: The capture's log.
    init(queue: DispatchQueue, continuation: AsyncStream<SoundEvent>.Continuation, logger: Logger) {
        self.queue = queue
        self.continuation = continuation
        self.logger = logger
    }

    /// Starts, changes or stops the playing. Call only on `queue`.
    ///
    /// - Parameter volume: From 0 to 1, or `nil` to stop.
    func setMonitorVolume(_ volume: Float?) {
        self.volume = volume
        if let volume { player?.setVolume(volume) } else { stopPlaying() }
    }

    /// Forgets the levels and stops the playing. Call only on `queue`.
    func stop() {
        accumulator = SoundAccumulator()
        format.withLock { $0 = nil }
        receive = nil
        volume = nil
        stopPlaying()
    }

    /// Stops the player.
    private func stopPlaying() {
        player?.stop()
        player = nil
    }

    /// Measures and plays one buffer of sound.
    func captureOutput(
        _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection
    ) {
        if let description = sampleBuffer.formatDescription?.audioStreamBasicDescription {
            format.withLock { $0 = description }
        }
        receive?(sampleBuffer)
        measure(sampleBuffer)
        guard let volume else { return }
        if player == nil {
            player = SoundPlayer(sampleBuffer, volume: volume, queue: queue)
            if player == nil {
                logger.error("Sound: the headphones could not be used")
                // Not tried again until the headphones or the choice change.
                self.volume = nil
            }
        }
        player?.play(sampleBuffer)
    }

    /// Sends the levels, when an update is due.
    ///
    /// - Parameter sampleBuffer: The sound.
    private func measure(_ sampleBuffer: CMSampleBuffer) {
        guard let format = sampleBuffer.formatDescription?.audioStreamBasicDescription,
            let layout = PCMLayout(
                bitsPerChannel: Int(format.mBitsPerChannel), isFloat: format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
                channelCount: Int(format.mChannelsPerFrame),
                isInterleaved: format.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0),
            let data = try? sampleBuffer.dataBuffer?.dataBytes(), let peaks = SoundPeaks(data, layout: layout)
        else { return }
        let process = ProcessInfo.processInfo
        let interval = SoundAccumulator.interval(
            isLowPowerMode: process.isLowPowerModeEnabled, heat: HeatLevel(process.thermalState))
        if let levels = accumulator.add(peaks, at: process.systemUptime, interval: interval) {
            continuation.yield(.levels(levels))
        }
    }
}

/// Plays the sound to the headphones with an audio engine.
///
/// `@unchecked Sendable`: every mutable property is confined to the sound's queue.
private final class SoundPlayer: @unchecked Sendable {
    /// The engine.
    private let engine = AVAudioEngine()

    /// Plays the buffers.
    private let node = AVAudioPlayerNode()

    /// Turns the microphone's samples into the engine's.
    private let converter: AVAudioConverter

    /// The sound's queue.
    private let queue: DispatchQueue

    /// The sound waiting to be played.
    private var waiting = SoundMonitorQueue()

    /// Starts the engine for the format of a buffer.
    ///
    /// - Parameters:
    ///   - sampleBuffer: The first sound.
    ///   - volume: The volume, from 0 to 1.
    ///   - queue: The sound's queue.
    /// - Returns: `nil` when the format or the engine is refused.
    init?(_ sampleBuffer: CMSampleBuffer, volume: Float, queue: DispatchQueue) {
        guard let description = sampleBuffer.formatDescription else { return nil }
        let input = AVAudioFormat(cmAudioFormatDescription: description)
        guard
            let output = AVAudioFormat(standardFormatWithSampleRate: input.sampleRate, channels: min(input.channelCount, 2)),
            let converter = AVAudioConverter(from: input, to: output)
        else { return nil }
        self.converter = converter
        self.queue = queue
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: output)
        node.volume = volume
        do { try engine.start() } catch { return nil }
        node.play()
    }

    /// Changes the volume. The recording isn't affected.
    ///
    /// - Parameter volume: From 0 to 1.
    func setVolume(_ volume: Float) {
        node.volume = volume
    }

    /// Stops the engine.
    func stop() {
        node.stop()
        engine.stop()
    }

    /// Plays one buffer, or leaves it out when it would be late.
    ///
    /// - Parameter sampleBuffer: The sound.
    func play(_ sampleBuffer: CMSampleBuffer) {
        let frames = AVAudioFrameCount(sampleBuffer.numSamples)
        let seconds = Double(frames) / converter.inputFormat.sampleRate
        let format = sampleBuffer.formatDescription?.audioStreamBasicDescription
        // A changed route stops the engine; the tap makes a new player for the new one.
        guard engine.isRunning, frames > 0, format?.mSampleRate == converter.inputFormat.sampleRate,
            format?.mChannelsPerFrame == converter.inputFormat.channelCount,
            let input = AVAudioPCMBuffer(pcmFormat: converter.inputFormat, frameCapacity: frames),
            let output = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: frames)
        else { return }
        input.frameLength = frames
        guard
            CMSampleBufferCopyPCMDataIntoAudioBufferList(
                sampleBuffer, at: 0, frameCount: Int32(frames), into: input.mutableAudioBufferList) == noErr,
            (try? converter.convert(to: output, from: input)) != nil, waiting.add(seconds)
        else { return }
        node.scheduleBuffer(output, completionCallbackType: .dataConsumed) { [weak self] _ in
            guard let self else { return }
            self.queue.async { self.waiting.played(seconds) }
        }
    }
}
