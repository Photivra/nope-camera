import Foundation
import Testing

@testable import NopeCore

/// The opacity of the backgrounds over the picture (issue #446): its range, how it is stored, and
/// that no preset holds or changes it.
@MainActor
struct OverlayOpacityTests {
    @Test func aValueStaysInsideTheRange() {
        #expect(OverlayOpacity(percent: 55).percent == 55)
        #expect(OverlayOpacity(percent: 55).fraction == 0.55)
        #expect(OverlayOpacity(percent: 0).percent == 10)
        #expect(OverlayOpacity(percent: -3).fraction == 0.1)
        #expect(OverlayOpacity(percent: 400) == .solid)
        #expect(OverlayOpacity.solid.fraction == 1)
    }

    @Test func itIsSolidUntilChosenAndStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.overlayOpacity == .solid)
        settings.setOverlayOpacity(OverlayOpacity(percent: 35))
        #expect(settings.overlayOpacity.percent == 35)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.overlayOpacity) as? Int == 35)
        #expect(NopeSettings(defaults: scratch.defaults).overlayOpacity.percent == 35)
        // A value another version could store is moved inside the range.
        scratch.defaults.set(3, forKey: NopeSettings.Key.overlayOpacity)
        #expect(settings.reload())
        #expect(settings.overlayOpacity.percent == 10)
    }

    @Test func itReachesTheLockScreenCameraButNoPreset() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setOverlayOpacity(OverlayOpacity(percent: 60))
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(lockScreen.apply(try settings.makeSnapshot()))
        #expect(lockScreen.overlayOpacity.percent == 60)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Street", camera: nil)
        let values = try #require(
            PropertyListSerialization.propertyList(from: preset.settings.values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.overlayOpacity] == nil)
        // Applying a preset, and undoing it, leaves a later choice as it is.
        settings.setOverlayOpacity(OverlayOpacity(percent: 20))
        _ = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(settings.overlayOpacity.percent == 20)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.overlayOpacity.percent == 20)
        // Factory Defaults returns to the first value, and undo brings the choice back.
        _ = await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(settings.overlayOpacity == .solid)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.overlayOpacity.percent == 20)
    }
}
