import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The app's factory camera at launch (decision 202, as answered on 2026-12-19): an app's own
/// factory camera is what the camera opens on, the tests' configuration (Photivra Nope Camera's
/// full auto on the default lens) opens as 1.1.0 did, and the stored Timer and Burst choices of
/// an update stay on top.
@MainActor
struct FactoryCameraLaunchTests {
    /// A factory camera on the telephoto, in Single.
    static var telephotoCamera: CameraSetup {
        var camera = CameraSetup.factory
        camera.lens = CameraSetup.LensChoice(CameraSetupTests.telephoto)
        return camera
    }

    /// Settings on an empty store with a configuration whose factory camera is `camera`.
    static func settings(camera: CameraSetup, store: InMemorySettingsStore = InMemorySettingsStore()) -> NopeSettings {
        var configuration = NopeConfiguration.test
        configuration.factoryCamera = camera
        return NopeSettings(store: store, configuration: configuration)
    }

    /// A model with the three lenses of ``CameraSetupTests``, not started.
    static func unstartedModel() -> CameraModel {
        CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedManualBackend(lenses: [ManualFixtures.wide, ManualFixtures.basicLens, CameraSetupTests.telephoto]),
            saver: CameraModelTests.saver(), sleep: { _ in }, deviceStatusReader: FakeStatusReader(bytes: nil))
    }

    /// A fresh install opens on the app's factory camera once the camera is ready.
    @Test func aFreshInstallOpensOnTheFactoryCamera() async {
        let model = Self.unstartedModel()
        var camera = Self.telephotoCamera
        camera.drive = CameraSetup.driveName(.burst)
        await model.restoreCamera(from: Self.settings(camera: camera))
        #expect(model.pendingFactoryCamera != nil, "waiting for the camera")
        await model.send(.start)
        #expect(model.pendingFactoryCamera == nil)
        #expect(model.selectedLensID == "tele")
        #expect(model.drive.mode == .burst)
    }

    /// Called once the camera is ready, the factory camera applies at once.
    @Test func aReadyCameraTakesTheFactoryCameraAtOnce() async {
        let model = await CameraSetupTests.makeModel()
        #expect(model.selectedLensID == "wide")
        await model.restoreCamera(from: Self.settings(camera: Self.telephotoCamera))
        #expect(model.pendingFactoryCamera == nil)
        #expect(model.selectedLensID == "tele")
    }

    /// With the tests' configuration, Photivra Nope Camera's, a fresh install opens in full auto
    /// on the default lens, exactly as a camera nothing is restored to.
    @Test func theFactoryCameraOfTheAppOpensAs110() async {
        let model = Self.unstartedModel()
        await model.restoreCamera(from: NopeSettings(store: InMemorySettingsStore(), configuration: .test))
        #expect(model.pendingFactoryCamera == nil, "nothing to apply")
        await model.send(.start)
        let untouched = Self.unstartedModel()
        await untouched.send(.start)
        #expect(model.selectedLensID == "wide")
        #expect(model.cameraSetup == untouched.cameraSetup)
        #expect(model.drive.mode == untouched.drive.mode)
        #expect(model.manual.settings == ManualSettings.automatic)
    }

    /// An update from 1.1.0 keeps the person's stored Timer and Burst choices on top of the
    /// factory camera.
    @Test func anUpdateKeepsTheStoredDriveChoices() async {
        let store = InMemorySettingsStore()
        let settings = Self.settings(camera: Self.telephotoCamera, store: store)
        settings.storeRememberedDrive(
            RememberedDrive(timerDelay: .tenSeconds, burstSpeed: .slow, startsOnTimer: true), changedFrom: RememberedDrive())
        let model = Self.unstartedModel()
        await model.restoreCamera(from: Self.settings(camera: Self.telephotoCamera, store: store))
        await model.send(.start)
        #expect(model.selectedLensID == "tele")
        #expect(model.drive.timerDelay == .tenSeconds)
        #expect(model.drive.burstSpeed == .slow)
        #expect(model.isOnTimer)
    }
}
