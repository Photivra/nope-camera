import Foundation
import Testing

@testable import NopeCore

/// The lock of the controls (new in 1.3): whether it is offered is a stored setting, off by default;
/// the lock itself is the camera's state, never stored, and ends when the app leaves the foreground.
@MainActor
struct ControlsLockTests {
    // MARK: - The setting

    @Test func theOfferIsOffWithoutAFactoryValueAndIsSaved() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        #expect(!settings.offersControlsLock)
        settings.setOffersControlsLock(true)
        #expect(settings.offersControlsLock)
        #expect(NopeSettings(store: store, configuration: .test).offersControlsLock)
        settings.setOffersControlsLock(false)
        #expect(!NopeSettings(store: store, configuration: .test).offersControlsLock)
    }

    @Test(arguments: [false, true])
    func theFirstValueIsTheApps(isOn: Bool) {
        var values = TestConfiguration.values110
        values.offersControlsLock = isOn
        let settings = NopeSettings(
            store: InMemorySettingsStore(), configuration: FactorySettingsValuesTests.configuration(values))
        #expect(settings.offersControlsLock == isOn)
        #expect(FactorySettings(settings).offersControlsLock == isOn)
    }

    @Test func aChangeFromAnotherProcessIsReloaded() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        store.set(true, forKey: NopeSettings.Key.offersControlsLock)
        #expect(settings.reload())
        #expect(settings.offersControlsLock)
    }

    // MARK: - The lock

    /// A model whose camera answers at once.
    private func model() async -> CameraModel {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: FirstStartTests.oneLens))
        await model.send(.start)
        return model
    }

    @Test func theLockFollowsItsIntent() async {
        let model = await model()
        #expect(!model.areControlsLocked)
        await model.send(.setControlsLocked(true))
        #expect(model.areControlsLocked)
        await model.send(.setControlsLocked(false))
        #expect(!model.areControlsLocked)
    }

    @Test func leavingTheForegroundUnlocks() async {
        let model = await model()
        await model.send(.setControlsLocked(true))
        await model.send(.setInForeground(true))
        #expect(model.areControlsLocked, "only leaving ends it")
        await model.send(.setInForeground(false))
        #expect(!model.areControlsLocked)
        await model.send(.setInForeground(true))
        #expect(!model.areControlsLocked, "it doesn't come back")
    }

    @Test func aLockedCameraStillTakesIntents() async {
        // The interface ignores touches; the shutter, the hardware buttons, the Apple Watch and Siri
        // send the same intents, so the model refuses none.
        let model = await model()
        await model.send(.setControlsLocked(true))
        await model.send(.setCleanView(true))
        #expect(model.isCleanView)
        #expect(model.areControlsLocked)
    }

    @Test func lockingIsAnActionOfThePerson() {
        #expect(CameraIntent.setControlsLocked(true).isActivity)
        #expect(CameraIntent.setControlsLocked(false).isActivity)
    }
}
