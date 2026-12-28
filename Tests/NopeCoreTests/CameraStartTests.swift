import Foundation
import Testing

@testable import NopeCore

/// Starts of the camera asked for while another runs: one at a time, the last choice wins, and a
/// camera that couldn't be configured is stopped.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct CameraStartTests {
    /// Settings with one format, at the fixture's 4K and 30 fps.
    private static func settings(_ format: VideoFormat, frameRate: VideoFrameRate = 30) -> VideoSettings {
        var settings = VideoSettings()
        settings.format = format
        settings.frameRate = frameRate
        return settings
    }

    /// Changes the format while a start is held, and asks for two more changes before that start ends.
    ///
    /// - Parameter error: How the held start ends.
    /// - Returns: The model and its backend, after everything ended.
    private func changeQuickly(heldStartEndsWith error: CaptureError?) async -> (CameraModel, ScriptedVideoBackend) {
        let backend = ScriptedVideoBackend()
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        let (began, hasBegun) = AsyncStream.makeStream(of: Void.self)
        let (released, release) = AsyncStream.makeStream(of: Void.self)
        await backend.setOnNextVideoStart {
            hasBegun.finish()
            for await _ in released {}
            return error
        }
        let first = Task { await model.send(.video(.setSettings(Self.settings(.standard)))) }
        for await _ in began {}
        let second = Task { await model.send(.video(.setSettings(Self.settings(.appleLogProRes422, frameRate: 24)))) }
        while model.cameraStarts.waiting.count < 1 { await Task.yield() }
        let third = Task { await model.send(.video(.setSettings(Self.settings(.appleLogProRes422, frameRate: 60)))) }
        while model.cameraStarts.waiting.count < 2 { await Task.yield() }
        #expect(model.sessionStatus == .starting)
        #expect(await backend.videoStarts.count == 2, "no start overlaps the held one")
        release.finish()
        await first.value
        await second.value
        await third.value
        return (model, backend)
    }

    @Test(arguments: [nil, CaptureError.configurationFailed])
    func theLastOfSeveralQuickChangesWins(heldStartEndsWith error: CaptureError?) async throws {
        let (model, backend) = await changeQuickly(heldStartEndsWith: error)
        #expect(model.sessionStatus == .running)
        let starts = await backend.videoStarts
        #expect(starts.map(\.plan.format) == [.appleLogProRes422, .standard, .appleLogProRes422])
        #expect(try #require(starts.last).plan.frameRate == 60)
        #expect(model.video.plan == starts.last?.plan)
        #expect(await backend.stopCount == 0, "a start that was replaced stops nothing")
        // The next change starts the camera as usual.
        await model.send(.video(.setMode(.photo)))
        #expect(model.sessionStatus == .running && model.canCapture)
    }

    @Test func aCameraThatCannotBeConfiguredIsStopped() async {
        let backend = ScriptedVideoBackend()
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await backend.setOnNextVideoStart { .configurationFailed }
        await model.send(.video(.setMode(.video)))
        #expect(model.sessionStatus == .failed(.configurationFailed))
        #expect(await backend.stopCount == 1)
        #expect(!model.canStartRecording)
        await model.send(.resumeCamera)
        #expect(model.sessionStatus == .running && model.canStartRecording)
    }

    /// Leaving the app and coming back after a failed start: the camera is started again, and never said
    /// to run while nothing is configured.
    ///
    /// The camera refuses the same format again and still says it records it, so nothing else is tried.
    @Test(arguments: [nil, CaptureError.configurationFailed])
    func aReturnAfterAFailedStartStartsTheCamera(secondStartEndsWith error: CaptureError?) async {
        let backend = ScriptedVideoBackend()
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await backend.setOnNextVideoStart { .configurationFailed }
        await model.send(.video(.setMode(.video)))
        #expect(model.sessionStatus == .failed(.configurationFailed))
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        backend.emit(.interrupted(.backgrounded))
        await waitUntil { model.sessionStatus == .interrupted(.backgrounded) }
        await backend.setOnNextVideoStart { error }
        backend.emit(.interruptionEnded)
        let expected: SessionStatus = error.map { .failed($0) } ?? .running
        await waitUntil { model.sessionStatus == expected }
        #expect(await backend.videoStarts.count == 2)
        #expect(model.canStartRecording == (error == nil))
    }

    // MARK: - A format the camera turns out not to write

    /// The wide lens with three formats, the first of which the app prefers.
    private static let threeFormats = VideoCapabilities(options: [
        "wide": [VideoFixture.option(.appleLogProRes), VideoFixture.option(.appleLogProRes422), VideoFixture.option(.standard)]
    ])

    /// The same lens once the camera was found not to write some formats.
    private static func without(_ formats: Set<VideoFormat>) -> VideoCapabilities {
        VideoCapabilities(options: threeFormats.options.mapValues { $0.filter { !formats.contains($0.format) } })
    }

    /// Which ProRes codecs a camera writes is known only once it runs in a format for them. A camera
    /// that refuses one and then offers it no longer is started in the nearest format it still has.
    @Test(arguments: [false, true]) func aRefusedFormatGivesWayToTheNextOne(keepsShutterAngle: Bool) async throws {
        let backend = ScriptedVideoBackend(recordable: Self.threeFormats)
        let model = VideoModelTests.model(backend)
        model.video.settings.keepsShutterAngle = keepsShutterAngle
        await model.send(.start)
        await backend.setOnNextVideoStart {
            await backend.setRecordable(Self.without([.appleLogProRes]))
            return .configurationFailed
        }
        await model.send(.video(.setMode(.video)))
        #expect(model.sessionStatus == .running)
        #expect(await backend.videoStarts.map(\.plan.format) == [.appleLogProRes, .appleLogProRes422])
        #expect(model.video.capabilities == Self.without([.appleLogProRes]))
        #expect(model.video.plan?.format == .appleLogProRes422)
        #expect(model.video.plan == (await backend.videoStarts.last?.plan), "the controls follow the format in use")
        #expect(model.manual.matchingShutter == model.video.plan?.matchingShutter)
        // A choice of the format that is gone names the one in use.
        await model.send(.video(.setSettings(Self.settings(.appleLogProRes))))
        let plan = try #require(model.video.plan)
        #expect(plan.format == .appleLogProRes422 && plan.replacesChosenFormat)
    }

    /// What the camera found while it started is read after a start that worked too, so the list
    /// loses the formats it doesn't write although the one in use is fine.
    @Test func theFormatsAreReadAgainAfterAStart() async {
        let backend = ScriptedVideoBackend(recordable: Self.threeFormats)
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await backend.setOnNextVideoStart {
            await backend.setRecordable(Self.without([.appleLogProRes422]))
            return nil
        }
        await model.send(.video(.setMode(.video)))
        #expect(model.sessionStatus == .running)
        #expect(await backend.videoStarts.map(\.plan.format) == [.appleLogProRes])
        #expect(model.video.capabilities == Self.without([.appleLogProRes422]))
    }

    /// Each format is tried once: a camera that refuses one after the other ends with the last error,
    /// and one that is left with nothing to record with the first.
    @Test func noFormatIsTriedTwice() async {
        let backend = ScriptedVideoBackend(recordable: Self.threeFormats)
        let model = VideoModelTests.model(backend)
        await model.send(.start)
        await backend.setOnNextVideoStart {
            await backend.setRecordable(Self.without([.appleLogProRes]))
            await backend.setOnNextVideoStart { .notRunning }
            return .configurationFailed
        }
        await model.send(.video(.setMode(.video)))
        #expect(model.sessionStatus == .failed(.notRunning))
        #expect(await backend.videoStarts.map(\.plan.format) == [.appleLogProRes, .appleLogProRes422])

        let empty = ScriptedVideoBackend(recordable: Self.threeFormats)
        let other = VideoModelTests.model(empty)
        await other.send(.start)
        await empty.setOnNextVideoStart {
            await empty.setRecordable(.none)
            return .configurationFailed
        }
        await other.send(.video(.setMode(.video)))
        #expect(other.sessionStatus == .failed(.configurationFailed))
        #expect(await empty.videoStarts.count == 1)
    }

    /// A camera that takes only photos can't be started in Video. The mode is set directly, because a model
    /// never enters Video with such a camera.
    @Test func aCameraWithoutVideoCannotStartInVideo() async throws {
        let model = VideoModelTests.model(ScriptedBackend(capabilities: CameraModelTests.oneLens))
        await model.send(.start)
        let lens = try #require(model.selectedLens)
        model.video.mode = .video
        await #expect(throws: CaptureError.configurationFailed) { try await model.startBackend(for: lens) }
        #expect(model.runningVideoRequest == nil)
    }
}
