import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Record pressed while the camera is still being set up for a change (issue #22): iOS ends a recording
/// whose camera is set up again, so the recording waits for the change.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct RecordingDuringChangeTests {
    /// What a person changes just before record is pressed.
    enum Change: CaseIterable, Sendable {
        case format, stabilization, sound, frameRate, look, lens, mode
    }

    /// Where the change is when record is pressed.
    enum Moment: CaseIterable, Sendable {
        /// The microphone access is being read: the camera still runs as before.
        case microphone
        /// The camera is being set up.
        case camera
    }

    /// Every change and moment, except a lens at the first: a new lens reads no access.
    nonisolated static let cases = Change.allCases.flatMap { change in Moment.allCases.map { (change, $0) } }.filter { $0 != (.lens, .microphone) }

    /// Makes a change, and returns once the camera has it.
    private static func make(_ change: Change, in model: CameraModel, style: PictureStyle.ID) async {
        var settings = model.video.settings
        switch change {
        case .format: settings.format = .appleLogProRes422
        case .stabilization: settings.stabilization = .standard
        case .sound: settings.recordsSound = false
        case .frameRate: settings.frameRate = 60
        case .look:
            model.saveSettings.chosenPictureStyle = style
            model.followVideoLook()
            await model.videoLookChange?.value
            return
        case .lens: return await model.send(.selectLens("tele"))
        case .mode: return await model.send(.video(.setMode(.video)))
        }
        await model.send(.video(.setSettings(settings)))
    }

    /// A camera whose standard video has a level of stabilization.
    private static func backend() -> ScriptedVideoBackend {
        let standard = VideoFixture.option(.standard, levels: [.standard: [24, 30, 60]])
        return ScriptedVideoBackend(
            recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(.appleLogProRes422), standard], "tele": [standard]]))
    }

    /// A model in Video, and two styles, whose waits never run out: a busy Mac's clock ends none.
    private static func model(_ backend: ScriptedVideoBackend) async throws -> (CameraModel, [PictureStyle]) {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        model.video.options = VideoFixture.app
        model.video.saver = FakeRecordingSaver()
        return try await VideoModelTests.styledModel(backend, model: model)
    }

    /// The recording starts once, after the change, with what was changed; a second press during the wait
    /// starts no other, and nothing sets the camera up again once it records.
    @Test(arguments: cases)
    func aRecordingWaitsForTheChange(_ change: Change, _ moment: Moment) async throws {
        let backend = Self.backend(), gate = Gate(), counts = Gate()
        let (model, styles) = try await Self.model(backend)
        if change == .mode { await model.send(.video(.setMode(.photo))) }
        let before = await backend.videoStarts.last
        switch moment {
        case .microphone: await backend.setOnNextMicrophoneRead { await gate.pass() }
        case .camera:
            await backend.setOnNextVideoStart {
                await gate.pass()
                return nil
            }
        }
        let changing = Task { await Self.make(change, in: model, style: styles[0].id) }
        while await gate.waitingCount == 0 { await Task.yield() }
        let presses = (1...2).map { _ in
            Task {
                await model.send(.video(.startRecording))
                await counts.pass()
            }
        }
        for _ in 0..<50 { await Task.yield() }
        #expect(await backend.recordingStarts == 0, "the camera is still being set up")
        #expect(!model.video.state.isActive)
        // An interface shows that the press was taken, and the shutter takes no other.
        #expect(model.video.waitsToStart)
        #expect(!model.canPressShutter)
        await gate.open()
        await changing.value
        while await counts.waitingCount < 2 { await Task.yield() }
        await counts.open()
        for press in presses { await press.value }
        #expect(await backend.recordingStarts == 1)
        #expect(!model.video.waitsToStart && model.canPressShutter)
        #expect(model.video.state.isRecordingOrPaused)
        let starts = await backend.videoStarts
        #expect(starts.last == model.runningVideoRequest)
        #expect(change == .mode || starts.last != before, "the recording has the change")
        // The camera had the change before the recording, and isn't set up again during it.
        #expect(await backend.videoStartsBeforeRecording == starts.count)
    }

    /// A change the camera refuses isn't followed by a recording, and the press is answered.
    @Test func aChangeThatFailsSaysThatNothingWasRecorded() async throws {
        let backend = Self.backend(), gate = Gate()
        let (model, styles) = try await Self.model(backend)
        await backend.setOnNextVideoStart {
            await gate.pass()
            return .configurationFailed
        }
        let changing = Task { await Self.make(.frameRate, in: model, style: styles[0].id) }
        while await gate.waitingCount == 0 { await Task.yield() }
        let press = Task { await model.startRecording() }
        for _ in 0..<50 { await Task.yield() }
        // Every format is refused.
        await backend.setRecordable(VideoCapabilities(options: [:]))
        await gate.open()
        await changing.value
        await press.value
        #expect(model.sessionStatus == .failed(.configurationFailed))
        #expect(model.video.state == .failed(.startFailed, nil))
        #expect(await backend.recordingStarts == 0)
    }

    /// A change that takes longer than a person would wait ends the wait, and a recording can start later.
    @Test func aChangeThatTakesTooLongEndsTheWait() async throws {
        let backend = Self.backend(), gate = Gate(), clock = Gate()
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, sleep: { _ in await clock.pass() })
        model.video.options = VideoFixture.app
        model.video.saver = FakeRecordingSaver()
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        await backend.setOnNextMicrophoneRead { await gate.pass() }
        var settings = model.video.settings
        settings.frameRate = 60
        let changing = Task { await model.send(.video(.setSettings(settings))) }
        while await gate.waitingCount == 0 { await Task.yield() }
        let press = Task { await model.startRecording() }
        while await clock.waitingCount == 0 { await Task.yield() }
        #expect(!model.canPressShutter)
        await clock.open()
        await press.value
        #expect(!model.video.waitsToStart && model.canPressShutter)
        #expect(model.video.state == .failed(.startFailed, nil))
        #expect(await backend.recordingStarts == 0)
        await gate.open()
        await changing.value
        await model.startRecording()
        #expect(await backend.recordingStarts == 1)
        #expect(model.video.plan?.frameRate == 60)
    }

    /// Record pressed while the camera changes to Photo records nothing, and says nothing about it.
    @Test func aChangeToPhotoDropsThePress() async throws {
        let backend = Self.backend(), gate = Gate()
        let (model, styles) = try await Self.model(backend)
        await backend.setOnNextVideoStart {
            await gate.pass()
            return nil
        }
        let changing = Task { await Self.make(.frameRate, in: model, style: styles[0].id) }
        while await gate.waitingCount == 0 { await Task.yield() }
        let press = Task { await model.startRecording() }
        for _ in 0..<50 { await Task.yield() }
        let leaving = Task { await model.send(.video(.setMode(.photo))) }
        for _ in 0..<50 { await Task.yield() }
        await gate.open()
        await changing.value
        await leaving.value
        await press.value
        #expect(model.video.state == .idle)
        #expect(await backend.recordingStarts == 0)
    }

    /// What began while the microphone access was read isn't disturbed: the change waits for its end.
    @Test func aChangeLooksAgainBeforeItSetsUpTheCamera() async throws {
        let backend = Self.backend(), gate = Gate()
        let (model, styles) = try await Self.model(backend)
        let count = await backend.videoStarts.count
        await backend.setOnNextMicrophoneRead { await gate.pass() }
        let changing = Task { await Self.make(.frameRate, in: model, style: styles[0].id) }
        while await gate.waitingCount == 0 { await Task.yield() }
        model.video.state = .recording(since: .now)
        await gate.open()
        await changing.value
        #expect(await backend.videoStarts.count == count)
        model.video.state = .idle
        await waitUntil { model.runningVideoRequest?.plan.frameRate == 60 }
        #expect(await backend.videoStarts.count == count + 1)
    }

    /// The watch's and Siri's start waits too, also after a countdown.
    @Test func anAssistantsStartWaitsForTheChange() async throws {
        let backend = Self.backend(), gate = Gate()
        let (model, styles) = try await Self.model(backend)
        await backend.setOnNextMicrophoneRead { await gate.pass() }
        let changing = Task { await Self.make(.format, in: model, style: styles[0].id) }
        while await gate.waitingCount == 0 { await Task.yield() }
        let start = Task { await model.startRecording(afterSeconds: 0) }
        for _ in 0..<50 { await Task.yield() }
        #expect(await backend.recordingStarts == 0)
        await gate.open()
        await changing.value
        #expect(await start.value == .started)
        #expect(model.video.plan?.format == .appleLogProRes422)
    }
}
