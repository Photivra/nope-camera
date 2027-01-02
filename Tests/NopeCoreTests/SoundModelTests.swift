import Foundation
import Testing

@testable import NopeCore

/// Sound in the camera model: when events count, when controls are sent and when microphones are
/// looked for.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct SoundModelTests {
    private static let builtIn = Microphone(id: "builtIn", name: "Built-in", kind: .builtIn)
    private static let status = SoundStatus(
        microphones: [builtIn], currentMicrophoneID: "builtIn", inputGain: 0.5, headphones: .wired,
        supportsStereo: true)
    private static let loud = SoundEvent.levels(SoundLevels(peaks: [0], isClipping: true))

    /// A model running in Video with the settings.
    private static func model(
        _ backend: ScriptedSoundBackend, settings: VideoSettings? = nil
    ) async -> CameraModel {
        let model = VideoModelTests.model(backend)
        if let settings { model.video.settings = settings }
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        return model
    }

    /// The simulated camera, with one lens that records.
    private static func simulated() -> SimulatedCaptureBackend {
        SimulatedCaptureBackend(
            permission: .authorized, capabilities: CameraModelTests.oneLens, recordable: VideoFixture.capabilities,
            capturePreference: .bayerRAWWhereAvailable)
    }

    /// The settings a model has, changed.
    private static func settings(_ change: (inout VideoSettings) -> Void) -> VideoSettings {
        var settings = VideoModelTests.model(ScriptedVideoBackend()).video.settings
        change(&settings)
        return settings
    }

    @Test func eventsReachTheModelWhileTheCameraRunsWithSound() async {
        let backend = ScriptedSoundBackend()
        let model = await Self.model(backend)
        backend.emit(.status(Self.status))
        backend.emit(Self.loud)
        backend.finish()
        await model.observeSound()
        #expect(model.video.sound.status == Self.status)
        #expect(model.video.sound.status?.currentMicrophone == Self.builtIn)
        #expect(model.video.sound.meter.isClipped)
        await model.send(.video(.clearClipping))
        #expect(!model.video.sound.meter.isClipped)
        await model.send(.video(.setMode(.photo)))
        #expect(model.video.sound.status == nil && model.video.sound.meter == SoundMeter())
        model.video.sound.handle(Self.loud, at: .now)
        #expect(model.video.sound.meter == SoundMeter(), "an event that came too late")
    }

    @Test func aStoppedCameraShowsNoLevels() async {
        let backend = Self.simulated()
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        model.video.sound.handle(Self.loud, at: .now)
        #expect(model.video.sound.meter.isClipped)
        backend.emit(.heat(.critical))
        backend.finishEvents()
        await model.observeEvents()
        #expect(model.sessionStatus == .pausedForHeat)
        #expect(model.video.sound.meter == SoundMeter() && model.video.sound.status == nil)
    }

    @Test func aCameraWithoutSoundEventsIsLeftAlone() async {
        let model = VideoModelTests.model(ScriptedVideoBackend())
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        await model.observeSound()
        await model.send(.video(.findMicrophones))
        #expect(model.video.sound.status == nil)
    }

    @Test func controlsAreSentAtTheStartAndWhenTheyChange() async {
        let backend = ScriptedSoundBackend()
        let model = await Self.model(backend)
        #expect(await backend.applied == [SoundControls(model.video.settings)])
        await model.send(.video(.setSettings(model.video.settings)))
        #expect(await backend.applied.count == 1, "nothing changed")
        await model.send(.video(.startRecording))
        var louder = model.video.settings
        louder.inputGain = 0.75
        louder.monitorsSound = true
        louder.monitorVolume = 0.25
        await model.send(.video(.setSettings(louder)))
        let last = await backend.applied.last
        #expect(last?.inputGain == 0.75 && last?.monitors == true && last?.monitorVolume == 0.25)
        #expect(model.video.state.isActive, "the recording goes on")
        #expect(await backend.videoStarts == 1)
    }

    @Test func withoutSoundNothingIsSent() async {
        let backend = ScriptedSoundBackend()
        let model = await Self.model(backend, settings: Self.settings { $0.recordsSound = false })
        await model.send(.video(.findMicrophones))
        #expect(await backend.applied.isEmpty)
        #expect(await backend.searches == 0)
        #expect(model.video.noSoundReason == .turnedOff)
    }

    @Test func microphonesAreLookedForOnlyWhileNothingRecords() async {
        let backend = ScriptedSoundBackend()
        let model = await Self.model(backend)
        await model.send(.video(.findMicrophones))
        #expect(await backend.searches == 1)
        await model.send(.video(.startRecording))
        await model.send(.video(.findMicrophones))
        #expect(await backend.searches == 1)
        #expect(!CameraIntent.video(.findMicrophones).isActivity)
        #expect(CameraIntent.video(.clearClipping).isActivity)
    }

    @Test func theClipMarkIsClearedWhenTheRecordingEnds() async {
        let backend = ScriptedSoundBackend()
        let model = await Self.model(backend)
        for finish in [
            { model.video.didFinish(VideoModelTests.movie()) }, { model.video.didFail(.recordingFailed) },
        ] {
            await model.send(.video(.startRecording))
            model.video.sound.handle(Self.loud, at: .now)
            #expect(model.video.state.isActive && model.video.sound.meter.isClipped)
            finish()
            #expect(!model.video.sound.meter.isClipped)
            await model.video.save?.value
            await model.send(.video(.dismissResult))
        }
    }

    @Test func aMicrophoneThatIsGoneIsReported() async {
        let backend = ScriptedSoundBackend()
        let model = await Self.model(backend)
        let sound = model.video.sound
        let gone = Self.settings { $0.microphoneID = "usb" }
        #expect(!sound.chosenMicrophoneIsMissing(gone), "not known yet")
        sound.handle(.status(Self.status), at: .now)
        #expect(sound.chosenMicrophoneIsMissing(gone))
        #expect(!sound.chosenMicrophoneIsMissing(Self.settings { $0.microphoneID = "builtIn" }))
        #expect(!sound.chosenMicrophoneIsMissing(Self.settings { $0.microphoneID = nil }))
    }

    /// What the camera said of uncompressed sound is kept by format, also without sound, until it says
    /// something else.
    @Test func formatsWithoutUncompressedSoundAreRemembered() async {
        let sound = await Self.model(ScriptedSoundBackend()).video.sound
        func report(_ uncompressedSound: [VideoFormat: Bool]) {
            sound.handle(
                .status(
                    SoundStatus(
                        microphones: [], currentMicrophoneID: nil, inputGain: nil, headphones: .none, supportsStereo: true,
                        uncompressedSound: uncompressedSound)), at: .now)
        }
        sound.handle(.status(Self.status), at: .now)
        #expect(sound.formatsWithoutUncompressedSound.isEmpty, "not known yet")
        report([.standard: false, .appleLogProRes: true])
        #expect(sound.formatsWithoutUncompressedSound == [.standard])
        sound.cameraChanges(recordsSound: false)
        #expect(sound.status == nil && sound.formatsWithoutUncompressedSound == [.standard])
        sound.cameraChanges(recordsSound: true)
        report([.standard: true, .appleLogProRes: false])
        #expect(sound.formatsWithoutUncompressedSound == [.appleLogProRes])
    }

    /// A direction is offered for the built-in microphones only, and says when it has no stereo.
    @Test func directionsBelongToTheBuiltInMicrophones() {
        let options = [
            MicrophoneDirectionOption(direction: .front, supportsStereo: true),
            MicrophoneDirectionOption(direction: .bottom, supportsStereo: false),
        ]
        let status = SoundStatus(
            microphones: [Self.builtIn], currentMicrophoneID: "builtIn", inputGain: nil, headphones: .none,
            supportsStereo: true, directions: options)
        #expect(Self.status.directions.isEmpty, "none unless the camera reports them")
        for (id, offered) in [(nil, options), ("builtIn", options), ("usb", [])] {
            #expect(status.offeredDirections(Self.settings { $0.microphoneID = id }) == offered)
        }
        for (direction, isMono) in [(nil, false), (.front, false), (.back, false), (.bottom, true)] as [(MicrophoneDirection?, Bool)] {
            #expect(status.directionRecordsOnlyMono(Self.settings { $0.microphoneDirection = direction }) == isMono)
        }
        let external = Self.settings {
            $0.microphoneID = "usb"
            $0.microphoneDirection = .bottom
        }
        #expect(!status.directionRecordsOnlyMono(external))
    }

    /// A new direction starts the camera again, as another microphone does.
    @Test func aDirectionReachesTheCamera() async throws {
        let model = await Self.model(ScriptedSoundBackend())
        #expect(model.runningVideoRequest?.microphoneDirection == nil)
        var settings = model.video.settings
        settings.microphoneDirection = .back
        await model.send(.video(.setSettings(settings)))
        #expect(model.runningVideoRequest?.microphoneDirection == .back)
    }

    @Test func theReasonForNoSoundIsNamed() {
        let video = VideoModelTests.model(ScriptedVideoBackend()).video
        video.microphoneAccess = .notDetermined
        #expect(video.noSoundReason == nil, "iOS asks first")
        video.microphoneAccess = .denied
        #expect(video.noSoundReason == .microphoneDenied)
        video.settings = Self.settings { $0.recordsSound = false }
        #expect(video.noSoundReason == .turnedOff)
        video.settings = Self.settings { $0.isTimeLapse = true }
        #expect(video.noSoundReason == .timeLapse)
    }

    @Test func theSimulatedCameraReportsSound() async {
        let backend = Self.simulated()
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        await model.send(.video(.findMicrophones))
        backend.finishEvents()
        await model.observeSound()
        #expect(model.video.sound.status == SimulatedCaptureBackend.placeholderSoundStatus)
        #expect(model.video.sound.meter.channels.map(\.level) == [-24, -30])
    }
}

