import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Shooting Modes (issue #172; docs/design/release-1.1.md, section 27): which modes the camera's
/// row shows, the modes a device offers, and the switch to Single when the mode in use is
/// hidden. The stored choice is in `NopeSettingsTests`.
@MainActor
struct ShootingModesTests {
    // MARK: - The rules

    @Test func theCurrentModeFollowsAstroThenBracketThenTheDriveMode() {
        #expect(ShootingMode.current(mode: .single, isAstroOn: false, isBracketOn: false) == .single)
        #expect(ShootingMode.current(mode: .timer(.tenSeconds), isAstroOn: false, isBracketOn: false) == .timer)
        #expect(ShootingMode.current(mode: .burst, isAstroOn: false, isBracketOn: false) == .burst)
        #expect(ShootingMode.current(mode: .interval, isAstroOn: false, isBracketOn: false) == .interval)
        // Single and Timer are a bracket's start delay.
        #expect(ShootingMode.current(mode: .single, isAstroOn: false, isBracketOn: true) == .bracket)
        #expect(ShootingMode.current(mode: .timer(.threeSeconds), isAstroOn: false, isBracketOn: true) == .bracket)
        #expect(ShootingMode.current(mode: .burst, isAstroOn: false, isBracketOn: true) == .burst)
        #expect(ShootingMode.current(mode: .interval, isAstroOn: false, isBracketOn: true) == .interval)
        // Astro takes over the shutter whatever the mode, and is part of Interval (issue #214).
        #expect(ShootingMode.current(mode: .burst, isAstroOn: true, isBracketOn: true) == .interval)
        #expect(ShootingMode.current(mode: .single, isAstroOn: true, isBracketOn: false) == .interval)
    }

    @Test func theRawValuesAreStable() {
        #expect(ShootingMode.allCases.map(\.rawValue) == ["single", "timer", "burst", "bracket", "interval"])
        #expect(ShootingMode.timer.id == .timer)
    }

    @Test func singleIsAlwaysShownAndTheOrderNeverChanges() {
        let all = ShootingMode.allCases
        #expect(DriveModeVisibility.shown(offered: all, hidden: [], current: .single) == all)
        #expect(
            DriveModeVisibility.shown(offered: all, hidden: [.single, .timer, .interval], current: .single)
                == [.single, .burst, .bracket])
        #expect(
            DriveModeVisibility.shown(offered: all, hidden: Set(all), current: .single) == [.single], "never fewer than one")
    }

    @Test func theModeInUseStaysShownWhileHidden() {
        let all = ShootingMode.allCases
        // Chosen by a preset or Shortcuts while hidden: shown, in its place, until another is
        // chosen.
        #expect(
            DriveModeVisibility.shown(offered: all, hidden: [.burst, .interval], current: .interval)
                == [.single, .timer, .bracket, .interval])
    }

    @Test func theCountLeavesOutModesTheDeviceDoesNotOffer() {
        let withoutBracket: [ShootingMode] = [.single, .timer, .burst, .interval]
        #expect(DriveModeVisibility.shownCount(offered: withoutBracket, hidden: []) == 4)
        #expect(DriveModeVisibility.shownCount(offered: withoutBracket, hidden: [.burst]) == 3, "3 of 4")
        // A stored mode this device doesn't offer is kept and has no effect.
        #expect(DriveModeVisibility.shownCount(offered: withoutBracket, hidden: [.bracket]) == 4, "All")
        #expect(DriveModeVisibility.shownCount(offered: withoutBracket, hidden: [.single]) == 4)
        #expect(DriveModeVisibility.storable([.single, .bracket]) == [.bracket])
    }

    @Test func hidingTheModeInUseSwitchesToSingleUnlessPhotosAreBeingTaken() {
        #expect(DriveModeVisibility.switchesToSingle(current: .burst, hidden: [.burst], isTakingPhotos: false))
        #expect(!DriveModeVisibility.switchesToSingle(current: .burst, hidden: [.burst], isTakingPhotos: true))
        #expect(!DriveModeVisibility.switchesToSingle(current: .burst, hidden: [.timer], isTakingPhotos: false))
        #expect(!DriveModeVisibility.switchesToSingle(current: .single, hidden: [.single], isTakingPhotos: false))
    }

    // MARK: - The camera

    /// A started camera with manual controls on every lens: all five modes.
    func manualModel(
        reader: (any DeviceStatusReading)? = FakeStatusReader(bytes: nil),
        sleep: @escaping @Sendable (Double) async throws -> Void = { _ in }
    ) async -> CameraModel {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [ManualFixtures.wide]), saver: CameraModelTests.saver(), sleep: sleep,
            deviceStatusReader: reader)
        await model.send(.start)
        return model
    }

    @Test func aDeviceOffersBracketOnlyWhereALensSupportsItAndAstroIsPartOfInterval() async {
        #expect(await manualModel().offeredShootingModes == ShootingMode.allCases)
        #expect(ShootingMode.allCases.count == 5, "Astro is a switch in Interval Shooting (issue #214)")
        // No storage and battery reading (the Lock Screen camera): the same modes.
        let withoutAstro = await manualModel(reader: nil)
        #expect(!withoutAstro.deviceOffersAstro)
        #expect(withoutAstro.offeredShootingModes == [.single, .timer, .burst, .bracket, .interval])
        // A lens without brackets or manual controls: the four basic modes.
        let basic = await CameraModelTests.runningModel(ScriptedBackend(capabilities: CameraModelTests.oneLens))
        #expect(!basic.deviceOffersBracket)
        #expect(basic.offeredShootingModes == [.single, .timer, .burst, .interval])
        // An exposure bracket alone is enough.
        let exposure = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", maxBracketedPhotoCount: 3)
        let bracket = await CameraModelTests.runningModel(ScriptedBackend(capabilities: DeviceCapabilities(lenses: [exposure])))
        #expect(bracket.deviceOffersBracket)
        // A focus bracket alone is enough too, with manual focus on a manual backend.
        let focusOnly = Lens(id: "focus", kind: .wide, bayerRAWFormat: nil, manualControls: ManualFixtures.full)
        let focus = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [focusOnly]), saver: CameraModelTests.saver())
        await focus.send(.start)
        #expect(focus.deviceOffersBracket)
        let noFocus = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [ManualFixtures.bare]), saver: CameraModelTests.saver())
        await noFocus.send(.start)
        #expect(!noFocus.deviceOffersBracket)
        // Before the camera is ready: nothing beyond the basic modes.
        let starting = CameraModel(driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens))
        #expect(!starting.deviceOffersBracket)
    }

    @Test(arguments: [DriveMode.timer(.threeSeconds), .burst, .interval])
    func hidingTheDriveModeInUseSwitchesToSingle(_ mode: DriveMode) async {
        let model = await manualModel()
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        await model.send(.drive(.setMode(mode)))
        let current = model.currentShootingMode
        settings.setShootingMode(current, isShown: false)
        await model.leaveHiddenShootingMode(hidden: settings.hiddenDriveModes, settings: settings)
        #expect(model.drive.mode == .single)
        #expect(model.currentShootingMode == .single)
    }

    @Test func hidingAnotherModeChangesNothing() async {
        let model = await manualModel()
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        await model.send(.drive(.setMode(.burst)))
        settings.setShootingMode(.interval, isShown: false)
        await model.leaveHiddenShootingMode(hidden: settings.hiddenDriveModes, settings: settings)
        #expect(model.drive.mode == .burst)
    }

    @Test func hidingBracketTurnsTheBracketOff() async {
        let model = await manualModel()
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        await model.send(.bracket(.setOn(true)))
        #expect(model.currentShootingMode == .bracket)
        settings.setShootingMode(.bracket, isShown: false)
        await model.leaveHiddenShootingMode(hidden: settings.hiddenDriveModes, settings: settings)
        #expect(!model.isBracketOn)
        #expect(model.currentShootingMode == .single)
    }

    /// Issue #214: the Astro switch of Interval Shooting, turned off, selects Interval in the row,
    /// unless the person hid Interval; then the camera stays in Single.
    @Test func turningAstroOffInIntervalShootingSelectsIntervalUnlessItIsHidden() async {
        let model = await manualModel()
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        await model.send(.drive(.setMode(.interval)))
        await model.setAstro(true, settings: settings)
        #expect(model.astro.isOn)
        #expect(model.drive.mode == .single, "the helper chose Single")
        await model.turnOffAstroInIntervalShooting(hidden: settings.hiddenDriveModes, settings: settings)
        #expect(!model.astro.isOn)
        #expect(model.drive.mode == .interval)

        settings.setShootingMode(.interval, isShown: false)
        await model.send(.drive(.setMode(.single)))
        await model.setAstro(true, settings: settings)
        #expect(model.currentShootingMode == .interval, "the row shows Interval while the helper is on")
        await model.turnOffAstroInIntervalShooting(hidden: settings.hiddenDriveModes, settings: settings)
        #expect(!model.astro.isOn)
        #expect(model.drive.mode == .single)
        #expect(model.currentShootingMode == .single)
    }

    @Test func hidingIntervalTurnsAstroOff() async {
        let model = await manualModel()
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        await model.send(.astro(.setOn(true)))
        #expect(model.currentShootingMode == .interval)
        settings.setShootingMode(.interval, isShown: false)
        await model.leaveHiddenShootingMode(hidden: settings.hiddenDriveModes, settings: settings)
        #expect(!model.astro.isOn)
        #expect(model.currentShootingMode == .single)
    }

    @Test func aRunningCountdownContinuesInItsMode() async {
        let ticker = Ticker()
        let model = await manualModel(sleep: { _ in await ticker.sleep() })
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        await model.send(.drive(.setMode(.burst)))
        await model.send(.drive(.startTimer(seconds: 3)))
        #expect(model.drive.countdown.isRunning)
        settings.setShootingMode(.burst, isShown: false)
        await model.leaveHiddenShootingMode(hidden: settings.hiddenDriveModes, settings: settings)
        #expect(model.drive.mode == .burst, "it continues to its end")
        #expect(model.drive.countdown.isRunning)
        await tick(ticker)
    }
}
