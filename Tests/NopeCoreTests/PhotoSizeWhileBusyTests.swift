import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The photo size while the camera is busy (item 51 of the 1.1.0 release bugs): a new size for
/// the selected lens restarts the camera, so during a photo or a series it waits until the camera
/// is free (`CameraModel.setPhotoSizes`), and the series' photos are all taken. Before, Settings ›
/// Photo Size restarted the camera at once and every frame a burst, an astro run or a focus
/// bracket had left failed with `CaptureError.notRunning`.
///
/// The camera runs like `AVFoundationCaptureBackend`: `GatedLensBackend` refuses a photo whose
/// size isn't the one the camera was started with.
@MainActor
struct PhotoSizeWhileBusyTests {
    typealias Busy = LensWhileBusyTests.Busy

    static let small = CaptureSettingValueTests.small
    static let medium = PhotoDimensions(width: 6000, height: 4500)
    static let large = CaptureSettingValueTests.large

    /// ``ManualFixtures/wide`` without Bayer RAW, so it offers three sizes; the camera's first
    /// lens, which every busy state uses.
    static let wide = Lens(
        id: "wide", kind: .wide, bayerRAWFormat: nil, isoRange: 50...6400, exposureDurationRange: 0.0001...1,
        aperture: .fixed(1.8), maxBracketedPhotoCount: 5, photoDimensions: [small, medium, large],
        manualControls: ManualFixtures.full)

    /// A second lens with sizes, which the camera doesn't use.
    static let front = Lens(
        id: "front", kind: .front, bayerRAWFormat: nil, photoDimensions: [small, large])

    static let lenses = [wide, front]

    /// What a test keeps from inside a busy state.
    @MainActor final class Seen {
        var blocker: PhotoSizeChangeBlocker?
        var canChange = true
        var sizes: [Lens.ID: PhotoDimensions] = [:]
        var pending: [Lens.ID: PhotoDimensions]?
        var starts = 0
        var wait: Task<Void, Never>?
    }

    /// The reason each state gives: as the lens's, except the compare view, whose photo is
    /// already saved and whose camera keeps running as it was.
    func blocker(in state: Busy) -> PhotoSizeChangeBlocker? {
        switch state.blocker {
        case .takingPhoto: .takingPhoto
        case .runningSeries: .runningSeries
        case .comparing, .recording: nil
        }
    }

    /// Runs a busy state on ``lenses``, the wide lens at its default size. An astro run needs a
    /// Bayer RAW lens (`AstroModel.startingExposure(for:)`), which offers no sizes
    /// (`Lens.photoSizeChoices`), so it runs on `LensWhileBusyTests.lenses`.
    @discardableResult
    func whileBusy(_ state: Busy, _ action: @escaping @MainActor @Sendable (CameraModel) async -> Void) async
        -> LensWhileBusyTests.Camera
    {
        await LensWhileBusyTests().whileBusy(
            state, lenses: state == .astroRun ? LensWhileBusyTests.lenses : Self.lenses, action)
    }

    /// The states in which the selected lens offers sizes.
    nonisolated static let statesWithSizes = Busy.allCases.filter { $0 != .astroRun }

    // MARK: - The rule

    @Test(arguments: Busy.allCases)
    func theSizeCantRestartTheCameraWhileBusy(_ state: Busy) async {
        let seen = Seen()
        let camera = await whileBusy(state) { model in
            seen.blocker = model.photoSizeChangeBlocker
            seen.canChange = model.canChangePhotoSize
        }
        #expect(seen.blocker == blocker(in: state))
        #expect(seen.canChange == (blocker(in: state) == nil))
        #expect(camera.model.photoSizeChangeBlocker == nil)
        #expect(camera.model.canChangePhotoSize)
    }

    @Test func aSeriesIsTheReasonForItsOwnPhotos() async {
        await whileBusy(.intervalFrame) { model in
            #expect(model.isTakingPhoto)
            #expect(model.photoSizeChangeBlocker == .runningSeries)
        }
    }

    // MARK: - A change while busy

