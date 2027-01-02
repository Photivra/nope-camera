import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The app-supplied timings and warning thresholds (decision 211, item A18): their bounds, and that
/// another app's values reach each rule that reads them.
@MainActor
struct TimingOptionsTests {
    static let second = TestConfiguration.secondTiming

    // MARK: - Bounds

    /// The values within the bounds are kept as given.
    @Test func valuesWithinTheBoundsAreKept() {
        let timing = Self.second
        #expect(timing.idlePause == .seconds(60))
        #expect(timing.previewIdleDelay == .seconds(20))
        #expect(timing.constrainedPreviewIdleDelay == .seconds(5))
        #expect(timing.lowStoragePhotoCount == 5)
        #expect(timing.lowBatteryLevel == 0.2)
        #expect(timing.seriesStopBatteryLevel == 0.3)
        #expect(timing.dimmedBrightness == 0.4)
        #expect(timing.liveActivityStaleMarginSeconds == 5)
        #expect(timing.liveActivitySavingStaleSeconds == 10)
        #expect(timing.liveActivityUnattendedStaleSeconds == 100)
        #expect(timing.liveActivityMinimumUpdateInterval == 7)
        #expect(timing.liveActivityEndedDuration == 15)
        #expect(timing.steadyHintQuietTime == .seconds(600))
        #expect(timing.flickerHintQuietTime == .seconds(300))
        #expect(timing.tooBrightHintQuietTime == .seconds(240))
        #expect(timing.closeUpHintQuietTime == .seconds(180))
        #expect(timing.recordingLockSettleTime == .seconds(2))
        #expect(timing.recordingPauseLimit == .seconds(60))
    }

    /// A value below its bounds is read as the lowest, above them as the highest, and a level that
    /// is not a number as the lowest.
    @Test func eachValueStaysInItsBounds() {
        let low = TimingOptions(
            idlePause: .zero, previewIdleDelay: .zero, constrainedPreviewIdleDelay: .zero, lowStoragePhotoCount: 0,
            lowBatteryLevel: 0, seriesStopBatteryLevel: -1, dimmedBrightness: 0, liveActivityStaleMarginSeconds: -1,
            liveActivitySavingStaleSeconds: 0, liveActivityUnattendedStaleSeconds: 0, liveActivityMinimumUpdateInterval: 0,
            liveActivityEndedDuration: -1, steadyHintQuietTime: .seconds(-1), flickerHintQuietTime: .seconds(-1), tooBrightHintQuietTime: .seconds(-1), closeUpHintQuietTime: .seconds(-1),
            recordingLockSettleTime: .seconds(-1), recordingPauseLimit: .seconds(-1))
        #expect(low.idlePause == .seconds(10))
        #expect(low.previewIdleDelay == .seconds(1))
        #expect(low.constrainedPreviewIdleDelay == .seconds(1))
        #expect(low.lowStoragePhotoCount == 1)
        #expect(low.lowBatteryLevel == 0.01)
        #expect(low.seriesStopBatteryLevel == 0.01)
        #expect(low.dimmedBrightness == 0.01)
        #expect(low.liveActivityStaleMarginSeconds == 0)
        #expect(low.liveActivitySavingStaleSeconds == 1)
        #expect(low.liveActivityUnattendedStaleSeconds == 1)
        #expect(low.liveActivityMinimumUpdateInterval == 1)
        #expect(low.liveActivityEndedDuration == 0)
        #expect(low.steadyHintQuietTime == .zero)
        #expect(low.flickerHintQuietTime == .zero)
        #expect(low.tooBrightHintQuietTime == .zero)
        #expect(low.closeUpHintQuietTime == .zero)
        #expect(low.recordingLockSettleTime == .zero)
        #expect(low.recordingPauseLimit == .zero)

        let high = TimingOptions(
            idlePause: .seconds(100_000), previewIdleDelay: .seconds(100_000),
            constrainedPreviewIdleDelay: .seconds(100_000), lowStoragePhotoCount: 100_000, lowBatteryLevel: 1,
            seriesStopBatteryLevel: 1, dimmedBrightness: 2, liveActivityStaleMarginSeconds: 100_000,
            liveActivitySavingStaleSeconds: 100_000, liveActivityUnattendedStaleSeconds: 1_000_000,
            liveActivityMinimumUpdateInterval: 100_000, liveActivityEndedDuration: 100_000,
            steadyHintQuietTime: .seconds(100_000), flickerHintQuietTime: .seconds(100_000), tooBrightHintQuietTime: .seconds(100_000), closeUpHintQuietTime: .seconds(100_000),
            recordingLockSettleTime: .seconds(100_000), recordingPauseLimit: .seconds(100_000))
        #expect(high.idlePause == .seconds(3600))
        #expect(high.previewIdleDelay == .seconds(600))
        #expect(high.constrainedPreviewIdleDelay == .seconds(600))
        #expect(high.lowStoragePhotoCount == 1000)
        #expect(high.lowBatteryLevel == 0.5)
        #expect(high.seriesStopBatteryLevel == 0.5)
        #expect(high.dimmedBrightness == 1)
        #expect(high.liveActivityStaleMarginSeconds == 3600)
        #expect(high.liveActivitySavingStaleSeconds == 3600)
        #expect(high.liveActivityUnattendedStaleSeconds == 86_400)
        #expect(high.liveActivityMinimumUpdateInterval == 3600)
        #expect(high.liveActivityEndedDuration == 14_400)
        #expect(high.steadyHintQuietTime == .seconds(86_400))
        #expect(high.flickerHintQuietTime == .seconds(86_400))
        #expect(high.tooBrightHintQuietTime == .seconds(86_400))
        #expect(high.closeUpHintQuietTime == .seconds(86_400))
        #expect(high.recordingLockSettleTime == .seconds(5))
        #expect(high.recordingPauseLimit == .seconds(3600))

        let unknown = TimingOptions(
            idlePause: .seconds(180), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
            lowStoragePhotoCount: 25, lowBatteryLevel: .nan, seriesStopBatteryLevel: .nan, dimmedBrightness: .nan,
            liveActivityStaleMarginSeconds: .nan, liveActivitySavingStaleSeconds: .nan,
            liveActivityUnattendedStaleSeconds: .nan, liveActivityMinimumUpdateInterval: .nan,
            liveActivityEndedDuration: .nan)
        #expect(unknown.lowBatteryLevel == 0.01)
        #expect(unknown.seriesStopBatteryLevel == 0.01)
        #expect(unknown.dimmedBrightness == 0.01)
        #expect(unknown.liveActivityStaleMarginSeconds == 0)
        #expect(unknown.liveActivityEndedDuration == 0)
    }

