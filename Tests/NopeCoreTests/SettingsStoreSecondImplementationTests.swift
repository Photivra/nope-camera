import Foundation
import Testing

@testable import NopeCore

/// The settings through a second store, `InMemorySettingsStore` (issue #206, part 4): a round
/// trip, a preset saved and applied, a snapshot, the shared-settings sync and the types that keep
/// their values in the settings' store. The rest of the settings tests run through
/// `NopeSettings(defaults:)`, the `UserDefaults` store.
@MainActor
struct SettingsStoreSecondImplementationTests {
    @Test func settingsRoundTripThroughAStoreInMemory() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .standard)
        #expect(settings.store === store)
        #expect(settings.configuration == .standard)
        settings.setNightMode(true)
        settings.setFormat(.jpeg, isSelected: true)
        settings.setTorchLevel(0.5)
        settings.setShootingMode(.burst, isShown: false)
        settings.storeRememberedDrive(RememberedDrive(timerDelay: .tenSeconds))
        var overlays = settings.overlays
        overlays.showsGrid = true
        settings.setOverlays(overlays)

        let reloaded = NopeSettings(store: store, configuration: .standard)
        #expect(reloaded.isNightModeOn)
        #expect(reloaded.formats == [.raw, .jpeg])
        #expect(reloaded.torchLevel == 0.5)
        #expect(reloaded.hiddenDriveModes == [.burst])
        #expect(reloaded.timerDelay == .tenSeconds)
        #expect(reloaded.overlays.showsGrid)
        // The keys are the ones the `UserDefaults` store has always used.
        #expect(store.bool(forKey: "NopeSettings.isNightModeOn"))
        #expect(store.bool(forKey: "NopeSettings.overlays.showsGrid"))
    }

    @Test func aPresetIsSavedAndAppliedInAStoreInMemory() async throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .standard)
        let presets = SettingsPresets(settings: settings)
        settings.setNightMode(true)
        let preset = try presets.saveCurrent(named: "Night", camera: nil)
        settings.setNightMode(false)
        let result = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(result.isApplied)
        #expect(settings.isNightModeOn)
        #expect(SettingsPresets(settings: settings).saved.map(\.name) == ["Night"], "the list is in the store")
    }

    @Test func aSnapshotCarriesTheStoresSettingsToAnotherStore() throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .standard)
        settings.setNightMode(true)
        settings.setShutterSound(false)
        let other = NopeSettings(store: InMemorySettingsStore(), configuration: .standard)
        #expect(other.apply(try settings.makeSnapshot()))
        #expect(other.isNightModeOn)
        #expect(!other.shutterSound)
    }

    /// The "Manual controls" key from before `NopeSettings` is a settings key outside the prefix:
    /// a snapshot copies it while the store holds it, as with a launch argument.
    @Test func theOldManualControlsKeyIsCopiedWhileTheStoreHoldsIt() throws {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .standard)
        #expect(!settings.storedSettingsKeys().contains(NopeSettings.Key.legacyManualControls))
        store.set(true, forKey: NopeSettings.Key.legacyManualControls)
        #expect(settings.storedSettingsKeys().contains(NopeSettings.Key.legacyManualControls))
        let values = try #require(
            PropertyListSerialization.propertyList(from: settings.makeSnapshot().values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.legacyManualControls] as? Bool == true)
    }

    @Test func theSyncPostsChangesMadeThroughAStoreInMemory() async {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .standard)
        let signal = FakeChangeSignal()
        var changes = 0
        let sync = SharedSettingsSync(settings: settings, signal: signal) { changes += 1 }
        settings.setNightMode(true)
        #expect(signal.posts >= 1, "posted before the setter returned")
        #expect(await eventually { changes == 1 })
        withExtendedLifetime(sync) {}
    }

    @Test func theGuideAndTheAssistantSessionKeepTheirValuesInTheSettingsStore() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .standard)
        GuideInvitation(settings: settings).dismiss()
        #expect(GuideInvitation(store: store).isAnswered)
        #expect(store.bool(forKey: GuideInvitation.answeredKey))

        store.set(AssistantSession.tipThreshold, forKey: AssistantSession.tipCounterKey)
        #expect(AssistantSession(store: store).showsTip)
        #expect(AssistantSession(settings: settings).showsTip)
    }
}
