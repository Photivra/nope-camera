import Foundation
import NopeCore
import Testing

struct MetadataSettingsTests {
    @Test func firstLaunchRemovesEverythingAndDoesntSign() {
        let settings = MetadataSettings()
        #expect(settings.removesAllOptionalDetails)
        #expect(!settings.isCustom)
        #expect(settings.enabledItems.isEmpty)
        // Signing is off by default (issue #80).
        #expect(!settings.signsPhotos)
        #expect(settings.ownerName.isEmpty)
        #expect(settings.copyrightNotice.isEmpty)
        for item in MetadataItem.allCases { #expect(!settings.isOn(item)) }
    }

    /// The tests' configuration keeps 1.1.0's seven; Photivra Nope Camera turns on none from 1.2.
    @Test func theTestConfigurationTurnsOn110sSeven() {
        let on = TestConfiguration.itemsOnWhenCustomizing
        #expect(
            on == [
                .dateAndTime, .cameraMakeAndModel, .lensMakeAndModel, .exactCameraModel, .lensCorrections,
                .exposureSettings, .appNameAndVersion,
            ])
    }

    @Test func turningTheMasterOffSetsTheDefaults() {
        var settings = MetadataSettings()
        settings.setRemovesAllOptionalDetails(false)
        #expect(settings.isCustom)
        #expect(settings.enabledItems == TestConfiguration.itemsOnWhenCustomizing)
    }

    @Test func anItemOutsideTheMasterLeavesItAsItIs() {
        var settings = MetadataSettings()
        settings.set(.lensCorrections, isOn: true, outsideRemoveAll: [.lensCorrections])
        #expect(settings.removesAllOptionalDetails && !settings.isCustom)
        #expect(settings.enabledItems == [.lensCorrections])
        settings.setRemovesAllOptionalDetails(false, customizing: [.dateAndTime], keeping: [.lensCorrections])
        #expect(settings.enabledItems == [.dateAndTime, .lensCorrections])
        settings.setRemovesAllOptionalDetails(true, customizing: [.dateAndTime], keeping: [.lensCorrections])
        #expect(settings.enabledItems == [.lensCorrections])
        settings.set(.lensCorrections, isOn: false, outsideRemoveAll: [.lensCorrections])
        #expect(settings.removesAllOptionalDetails && settings.enabledItems.isEmpty)
    }

    @Test func withoutAKeepingSetTheMasterClearsEveryItem() {
        var settings = MetadataSettings()
        settings.set(.lensCorrections, isOn: true)
        #expect(settings.isCustom)
        settings.setRemovesAllOptionalDetails(true, customizing: [])
        #expect(settings.enabledItems.isEmpty)
    }

    @Test func turningAnItemOnTurnsTheMasterOffAndOnlyThatItemOn() {
        var settings = MetadataSettings()
        settings.set(.location, isOn: true)
        #expect(settings.isCustom)
        #expect(!settings.removesAllOptionalDetails)
        #expect(settings.enabledItems == [.location])
    }

    @Test func turningTheMasterBackOnTurnsEveryItemOff() {
        var settings = MetadataSettings()
        settings.setRemovesAllOptionalDetails(false)
        settings.set(.makerNotes, isOn: true)
        settings.setRemovesAllOptionalDetails(true)
        #expect(settings.enabledItems.isEmpty)
        #expect(!settings.isCustom)
    }

    @Test func turningAnItemOffKeepsCustom() {
        var settings = MetadataSettings()
        settings.set(.timeZone, isOn: true)
        settings.set(.timeZone, isOn: false)
        #expect(settings.isCustom)
        #expect(settings.enabledItems.isEmpty)
    }

    @Test func signingIsOutsideTheMasterSwitch() {
        var settings = MetadataSettings()
        settings.signsPhotos = false
        settings.setRemovesAllOptionalDetails(false)
        settings.setRemovesAllOptionalDetails(true)
        #expect(!settings.signsPhotos)
    }

    @Test func settingsRoundTripThroughCodable() throws {
        var settings = SaveSettings()
        settings.metadata.set(.location, isOn: true)
        settings.metadata.ownerName = "A. Person"
        settings.setFormat(.jpeg, isSelected: true)
        settings.mirrorsFrontCamera = true
        let decoded = try JSONDecoder().decode(SaveSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded == settings)
        #expect(PhotoFormat(rawValue: "raw") == .raw)
    }

    @Test func formatsDefaultToRAWOnlyAndNeverBecomeEmpty() {
        var settings = SaveSettings()
        // RAW only by default (issue #80).
        #expect(settings.formats == [.raw])
        #expect(settings.metadata == MetadataSettings())
        var results: [Bool] = []
        results.append(settings.setFormat(.heif, isSelected: true))
        results.append(settings.setFormat(.jpeg, isSelected: true))
        #expect(settings.formats == [.raw, .heif, .jpeg])
        results.append(settings.setFormat(.raw, isSelected: false))
        results.append(settings.setFormat(.heif, isSelected: false))
        #expect(settings.formats == [.jpeg])
        results.append(settings.setFormat(.jpeg, isSelected: false))
        #expect(settings.formats == [.jpeg])
        results.append(settings.setFormat(.raw, isSelected: false))
        #expect(settings.formats == [.jpeg])
        #expect(results == [true, true, true, true, false, true])
    }
}
