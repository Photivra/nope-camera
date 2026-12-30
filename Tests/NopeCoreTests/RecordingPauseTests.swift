import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Pausing a recording and going on in the same file (issue #22).
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct RecordingPauseTests {
    /// A model recording on a clock the test moves, in an app that allows a pause of one minute.
    struct Recording {
        let model: CameraModel
        let backend: ScriptedVideoBackend
        let saver: FakeRecordingSaver
        let clock: FakeClock
        let events: Task<Void, Never>
    }

    static func recording(
        _ backend: ScriptedVideoBackend = ScriptedVideoBackend(), timing: TimingOptions = TestConfiguration.secondTiming,
        settings: VideoSettings = .neutral, starts: Bool = true
    ) async -> Recording {
        let clock = FakeClock(), saver = FakeRecordingSaver()
        let model = CameraModel(driveOptions: .test, timingOptions: timing, backend: backend, saver: nil, clock: clock.clock)
        model.video.options = VideoFixture.app
        model.video.saver = saver
        await model.send(.start)
        await model.send(.video(.setSettings(settings)))
        await model.send(.video(.setMode(.video)))
        let events = Task { await model.observeEvents() }
        if starts { await model.send(.video(.startRecording)) }
        return Recording(model: model, backend: backend, saver: saver, clock: clock, events: events)
    }

    /// Only the time recorded counts, over two pauses.
    @Test func thePausedTimeIsNotCounted() async {
        let recording = await Self.recording()
        defer { recording.events.cancel() }
        let (model, clock) = (recording.model, recording.clock)
        let start = clock.now
        #expect(model.video.state == .recording(since: start) && model.offersRecordingPause)
        model.video.secondsLeftAtStart = 100
        clock.advance(by: 7)
        await model.send(.video(.pauseRecording))
        #expect(model.video.state == .paused(elapsed: .seconds(7)))
        #expect(model.video.state.isActive && !model.video.state.canStart && model.offersRecordingPause)
        #expect(model.lensChangeBlocker == .recording && model.cameraModeChangeBlocker == .recording)
        clock.advance(by: 20)
        #expect(model.recordingSecondsLeft(at: clock.now) == 93, "nothing is written meanwhile")
        await model.send(.video(.resumeRecording))
        #expect(model.video.state == .recording(since: start + .seconds(20)))
        clock.advance(by: 3)
        await model.send(.video(.pauseRecording))
        #expect(model.video.state == .paused(elapsed: .seconds(10)))
        #expect(await recording.backend.pauseCalls == [.pause, .resume, .pause])
    }

    /// Each is ignored where it has nothing to do.
    @Test func aPauseNeedsARecordingAndAResumeAPause() async {
        let recording = await Self.recording(starts: false)
        defer { recording.events.cancel() }
        let model = recording.model
        #expect(!model.offersRecordingPause)
        await model.send(.video(.pauseRecording))
        await model.send(.video(.resumeRecording))
        #expect(model.video.state == .idle)
        await model.send(.video(.startRecording))
        let state = model.video.state
        await model.send(.video(.resumeRecording))
        #expect(model.video.state == state)
        await model.send(.video(.pauseRecording))
        await model.send(.video(.pauseRecording))
        #expect(await recording.backend.pauseCalls == [.pause])
        await model.send(.video(.stopRecording))
        #expect(!model.offersRecordingPause)
        await model.send(.video(.resumeRecording))
        #expect(model.video.state == .stopping)
    }

    /// While the camera is still being told, another press does nothing, so the two never cross.
    @Test func aPressWhileTheCameraIsToldDoesNothing() async {
        let recording = await Self.recording()
        defer { recording.events.cancel() }
        let model = recording.model
        await recording.backend.setWhilePausing {
            await model.send(.video(.resumeRecording))
        }
        await model.send(.video(.pauseRecording))
        #expect(model.video.state == .paused(elapsed: .zero))
        #expect(await recording.backend.pauseCalls == [.pause])
    }

    /// The same while the camera is told to go on: a press then doesn't pause it again.
    @Test func aPressWhileTheCameraGoesOnDoesNothing() async {
        let recording = await Self.recording()
        defer { recording.events.cancel() }
        let model = recording.model
        await model.send(.video(.pauseRecording))
        await recording.backend.setWhileResuming {
            await model.send(.video(.pauseRecording))
        }
        await model.send(.video(.resumeRecording))
        guard case .recording = model.video.state else {
            Issue.record("the recording was paused again: \(model.video.state)")
            return
        }
        #expect(await recording.backend.pauseCalls == [.pause, .resume])
    }

    /// Video has a pause before, during and after a recording, so an interface can keep the button
    /// in place; Photo has none.
    @Test func videoHasAPauseAlsoWhileNothingRecords() async {
        let recording = await Self.recording(starts: false)
        defer { recording.events.cancel() }
        let model = recording.model
        #expect(model.hasRecordingPause && !model.offersRecordingPause)
        await model.send(.video(.startRecording))
        #expect(model.hasRecordingPause && model.offersRecordingPause)
        await model.send(.video(.stopRecording))
        #expect(model.hasRecordingPause && !model.offersRecordingPause)
        // The mode can't change until the recording is saved.
        recording.backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { !model.video.state.isActive }
        #expect(model.hasRecordingPause && !model.offersRecordingPause)
        await model.send(.video(.setMode(.photo)))
        #expect(!model.hasRecordingPause)
    }

    /// No pause in a time-lapse, with a camera that can't, or in an app that allows none.
    @Test func whereNoPauseIsOffered() async {
        var timeLapse = VideoSettings()
        timeLapse.isTimeLapse = true
        let recordings = [
            await Self.recording(settings: timeLapse), await Self.recording(ScriptedVideoBackend(pausesRecordings: false)),
            await Self.recording(timing: .test),
        ]
        for recording in recordings {
            #expect(!recording.model.offersRecordingPause)
            #expect(!recording.model.hasRecordingPause)
            await recording.model.send(.video(.pauseRecording))
            guard case .recording = recording.model.video.state else {
                Issue.record("\(recording.model.video.state)")
                return
            }
            #expect(await recording.backend.pauseCalls.isEmpty)
            recording.events.cancel()
        }
    }

    /// The record button, and every end by the app or the system, stops a paused recording and saves it.
    @Test func aPausedRecordingIsStoppedAndSaved() async {
        let cases: [(RecordingEnd, @MainActor (Recording) async -> Void)] = [
            (.person, { await $0.model.pressRecord() }),
            (.leftForeground, { await $0.model.send(.setInForeground(false)) }),
            (.tooHot, { $0.backend.emit(.heat(.critical)) }),
        ]
        for (end, act) in cases {
            let recording = await Self.recording()
            await recording.model.send(.video(.pauseRecording))
            await act(recording)
            await waitUntil { recording.model.video.state == .stopping }
            #expect(recording.model.video.pauseLimit == nil)
            recording.backend.emit(.recordingFinished(VideoModelTests.movie()))
            await waitUntil { if case .saved = recording.model.video.state { true } else { false } }
            #expect(await recording.saver.saved.map(\.end) == [end])
            recording.events.cancel()
        }
    }

    /// A camera that ends a paused recording by itself is heard.
    @Test func aPausedRecordingThatFailsSaysSo() async {
        let recording = await Self.recording()
        defer { recording.events.cancel() }
        await recording.model.send(.video(.pauseRecording))
        recording.backend.emit(.recordingFailed(.recordingFailed))
        await waitUntil { !recording.model.video.state.isActive }
        #expect(recording.model.video.state == .failed(.recordingFailed, .cameraStopped))
        #expect(recording.model.video.pauseLimit == nil)
    }

    /// A recording left paused is stopped and saved after the app's time, counted anew for each pause.
    @Test func aPauseThatLastsTooLongEndsTheRecording() async {
        let recording = await Self.recording()
        defer { recording.events.cancel() }
        let (model, clock) = (recording.model, recording.clock)
        await model.send(.video(.pauseRecording))
        await waitUntil { clock.pendingSleeps == 1 }
        clock.advance(by: 59)
        await model.send(.video(.resumeRecording))
        #expect(model.video.pauseLimit == nil)
        await waitUntil { clock.pendingSleeps == 0 }
        clock.advance(by: 100)
        await model.send(.video(.pauseRecording))
        await waitUntil { clock.pendingSleeps == 1 }
        clock.advance(by: 59)
        #expect(model.video.state == .paused(elapsed: .seconds(100)))
        clock.advance(by: 1)
        await waitUntil { model.video.state == .stopping }
        #expect(await waitUntilAsync { await recording.backend.recordingStops == 1 })
        recording.backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        #expect(await recording.saver.saved.map(\.end) == [.pausedTooLong])
    }

    /// The saved recording says how long it was paused in all; a pause it never went on after doesn't
    /// count, and the next recording starts anew.
    @Test func theSavedRecordingKnowsItsPauses() async {
        let recording = await Self.recording()
        defer { recording.events.cancel() }
        let (model, clock) = (recording.model, recording.clock)
        /// Ends the recording and waits for its save.
        func finish(_ count: Int) async {
            await model.send(.video(.stopRecording))
            recording.backend.emit(.recordingFinished(VideoModelTests.movie()))
            #expect(await waitUntilAsync { await recording.saver.saved.count == count })
            await waitUntil { if case .saved = model.video.state { true } else { false } }
        }
        for seconds in [20.0, 15] {
            await model.send(.video(.pauseRecording))
            clock.advance(by: seconds)
            await model.send(.video(.resumeRecording))
            clock.advance(by: 5)
        }
        await finish(1)
        // Paused once and stopped: the file is one unbroken take.
        await model.send(.video(.startRecording))
        await model.send(.video(.pauseRecording))
        clock.advance(by: 9)
        await finish(2)
        let plans = await recording.saver.saved.map(\.plan)
        #expect(plans.map(\.timePaused) == [.seconds(35), .zero])
        #expect(plans.map(\.wasPausedAndResumed) == [true, false])
        #expect(model.video.plan?.wasPausedAndResumed == false, "the next recording's plan has no pause")
    }

    /// The Photo button stays, and takes a photo of what the camera sees.
    @Test func aPhotoCanBeTakenWhilePaused() async {
        let recording = await Self.recording(ScriptedVideoBackend(photoFormat: PhotoWhileRecordingTests.heif))
        defer { recording.events.cancel() }
        #expect(recording.model.canTakePhotoWhileRecording)
        await recording.model.send(.video(.pauseRecording))
        #expect(recording.model.canTakePhotoWhileRecording)
    }

    /// A camera that says nothing about pauses has none, and is asked for none.
    @Test func aCameraCanLeavePausesOut() async {
        let plain = PlainVideoBackend()
        #expect(!plain.pausesRecordings)
        await plain.pauseRecording()
        await plain.resumeRecording()
        let simulated = SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable)
        #expect(simulated.pausesRecordings)
    }
}

/// A camera that records and implements only what it must.
private struct PlainVideoBackend: VideoCaptureBackend {
    let capturePreference = CapturePreference.bayerRAWWhereAvailable
    let events = AsyncStream<CaptureEvent> { $0.finish() }
    let previewSource: (any CameraPreviewSource)? = nil

    func currentPermission() async -> CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    func deviceCapabilities() async -> DeviceCapabilities { DeviceCapabilities(lenses: []) }
    func startSession(_ request: CaptureRequest) async throws(CaptureError) {}
    func stopSession() async {}
    func capturePhoto(_ request: CaptureRequest) async throws(CaptureError) -> CapturedPhoto { throw .notRunning }
    func videoCapabilities() async -> VideoCapabilities { .none }
    func microphoneAccess() async -> MicrophoneAccess { .denied }
    func requestMicrophoneAccess() async -> MicrophoneAccess { .denied }
    func startVideoSession(_ request: VideoRequest) async throws(CaptureError) {}
    func startRecording(
        metadata: [MovieMetadataItem], to file: URL?, readableWhileLocked: Bool, look: RecordingLook?
    ) async throws(RecordingError) {}
    func stopRecording() async {}
}
