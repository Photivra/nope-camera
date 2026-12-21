import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The options of an interval series (issue #213): a start delay before the first photo and
/// after a pause, a stop when the battery is low, a storage check before each photo, retaking or
/// missing a photo cut short by a pause, and the estimate shown above Start.
@MainActor
struct IntervalOptionsTests {
    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// A started camera on `clock` reading `reader`, whose pause after a failed photo is
    /// `pauseAfterError` (at once by default).
    func makeModel(
        clock: FakeClock, reader: FakeStatusReader = FakeStatusReader(bytes: nil),
        pauseAfterError: (@Sendable () async throws -> Void)? = nil
    ) async -> (CameraModel, PausingBackend, Task<Void, Never>) {
        let backend = PausingBackend(ScriptedManualBackend(lenses: [ManualFixtures.wide]))
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver(), clock: clock.clock, deviceStatusReader: reader)
        model.pauseAfterErrorSleep = pauseAfterError ?? {}
        await model.send(.start)
        let events = Task { await model.observeEvents() }
        return (model, backend, events)
    }

    /// Lets time pass once `count` sleeps wait.
    func pass(_ seconds: Double, on clock: FakeClock, whenWaiting count: Int = 1) async {
        await waitForSleeps(clock, count: count)
        clock.advance(by: seconds)
    }

    func start(_ model: CameraModel, _ settings: IntervalSettings) async {
        await model.send(.manual(.setInterval(settings)))
        await model.send(.manual(.startInterval))
    }

    func finish(_ backend: PausingBackend, _ events: Task<Void, Never>) async {
        backend.inner.finishEvents()
        await events.value
    }

    /// The upper estimate of one photo from the wide lens, at the camera's formats.
    func bytesPerPhoto(_ model: CameraModel) throws -> Int64 {
        PhotoSizeEstimate.bytes(for: try #require(model.selectedLens), settings: model.saveSettings)
    }

    // MARK: - Settings

    @Test func theOptionsHaveTheirDefaultsAndSurviveOtherChanges() {
        let standard = IntervalSettings.standard
        #expect(standard.startDelay == nil)
        #expect(!standard.stopsOnLowBattery)
        #expect(standard.checksStorage)
        #expect(standard.retakesInterruptedPhotos)
        #expect(standard.showsEstimate)

        var custom = standard.with(startDelay: .threeSeconds)
        custom.stopsOnLowBattery = true
        custom.checksStorage = false
        custom.retakesInterruptedPhotos = false
        custom.showsEstimate = false
        #expect(custom.startDelay == .threeSeconds)
        for changed in [
            custom.with(interval: 30), custom.with(count: 20), custom.with(stopAfter: .time), custom.with(duration: 600),
        ] {
            #expect(changed.startDelay == .threeSeconds)
            #expect(changed.stopsOnLowBattery)
            #expect(!changed.checksStorage)
            #expect(!changed.retakesInterruptedPhotos)
            #expect(!changed.showsEstimate)
        }
        #expect(custom.with(startDelay: nil).startDelay == nil)
    }

    @Test func progressCountsMissedPhotosAsDone() {
        let start = ContinuousClock.now
        let progress = IntervalProgress(taken: 2, total: 10, missed: 3)
        #expect(progress.missed == 3)
        #expect(progress.fractionDone(at: start) == 0.5)
        #expect(progress.with(taken: 3, missed: 4, nextPhotoStart: start, isBehindSchedule: true).missed == 4)
        #expect(progress.with(isPaused: true).missed == 3)

        // A timed series waiting for its start delay is timed, but has no end yet.
        let waiting = IntervalProgress(taken: 0, total: nil, duration: .seconds(600))
        #expect(waiting.isTimed)
        #expect(waiting.secondsLeft(at: start) == nil)
        let begun = waiting.with(deadline: start + .seconds(600))
        #expect(begun.deadline == start + .seconds(600))
        #expect(begun.secondsLeft(at: start) == 600)
        #expect(IntervalResult(end: .finished, taken: 4) == IntervalResult(end: .finished, taken: 4, missed: 0))
    }

    // MARK: - Start delay

    @Test func aStartDelayCountsDownBeforeTheFirstPhotoOnly() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock)
        await start(model, IntervalSettings(interval: 60, count: 2, startDelay: .threeSeconds))
        await waitUntil { model.drive.countdown.isRunning }
        #expect(await backend.captures == 0)
        #expect(model.drive.countdown.remainingSeconds == 3)
        // The idle pause never fires during a series or its delay (issue #179).
        #expect(model.idlePauseBlockers.isSuperset(of: [.countdown, .series]))
        #expect(
            model.liveActivityContent(continuing: nil, isInForeground: true, now: Self.start)
                == LiveActivityContent(
                    kind: .interval, phase: .countingDown, taken: 0, total: 2,
                    countdownEnd: Self.start.addingTimeInterval(3)))

        await pass(3, on: clock)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        #expect(!model.drive.countdown.isRunning, "no count before the next photo")
        #expect(model.idlePauseBlockers.contains(.series), "nor between two photos")
        await pass(60, on: clock)
        await waitUntil { model.manual.intervalProgress == nil }
        #expect(await backend.captures == 2)
        #expect(model.manual.lastIntervalResult == IntervalResult(end: .finished, taken: 2, missed: 0))
        #expect(clock.seconds(at: clock.now) == 63)
        await finish(backend, events)
    }

    @Test func aPausedSeriesCountsDownAgainWhenItContinues() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock)
        await start(model, IntervalSettings(interval: 60, count: 3, startDelay: .threeSeconds))
        await pass(3, on: clock)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }

        await waitForSleeps(clock)
        await model.send(.setInForeground(false))
        clock.advance(by: 60)
        await waitUntil { model.manual.intervalProgress?.isPaused == true }
        await model.send(.setInForeground(true))
        await waitUntil { model.drive.countdown.isRunning }
        #expect(await backend.captures == 1)
        await pass(3, on: clock)
        await waitUntil { model.manual.intervalProgress?.taken == 2 }
        await model.send(.manual(.stopInterval))
        await finish(backend, events)
    }

    @Test func leavingDuringTheDelayPausesTheSeriesAndCountsAgain() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock)
        await start(model, IntervalSettings(interval: 60, count: 2, startDelay: .tenSeconds))
        await waitUntil { model.drive.countdown.isRunning }
        await model.send(.setInForeground(false))
        await waitUntil { model.manual.intervalProgress?.isPaused == true }
        #expect(!model.drive.countdown.isRunning)
        #expect(model.manual.intervalProgress != nil, "paused, not stopped")

        await model.send(.setInForeground(true))
        await waitUntil { model.drive.countdown.remainingSeconds == 10 }
        await pass(10, on: clock)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        #expect(await backend.captures == 1)
        await model.send(.manual(.stopInterval))
        await finish(backend, events)
    }

    @Test func aCameraPauseDuringTheDelayCountsAgainAfterIt() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock)
        await start(model, IntervalSettings(interval: 60, count: 2, startDelay: .threeSeconds))
        await waitUntil { model.drive.countdown.isRunning }
        // A call comes during the count; the count still reaches zero, and the photo waits.
        backend.inner.emitEvent(.interrupted(.inUseElsewhere))
        await waitUntil { model.sessionStatus == .interrupted(.inUseElsewhere) }
        await pass(3, on: clock)
        await waitUntil { model.manual.intervalProgress?.isPaused == true }
        #expect(await backend.captures == 0)
        #expect(model.idlePauseBlockers.contains(.series), "a paused series still holds the idle pause off")

        backend.inner.emitEvent(.interruptionEnded)
        await waitUntil { model.drive.countdown.isRunning }
        await pass(3, on: clock)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        await model.send(.manual(.stopInterval))
        await finish(backend, events)
    }

    @Test func theTimeOfATimedSeriesStartsAfterTheDelay() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock)
        await start(
            model, IntervalSettings(interval: 60, count: 10, stopAfter: .time, duration: 120, startDelay: .tenSeconds))
        await waitUntil { model.drive.countdown.isRunning }
        #expect(model.manual.intervalProgress?.deadline == nil)
        #expect(model.manual.intervalProgress?.duration == .seconds(120))

        await pass(10, on: clock)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        #expect(model.manual.intervalProgress?.deadline == clock.start + .seconds(130))
        await pass(60, on: clock)
        await waitUntil { model.manual.intervalProgress == nil }
        #expect(await backend.captures == 2)
        #expect(model.manual.lastIntervalEnd == .finished)
        await finish(backend, events)
    }

    @Test func aTimedSeriesCountsDownAgainAfterAPauseWhileItHasTime() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock)
        await start(
            model, IntervalSettings(interval: 60, count: 10, stopAfter: .time, duration: 600, startDelay: .threeSeconds))
        await pass(3, on: clock)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }

        await waitForSleeps(clock)
        await model.send(.setInForeground(false))
        clock.advance(by: 60)
        await waitUntil { model.manual.intervalProgress?.isPaused == true }
        await model.send(.setInForeground(true))
        await waitUntil { model.drive.countdown.isRunning }
        // The count and the wait for the series' end both sleep; the count ends first.
        await pass(3, on: clock, whenWaiting: 2)
        await waitUntil { model.manual.intervalProgress?.taken == 2 }
        await waitUntil { clock.pendingSleeps == 1 }
        #expect(model.manual.intervalProgress?.deadline == clock.start + .seconds(603), "the end didn't move")
        await model.send(.manual(.stopInterval))
        #expect(model.manual.lastIntervalResult == IntervalResult(end: .stopped, taken: 2))
        await finish(backend, events)
    }

    @Test func theTimeRunningOutDuringTheDelayFinishesTheSeries() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock)
        await start(
            model, IntervalSettings(interval: 60, count: 10, stopAfter: .time, duration: 600, startDelay: .tenSeconds))
        await pass(10, on: clock)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }

        // Away until 5 seconds before the end; the count back would take 10.
        await waitForSleeps(clock)
        await model.send(.setInForeground(false))
        clock.advance(by: 595)
        await waitUntil { model.manual.intervalProgress?.isPaused == true }
        await model.send(.setInForeground(true))
        await waitUntil { model.drive.countdown.isRunning }
        await pass(5, on: clock, whenWaiting: 2)
        await waitUntil { model.manual.intervalProgress == nil }
        #expect(!model.drive.countdown.isRunning)
        #expect(await backend.captures == 1)
        #expect(model.manual.lastIntervalResult == IntervalResult(end: .finished, taken: 1))
        await finish(backend, events)
    }

    @Test func stoppingDuringTheDelayStopsTheSeries() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock)
        await start(model, IntervalSettings(interval: 60, count: 2, startDelay: .tenSeconds))
        await waitUntil { model.drive.countdown.isRunning }
        await model.send(.manual(.stopInterval))
        await waitUntil { !model.drive.countdown.isRunning }
        #expect(model.manual.intervalProgress == nil)
        #expect(model.manual.lastIntervalResult == IntervalResult(end: .stopped, taken: 0))
        #expect(await backend.captures == 0)
        await finish(backend, events)
    }

    @Test func aCountdownCancelledInTheForegroundStopsTheSeries() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock)
        await start(model, IntervalSettings(interval: 60, count: 2, startDelay: .tenSeconds))
        await waitUntil { model.drive.countdown.isRunning }
        model.drive.countdown.cancel()
        await waitUntil { model.manual.intervalProgress == nil }
        #expect(model.manual.lastIntervalEnd == .stopped)
        #expect(await backend.captures == 0)
        await finish(backend, events)
    }

    // MARK: - Battery

    @Test func aLowBatteryStopsTheSeriesBeforeTheNextPhoto() async {
        let clock = FakeClock(date: Self.start)
        let reader = FakeStatusReader(bytes: nil, battery: BatteryReading(level: 0.5, isCharging: false, isLowPowerMode: false))
        let (model, backend, events) = await makeModel(clock: clock, reader: reader)
        var settings = IntervalSettings(interval: 60, count: 5)
        settings.stopsOnLowBattery = true
        await start(model, settings)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        reader.batteryReading = BatteryReading(level: 0.1, isCharging: false, isLowPowerMode: false)
        await pass(60, on: clock)
        await waitUntil { model.manual.intervalProgress == nil }
        #expect(await backend.captures == 1)
        #expect(model.manual.lastIntervalResult == IntervalResult(end: .batteryLow, taken: 1))
        // The Live Activity says why, with the photos saved, also when it was one photo behind.
        let outcome = model.liveActivityOutcome(after: LiveActivityContent(kind: .interval, phase: .paused, taken: 0, total: 5))
        #expect(outcome == LiveActivityContent(kind: .interval, phase: .stopped, taken: 1, total: 5, stopReason: .batteryLow))
        #expect(outcome.statusLine == .seriesStoppedBatteryLow(saved: 1))
        await finish(backend, events)
    }

    @Test func aLowBatteryDoesNotStopTheSeriesWhileChargingOrWithTheOptionOff() async {
        for (charging, option) in [(true, true), (false, false)] {
            let clock = FakeClock(date: Self.start)
            let reader = FakeStatusReader(
                bytes: nil, battery: BatteryReading(level: 0.05, isCharging: charging, isLowPowerMode: false))
            let (model, backend, events) = await makeModel(clock: clock, reader: reader)
            var settings = IntervalSettings(interval: 60, count: 2)
            settings.stopsOnLowBattery = option
            await start(model, settings)
            await waitUntil { model.manual.intervalProgress?.taken == 1 }
            await pass(60, on: clock)
            await waitUntil { model.manual.intervalProgress == nil }
            #expect(await backend.captures == 2)
            #expect(model.manual.lastIntervalEnd == .finished)
            await finish(backend, events)
        }
    }

    // MARK: - Storage

    @Test func fullStorageStopsTheSeriesBeforeAPhotoThatMightNotFit() async throws {
        let clock = FakeClock(date: Self.start)
        let reader = FakeStatusReader(bytes: Int64.max / 2)
        let (model, backend, events) = await makeModel(clock: clock, reader: reader)
        await start(model, IntervalSettings(interval: 60, count: 5))
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        reader.bytes = try bytesPerPhoto(model) - 1
        await pass(60, on: clock)
        await waitUntil { model.manual.intervalProgress == nil }
        #expect(await backend.captures == 1)
        #expect(model.manual.lastIntervalResult == IntervalResult(end: .storageFull, taken: 1))
        let outcome = model.liveActivityOutcome(after: LiveActivityContent(kind: .interval, phase: .paused, taken: 1, total: 5))
        #expect(outcome == LiveActivityContent(kind: .interval, phase: .stopped, taken: 1, total: 5, stopReason: .storageFull))
        #expect(outcome.statusLine == .seriesStoppedStorageFull(saved: 1))
        await finish(backend, events)
    }

    @Test func withTheStorageCheckOffEveryPhotoIsTried() async {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock, reader: FakeStatusReader(bytes: 0))
        var settings = IntervalSettings(interval: 60, count: 2)
        settings.checksStorage = false
        await start(model, settings)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        await pass(60, on: clock)
        await waitUntil { model.manual.intervalProgress == nil }
        #expect(await backend.captures == 2)
        #expect(model.manual.lastIntervalEnd == .finished)
        await finish(backend, events)
    }

    // MARK: - Interrupted photos

    /// Runs a series of 3 whose second photo is cut short by a call, with Retake Interrupted
    /// Photos as given, and returns the result and the captures.
    func runInterruptedSeries(retakes: Bool) async -> (IntervalResult?, Int) {
        await runInterruptedSeries(retakes: retakes) { _ in }
    }

    /// The same, and hands the model to `check` after the series ended.
    func runInterruptedSeries(retakes: Bool, check: (CameraModel) -> Void) async -> (IntervalResult?, Int) {
        let clock = FakeClock(date: Self.start)
        let waits = WaitCounter()
        let (model, backend, events) = await makeModel(clock: clock) {
            await waits.add()
            try await Task.sleep(for: .seconds(60))
        }
        await backend.setOnCapture { number in number == 2 ? .notRunning : nil }
        var settings = IntervalSettings(interval: 60, count: 3)
        settings.retakesInterruptedPhotos = retakes
        await start(model, settings)
        await waitUntil { model.manual.intervalProgress?.taken == 1 }
        await pass(60, on: clock)
        await eventually { await waits.count == 1 }
        backend.inner.emitEvent(.interrupted(.inUseElsewhere))
        await waitUntil { model.manual.intervalProgress?.isPaused == true }
        if !retakes {
            #expect(model.manual.intervalProgress?.missed == 1)
            // The Live Activity counts the photo missed (issue #213). Once counted, the series runs
            // on toward its next photo on schedule (`IntervalProgress.with(taken:missed:…)`).
            let content = model.liveActivityContent(continuing: .interval, isInForeground: true, now: Self.start)
            #expect(content?.missed == 1)
            #expect(content?.statusLine == .photosTakenMissed(taken: 1, total: 3, missed: 1))
            await pass(60, on: clock)
        }
        backend.inner.emitEvent(.interruptionEnded)
        await waitUntil { model.manual.intervalProgress?.taken == 2 }
        if retakes { await pass(60, on: clock) }
        await waitUntil { model.manual.intervalProgress == nil }
        let captures = await backend.captures
        check(model)
        await finish(backend, events)
        return (model.manual.lastIntervalResult, captures)
    }

    /// A finished series' Live Activity ends with the photos taken, not the series' count, when
    /// photos were missed: a missed photo is never shown as taken.
    @Test func theLiveActivityOfAFinishedSeriesCountsOnlyThePhotosTaken() async {
        let behind = LiveActivityContent(kind: .interval, phase: .paused, taken: 1, total: 3)
        _ = await runInterruptedSeries(retakes: false) { model in
            let outcome = model.liveActivityOutcome(after: behind)
            #expect(outcome == LiveActivityContent(kind: .interval, phase: .finished, taken: 2, total: 3, missed: 1))
            // It says the photos missed, as the camera's card does.
            #expect(outcome.statusLine == .seriesFinishedMissed(saved: 2, missed: 1))
        }
        _ = await runInterruptedSeries(retakes: true) { model in
            #expect(
                model.liveActivityOutcome(after: behind)
                    == LiveActivityContent(kind: .interval, phase: .finished, taken: 3, total: 3))
        }
    }

    @Test func aPhotoCutShortIsTakenAgainWithRetakeOn() async {
        let (result, captures) = await runInterruptedSeries(retakes: true)
        #expect(result == IntervalResult(end: .finished, taken: 3, missed: 0))
        #expect(captures == 4)
    }

    @Test func aPhotoCutShortIsMissedWithRetakeOff() async {
        let (result, captures) = await runInterruptedSeries(retakes: false)
        #expect(result == IntervalResult(end: .finished, taken: 2, missed: 1))
        #expect(captures == 3)
    }

    // MARK: - Estimate

    @Test func theEstimateOfACountedSeriesGivesItsLeastTimeAndMostStorage() {
        let settings = IntervalSettings(interval: 10, count: 10)
        let estimate = IntervalEstimate(settings: settings, bytesPerPhoto: 1000, availableBytes: 20_000)
        #expect(estimate.stopAfter == .numberOfPhotos)
        #expect(estimate.photoCount == 10)
        #expect(estimate.leastSeconds == 90)
        #expect(estimate.bytes == 10_000)
        #expect(estimate.photosThatFit == 20)
        #expect(estimate.fits)

        let short = IntervalEstimate(settings: settings, bytesPerPhoto: 1000, availableBytes: 5_500)
        #expect(short.photosThatFit == 5)
        #expect(!short.fits)
        #expect(IntervalEstimate(settings: settings, bytesPerPhoto: 1000, availableBytes: -1).photosThatFit == 0)
        #expect(IntervalEstimate(settings: settings, bytesPerPhoto: 0, availableBytes: 7).photosThatFit == 7)
    }

    @Test func theEstimateOfATimedSeriesGivesItsMostPhotos() {
        let settings = IntervalSettings(interval: 10, count: 10, stopAfter: .time, duration: 3600)
        let estimate = IntervalEstimate(settings: settings, bytesPerPhoto: 1000, availableBytes: 100_000)
        #expect(estimate.stopAfter == .time)
        #expect(estimate.photoCount == 360)
        #expect(estimate.leastSeconds == 3600)
        #expect(estimate.bytes == 360_000)
        #expect(estimate.photosThatFit == 100)
        #expect(!estimate.fits)
    }

    @Test func theCameraEstimatesOnlyWhatItCanRead() async throws {
        let clock = FakeClock(date: Self.start)
        let (model, backend, events) = await makeModel(clock: clock, reader: FakeStatusReader(bytes: 1_000_000_000))
        let estimate = try #require(model.intervalEstimate)
        let bytes = try bytesPerPhoto(model)
        #expect(estimate == IntervalEstimate(settings: model.manual.interval, bytesPerPhoto: bytes, availableBytes: 1_000_000_000))
        await finish(backend, events)

        let (unknown, unknownBackend, unknownEvents) = await makeModel(clock: clock, reader: FakeStatusReader(bytes: nil))
        #expect(unknown.intervalEstimate == nil, "unknown storage")
        await finish(unknownBackend, unknownEvents)

        // The Lock Screen camera can't read the device's status.
        let lockScreen = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens))
        #expect(!lockScreen.deviceStatus.canRead)
        #expect(lockScreen.intervalEstimate == nil)
    }

    // MARK: - Presets

    @Test func presetsKeepTheOptionsAndOlderPresetsReadTheDefaults() throws {
        var setup = CameraSetup.factory
        #expect(setup.intervalStartDelay == 0)
        #expect(!setup.intervalStopsOnLowBattery)
        #expect(setup.intervalChecksStorage)
        #expect(setup.intervalRetakesInterruptedPhotos)
        #expect(setup.intervalShowsEstimate)

        setup.intervalStartDelay = 10
        setup.intervalStopsOnLowBattery = true
        setup.intervalChecksStorage = false
        setup.intervalRetakesInterruptedPhotos = false
        setup.intervalShowsEstimate = false
        let data = try JSONEncoder().encode(setup)
        let decoded = try JSONDecoder().decode(CameraSetup.self, from: data)
        #expect(decoded == setup)
        #expect(
            decoded.intervalSettings
                == IntervalSettings(
                    interval: 10, count: 10, startDelay: .tenSeconds, stopsOnLowBattery: true, checksStorage: false,
                    retakesInterruptedPhotos: false, showsEstimate: false))

        // A preset saved by 1.0.0 has none of the options.
        var older = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in [
            "intervalStartDelay", "intervalStopsOnLowBattery", "intervalChecksStorage", "intervalRetakesInterruptedPhotos",
            "intervalShowsEstimate",
        ] {
            older[key] = nil
        }
        let olderSetup = try JSONDecoder().decode(CameraSetup.self, from: JSONSerialization.data(withJSONObject: older))
        #expect(olderSetup.intervalSettings == .standard)

        // A start delay this version doesn't know is none.
        var later = setup
        later.intervalStartDelay = 5
        #expect(later.intervalSettings.startDelay == nil)
    }

    @Test func thePresetOfTheCameraHoldsTheOptions() async {
        let model = await CameraSetupTests.makeModel()
        var settings = IntervalSettings(interval: 30, count: 20, startDelay: .threeSeconds)
        settings.stopsOnLowBattery = true
        settings.retakesInterruptedPhotos = false
        await model.send(.manual(.setInterval(settings)))
        let setup = model.cameraSetup
        #expect(setup.intervalStartDelay == 3)
        #expect(setup.intervalStopsOnLowBattery)
        #expect(setup.intervalChecksStorage)
        #expect(!setup.intervalRetakesInterruptedPhotos)
        #expect(setup.intervalShowsEstimate)
        #expect(setup.intervalSettings == settings)
    }
}

