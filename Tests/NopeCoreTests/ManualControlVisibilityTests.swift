import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The manual controls the person chose to see (issue #441): the rules, how the choice is stored, what
/// hiding a control does to the camera, and what follows the choice.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ManualControlVisibilityTests {
    typealias Fixtures = ManualFixtures
    typealias Rules = ManualControlVisibility

    nonisolated static let all = Set(ManualControl.allCases)

    // MARK: - The rules

    @Test func theLastControlStaysShown() {
        let five = Self.all.subtracting([.iso])
        #expect(Rules.canHide(.iso, hidden: []))
        #expect(!Rules.canHide(.iso, hidden: five))
        #expect(Rules.canHide(.focus, hidden: five), "one that is hidden already")
        #expect(Rules.storable(five) == five)
        #expect(Rules.storable(Self.all).isEmpty)
        #expect(Rules.shownCount(hidden: []) == 6)
        #expect(Rules.shownCount(hidden: [.focus, .aperture]) == 4)
        #expect(Rules.shownCount(hidden: five) == 1)
        #expect(Rules.shownCount(hidden: Self.all) == 6)
    }

    @Test func onlyModesWhoseControlsShowAreListed() {
        let modes = ExposureMode.allCases
        #expect(Rules.exposureModes(modes, hidden: [], current: .program) == modes)
        #expect(Rules.exposureModes(modes, hidden: [.focus, .exposureCompensation], current: .program) == modes)
        #expect(Rules.exposureModes(modes, hidden: [.shutter], current: .program) == [.program, .aperturePriority, .isoPriority])
        #expect(Rules.exposureModes(modes, hidden: [.iso, .aperture], current: .program) == [.program, .shutterPriority])
        #expect(Rules.exposureModes(modes, hidden: [.iso, .shutter, .aperture], current: .manual) == [.program, .manual])
        #expect(ExposureMode.program.controls.isEmpty)
    }

    // MARK: - The setting

    @Test func aChoiceIsStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.hiddenManualControls.isEmpty)
        for control in ManualControl.allCases { settings.setManualControl(control, isShown: false) }
        #expect(settings.hiddenManualControls == Self.all.subtracting([.whiteBalance]), "the last one stays")
        settings.setManualControl(.iso, isShown: true)
        settings.setManualControl(.shutter, isShown: true)
        settings.setManualControl(.shutter, isShown: true)
        #expect(settings.hiddenManualControls == [.exposureCompensation, .aperture, .focus])
        #expect(
            scratch.defaults.stringArray(forKey: NopeSettings.Key.hiddenManualControls)
                == ["aperture", "exposureCompensation", "focus"])
        #expect(NopeSettings(defaults: scratch.defaults).hiddenManualControls == settings.hiddenManualControls)
        // A name this version doesn't know is dropped, and a list of them all hides none.
        scratch.defaults.set(["focus", "later"], forKey: NopeSettings.Key.hiddenManualControls)
        #expect(settings.reload())
        #expect(settings.hiddenManualControls == [.focus])
        scratch.defaults.set(ManualControl.allCases.map(\.rawValue), forKey: NopeSettings.Key.hiddenManualControls)
        #expect(settings.reload())
        #expect(settings.hiddenManualControls.isEmpty)
    }

    @Test func itReachesTheLockScreenCameraButNoPreset() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setManualControl(.focus, isShown: false)
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(lockScreen.apply(try settings.makeSnapshot()))
        #expect(lockScreen.hiddenManualControls == [.focus])
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Street", camera: nil)
        let values = try #require(
            PropertyListSerialization.propertyList(from: preset.settings.values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.hiddenManualControls] == nil)
        settings.setManualControl(.iso, isShown: false)
        _ = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(settings.hiddenManualControls == [.focus, .iso])
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.hiddenManualControls == [.focus, .iso])
        // Factory Defaults shows them all, and undo brings the choice back.
        _ = await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(settings.hiddenManualControls.isEmpty)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.hiddenManualControls == [.focus, .iso])
    }

    // MARK: - The camera

    /// A camera in Photo with Manual Controls on, whose modes keep their own exposure.
    private func makeModel(lens: Lens = Fixtures.wide, manual: Bool = true) async -> CameraModel {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ManualVideoBackend(lens: lens), saver: CameraModelTests.saver())
        model.video.options = VideoFixture.app
        await model.send(.start)
        if manual { await model.send(.manual(.setEnabled(true))) }
        return model
    }

    @Test func aHiddenControlShowsWhileItIsSetByHand() async {
        let model = await makeModel()
        model.manual.hiddenControls = [.iso, .exposureCompensation]
        #expect(model.manual.isShown(.shutter))
        #expect(!model.manual.isShown(.iso) && !model.manual.isShown(.exposureCompensation))
        #expect(!model.manual.shownExposureModes.contains(.isoPriority))
        await model.send(.manual(.setValue(.iso, 800)))
        #expect(model.manual.isShown(.iso))
        #expect(model.manual.shownExposureModes.contains(.isoPriority), "the mode in use")
        #expect(!model.manual.shownExposureModes.contains(.manual))
        // Compensation that a manual exposure leaves without effect is still set.
        await model.send(.manual(.setValue(.exposureCompensation, 1)))
        await model.send(.manual(.setValue(.shutter, 0.01)))
        #expect(model.manual.availability(of: .exposureCompensation) == .blockedByManualExposure)
        #expect(model.manual.isShown(.exposureCompensation))
        await model.send(.manual(.setAuto(.iso)))
        #expect(!model.manual.isShown(.iso))
    }

    /// An aperture set on another lens has no effect on one that can't change its own.
    @Test func aControlTheLensCannotUseStaysHidden() async {
        let fixed = await makeModel(lens: Fixtures.basicLens)
        fixed.manual.hiddenControls = [.aperture]
        fixed.manual.settings.aperture = 2.8
        #expect(!fixed.manual.isShown(.aperture))
        fixed.manual.hiddenControls = []
        #expect(fixed.manual.isShown(.aperture))
        let bare = await makeModel(lens: Fixtures.bare)
        bare.manual.hiddenControls = [.focus]
        bare.manual.settings.focus = 0.2
        #expect(!bare.manual.isShown(.focus))
    }

    @Test func hidingAControlPutsItOnAutoInBothModes() async {
        let model = await makeModel()
        await model.send(.manual(.setValue(.shutter, 0.001)))
        await model.send(.manual(.setValue(.iso, 800)))
        await model.send(.video(.setMode(.video)))
        await model.send(.manual(.setValue(.shutter, 0.02)))
        await model.send(.manual(.setValue(.exposureCompensation, 1)))
        await model.leaveHiddenManualControl(.shutter)
        #expect(model.manual.settings.shutter == nil)
        #expect(model.manual.exposureOfOtherMode == ManualExposure(iso: 800))
        await model.leaveHiddenManualControl(.exposureCompensation)
        #expect(model.manual.settings.exposureCompensation == 0)
        #expect(model.manual.exposureOfOtherMode == ManualExposure(iso: 800))
        // One on Auto already changes nothing.
        let settings = model.manual.settings
        await model.leaveHiddenManualControl(.focus)
        #expect(model.manual.settings == settings)
    }

    /// Without ISO or shutter priority the two are set together, so they go together.
    @Test func withoutPriorityModesTheOtherModesPairGoesTogether() async {
        let model = await makeModel(lens: Fixtures.basicLens)
        model.manual.exposureOfOtherMode = ManualExposure(iso: 400, shutter: 0.01)
        await model.leaveHiddenManualControl(.iso)
        #expect(model.manual.exposureOfOtherMode == .automatic)
    }

    @Test func hidingWhiteBalanceEndsAiming() async {
        let model = await makeModel()
        await model.send(.manual(.beginWhiteBalanceMeasurement))
        #expect(model.manual.whiteBalanceMeasurement == .aiming)
        await model.leaveHiddenManualControl(.whiteBalance)
        #expect(model.manual.whiteBalanceMeasurement == .none)
    }

    /// The Exposure control of full auto isn't in the row.
    @Test func fullAutoKeepsItsCompensation() async {
        let model = await makeModel(manual: false)
        await model.send(.auto(.setExposureCompensation(1)))
        await model.leaveHiddenManualControl(.exposureCompensation)
        #expect(model.manual.settings.exposureCompensation == 1)
    }

    @Test func astroKeepsItsValues() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ManualVideoBackend(), saver: CameraModelTests.saver(), sleep: { _ in },
            deviceStatusReader: FakeStatusReader(bytes: nil))
        await model.send(.start)
        await model.setAstro(true, settings: settings)
        let iso = model.manual.settings.iso
        #expect(iso != nil)
        model.manual.hiddenControls = [.iso]
        await model.leaveHiddenManualControl(.iso)
        #expect(model.manual.settings.iso == iso && model.manual.isShown(.iso))
    }

    @Test func aRecordingIsWaitedFor() async {
        let model = await makeModel()
        await model.send(.manual(.setValue(.iso, 800)))
        await model.send(.manual(.setValue(.focus, 0.3)))
        model.video.state = .recording(since: .now)
        model.manual.hiddenControls = [.iso, .focus]
        await model.leaveHiddenManualControl(.iso)
        await model.leaveHiddenManualControl(.focus)
        #expect(model.manual.settings.iso == 800 && model.manual.settings.focus == 0.3)
        // Shown again before the recording ends.
        model.manual.hiddenControls = [.iso]
        model.video.state = .saving
        await waitUntil { model.manual.settings.iso == nil }
        #expect(model.manual.settings.iso == nil)
        #expect(model.manual.settings.focus == 0.3)
        #expect(model.manualControlsWait == nil && model.manualControlsToLeave.isEmpty)
    }

    // MARK: - The capture button

    @Test func aHiddenControlHasNoPicker() async {
        let (model, _) = await CaptureControlsTests.camera(manual: true)
        #expect(model.captureControlPickers().contains { $0.item == .iso })
        model.manual.hiddenControls = [.iso, .exposureCompensation]
        #expect(!model.captureControlPickers().contains { $0.item == .iso || $0.item == .exposureCompensation })
        #expect(model.captureControlPickers().contains { $0.item == .shutter })
        await model.send(.manual(.setValue(.iso, 400)))
        #expect(model.captureControlPickers().contains { $0.item == .iso })
        // In full auto there is no row to hide it from.
        await model.send(.manual(.setEnabled(false)))
        #expect(model.captureControlPickers().contains { $0.item == .exposureCompensation })
    }
}
