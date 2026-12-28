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
        let second = Task { await model.send(.video(.setSettings(Self.settings(.appleLogHEVC, frameRate: 24)))) }
        while model.cameraStarts.waiting.count < 1 { await Task.yield() }
        let third = Task { await model.send(.video(.setSettings(Self.settings(.appleLogHEVC, frameRate: 60)))) }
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
        #expect(starts.map(\.plan.format) == [.appleLogHEVC, .standard, .appleLogHEVC])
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
}
