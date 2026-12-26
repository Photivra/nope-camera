import Foundation
import Testing

@testable import NopeCore

/// Save settings stored before a detail got its own switch outside Remove All Optional Details
/// take the factory value for that switch (the maintainer's decision of 2026-12-21, for
/// Lens Correction Instructions in an update from 1.1.0), and a switch the person has set is kept.
@MainActor
struct OutsideDetailsUpdateTests {
    /// The details outside the master switch in these tests.
    static let outside: Set<MetadataItem> = [.lensCorrections]

    /// A configuration with Lens Correction Instructions outside the master switch, as in Photivra
    /// Nope Camera, and on unless told otherwise, so an update visibly changes it.
    ///
    /// - Parameter factoryIsOn: Whether the factory settings turn the detail on.
    static func configuration(factoryIsOn: Bool = true) -> NopeConfiguration {
        var values = TestConfiguration.values110
        values.save.metadata.set(.lensCorrections, isOn: factoryIsOn, outsideRemoveAll: outside)
        var configuration = NopeConfiguration.test
        configuration.factorySettings = NopeSettingsSnapshot(factory: values)
        configuration.itemsOutsideRemoveAll = outside
        return configuration
    }

    /// A store holding save settings as 1.1.0 wrote them: no detail has a chosen setting.
    ///
    /// - Parameter change: A change to 1.1.0's first settings.
    static func storeFrom110(_ change: (inout SaveSettings) -> Void = { _ in }) throws -> InMemorySettingsStore {
        var save = SaveSettings()
        change(&save)
        #expect(save.metadata.chosenOutsideItems.isEmpty)
        let store = InMemorySettingsStore()
        store.set(try JSONEncoder().encode(save), forKey: NopeSettings.Key.save)
        return store
    }

    // MARK: - MetadataSettings

    @Test func settingADetailOutsideTheMasterMarksItChosen() {
        var settings = MetadataSettings()
        #expect(settings.chosenOutsideItems.isEmpty)
        settings.set(.dateAndTime, isOn: true, outsideRemoveAll: Self.outside)
        #expect(settings.chosenOutsideItems.isEmpty, "a detail inside the master is not listed")
        settings.set(.lensCorrections, isOn: false, outsideRemoveAll: Self.outside)
        #expect(settings.chosenOutsideItems == Self.outside)
        #expect(!settings.isOn(.lensCorrections))
    }

    @Test func theChosenDetailsRoundTripAndOlderSettingsDecodeWithNone() throws {
        var settings = MetadataSettings()
        let older = try JSONEncoder().encode(settings)
        #expect(!String(decoding: older, as: UTF8.self).contains("storedChosenOutsideItems"))
        #expect(try JSONDecoder().decode(MetadataSettings.self, from: older).chosenOutsideItems.isEmpty)
        settings.set(.lensCorrections, isOn: false, outsideRemoveAll: Self.outside)
        let decoded = try JSONDecoder().decode(MetadataSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded == settings)
        #expect(decoded.chosenOutsideItems == Self.outside)
    }

    @Test(arguments: [true, false])
    func anUnchosenDetailTakesTheFactoryValueOnce(factoryIsOn: Bool) {
        var factory = MetadataSettings()
        factory.set(.lensCorrections, isOn: factoryIsOn, outsideRemoveAll: Self.outside)
        var settings = MetadataSettings()
        settings.adoptFactoryChoices(of: factory, outside: Self.outside)
        #expect(settings.isOn(.lensCorrections) == factoryIsOn)
        #expect(settings.removesAllOptionalDetails, "the master switch is unchanged")
        #expect(settings.chosenOutsideItems == Self.outside)
        #expect(settings == factory)
    }

    @Test func aChosenDetailIsNeverChanged() {
        var factory = MetadataSettings()
        factory.set(.lensCorrections, isOn: true, outsideRemoveAll: Self.outside)
        var settings = MetadataSettings()
        settings.set(.lensCorrections, isOn: false, outsideRemoveAll: Self.outside)
        settings.adoptFactoryChoices(of: factory, outside: Self.outside)
        #expect(!settings.isOn(.lensCorrections))
        settings.adoptFactoryChoices(of: factory, outside: [])
        #expect(!settings.isOn(.lensCorrections))
    }

    // MARK: - NopeSettings

    @Test func aFreshInstallReadsTheFactoryValue() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: Self.configuration())
        #expect(settings.metadata.isOn(.lensCorrections))
        #expect(settings.metadata.removesAllOptionalDetails)
    }

    /// The update from 1.1.0, whatever the person had changed: a format, the master switch, or
    /// nothing in the save settings that differs from the first ones.
    @Test func anUpdateFrom110TurnsTheDetailOn() throws {
        let stores = [
            try Self.storeFrom110(),
            try Self.storeFrom110 { $0.setFormat(.jpeg, isSelected: true) },
            try Self.storeFrom110 { $0.metadata.setRemovesAllOptionalDetails(false, customizing: [.dateAndTime]) },
        ]
        for store in stores {
            let settings = NopeSettings(store: store, configuration: Self.configuration())
            #expect(settings.metadata.isOn(.lensCorrections))
            #expect(settings.metadata.chosenOutsideItems == Self.outside)
        }
        let customized = NopeSettings(store: stores[2], configuration: Self.configuration())
        #expect(customized.metadata.enabledItems == [.dateAndTime, .lensCorrections])
        #expect(!customized.metadata.removesAllOptionalDetails, "the person's other choices are kept")
        let withJPEG = NopeSettings(store: stores[1], configuration: Self.configuration())
        #expect(withJPEG.save.formats.contains(.jpeg))
        #expect(withJPEG.metadata.removesAllOptionalDetails)
    }

    @Test func aSwitchTurnedOffStaysOffAtTheNextLaunch() throws {
        let store = try Self.storeFrom110()
        let settings = NopeSettings(store: store, configuration: Self.configuration())
        settings.setMetadataItem(.lensCorrections, isIncluded: false)
        let relaunched = NopeSettings(store: store, configuration: Self.configuration())
        #expect(!relaunched.metadata.isOn(.lensCorrections))
        #expect(relaunched.metadata.removesAllOptionalDetails)
    }

    @Test func anUpdateKeepsTheDetailOffWhenTheFactorySettingsDo() throws {
        let settings = NopeSettings(store: try Self.storeFrom110(), configuration: Self.configuration(factoryIsOn: false))
        #expect(!settings.metadata.isOn(.lensCorrections))
    }

    /// Without factory save settings, stored settings are read as saved.
    @Test func storedSettingsAreReadAsSavedWithoutFactorySaveSettings() throws {
        var configuration = NopeConfiguration.test
        configuration.itemsOutsideRemoveAll = Self.outside
        let settings = NopeSettings(store: try Self.storeFrom110(), configuration: configuration)
        #expect(!settings.metadata.isOn(.lensCorrections))
        #expect(settings.metadata.chosenOutsideItems.isEmpty)
        #expect(SettingsReader(store: InMemorySettingsStore(), factorySettings: .empty).factorySaveSettings == nil)
    }

    /// Fail closed: unreadable stored save settings stay the most private ones, whatever the
    /// factory settings turn on.
    @Test func unreadableStoredSettingsStayTheMostPrivate() {
        let store = InMemorySettingsStore()
        store.set(Data("damaged".utf8), forKey: NopeSettings.Key.save)
        let settings = NopeSettings(store: store, configuration: Self.configuration())
        #expect(settings.save == SaveSettings())
        #expect(!settings.metadata.isOn(.lensCorrections))
    }
}