    @Test(arguments: statesWithSizes.filter { $0 != .compareView })
    func aChangeWhileBusyWaitsAndEveryPhotoIsTaken(_ state: Busy) async {
        let seen = Seen()
        let camera = await whileBusy(state) { model in
            await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
            seen.sizes = model.photoSizes
            seen.pending = model.pendingPhotoSizes
            seen.starts = await (model.backend as! GatedLensBackend).startSizes.count
            seen.wait = model.pendingPhotoSizeWait
        }
        // Nothing restarted the camera during the state, and its photos were all taken.
        #expect(seen.sizes.isEmpty)
        #expect(seen.pending == [Self.wide.id: Self.large])
        #expect(seen.starts == 1)
        let shots = await camera.backend.shotSizes
        #expect(shots.count == LensWhileBusyTests().photos(in: state))
        #expect(shots.allSatisfy { $0 == Self.small })
        if case .failed(let error) = camera.model.captureStatus { Issue.record("a photo failed: \(error)") }

        // Once free, the camera starts once more, at the new size, and the next photo uses it.
        await seen.wait?.value
        #expect(camera.model.photoSizes == [Self.wide.id: Self.large])
        #expect(camera.model.pendingPhotoSizes == nil)
        #expect(camera.model.pendingPhotoSizeWait == nil)
        #expect(await camera.backend.startSizes == [Self.small, Self.large])
        await camera.model.send(.drive(.setMode(.single)))
        await camera.model.send(.manual(.setBracket(nil)))
        await camera.model.send(.astro(.setOn(false)))
        await camera.model.send(.capture)
        #expect(await camera.backend.shotSizes.last == Self.large)
    }

    @Test func anAstroRunsLensOffersNoSizeToChange() async {
        // The helper needs Bayer RAW; a Bayer RAW lens always takes the sensor's binned RAW, so
        // its size can't change. Another lens's size is only kept.
        #expect(!AstroModel.isAvailable(on: Self.wide))
        #expect(AstroModel.isAvailable(on: ManualFixtures.wide))
        #expect(ManualFixtures.wide.photoSizeChoices.isEmpty)
        let camera = await LensWhileBusyTests().whileBusy(.astroRun, lenses: LensWhileBusyTests.lenses + [Self.front]) {
            model in
            await model.send(.setPhotoSizes([Self.front.id: Self.large]))
            #expect(model.photoSizeChangeBlocker == .runningSeries)
            #expect(model.photoSizes == [Self.front.id: Self.large])
            #expect(model.pendingPhotoSizes == nil)
        }
        #expect(await camera.backend.startRequests == ["wide"])
        #expect(await camera.backend.shotSizes.count == 5)
    }

    @Test func aChangeOnTheCompareViewRestartsAtOnce() async {
        let camera = await whileBusy(.compareView) { model in
            await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
            #expect(model.pendingPhotoSizes == nil)
        }
        #expect(await camera.backend.startSizes == [Self.small, Self.large])
    }

    @Test func aFocusBracketTakesEveryFrameAndTheSizeWaits() async {
        let seen = Seen()
        let camera = await LensWhileBusyTests().makeCamera(GatedLensBackend(lenses: Self.lenses))
        let model = camera.model
        await model.send(.bracket(.setFocus(FocusBracketSettings(nearest: 0.2, farthest: 0.6, frameCount: 3))))
        await model.send(.bracket(.setFocusStartDelay(nil)))
        await model.send(.bracket(.setType(.focus)))
        await model.send(.bracket(.setOn(true)))
        await camera.backend.setOnCapture { count in
            guard count == 2 else { return }
            await MainActor.run {
                seen.blocker = model.photoSizeChangeBlocker
            }
            await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
            await MainActor.run { seen.wait = model.pendingPhotoSizeWait }
        }
        await model.send(.capture)
        guard case .savedBracket(let photos) = model.captureStatus else {
            Issue.record("expected a saved focus bracket, got \(model.captureStatus)")
            return
        }
        #expect(photos.count == 3)
        #expect(seen.blocker == .runningSeries)
        #expect(await camera.backend.shotSizes == [Self.small, Self.small, Self.small])
        await seen.wait?.value
        #expect(await camera.backend.startSizes == [Self.small, Self.large])
        #expect(model.photoSizes == [Self.wide.id: Self.large])
    }

    @Test func onlyTheNewestChangeIsAppliedWithOneRestart() async {
        let seen = Seen()
        let camera = await whileBusy(.burst) { model in
            await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
            seen.wait = model.pendingPhotoSizeWait
            await model.send(.setPhotoSizes([Self.wide.id: Self.medium]))
            // One wait serves both.
            #expect(model.pendingPhotoSizeWait == seen.wait)
            #expect(model.pendingPhotoSizes == [Self.wide.id: Self.medium])
        }
        await seen.wait?.value
        #expect(await camera.backend.startSizes == [Self.small, Self.medium])
        #expect(camera.model.photoSizes == [Self.wide.id: Self.medium])
    }

    @Test func aChangeSetBackWhileBusyRestartsNothing() async {
        let seen = Seen()
        let camera = await whileBusy(.burst) { model in
            await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
            seen.wait = model.pendingPhotoSizeWait
            await model.send(.setPhotoSizes([:]))
            #expect(model.pendingPhotoSizes == nil)
            #expect(model.photoSizes.isEmpty)
        }
        await seen.wait?.value
        #expect(camera.model.pendingPhotoSizeWait == nil)
        #expect(await camera.backend.startSizes == [Self.small])
        #expect(await camera.backend.shotSizes.count == 3)
    }

