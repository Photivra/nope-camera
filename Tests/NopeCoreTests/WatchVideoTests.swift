import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Video on the Apple Watch (issue #22): the messages, the camera's status, the phone's server and
/// the watch's model.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct WatchVideoTests {
    nonisolated static let ready = WatchStatus.videoReady(WatchVideoReady(recordsSound: true, isTimeLapse: false))
    nonisolated static let recording = WatchStatus.recording(WatchRecording(isOnDrive: false, isNightMode: false))
    nonisolated static let paused = WatchStatus.recording(WatchRecording(isOnDrive: false, isNightMode: false, isPaused: true))

    /// A phone in Video: the camera, its link to the watch and the server, which follows it.
    struct Phone {
        let backend: ScriptedVideoBackend
        let model: CameraModel
        let link: FakeWatchLink
        let server: WatchCommandServer
        let clock: FakeClock
        let tasks: [Task<Void, Never>]

        /// The updates sent with a result or a haptic.
        @MainActor var events: [PhoneUpdate] { link.sent.filter { $0.result != nil || $0.haptic != nil } }

        /// Ends the tasks that follow the camera.
        func stop() { tasks.forEach { $0.cancel() } }

        /// Sends a command and decodes the reply.
        @MainActor func reply(to command: WatchCommand) async throws -> PhoneUpdate {
            try WatchMessageCoding.decodeUpdate(await server.reply(to: WatchMessageCoding.encode(command)))
        }
    }

    func makePhone(
        _ backend: ScriptedVideoBackend = ScriptedVideoBackend(), saver: any RecordingSaving = FakeRecordingSaver(),
        mode: CameraMode = .video, haptics: WatchRecordingHaptics = WatchRecordingHaptics(), isReachable: Bool = true
    ) async -> Phone {
        let clock = FakeClock()
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: nil, clock: clock.clock)
        model.video.options = VideoFixture.app
        model.video.saver = saver
        var settings = VideoSettings()
        settings.watchHaptics = haptics
        await model.send(.start)
        await model.send(.video(.setSettings(settings)))
        await model.send(.video(.setMode(mode)))
        let link = FakeWatchLink()
        link.isWatchReachable = isReachable
        let server = WatchCommandServer(model: model, inbox: ShortcutInbox(), link: link)
        let tasks = [Task { await model.observeEvents() }, Task { await server.sendStatusChanges() }]
        await waitUntil { server.isServing && (!isReachable || link.sent.count == 1) }
        return Phone(backend: backend, model: model, link: link, server: server, clock: clock, tasks: tasks)
    }

    // MARK: - Messages

    @Test(arguments: [WatchCommand.startRecording(delay: .tenSeconds), .stopRecording])
    func commandsRoundTrip(command: WatchCommand) throws {
        #expect(try WatchMessageCoding.decodeCommand(WatchMessageCoding.encode(command)) == command)
    }

    @Test(arguments: [
        PhoneUpdate(status: ready), PhoneUpdate(status: .countingDownToRecording(secondsLeft: 3)),
        PhoneUpdate(status: .startingRecording), PhoneUpdate(status: recording, recordingSeconds: 12.5, haptic: .start),
        PhoneUpdate(status: .savingVideo), PhoneUpdate(status: paused, recordingSeconds: 12.5),
        PhoneUpdate(status: ready, result: .savedVideo(WatchVideoSummary(seconds: 4, isSigned: true))),
        PhoneUpdate(status: ready, result: .recordingStopped, haptic: .error),
        PhoneUpdate(status: ready, result: .notRecorded), PhoneUpdate(status: ready, result: .recordingCancelled),
    ])
    func updatesRoundTrip(update: PhoneUpdate) throws {
        #expect(try WatchMessageCoding.decodeUpdate(WatchMessageCoding.encode(update)) == update)
    }

    /// A phone app without Video sends no time and no haptic.
    @Test func anUpdateWithoutTheNewValuesIsRead() throws {
        let update = try WatchMessageCoding.decodeUpdate(Data(#"{"version":2,"body":{"status":{"ready":{}}}}"#.utf8))
        #expect(update == PhoneUpdate(status: .ready))
        #expect(update.recordingSeconds == nil && update.haptic == nil)
    }

    // MARK: - The camera's status

    @Test func theStatusFollowsTheRecording() async {
        let phone = await makePhone()
        defer { phone.stop() }
        let model = phone.model
        #expect(model.watchStatus == Self.ready)
        model.video.state = .starting
        #expect(model.watchStatus == .startingRecording)
        model.video.state = .recording(since: phone.clock.now)
        #expect(model.watchStatus == Self.recording)
        model.video.state = .paused(elapsed: .seconds(3))
        #expect(model.watchStatus == Self.paused)
        model.video.state = .stopping
        #expect(model.watchStatus == .savingVideo)
        model.video.state = .saving
        #expect(model.watchStatus == .savingVideo)
        model.video.state = .failed(.saveFailed, .person)
        #expect(model.watchStatus == Self.ready)
        model.video.plan = nil
        #expect(model.watchStatus == .unavailable(.notRunning))
    }

    @Test func theReadyStatusSaysNoSoundAndTimeLapse() async {
        let phone = await makePhone(ScriptedVideoBackend(microphone: .denied))
        defer { phone.stop() }
        #expect(phone.model.watchStatus == .videoReady(WatchVideoReady(recordsSound: false, isTimeLapse: false)))
        var settings = VideoSettings()
        settings.isTimeLapse = true
        await phone.model.send(.video(.setSettings(settings)))
        #expect(phone.model.watchStatus == .videoReady(WatchVideoReady(recordsSound: false, isTimeLapse: true)))
    }

    @Test func nightModeReachesTheRecordingScreen() async {
        let phone = await makePhone()
        defer { phone.stop() }
        phone.server.isNightModeOn = { true }
        #expect(phone.server.status == Self.ready)
        phone.model.video.state = .recording(since: phone.clock.now)
        #expect(phone.server.status == .recording(WatchRecording(isOnDrive: false, isNightMode: true)))
        phone.model.video.state = .paused(elapsed: .zero)
        #expect(phone.server.status == .recording(WatchRecording(isOnDrive: false, isNightMode: true, isPaused: true)))
    }

    @Test func refusals() {
        let video: [WatchStatus] = [
            Self.ready, .countingDownToRecording(secondsLeft: 1), .startingRecording, Self.recording, .savingVideo,
        ]
        for status in video {
            #expect(WatchResult(refusing: status) == .notTaken(.notRunning))
            #expect(WatchResult(refusingBurst: status) == .notInBurst)
        }
        #expect(WatchResult(refusingRecording: Self.ready) == nil)
        for status in video.dropFirst() + [.ready, .burstReady, .busy, .unavailable(.noCamera)] {
            #expect(WatchResult(refusingRecording: status) == .notRecorded)
        }
        #expect(WatchResult.savedVideo(WatchVideoSummary(seconds: 1, isSigned: false)).includesUnsignedPhotos)
        #expect(!WatchResult.savedVideo(WatchVideoSummary(seconds: 1, isSigned: true)).includesUnsignedPhotos)
        #expect(!WatchResult.recordingStopped.includesUnsignedPhotos)
        #expect(WatchResult.recordingStopped.endsRecording)
        #expect(!WatchResult.recordingCancelled.endsRecording)
    }

    // MARK: - Events

    static func saved(
        _ signature: RecordingSignature, end: RecordingEnd = .person, droppedFrames: Int? = nil
    ) throws -> RecordingState {
        let plan = try #require(
            VideoPlan(
                settings: VideoSettings(), options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: false,
                microphoneIsAllowed: true))
        return .saved(SavedRecording(duration: 4, byteCount: 1, plan: plan, end: end, signature: signature, droppedFrames: droppedFrames))
    }

    /// Only frames found missing are told: neither none nor unknown is.
    @Test func aSavedRecordingSaysWhetherFramesAreMissing() throws {
        for (count, misses) in [(nil, false), (0, false), (2, true)] as [(Int?, Bool)] {
            let event = try #require(
                WatchRecordingEvent(from: .saving, to: Self.saved(.signed, droppedFrames: count), haptics: WatchRecordingHaptics()))
            #expect(event.result == .savedVideo(WatchVideoSummary(seconds: 4, isSigned: true, missesFrames: misses)))
        }
    }

    @Test func aSavedRecordingSaysWhetherItIsSigned() throws {
        let haptics = WatchRecordingHaptics()
        let signatures: [(RecordingSignature, SignatureStatus.UnsignedReason?)] = [
            (.signed, nil), (.off, .turnedOff), (.failed, .failed), (.noRoom, .failed),
        ]
        for (signature, reason) in signatures {
            let event = try #require(WatchRecordingEvent(from: .saving, to: Self.saved(signature), haptics: haptics))
            #expect(event.result == .savedVideo(WatchVideoSummary(seconds: 4, isSigned: signature == .signed)))
            #expect(event.unsignedReason == reason && event.haptic == .stop)
        }
    }

    @Test func aRecordingThatFailedOrLostItsDriveIsAWarning() throws {
        let haptics = WatchRecordingHaptics()
        for state in [try Self.saved(.signed, end: .driveDisconnected), .failed(.saveFailed, .person)] {
            let event = try #require(WatchRecordingEvent(from: .saving, to: state, haptics: haptics))
            #expect(event.result == .recordingStopped && event.unsignedReason == nil && event.haptic == .error)
        }
        let camera = try #require(
            WatchRecordingEvent(from: .recording(since: .now), to: .failed(.recordingFailed, .cameraStopped), haptics: haptics))
        #expect(camera.result == .recordingStopped)
        let start = try #require(WatchRecordingEvent(from: .starting, to: .failed(.storageFull, nil), haptics: haptics))
        #expect(start.result == .notRecorded && start.haptic == nil)
    }

    @Test func otherChangesAreNoEvent() {
        let haptics = WatchRecordingHaptics()
        #expect(WatchRecordingEvent(from: .idle, to: .idle, haptics: haptics) == nil)
        for state in [RecordingState.idle, .starting, .paused(elapsed: .zero), .stopping, .saving] {
            #expect(WatchRecordingEvent(from: .failed(.saveFailed, nil), to: state, haptics: haptics) == nil)
        }
        let resumed = WatchRecordingEvent(from: .paused(elapsed: .zero), to: .recording(since: .now), haptics: haptics)
        #expect(resumed == nil, "a recording that goes on didn't start")
    }

    @Test func hapticsFollowTheSettings() {
        var haptics = WatchRecordingHaptics(
            started: .init(isOn: true, pattern: .success), saved: .init(isOn: false, pattern: .stop))
        #expect(haptics.pattern(for: \.started) == .success)
        #expect(haptics.pattern(for: \.saved) == nil)
        haptics.isOn = false
        #expect(haptics.pattern(for: \.started) == nil)
    }

    // MARK: - The server

    @Test func aRecordingFromThePhoneIsToldToTheWatch() async {
        let phone = await makePhone()
        defer { phone.stop() }
        await phone.model.send(.video(.startRecording))
        await waitUntil { phone.events.count == 1 }
        #expect(phone.events.last == PhoneUpdate(status: Self.recording, recordingSeconds: 0, haptic: .start))
        await phone.model.send(.video(.stopRecording))
        phone.backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { phone.events.count == 2 }
        #expect(
            phone.events.last
                == PhoneUpdate(
                    status: Self.ready, result: .savedVideo(WatchVideoSummary(seconds: 4, isSigned: false)),
                    unsignedReason: .turnedOff, haptic: .stop))
        #expect(phone.server.undeliveredResult == nil)
    }

    @Test func theWatchStartsAndStopsARecording() async throws {
        let phone = await makePhone()
        defer { phone.stop() }
        #expect(try await phone.reply(to: .startRecording(delay: .none)).result == nil)
        await waitUntil { phone.events.count == 1 }
        #expect(await phone.backend.recordingStarts == 1)
        phone.clock.advance(by: 7)
        let status = try await phone.reply(to: .requestStatus)
        #expect(status == PhoneUpdate(status: Self.recording, recordingSeconds: 7))
        #expect(try await phone.reply(to: .startRecording(delay: .none)).result == .notRecorded, "one at a time")
        #expect(try await phone.reply(to: .stopRecording).status == .savingVideo)
        #expect(await phone.backend.recordingStops == 1)
    }

    @Test func theDelayCountsDownAndCanBeCancelled() async throws {
        let phone = await makePhone()
        defer { phone.stop() }
        _ = try await phone.reply(to: .startRecording(delay: .threeSeconds))
        await waitUntil { phone.model.drive.countdown.isRunning }
        #expect(phone.model.watchStatus == .countingDownToRecording(secondsLeft: 3))
        _ = try await phone.reply(to: .cancelTimer)
        await waitUntil { phone.events.count == 1 }
        #expect(phone.events.last?.result == .recordingCancelled)
        #expect(await phone.backend.recordingStarts == 0)
    }

    @Test func aCameraThatChangesDuringTheDelayRecordsNothing() async throws {
        let phone = await makePhone()
        defer { phone.stop() }
        _ = try await phone.reply(to: .startRecording(delay: .threeSeconds))
        await waitUntil { phone.model.drive.countdown.isRunning && phone.clock.pendingSleeps > 0 }
        phone.model.video.plan = nil
        for _ in 0..<3 {
            await waitUntil { phone.clock.pendingSleeps > 0 }
            phone.clock.advance(by: 1)
        }
        await waitUntil { phone.events.count == 1 }
        #expect(phone.events.last?.result == .notRecorded)
        #expect(await phone.backend.recordingStarts == 0)
    }

    @Test func aRecordingThatDoesNotStartSaysSo() async throws {
        let phone = await makePhone(ScriptedVideoBackend(recordingError: .storageFull))
        defer { phone.stop() }
        _ = try await phone.reply(to: .startRecording(delay: .none))
        await waitUntil { phone.events.count == 1 }
        #expect(phone.events.last == PhoneUpdate(status: Self.ready, result: .notRecorded))
    }

    @Test func theWatchNeverChangesTheMode() async throws {
        let phone = await makePhone(mode: .photo)
        defer { phone.stop() }
        #expect(try await phone.reply(to: .startRecording(delay: .none)).result == .notRecorded)
        #expect(!phone.model.video.isOn)
    }

    @Test func theEndOfARecordingTheWatchKnewOfWaitsForIt() async throws {
        let phone = await makePhone()
        defer { phone.stop() }
        await phone.model.send(.video(.startRecording))
        await waitUntil { phone.events.count == 1 }
        phone.link.isWatchReachable = false
        await phone.model.send(.video(.stopRecording))
        phone.backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { phone.server.undeliveredResult != nil }
        let reply = try await phone.reply(to: .requestStatus)
        #expect(reply.result == .savedVideo(WatchVideoSummary(seconds: 4, isSigned: false)))
        #expect(reply.unsignedReason == .turnedOff && reply.haptic == nil, "a late haptic isn't played")
        #expect(phone.server.undeliveredResult == nil)
    }

    @Test func aFailedDeliveryIsKept() async throws {
        let phone = await makePhone()
        defer { phone.stop() }
        await phone.model.send(.video(.startRecording))
        await waitUntil { phone.events.count == 1 }
        phone.link.delivers = false
        phone.backend.emit(.recordingFailed(.recordingFailed))
        await waitUntil { phone.server.undeliveredResult != nil }
        #expect(phone.server.undeliveredResult == .recordingStopped)
        #expect(phone.server.lastSentStatus == nil, "the status is sent again")
    }

    @Test func aRecordingTheWatchNeverSawIsNotReportedLater() async throws {
        let phone = await makePhone(isReachable: false)
        defer { phone.stop() }
        await phone.model.send(.video(.startRecording))
        await phone.model.send(.video(.stopRecording))
        phone.backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { if case .saved = phone.model.video.state { true } else { false } }
        for _ in 0..<50 { await Task.yield() }
        #expect(try await phone.reply(to: .requestStatus) == PhoneUpdate(status: Self.ready))
    }

    @Test func tryOnAppleWatchPlaysAHaptic() async {
        let phone = await makePhone()
        defer { phone.stop() }
        phone.server.tryHaptic(.increase)
        await waitUntil { phone.events.count == 1 }
        #expect(phone.events.last == PhoneUpdate(status: Self.ready, haptic: .increase))
        phone.link.isWatchReachable = false
        phone.server.tryHaptic(.increase)
        for _ in 0..<50 { await Task.yield() }
        #expect(phone.events.count == 1)
    }

    // MARK: - The watch's model

    /// A watch whose phone answers every command with the update.
    func makeRemote(_ update: PhoneUpdate, clock: FakeClock = FakeClock()) async -> (WatchRemote, FakePhoneLink) {
        let link = FakePhoneLink { _ in WatchMessageCoding.encode(update) }
        let remote = WatchRemote(link: link, clock: clock.clock)
        remote.isActive = true
        await remote.refresh()
        return (remote, link)
    }

    @Test func theWatchStartsRecording() async {
        let (remote, link) = await makeRemote(PhoneUpdate(status: Self.ready))
        #expect(remote.display == .videoReady(WatchVideoReady(recordsSound: true, isTimeLapse: false)))
        #expect(remote.mainAction == .startRecording && remote.isMainActionEnabled && !remote.canTakePhoto)
        #expect(!remote.canStopRecording)
        remote.delay = .threeSeconds
        await remote.performMainAction()
        #expect(link.sent.last == .startRecording(delay: .threeSeconds))
        #expect(remote.isAwaitingResult && !remote.isMainActionEnabled)
        let sent = link.sent.count
        await remote.startRecording()
        await remote.stopRecording()
        #expect(link.sent.count == sent, "nothing more is asked while waiting")
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: .countingDownToRecording(secondsLeft: 3))))
        #expect(remote.display == .countingDownToRecording(secondsLeft: 3))
        #expect(remote.mainAction == .cancelTimer && remote.canCancelTimer && remote.isAwaitingResult)
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: .startingRecording)))
        #expect(remote.display == .startingRecording && remote.mainAction == .startRecording && !remote.isMainActionEnabled)
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: Self.recording, recordingSeconds: 0)))
        #expect(!remote.isAwaitingResult && remote.mainAction == .stopRecording && remote.isMainActionEnabled)
        await remote.performMainAction()
        #expect(link.sent.last == .stopRecording)
    }

    @Test func theTimeCountsOnTheWatch() async {
        let clock = FakeClock()
        let (remote, _) = await makeRemote(PhoneUpdate(status: Self.recording, recordingSeconds: 5), clock: clock)
        #expect(remote.display == .recording(WatchRecording(isOnDrive: false, isNightMode: false)))
        clock.advance(by: 10)
        #expect(remote.recordingElapsed(at: clock.date) == .seconds(15))
        #expect(remote.recordingElapsed(at: clock.date.addingTimeInterval(-60)) == .zero)
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: .savingVideo)))
        #expect(remote.recordingElapsed(at: clock.date) == nil)
        #expect(remote.display == .savingVideo && !remote.isMainActionEnabled)
    }

    /// The time stands still while the phone's recording is paused, and Stop still works.
    @Test func aPausedRecordingsTimeStandsStillOnTheWatch() async {
        let clock = FakeClock()
        let (remote, _) = await makeRemote(PhoneUpdate(status: Self.paused, recordingSeconds: 5.6), clock: clock)
        #expect(remote.display == .recording(WatchRecording(isOnDrive: false, isNightMode: false, isPaused: true)))
        #expect(remote.mainAction == .stopRecording && remote.isMainActionEnabled && remote.recordingStart == nil)
        clock.advance(by: 100)
        #expect(remote.recordingElapsed(at: clock.date) == .seconds(6))
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: Self.recording, recordingSeconds: 5.6)))
        clock.advance(by: 10)
        #expect(remote.recordingElapsed(at: clock.date) == .seconds(16))
    }

    /// The watch hears that the recording paused and went on, with the time recorded and no haptic.
    @Test func aPauseIsToldToTheWatch() async throws {
        let phone = await makePhone()
        defer { phone.stop() }
        await phone.model.send(.video(.startRecording))
        await waitUntil { phone.events.count == 1 }
        phone.clock.advance(by: 7)
        phone.model.video.state = .paused(elapsed: .seconds(7))
        await waitUntil { phone.link.sent.last?.status == Self.paused }
        phone.clock.advance(by: 30)
        #expect(try await phone.reply(to: .requestStatus) == PhoneUpdate(status: Self.paused, recordingSeconds: 7))
        phone.model.video.state = .recording(since: phone.clock.now - .seconds(7))
        await waitUntil { phone.link.sent.last?.status == Self.recording }
        #expect(phone.link.sent.last == PhoneUpdate(status: Self.recording, recordingSeconds: 7))
        #expect(phone.events.count == 1, "no haptic for either")
    }

    /// A length the system doesn't know is "not a number", which can't be sent, counted from or
    /// shown: it is limited where it enters, on the phone and on the watch.
    @Test func aLengthThatIsNotATimeIsLimited() async throws {
        #expect(RecordingLength.limited(4.5) == 4.5 && RecordingLength.limited(-1) == 0)
        #expect(RecordingLength.limited(.nan) == 0 && RecordingLength.limited(.infinity) == 0)
        #expect(RecordingLength.limited(1e300) == RecordingLength.longest)
        let movie = RecordedMovie(url: URL(fileURLWithPath: "/dev/null"), duration: .nan, byteCount: 0)
        #expect(movie.duration == 0)
        guard case .saved(let recording) = try Self.saved(.off) else { return }
        let saved = SavedRecording(duration: .nan, byteCount: 1, plan: recording.plan, end: .person, signature: .off)
        #expect(saved.duration == 0)
        // The phone can tell the watch of it.
        let update = PhoneUpdate(status: Self.ready, result: .savedVideo(WatchVideoSummary(seconds: saved.duration, isSigned: false)))
        #expect(try WatchMessageCoding.decodeUpdate(WatchMessageCoding.encode(update)) == update)
        // The watch counts from a number that no recording has, and shows one, without failing.
        let clock = FakeClock()
        let (remote, _) = await makeRemote(PhoneUpdate(status: Self.recording, recordingSeconds: 1e300), clock: clock)
        #expect(remote.recordingElapsed(at: clock.date) == .seconds(RecordingLength.longest))
        let shown = WatchResultPresentation(.savedVideo(WatchVideoSummary(seconds: 1e300, isSigned: true)), unsignedReason: nil)
        #expect(shown.lines == [.videoLength(RecordingLength.longest)])
        // A burst's time is limited the same way.
        let burst = WatchResultPresentation(
            .savedBurst(WatchBurstSummary(saved: 3, allSigned: true, seconds: 1e300, rate: nil)), unsignedReason: nil)
        #expect(burst.lines == [.summary(WatchBurstSummary(saved: 3, allSigned: true, seconds: RecordingLength.longest, rate: nil))])
    }

    @Test func aTimeLapseHasItsOwnButton() async {
        let update = PhoneUpdate(status: .videoReady(WatchVideoReady(recordsSound: false, isTimeLapse: true)))
        let (remote, link) = await makeRemote(update)
        #expect(remote.mainAction == .startTimeLapse && remote.isMainActionEnabled)
        await remote.performMainAction()
        #expect(link.sent.last == .startRecording(delay: .none))
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: .savingVideo)))
        #expect(remote.mainAction == .startTimeLapse, "the button keeps its name while saving")
    }

    @Test func aHapticPlaysOnlyWhileTheAppIsActive() async {
        let (remote, _) = await makeRemote(PhoneUpdate(status: Self.ready))
        #expect(remote.hapticCue == nil)
        let update = WatchMessageCoding.encode(PhoneUpdate(status: Self.ready, haptic: .success))
        remote.receive(update)
        let first = remote.hapticCue
        #expect(first?.pattern == .success)
        remote.receive(update)
        #expect(remote.hapticCue != first, "the same haptic plays twice")
        remote.isActive = false
        let last = remote.hapticCue
        remote.receive(update)
        #expect(remote.hapticCue == last)
    }

    @Test func theWarningStaysUntilItIsSeen() async {
        let (remote, _) = await makeRemote(PhoneUpdate(status: Self.ready, result: .recordingStopped))
        #expect(remote.showsRecordingStopped)
        await remote.refresh()
        remote.resultSeen()
        #expect(!remote.showsRecordingStopped && remote.lastResult == .recordingStopped)
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: Self.ready, result: .recordingStopped)))
        #expect(remote.showsRecordingStopped)
        remote.receive(WatchMessageCoding.encode(PhoneUpdate(status: Self.recording, recordingSeconds: 0)))
        #expect(!remote.showsRecordingStopped, "the next recording ends it")
    }

    @Test func presentations() {
        func presentation(_ isSigned: Bool, _ reason: SignatureStatus.UnsignedReason?) -> WatchResultPresentation {
            WatchResultPresentation(.savedVideo(WatchVideoSummary(seconds: 4, isSigned: isSigned)), unsignedReason: reason)
        }
        #expect(presentation(true, nil).mark == .seal && presentation(true, nil).lines == [.videoLength(4)])
        #expect(presentation(false, .turnedOff).mark == .info && presentation(false, .turnedOff).lines == [.videoLength(4)])
        #expect(presentation(false, .failed).mark == .warning)
        #expect(presentation(false, .failed).lines == [.videoLength(4), .videoNotSigned])
        func missing(_ isSigned: Bool, _ reason: SignatureStatus.UnsignedReason?) -> WatchResultPresentation {
            WatchResultPresentation(
                .savedVideo(WatchVideoSummary(seconds: 4, isSigned: isSigned, missesFrames: true)), unsignedReason: reason)
        }
        for shown in [missing(true, nil), missing(false, .turnedOff), missing(false, .failed), missing(false, nil)] {
            #expect(shown.mark == .warning)
        }
        #expect(missing(true, nil).lines == [.videoLength(4)])
        #expect(missing(false, .turnedOff).lines == [.videoLength(4), .unsignedReason(.turnedOff)])
        #expect(missing(false, .failed).lines == [.videoLength(4), .videoNotSigned])
        #expect(WatchResultPresentation(.recordingCancelled, unsignedReason: nil).mark == .timer)
        for result in [WatchResult.recordingStopped, .notRecorded] {
            #expect(WatchResultPresentation(result, unsignedReason: nil).mark == .warning)
        }
    }
}