/// The battery and storage tests made before each photo of a series (issue #213).
@MainActor
struct SeriesGuardTests {
    @Test func theBatteryIsTestedFirstThenTheStorage() {
        let reader = FakeStatusReader(bytes: 100, battery: BatteryReading(level: 0.1, isCharging: false, isLowPowerMode: false))
        let status = DeviceStatus(reader: reader, timing: .test)
        #expect(SeriesGuard.stop(status, bytesPerPhoto: 1000, checksBattery: true) == .batteryLow)
        #expect(SeriesGuard.stop(status, bytesPerPhoto: 1000, checksBattery: false) == .storageFull)
        #expect(SeriesGuard.stop(status, bytesPerPhoto: 1000, checksBattery: false, checksStorage: false) == nil)
        #expect(SeriesGuard.stop(status, bytesPerPhoto: 100, checksBattery: false) == nil, "a photo that just fits")

        // The status is read again each time.
        reader.batteryReading = BatteryReading(level: 0.11, isCharging: false, isLowPowerMode: false)
        reader.bytes = 1000
        #expect(SeriesGuard.stop(status, bytesPerPhoto: 1000, checksBattery: true) == nil)
        reader.batteryReading = BatteryReading(level: 0.01, isCharging: true, isLowPowerMode: false)
        #expect(SeriesGuard.stop(status, bytesPerPhoto: 1000, checksBattery: true) == nil, "charging")
    }

    @Test func anUnknownStatusNeverStopsASeries() {
        let status = DeviceStatus(reader: nil, timing: .test)
        #expect(SeriesGuard.stop(status, bytesPerPhoto: .max, checksBattery: true) == nil)
        let unknownBattery = DeviceStatus(
            reader: FakeStatusReader(bytes: nil, battery: BatteryReading(level: nil, isCharging: false, isLowPowerMode: false)),
            timing: .test)
        #expect(SeriesGuard.stop(unknownBattery, bytesPerPhoto: .max, checksBattery: true) == nil)
    }

    @Test func aStopReadsAsTheEndOfARunOrASeries() {
        #expect(SeriesStop.batteryLow.burstEnd == .batteryLow)
        #expect(SeriesStop.storageFull.burstEnd == .storageFull)
        #expect(SeriesStop.batteryLow.intervalEnd == .batteryLow)
        #expect(SeriesStop.storageFull.intervalEnd == .storageFull)
    }
}