    /// The fixture is 1.1.0's values, written out, and it is the tests' configuration's.
    @Test func theFixtureIs110s() {
        let timing = TimingOptions.test
        #expect(timing == NopeConfiguration.test.timing)
        #expect(timing.idlePause == .seconds(180))
        #expect(timing.previewIdleDelay == .seconds(10))
        #expect(timing.constrainedPreviewIdleDelay == .seconds(3))
        #expect(timing.lowStoragePhotoCount == 25)
        #expect(timing.lowBatteryLevel == 0.03)
        #expect(timing.seriesStopBatteryLevel == 0.1)
        #expect(timing.dimmedBrightness == 0.1)
        #expect(timing.liveActivityStaleMarginSeconds == 30)
        #expect(timing.liveActivitySavingStaleSeconds == 60)
        #expect(timing.liveActivityUnattendedStaleSeconds == 600)
        #expect(timing.liveActivityMinimumUpdateInterval == 30)
        #expect(timing.liveActivityEndedDuration == 120)
        #expect(timing.steadyHintQuietTime == .zero, "left out: a closed hint returns as in 1.2")
        #expect(timing.flickerHintQuietTime == .zero)
        #expect(timing.tooBrightHintQuietTime == .zero)
        #expect(timing.closeUpHintQuietTime == .zero)
        #expect(timing.recordingLockSettleTime == .zero, "left out: no wait")
        #expect(timing.recordingPauseLimit == .zero, "left out: no pause")
    }

    // MARK: - Another app's values reach each rule

