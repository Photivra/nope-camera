import Foundation
import Testing

@testable import NopeCore

struct MetadataPresentationTests {
    @Test func everyItemIsOffered() {
        #expect(MetadataItem.offeredInSettings == MetadataItem.allCases)
        #expect(MetadataItem.offeredInSettings.first == .location)
    }

    @Test func lockedItemsMatchThePrivacyPlan() {
        #expect(LockedMetadataItem.allCases.count == 8)
    }
}

@MainActor
struct NopeSettingsTests {
    @Test func firstLaunchDefaults() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        // Issue #80: RAW only, signing off, Face Detection off, the Processed marker on.
        #expect(settings.formats == [.raw])
        #expect(settings.orderedFormats == [.raw])
        #expect(settings.metadata == MetadataSettings())
        #expect(settings.save == SaveSettings())
        #expect(!settings.signsPhotos)
        #expect(!settings.followsFaces)
        #expect(settings.showsProcessedMarker)
        #expect(!settings.savesDevelopedFormat)
        #expect(!settings.showsManualControls)
        #expect(!settings.startsInCleanView)
        #expect(!settings.showsLiveActivity)
        // Issue #233: Shutter Sound on, and nothing written for it.
        #expect(settings.shutterSound)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.shutterSound) == nil)
        // Issue #263: a store with no choice reads Photos, and reading writes nothing.
        #expect(settings.lastPhotoOpens == .photos)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.lastPhotoOpens) == nil)
    }

    @Test func lastPhotoOpensIsStoredReadAndReloaded() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setLastPhotoOpens(.viewer)
        #expect(settings.lastPhotoOpens == .viewer)
        #expect(scratch.defaults.string(forKey: NopeSettings.Key.lastPhotoOpens) == "viewer")
        // A relaunch on the same store.
        #expect(NopeSettings(defaults: scratch.defaults).lastPhotoOpens == .viewer)
        // A change from another process.
        NopeSettings(defaults: scratch.defaults).setLastPhotoOpens(.photos)
        #expect(settings.reload())
        #expect(settings.lastPhotoOpens == .photos)
        // An unknown stored value, from a later version, reads as the default.
        scratch.defaults.set("map", forKey: NopeSettings.Key.lastPhotoOpens)
        #expect(NopeSettings(defaults: scratch.defaults).lastPhotoOpens == .photos)
        // The stored names never change.
        #expect(LastPhotoOpens.allCases.map(\.rawValue) == ["photos", "viewer"])
    }

    @Test func lastPhotoOpensIsInTheLockScreenCopyAndNotInPresets() throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setLastPhotoOpens(.viewer)
        let copy = try #require(
            PropertyListSerialization.propertyList(from: settings.makeSnapshot().values, format: nil) as? [String: Any])
        #expect(copy[NopeSettings.Key.lastPhotoOpens] as? String == "viewer")
        let preset = try #require(
            PropertyListSerialization.propertyList(from: settings.makePresetSnapshot().values, format: nil) as? [String: Any])
        #expect(preset[NopeSettings.Key.lastPhotoOpens] == nil)
        #expect(NopeSettings.Key.presetExcludedKeys.contains(NopeSettings.Key.lastPhotoOpens))
    }

    @Test func everyChangeIsSavedAndReloaded() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.setFormat(.jpeg, isSelected: true))
        #expect(settings.setFormat(.heif, isSelected: false))
        settings.setMetadataItem(.timeZone, isIncluded: true)
        settings.setSignsPhotos(true)
        settings.setShowsProcessedMarker(false)
        settings.setShowsManualControls(true)
        settings.setStartsInCleanView(true)
        settings.setShowsLiveActivity(true)

        let reloaded = NopeSettings(defaults: scratch.defaults)
        #expect(reloaded.orderedFormats == [.raw, .jpeg])
        #expect(reloaded.metadata.isCustom)
        #expect(reloaded.metadata.enabledItems == [.timeZone])
        #expect(reloaded.signsPhotos)
        #expect(!reloaded.showsProcessedMarker)
        #expect(reloaded.showsManualControls)
        #expect(reloaded.startsInCleanView)
        #expect(reloaded.showsLiveActivity)

        reloaded.setRemovesAllOptionalDetails(true)
        let master = NopeSettings(defaults: scratch.defaults).metadata
        #expect(master.removesAllOptionalDetails)
        #expect(master.enabledItems.isEmpty)
    }

    @Test func theLastFormatCantBeTurnedOff() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(!settings.canTurnOff(.raw, deviceSupportsBayerRAW: true))
        settings.setFormat(.heif, isSelected: true)
        #expect(settings.canTurnOff(.raw, deviceSupportsBayerRAW: true))
        settings.setFormat(.heif, isSelected: false)
        #expect(!settings.canTurnOff(.raw, deviceSupportsBayerRAW: true))
        #expect(!settings.setFormat(.raw, isSelected: false))
        #expect(settings.formats == [.raw])
    }

    @Test func rawIsUnavailableWithoutBayerRAW() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(!NopeSettings.isAvailable(.raw, deviceSupportsBayerRAW: false))
        #expect(NopeSettings.isAvailable(.raw, deviceSupportsBayerRAW: true))
        #expect(NopeSettings.isAvailable(.heif, deviceSupportsBayerRAW: false))
        // RAW only (the default) leaves nothing a device without RAW can save: HEIF stands in.
        #expect(settings.selectedFormats(deviceSupportsBayerRAW: false) == [.heif])
        #expect(settings.selectedFormats(deviceSupportsBayerRAW: true) == [.raw])
        #expect(!settings.canTurnOff(.heif, deviceSupportsBayerRAW: false))
        settings.setFormat(.jpeg, isSelected: true)
        #expect(settings.selectedFormats(deviceSupportsBayerRAW: false) == [.jpeg])
        settings.setFormat(.heif, isSelected: true)
        #expect(settings.selectedFormats(deviceSupportsBayerRAW: false) == [.heif, .jpeg])
        #expect(settings.selectedFormats(deviceSupportsBayerRAW: true) == [.raw, .heif, .jpeg])
        settings.setFormat(.jpeg, isSelected: false)
        // HEIF is the only format this device can save, so it stays on.
        #expect(!settings.canTurnOff(.heif, deviceSupportsBayerRAW: false))
        #expect(settings.canTurnOff(.heif, deviceSupportsBayerRAW: true))
    }

    @Test func unreadableValuesFallBackToDefaults() {
        let scratch = ScratchDefaults()
        scratch.defaults.set(Data(#"{"formats":["tiff"]}"#.utf8), forKey: NopeSettings.Key.save)
        scratch.defaults.set("maybe", forKey: NopeSettings.Key.showsManualControls)
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.save == SaveSettings())
        #expect(!settings.showsManualControls)
    }

    @MainActor
    @Test func theFastShutterChoiceIsSavedAndAnUnknownOneIsStandard() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.fastShutter == .handheld)
        settings.setFastShutter(.freezeFastMotion)
        #expect(NopeSettings(defaults: scratch.defaults).fastShutter == .freezeFastMotion)
        scratch.defaults.set("warp", forKey: NopeSettings.Key.fastShutter)
        #expect(NopeSettings(defaults: scratch.defaults).fastShutter == .handheld)
    }

    @Test func theOldManualControlsOptionIsMigratedOnce() {
        let scratch = ScratchDefaults()
        scratch.defaults.set(true, forKey: NopeSettings.Key.legacyManualControls)
        #expect(NopeSettings(defaults: scratch.defaults).showsManualControls)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.legacyManualControls) == nil)
        #expect(NopeSettings(defaults: scratch.defaults).showsManualControls)

        // A value the model already stored wins over the old key.
        scratch.defaults.set(false, forKey: NopeSettings.Key.legacyManualControls)
        #expect(NopeSettings(defaults: scratch.defaults).showsManualControls)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.legacyManualControls) == nil)
    }

    @Test func launchArgumentStringsReadAsBooleans() {
        let scratch = ScratchDefaults()
        scratch.defaults.set("YES", forKey: NopeSettings.Key.showsManualControls)
        #expect(NopeSettings(defaults: scratch.defaults).showsManualControls)
    }

    @Test func developedFormatsAreReported() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(!settings.savesDevelopedFormat)
        settings.setFormat(.heif, isSelected: true)
        #expect(settings.savesDevelopedFormat)
        settings.setFormat(.heif, isSelected: false)
        #expect(!settings.savesDevelopedFormat)
    }

    @Test func settingsSavedBeforeTheNewDefaultsAreKept() {
        // Stored by 0.x before issue #80: RAW plus HEIF, signing on and Face Detection on.
        let scratch = ScratchDefaults()
        let old = #"{"formats":["raw","heif"],"metadata":{"removesAllOptionalDetails":true,"enabledItems":[],"signsPhotos":true,"ownerName":"","copyrightNotice":""},"developedLook":"standard"}"#
        scratch.defaults.set(Data(old.utf8), forKey: NopeSettings.Key.save)
        scratch.defaults.set(true, forKey: NopeSettings.Key.followsFaces)
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.formats == [.raw, .heif])
        #expect(settings.signsPhotos)
        #expect(settings.followsFaces)
        #expect(settings.showsProcessedMarker)
        // A stored "off" is kept too.
        scratch.defaults.set(false, forKey: NopeSettings.Key.followsFaces)
        #expect(!NopeSettings(defaults: scratch.defaults).followsFaces)
    }

    // MARK: - The burst count setting removed (issue #180)

    /// docs/plans/1.1.0.md, 3.48: the stored 1.0.0 value is deleted at the first launch, before
    /// the camera starts, and nothing else changes.
    @Test(arguments: ["off", "ten", "fifty"])
    func aStoredBurstLimitIsDeletedAtLaunch(_ stored: String) {
        let scratch = ScratchDefaults()
        scratch.defaults.set(stored, forKey: NopeSettings.Key.removedBurstLimit)
        scratch.defaults.set(true, forKey: NopeSettings.Key.isNightModeOn)
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.removedBurstLimit) == nil)
        #expect(settings.isNightModeOn, "the other settings are kept")
        // A launch without the key changes nothing.
        #expect(NopeSettings(defaults: scratch.defaults).isNightModeOn)
    }

    @Test func aSnapshotNeverCarriesTheRemovedBurstLimit() throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        // As if written after launch by another process of 1.0.0.
        scratch.defaults.set("ten", forKey: NopeSettings.Key.removedBurstLimit)
        let lockScreen = try settings.makeSnapshot()
        let values = try #require(
            PropertyListSerialization.propertyList(from: lockScreen.values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.removedBurstLimit] == nil, "the Lock Screen copy holds no limit")
        // An older snapshot with the key applies, and the key isn't written back.
        let older = NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(
                fromPropertyList: [NopeSettings.Key.removedBurstLimit: "five", NopeSettings.Key.isNightModeOn: true],
                format: .binary, options: 0))
        let target = ScratchDefaults()
        let other = NopeSettings(defaults: target.defaults)
        #expect(other.apply(older))
        #expect(other.isNightModeOn)
        #expect(target.defaults.object(forKey: NopeSettings.Key.removedBurstLimit) == nil)
        #expect(NopeSettings.isCopied(NopeSettings.Key.isNightModeOn))
        #expect(!NopeSettings.isCopied(NopeSettings.Key.removedBurstLimit))
    }

    // MARK: - Shooting Modes (issue #172)

    @Test func everyModeIsShownByDefaultAndTheChoiceIsStoredSorted() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.hiddenDriveModes.isEmpty)
        settings.setShootingMode(.interval, isShown: false)
        settings.setShootingMode(.burst, isShown: false)
        #expect(settings.hiddenDriveModes == [.burst, .interval])
        #expect(scratch.defaults.stringArray(forKey: NopeSettings.Key.hiddenDriveModes) == ["burst", "interval"])
        #expect(NopeSettings(defaults: scratch.defaults).hiddenDriveModes == [.burst, .interval], "kept across launches")
        settings.setShootingMode(.burst, isShown: true)
        #expect(settings.hiddenDriveModes == [.interval])
        // Single is never hidden.
        settings.setShootingMode(.single, isShown: false)
        #expect(settings.hiddenDriveModes == [.interval])
        // Another process's change is picked up by reload.
        scratch.defaults.set(["timer"], forKey: NopeSettings.Key.hiddenDriveModes)
        #expect(settings.reload())
        #expect(settings.hiddenDriveModes == [.timer])
    }

    @Test func aStoredSingleOrAnUnknownModeIsDropped() {
        let scratch = ScratchDefaults()
        // "astro" was a mode of the row in 1.0 (issue #214): it is unknown now, and dropped.
        scratch.defaults.set(["single", "panorama", "astro", "burst"], forKey: NopeSettings.Key.hiddenDriveModes)
        #expect(NopeSettings(defaults: scratch.defaults).hiddenDriveModes == [.burst])
        scratch.defaults.set("burst", forKey: NopeSettings.Key.hiddenDriveModes)
        #expect(NopeSettings(defaults: scratch.defaults).hiddenDriveModes.isEmpty, "not a list: the default")
    }

    @Test func theHiddenModesAreInTheLockScreenSnapshotButNotInPresets() async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setShootingMode(.bracket, isShown: false)
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(lockScreen.apply(try settings.makeSnapshot()))
        #expect(lockScreen.hiddenDriveModes == [.bracket])
        // A saved preset neither stores nor changes them.
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Street", camera: nil)
        let values = try #require(
            PropertyListSerialization.propertyList(from: preset.settings.values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.hiddenDriveModes] == nil)
        settings.setShootingMode(.timer, isShown: false)
        _ = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(settings.hiddenDriveModes == [.bracket, .timer])
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.hiddenDriveModes == [.bracket, .timer])
        // Factory Defaults shows every mode again, and undo hides them again.
        _ = await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(settings.hiddenDriveModes.isEmpty)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.hiddenDriveModes == [.bracket, .timer])
    }

    // MARK: - Show Steady Hint (issue #178)

    @Test func theSteadyHintIsOnByDefaultAndStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.showsSteadyHint)
        #expect(settings.save.showsSteadyHint)
        settings.setShowsSteadyHint(false)
        #expect(!settings.showsSteadyHint)
        #expect(!settings.save.showsSteadyHint, "carried to the camera")
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.showsSteadyHint) as? Bool == false)
        let loaded = NopeSettings(defaults: scratch.defaults)
        #expect(!loaded.showsSteadyHint && !loaded.save.showsSteadyHint)
        settings.setShowsSteadyHint(true)
        #expect(NopeSettings(defaults: scratch.defaults).showsSteadyHint)
        // Another process's change is picked up by reload.
        scratch.defaults.set(false, forKey: NopeSettings.Key.showsSteadyHint)
        #expect(settings.reload())
        #expect(!settings.showsSteadyHint)
    }

    @Test func theSteadyHintIsInPresetsAndFactoryDefaultsTurnsItOn() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setShowsSteadyHint(false)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Tripod", camera: nil)
        _ = await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(settings.showsSteadyHint)
        _ = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(!settings.showsSteadyHint)
    }

    // MARK: - Too Close Hint

    @Test func theCloseUpHintIsOnByDefaultAndStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.showsCloseUpHint)
        #expect(settings.save.showsCloseUpHint)
        settings.setShowsCloseUpHint(false)
        #expect(!settings.showsCloseUpHint)
        #expect(!settings.save.showsCloseUpHint, "carried to the camera")
        #expect(settings.showsSteadyHint, "the steady hint has its own switch")
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.showsCloseUpHint) as? Bool == false)
        let loaded = NopeSettings(defaults: scratch.defaults)
        #expect(!loaded.showsCloseUpHint && !loaded.save.showsCloseUpHint)
        settings.setShowsCloseUpHint(true)
        #expect(NopeSettings(defaults: scratch.defaults).showsCloseUpHint)
        // Another process's change is picked up by reload.
        scratch.defaults.set(false, forKey: NopeSettings.Key.showsCloseUpHint)
        #expect(settings.reload())
        #expect(!settings.showsCloseUpHint)
    }

    @Test func theProcessedMarkerSwitchIsSavedAndReloaded() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.showsProcessedMarker)
        settings.setShowsProcessedMarker(false)
        #expect(!settings.showsProcessedMarker)
        #expect(!NopeSettings(defaults: scratch.defaults).showsProcessedMarker)
        // Another process's change is picked up by reload.
        let other = NopeSettings(defaults: scratch.defaults)
        settings.setShowsProcessedMarker(true)
        #expect(other.reload())
        #expect(other.showsProcessedMarker)
        // A launch argument string reads as a Boolean.
        scratch.defaults.set("NO", forKey: NopeSettings.Key.showsProcessedMarker)
        #expect(!NopeSettings(defaults: scratch.defaults).showsProcessedMarker)
    }

    /// Show No RAW on Lens Buttons (issue #267): on by default, saved, reloaded and read from a
    /// launch argument.
    @Test func theNoRAWOnLensButtonsSwitchIsSavedAndReloaded() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.showsNoRAWOnLensButtons)
        settings.setShowsNoRAWOnLensButtons(false)
        #expect(!settings.showsNoRAWOnLensButtons)
        #expect(!NopeSettings(defaults: scratch.defaults).showsNoRAWOnLensButtons)
        let other = NopeSettings(defaults: scratch.defaults)
        settings.setShowsNoRAWOnLensButtons(true)
        #expect(other.reload())
        #expect(other.showsNoRAWOnLensButtons)
        scratch.defaults.set("NO", forKey: NopeSettings.Key.showsNoRAWOnLensButtons)
        #expect(!NopeSettings(defaults: scratch.defaults).showsNoRAWOnLensButtons)
    }

    /// Lens Buttons in mm (the maintainer's decision of 2026-12-29): off by default, saved,
    /// reloaded, and separate from the "No RAW" switch.
    @Test func theFocalLengthsSwitchIsOffByDefaultAndStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(!settings.showsFocalLengths)
        settings.setShowsFocalLengths(true)
        #expect(settings.showsFocalLengths)
        #expect(settings.showsNoRAWOnLensButtons, "the No RAW switch is its own")
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.showsFocalLengths) as? Bool == true)
        #expect(NopeSettings(defaults: scratch.defaults).showsFocalLengths)
        let other = NopeSettings(defaults: scratch.defaults)
        settings.setShowsFocalLengths(false)
        #expect(!settings.showsFocalLengths)
        // Another process's change is picked up by reload.
        #expect(other.reload())
        #expect(!other.showsFocalLengths)
        #expect(!NopeSettings(defaults: scratch.defaults).showsFocalLengths)
    }
}