/// A camera whose sound events a test sends, and that records the sound calls it gets.
actor ScriptedSoundBackend: SoundCaptureBackend {
    nonisolated let capturePreference = CapturePreference.bayerRAWWhereAvailable
    nonisolated let events = AsyncStream<CaptureEvent> { $0.finish() }
    nonisolated let soundEvents: AsyncStream<SoundEvent>
    nonisolated let previewSource: (any CameraPreviewSource)? = nil
    private nonisolated let continuation: AsyncStream<SoundEvent>.Continuation

    private(set) var applied: [SoundControls] = []
    private(set) var searches = 0
    private(set) var videoStarts = 0

    init() { (soundEvents, continuation) = AsyncStream.makeStream(of: SoundEvent.self) }

    nonisolated func emit(_ event: SoundEvent) { continuation.yield(event) }
    nonisolated func finish() { continuation.finish() }

    func applySound(_ controls: SoundControls) async { applied.append(controls) }
    func findMicrophones() async { searches += 1 }

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities {
        DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")])
    }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {}
    func stopSession() async {}
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto { throw .captureFailed }
    func videoCapabilities() async -> VideoCapabilities { VideoFixture.capabilities }
    func microphoneAccess() async -> MicrophoneAccess { .allowed }
    func requestMicrophoneAccess() async -> MicrophoneAccess { .allowed }
    func startVideoSession(_ request: VideoRequest) async throws(CaptureError) { videoStarts += 1 }
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {}
    func stopRecording() async {}
}
