import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Match Your Meter (issue #391): the adjustment's range and arithmetic, the stored setting, and
/// how presets and Factory Defaults treat it (the maintainer, 2026-12-22).
@MainActor
struct MeterMatchTests {
    // MARK: - The value

    @Test func theRangeIsThirdsFromMinusTwoToPlusTwoStops() {
        #expect(MeterMatch.thirdsRange == -6...6)
        #expect(MeterMatch(thirds: 6).stops == 2)
        #expect(MeterMatch(thirds: -6).stops == -2)
        #expect(MeterMatch(thirds: 1).stops == 1.0 / 3.0)
    }

    @Test(arguments: [(-100, -6), (-7, -6), (-6, -6), (0, 0), (4, 4), (6, 6), (7, 6), (Int.max, 6)])
    func aValueOutsideTheRangeIsMovedInside(thirds: Int, expected: Int) {
        #expect(MeterMatch(thirds: thirds).thirds == expected)
    }

    @Test func offIsTheOnlyValueThatIsNotOn() {
        #expect(MeterMatch.off.thirds == 0)
        #expect(!MeterMatch.off.isOn)
        for thirds in MeterMatch.thirdsRange where thirds != 0 {
            #expect(MeterMatch(thirds: thirds).isOn)
        }
    }

    @Test func theAdjustmentIsAddedToTheExposureValue() {
        #expect(MeterMatch.off.adjusted(11.2) == 11.2)
        #expect(abs(MeterMatch(thirds: 1).adjusted(11) - (11 + 1.0 / 3.0)) < 1e-12)
        #expect(abs(MeterMatch(thirds: -5).adjusted(11) - (11 - 5.0 / 3.0)) < 1e-12)
        #expect(MeterMatch(thirds: 6).adjusted(-1) == 1)
    }

    // MARK: - The setting

    @Test func theSettingIsOffWithoutAStoredValueAndIsSaved() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        #expect(settings.meterMatch == .off)
        settings.setMeterMatch(MeterMatch(thirds: 2))
        #expect(settings.meterMatch == MeterMatch(thirds: 2))
        #expect(store.integer(forKey: NopeSettings.Key.meterMatch) == 2)
        #expect(NopeSettings(store: store, configuration: .test).meterMatch == MeterMatch(thirds: 2))
        settings.setMeterMatch(.off)
        #expect(NopeSettings(store: store, configuration: .test).meterMatch == .off)
    }

    @Test func aStoredValueOutsideTheRangeIsReadInsideIt() {
        let store = InMemorySettingsStore()
        store.set(40, forKey: NopeSettings.Key.meterMatch)
        #expect(NopeSettings(store: store, configuration: .test).meterMatch == MeterMatch(thirds: 6))
    }

    @Test(arguments: [MeterMatch.off, MeterMatch(thirds: -2)])
    func theFirstValueIsTheApps(match: MeterMatch) {
        var values = TestConfiguration.values110
        values.meterMatch = match
        let settings = NopeSettings(
            store: InMemorySettingsStore(), configuration: FactorySettingsValuesTests.configuration(values))
        #expect(settings.meterMatch == match)
    }

    @Test func aChangeFromAnotherProcessIsReloaded() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        store.set(-3, forKey: NopeSettings.Key.meterMatch)
        #expect(settings.reload())
        #expect(settings.meterMatch == MeterMatch(thirds: -3))
    }

    @Test func theKeyIsASharedSettingsKeyThatNoPresetStores() {
        #expect(SharedSettingsStore.isSettingsKey(NopeSettings.Key.meterMatch))
        #expect(NopeSettings.isCopied(NopeSettings.Key.meterMatch))
        #expect(NopeSettings.Key.presetExcludedKeys.contains(NopeSettings.Key.meterMatch))
    }

    // MARK: - Presets and Factory Defaults

    @Test func aSavedPresetNeitherStoresNorChangesIt() async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setMeterMatch(MeterMatch(thirds: 1))
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Studio", camera: nil)
        let values = try #require(
            PropertyListSerialization.propertyList(from: preset.settings.values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.meterMatch] == nil)
        let all = try #require(
            PropertyListSerialization.propertyList(from: settings.makeSnapshot().values, format: nil) as? [String: Any])
        #expect(all[NopeSettings.Key.meterMatch] as? Int == 1, "the Lock Screen camera's snapshot carries it")

        settings.setMeterMatch(MeterMatch(thirds: -2))
        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        #expect(settings.meterMatch == MeterMatch(thirds: -2))
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.meterMatch == MeterMatch(thirds: -2))
    }

    @Test(arguments: [false, true])
    func factoryDefaultsTurnsItOffAndUndoPutsItBack(keepsPrivacySettings: Bool) async {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setMeterMatch(MeterMatch(thirds: 4))
        let presets = SettingsPresets(settings: settings)

        #expect(
            await presets.apply(.factoryDefaults, camera: nil, location: nil, keepsPrivacySettings: keepsPrivacySettings)
                .isApplied)
        #expect(settings.meterMatch == .off)
        #expect(NopeSettings(defaults: scratch.defaults).meterMatch == .off)

        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.meterMatch == MeterMatch(thirds: 4))
    }
}