    /// The model starts its idle pause with the app's period and gives its status the app's
    /// thresholds.
    @Test func theModelUsesTheAppsIdlePauseAndThresholds() {
        let model = CameraModel(driveOptions: .test, timingOptions: Self.second, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable))
        #expect(model.timingOptions == Self.second)
        #expect(model.idlePause.pauseAfter == .seconds(60))
        #expect(model.deviceStatus.timing == Self.second)
        #expect(model.manual.steadyHintQuietTime == .seconds(600))
        #expect(model.manual.flickerHintQuietTime == .seconds(300))
        #expect(model.manual.tooBrightHintQuietTime == .seconds(240))
        #expect(model.manual.recordingLockSettleTime == .seconds(2))
    }

    /// The storage and battery warnings show at the app's thresholds.
    @Test func theWarningsFollowTheAppsThresholds() {
        let reader = FakeStatusReader(bytes: 4000, battery: BatteryReading(level: 0.2, isCharging: false, isLowPowerMode: false))
        let status = DeviceStatus(reader: reader, timing: Self.second)
        status.refresh()
        #expect(status.storageWarning(bytesPerPhoto: 1000) == .low(photosThatFit: 4))
        #expect(status.storageWarning(bytesPerPhoto: 800) == nil, "5 fit")
        #expect(status.batteryWarning == BatteryWarning(percent: 20, isLowPowerMode: false))
        let fixture = DeviceStatus(reader: reader, timing: .test)
        fixture.refresh()
        #expect(fixture.batteryWarning == nil, "20% is above 1.1.0's 3%")
        #expect(fixture.storageWarning(bytesPerPhoto: 800) == .low(photosThatFit: 5))
    }

    /// A series stops at the app's level.
    @Test func aSeriesStopsAtTheAppsLevel() {
        let reader = FakeStatusReader(bytes: nil, battery: BatteryReading(level: 0.25, isCharging: false, isLowPowerMode: false))
        #expect(SeriesGuard.stop(DeviceStatus(reader: reader, timing: Self.second), bytesPerPhoto: 1, checksBattery: true) == .batteryLow)
        #expect(SeriesGuard.stop(DeviceStatus(reader: reader, timing: .test), bytesPerPhoto: 1, checksBattery: true) == nil)
    }

    /// The viewfinder's rate is lowered after the app's delays.
    @Test func thePreviewRateFollowsTheAppsDelays() {
        let rate = { (idle: Duration, lowPower: Bool) in
            PreviewRateRule.rate(
                idleFor: idle, isSeriesRunning: false, isControlInUse: false, heat: .nominal, isLowPowerMode: lowPower,
                timing: Self.second)
        }
        #expect(rate(.seconds(19), false) == .full)
        #expect(rate(.seconds(20), false) == .reduced)
        #expect(rate(.seconds(4), true) == .full)
        #expect(rate(.seconds(5), true) == .reduced)
        #expect(
            PreviewRateRule.timeUntilReduced(
                idleFor: .seconds(2), isSeriesRunning: false, isControlInUse: false, heat: .serious, isLowPowerMode: false,
                timing: Self.second) == .seconds(3))
    }

    /// The Live Activity's stale dates follow the app's times.
    @Test func theStaleDatesFollowTheAppsTimes() {
        let sent = Date(timeIntervalSince1970: 1_800_000_000)
        let timing = Self.second
        let bare = LiveActivityContent(kind: .interval, phase: .countingDown, taken: 0, total: 5)
        #expect(
            bare.staleDate(sentAt: sent, nextChange: nil, changeSeconds: 0, leftScreenAt: nil, timing: timing)
                == sent.addingTimeInterval(5))
        let running = LiveActivityContent(kind: .burst, phase: .running, taken: 1)
        #expect(
            running.staleDate(sentAt: sent, nextChange: nil, changeSeconds: 6, leftScreenAt: nil, timing: timing)
                == sent.addingTimeInterval(7 + 6 + 5))
        let saving = LiveActivityContent(kind: .burst, phase: .saving, taken: 1)
        #expect(
            saving.staleDate(sentAt: sent, nextChange: nil, changeSeconds: 0, leftScreenAt: nil, timing: timing)
                == sent.addingTimeInterval(10))
        let paused = LiveActivityContent(kind: .burst, phase: .savingPaused, taken: 1)
        #expect(
            paused.staleDate(sentAt: sent, nextChange: nil, changeSeconds: 0, leftScreenAt: nil, timing: timing)
                == sent.addingTimeInterval(100))
    }

    /// The coordinator reads the model's times: an activity that ends out of the foreground stays
    /// for the app's time.
    @Test func theCoordinatorUsesTheModelsTimes() async {
        let backend = ScriptedManualBackend(lenses: [ManualFixtures.wide])
        let model = CameraModel(driveOptions: .test, timingOptions: Self.second, backend: backend, saver: CameraModelTests.saver(), sleep: { _ in })
        await model.send(.start)
        let presenter = FakeLiveActivities()
        let clock = FakeClock()
        let coordinator = LiveActivityCoordinator(presenter: presenter, backgroundTime: FakeBackgroundTime(), clock: clock.clock)
        coordinator.isEnabled = true
        model.drive.beginBurst()
        coordinator.apply(model)
        model.drive.recordTaken()
        clock.advance(by: 6)
        coordinator.apply(model)
        #expect(presenter.updates.isEmpty, "within the app's 7 seconds")
        clock.advance(by: 1)
        coordinator.apply(model)
        #expect(presenter.updates.count == 1)
        coordinator.isInForeground = false
        model.drive.endBurst(.cameraStopped)
        coordinator.apply(model)
        #expect(presenter.ends.last?.dismissal == .after(clock.date.addingTimeInterval(15)))
    }

    /// The screen dims to the app's brightness.
    @Test func theScreenDimsToTheAppsBrightness() {
        let screen = CountingScreen(brightness: 0.8)
        let keeper = SeriesScreenKeeper(screen: screen, dimmedBrightness: Self.second.dimmedBrightness)
        #expect(keeper.dimmedBrightness == 0.4)
        keeper.update(isSeriesRunning: true, isInForeground: true)
        #expect(screen.brightness == 0.4)
    }
}
