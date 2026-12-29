import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Photo and Video each keep their own ISO, shutter speed and aperture
/// (`VideoOptions.keepsExposurePerMode`): what changes with the mode, what is shared, what clears
/// both, and what a preset keeps.
@MainActor
struct ExposurePerModeTests {
    typealias Fixtures = ManualFixtures

    /// The same app, with its exposure values shared.
    static let sharing = VideoOptions(
        offeredFormats: VideoFixture.app.offeredFormats, preferredFormats: VideoFixture.app.preferredFormats,
        hevcDataRate: VideoFixture.app.hevcDataRate, clipNames: VideoFixture.clipNames, keepsExposurePerMode: false)

    /// A camera in Photo with Manual Controls on.
    func makeModel(options: VideoOptions = VideoFixture.app) async -> (CameraModel, ManualVideoBackend) {
        let backend = ManualVideoBackend()
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: CameraModelTests.saver())
        model.video.options = options
        await model.send(.start)
        await model.send(.manual(.setEnabled(true)))
        return (model, backend)
    }

    /// Changes the mode.
    func enter(_ mode: CameraMode, _ model: CameraModel) async { await model.send(.video(.setMode(mode))) }

    @Test func eachModeKeepsItsOwnValues() async {
        let (model, backend) = await makeModel()
        await model.send(.manual(.setValue(.shutter, 0.001)))
        await model.send(.manual(.setValue(.iso, 800)))
        await model.send(.manual(.setValue(.aperture, 2.8)))
        await enter(.video, model)
        #expect(model.manual.settings.exposure == .automatic, "Auto the first time")
        #expect(model.manual.exposureMode == .program)
        await model.send(.manual(.setValue(.shutter, 0.02)))
        await enter(.photo, model)
        #expect(model.manual.settings.exposure == ManualExposure(iso: 800, shutter: 0.001, aperture: 2.8))
        #expect(await backend.applied.last?.exposure == DeviceControls(settings: model.manual.settings, lens: Fixtures.wide).exposure)
        await enter(.video, model)
        #expect(model.manual.settings.exposure == ManualExposure(shutter: 0.02))
    }

    /// Focus, white balance, exposure compensation and metering are the same in both.
    @Test func theRestIsShared() async {
        let (model, _) = await makeModel()
        await model.send(.manual(.setValue(.focus, 0.3)))
        await model.send(.manual(.setWhiteBalancePreset(.shade)))
        await model.send(.manual(.setValue(.exposureCompensation, 1)))
        await model.send(.manual(.setMetering(.spot)))
        let photo = model.manual.settings
        await enter(.video, model)
        #expect(model.manual.settings == photo)
    }

    @Test func anAppCanShareThemAll() async {
        let (model, _) = await makeModel(options: Self.sharing)
        await model.send(.manual(.setValue(.shutter, 0.001)))
        await enter(.video, model)
        #expect(model.manual.settings.shutter == 0.001)
        #expect(!model.keepsExposurePerMode)
    }

    /// An app without video has one set of values.
    @Test func anAppWithoutVideoKeepsOneSet() {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ManualVideoBackend(), saver: CameraModelTests.saver())
        #expect(!model.keepsExposurePerMode)
    }

    /// A lock is for an exposure the camera sets whole: it ends where a mode has values set by hand,
    /// and stays otherwise.
    @Test func aLockDoesNotOutliveValuesSetByHand() async {
        let (model, _) = await makeModel()
        await model.send(.manual(.setValue(.iso, 400)))
        await enter(.video, model)
        await model.send(.manual(.setExposureLock(true)))
        #expect(model.manual.settings.exposureLocked)
        await enter(.photo, model)
        #expect(model.manual.settings.iso == 400)
        #expect(!model.manual.settings.exposureLocked)
        await model.send(.manual(.setAuto(.iso)))
        await model.send(.manual(.setExposureLock(true)))
        await enter(.video, model)
        #expect(model.manual.settings.exposureLocked)
    }

    /// Set All to Auto, and Manual Controls off, clear the values of both modes.
    @Test(arguments: [ManualControlIntent.allAuto, .setEnabled(false)])
    func autoClearsBothModes(intent: ManualControlIntent) async {
        let (model, _) = await makeModel()
        await model.send(.manual(.setValue(.shutter, 0.001)))
        await enter(.video, model)
        await model.send(.manual(.setValue(.shutter, 0.02)))
        await model.send(.manual(intent))
        #expect(model.manual.settings.exposure == .automatic)
        await enter(.photo, model)
        #expect(model.manual.settings.exposure == .automatic)
    }

    /// The mode in use changes nothing when it is entered again.
    @Test func theSameModeChangesNothing() async {
        let (model, _) = await makeModel()
        await model.send(.manual(.setValue(.iso, 400)))
        model.enterCameraMode(.photo)
        #expect(model.manual.settings.iso == 400)
    }

    // MARK: - Presets

    /// A preset saved in either mode holds both, and sets both in either mode.
    @Test(arguments: [CameraMode.photo, .video], [CameraMode.photo, .video])
    func aPresetHoldsBothModes(savedIn: CameraMode, appliedIn: CameraMode) async throws {
        let (model, _) = await makeModel()
        await model.send(.manual(.setValue(.shutter, 0.001)))
        await enter(.video, model)
        await model.send(.manual(.setValue(.shutter, 0.02)))
        await model.send(.manual(.setValue(.iso, 100)))
        await enter(savedIn, model)
        let setup = try JSONDecoder().decode(CameraSetup.self, from: try JSONEncoder().encode(model.cameraSetup))
        #expect(setup.shutter == 0.001 && setup.iso == nil)
        #expect(setup.videoExposure == ManualExposure(iso: 100, shutter: 0.02))

        let (other, _) = await makeModel()
        await enter(appliedIn, other)
        #expect(await other.applyCameraSetup(setup, manualControlsOn: true) == [])
        #expect(other.manual.settings.shutter == (appliedIn == .photo ? 0.001 : 0.02))
        await enter(appliedIn == .photo ? .video : .photo, other)
        #expect(other.manual.settings.shutter == (appliedIn == .photo ? 0.02 : 0.001))
    }

    /// A preset of an earlier version has Photo's values; Video is on Auto.
    @Test func anOlderPresetHasPhotosValues() async throws {
        let (model, _) = await makeModel()
        await enter(.video, model)
        let old = try JSONDecoder().decode(CameraSetup.self, from: Data(#"{"iso": 400, "shutter": 0.01}"#.utf8))
        #expect(old.videoExposure == .automatic)
        #expect(await model.applyCameraSetup(old, manualControlsOn: true) == [])
        #expect(model.manual.settings.exposure == .automatic)
        await enter(.photo, model)
        #expect(model.manual.settings.exposure == ManualExposure(iso: 400, shutter: 0.01))
    }

    /// Where the modes share their values, a preset sets the ones it always had, also in Video.
    @Test func aPresetInAnAppThatSharesThem() async {
        let (model, _) = await makeModel(options: Self.sharing)
        await enter(.video, model)
        var setup = CameraSetup()
        setup.lens = model.cameraSetup.lens
        setup.iso = 400
        #expect(await model.applyCameraSetup(setup, manualControlsOn: true) == [])
        #expect(model.manual.settings.iso == 400)
        #expect(model.cameraSetup.iso == 400 && model.cameraSetup.videoISO == nil)
    }

    /// Without manual controls every value is on Auto, whatever a preset says.
    @Test func withoutManualControlsNothingIsKeptForLater() async {
        let (model, _) = await makeModel()
        await model.send(.manual(.setEnabled(false)))
        model.manual.setExposureOfOtherMode(ManualExposure(iso: 400))
        #expect(model.manual.exposureOfOtherMode == .automatic)
    }
}
