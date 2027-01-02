import Foundation
import Testing

@testable import NopeCore

/// The camera's restarts after runtime errors (issue #402): limited, paused, and tried again when
/// the person asks.
@MainActor
struct SessionRestartTests {
    /// A camera that runs, on a clock the test moves, with its events observed.
    private struct Setup {
        let backend: ScriptedBackend
        let clock = FakeClock()
        let model: CameraModel

        @MainActor
        init(startErrors: [CaptureError?] = [], capabilities: DeviceCapabilities = CameraModelTests.oneLens) async {
            backend = ScriptedBackend(capabilities: capabilities, startErrors: startErrors)
            model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, clock: clock.clock)
            await model.send(.start)
        }

        /// The starts asked of the backend so far.
        var starts: Int {
            get async { await backend.startRequests.count }
        }

        /// Lets a runtime error reach the model.
        @MainActor
        func fail() async {
            await model.restartAfterError()
        }

        /// Waits until the pause before a restart runs, then ends it and waits for the restart.
        @MainActor
        func endPause() async {
            let wait = model.errorRestarts.wait
            while clock.pendingSleeps == 0 { await Task.yield() }
            clock.advance(by: CameraModel.errorRestartPauseSeconds)
            await wait?.value
        }
    }

    @Test func oneErrorRestartsAtOnce() async {
        let setup = await Setup()
        await setup.fail()
        #expect(await setup.starts == 2)
        #expect(setup.model.sessionStatus == .running)
        #expect(setup.clock.requestedWakes.isEmpty)
    }

    @Test func errorsThatKeepComingEndInAStoppedCamera() async {
        let setup = await Setup()
        await setup.fail()
        for start in 3...4 {
            await setup.fail()
            #expect(setup.model.sessionStatus == .starting)
            // A second error during the pause changes nothing.
            await setup.fail()
            await setup.endPause()
            #expect(await setup.starts == start)
            #expect(setup.model.sessionStatus == .running)
        }
        await setup.fail()
        #expect(setup.model.sessionStatus == .failed(.configurationFailed))
        #expect(await setup.backend.stopCount == 1)
        // The stopped camera isn't started, or stopped, by another error.
        setup.clock.advance(by: 60)
        await setup.fail()
        #expect(await setup.starts == 4)
        #expect(await setup.backend.stopCount == 1)
    }

    @Test func aSteadyRunMakesTheNextErrorANewOne() async {
        let setup = await Setup()
        for start in 2...8 {
            await setup.fail()
            #expect(await setup.starts == start)
            #expect(setup.model.sessionStatus == .running)
            setup.clock.advance(by: CameraModel.steadyRunSeconds)
        }
    }

    @Test func thePersonCanTryAgain() async {
        let setup = await Setup()
        setup.model.errorRestarts.count = CameraModel.errorRestartLimit
        await setup.fail()
        #expect(setup.model.sessionStatus == .failed(.configurationFailed))
        await setup.model.send(.resumeCamera)
        #expect(setup.model.sessionStatus == .running)
        #expect(await setup.starts == 2)
        // Every restart is available again.
        await setup.fail()
        #expect(await setup.starts == 3)
        #expect(setup.model.sessionStatus == .running)
    }

    @Test func tryingAgainAlsoStartsACameraThatNeverStarted() async {
        let setup = await Setup(startErrors: [.configurationFailed])
        #expect(setup.model.sessionStatus == .failed(.configurationFailed))
        await setup.model.send(.resumeCamera)
        #expect(setup.model.sessionStatus == .running)
    }

    /// Another start came between the end of the pause and the restart: the camera isn't started twice.
    @Test func aPauseThatEndsAfterAnotherStartStartsNothing() async {
        let setup = await Setup()
        await setup.model.endErrorRestartWait()
        #expect(await setup.starts == 1)
        #expect(setup.model.sessionStatus == .running)
    }

    /// Before a lens is chosen there is no camera to start.
    @Test func withoutALensNothingStarts() async {
        let backend = ScriptedBackend(capabilities: CameraModelTests.oneLens)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend)
        let status = model.sessionStatus
        await model.startSession()
        #expect(await backend.startRequests.isEmpty)
        #expect(model.sessionStatus == status)
    }

    @Test func anotherLensTakesThePlaceOfAWaitingRestart() async {
        let setup = await Setup(capabilities: CameraModelTests.twoLenses)
        await setup.fail()
        await setup.fail()
        let wait = setup.model.errorRestarts.wait
        await setup.model.send(.selectLens("tele"))
        await wait?.value
        #expect(await setup.starts == 3)
        #expect(setup.model.sessionStatus == .running)
        #expect(setup.model.errorRestarts.count == 0)
        #expect(!setup.model.errorRestarts.isOwed)
    }

    /// An interruption during the pause keeps the restart waiting for its end, which starts the
    /// camera rather than only saying that it runs.
    @Test(arguments: [false, true]) func anInterruptionDuringThePauseEndsWithAStart(endsBeforeThePause: Bool) async {
        let setup = await Setup()
        await setup.fail()
        await setup.fail()
        let wait = setup.model.errorRestarts.wait
        let events = Task { await setup.model.observeEvents() }
        setup.backend.emit(.interrupted(.inUseElsewhere))
        while setup.model.sessionStatus == .starting { await Task.yield() }
        if !endsBeforeThePause {
            await setup.endPause()
            #expect(setup.model.sessionStatus == .interrupted(.inUseElsewhere))
            #expect(await setup.starts == 2)
        }
        setup.backend.emit(.interruptionEnded)
        setup.backend.finish()
        await events.value
        await wait?.value
        #expect(await setup.starts == 3)
        #expect(setup.model.sessionStatus == .running)
    }
}