    @Test func anotherLensesSizeIsKeptAtOnceWhileBusy() async {
        let camera = await whileBusy(.burst) { model in
            await model.send(.setPhotoSizes([Self.front.id: Self.large]))
            #expect(model.photoSizes == [Self.front.id: Self.large])
            #expect(model.pendingPhotoSizes == nil)
            #expect(model.pendingPhotoSizeWait == nil)
        }
        #expect(await camera.backend.startSizes == [Self.small])
        #expect(await camera.backend.shotSizes.count == 3)
    }

    @Test func aStoppedSeriesAppliesTheWaitingSize() async {
        let camera = await LensWhileBusyTests().makeCamera(GatedLensBackend(lenses: Self.lenses), ticks: true)
        let model = camera.model
        await model.send(.manual(.setInterval(IntervalSettings(interval: 60, count: 3))))
        await model.send(.manual(.startInterval))
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
        let wait = model.pendingPhotoSizeWait
        #expect(wait != nil)
        await model.send(.manual(.stopInterval))
        await wait?.value
        #expect(await camera.backend.startSizes == [Self.small, Self.large])
        #expect(await camera.backend.shotSizes == [Self.small])
    }

    @Test func aSeriesThatBeginsBeforeTheWaitEndsKeepsItWaiting() async {
        let camera = await LensWhileBusyTests().makeCamera(GatedLensBackend(lenses: Self.lenses), ticks: true)
        let model = camera.model
        model.startTimer(seconds: 3)
        await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
        let wait = model.pendingPhotoSizeWait
        #expect(wait != nil)
        // One countdown ends and the next begins before the wait can run.
        model.drive.countdown.cancel()
        model.startTimer(seconds: 3)
        #expect(model.photoSizeChangeBlocker == .runningSeries)
        // The canceled countdown can leave a sleep on the ticker, so tick until this one ends.
        for _ in 0..<20 where model.drive.countdown.isRunning {
            await tick(camera.ticker)
            for _ in 0..<50 { await Task.yield() }
        }
        await waitUntil { model.captureStatus != .idle && !model.isTakingPhoto }
        await wait?.value
        // The second countdown's photo was taken at the size it began with, then the camera
        // started once at the new size.
        #expect(await camera.backend.shotSizes == [Self.small])
        #expect(await camera.backend.startSizes == [Self.small, Self.large])
    }

    @Test func theWaitingSizeIsAppliedOnlyInTheForeground() async {
        // A size chosen while a photo is saved, the app left before the save ends: the camera
        // isn't started from the background; the size is applied when the app is back.
        let library = HeldLibrary()
        let camera = await LensWhileBusyTests().makeCamera(GatedLensBackend(lenses: Self.lenses), library: library)
        let model = camera.model
        let shot = Task { await model.send(.capture) }
        await waitForActor { await library.isHeld }
        await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
        let wait = model.pendingPhotoSizeWait
        await model.send(.setInForeground(false))
        await library.release()
        await shot.value
        await waitUntil { !model.isTakingPhoto }
        #expect(model.canChangePhotoSize)
        for _ in 0..<100 { await Task.yield() }
        #expect(await camera.backend.startSizes == [Self.small])
        #expect(model.pendingPhotoSizes == [Self.wide.id: Self.large])
        await model.send(.setInForeground(true))
        await wait?.value
        #expect(await camera.backend.startSizes == [Self.small, Self.large])
        #expect(model.pendingPhotoSizes == nil)
    }

    @Test func aRestartDuringASeriesKeepsTheSeriesSize() async {
        // A restart for heat, a runtime error or a blank picture during the series starts the
        // camera as the series' photos ask, so they are still taken.
        let seen = Seen()
        let camera = await whileBusy(.burst) { model in
            await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
            seen.wait = model.pendingPhotoSizeWait
            await model.startSession()
        }
        #expect(await camera.backend.shotSizes == [Self.small, Self.small, Self.small])
        await seen.wait?.value
        #expect(await camera.backend.startSizes == [Self.small, Self.small, Self.large])
    }

    @Test func aChangeWithTheCameraStoppedIsOnlyKept() async {
        let backend = GatedLensBackend(lenses: Self.lenses)
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in })
        await model.send(.setPhotoSizes([Self.wide.id: Self.large]))
        #expect(model.photoSizes == [Self.wide.id: Self.large])
        #expect(await backend.startSizes.isEmpty)
        await model.send(.start)
        #expect(await backend.startSizes == [Self.large])
    }
}
