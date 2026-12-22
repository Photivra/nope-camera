import Foundation
import Testing

@testable import NopeCore

/// The app's configuration (issue #206, part 4; decisions 201, 202 and 209): a configuration
/// keeps every value it is given, the empty snapshot gives every setting the package's built-in
/// value, and a second configuration with its own factory settings, factory camera and
/// customizing items goes through first launch, Factory Defaults, a saved preset and Undo.
@MainActor
struct FactorySettingsTests {
    /// A second factory snapshot: night mode on, a torch level of 0.25, the grid shown, JPEG
    /// added, and a key that isn't a setting, which is ignored.
    static func secondFactorySettings() throws -> NopeSettingsSnapshot {
        let values: [String: Any] = [
            "NopeSettings.isNightModeOn": true,
            "NopeSettings.torchLevel": 0.25,
            "NopeSettings.overlays.showsGrid": true,
            "NopePresets.saved": Data("not a setting".utf8),
            "Other.key": "ignored",
        ]
        let draft = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        draft.setFormat(.jpeg, isSelected: true)
        var all = values
        all["NopeSettings.save"] = draft.store.data(forKey: "NopeSettings.save")
        return NopeSettingsSnapshot(values: try PropertyListSerialization.data(fromPropertyList: all, format: .binary, options: 0))
    }

    /// A second configuration: the factory settings above, a factory camera on the telephoto in
    /// burst, and only Date and Time on when customizing.
    ///
    /// - Parameter factorySettings: The snapshot to use; a new ``secondFactorySettings()`` when
    ///   `nil`. Two encodings of the same values may order the property list's keys differently,
    ///   so a test that compares snapshots passes the one it compares against.
    static func secondConfiguration(factorySettings: NopeSettingsSnapshot? = nil) throws -> NopeConfiguration {
        var camera = CameraSetup.factory
        camera.lens = CameraSetup.LensChoice(CameraSetupTests.telephoto)
        camera.drive = CameraSetup.driveName(.burst)
        return NopeConfiguration(
            metadataPolicy: MetadataPolicy(fields: MetadataPolicy.documented.fields.filter { $0 != .software }),
            factorySettings: try factorySettings ?? secondFactorySettings(), factoryCamera: camera,
            itemsOnWhenCustomizing: [.dateAndTime], itemsOutsideRemoveAll: [],
            development: DevelopmentOptions(
                luminanceNoiseReduction: 0.5, colorNoiseReduction: 0.5, sharpness: 0.5, lensCorrection: true, detail: 0.5,
                moireReduction: 0.5, localContrast: 0.5, localToneMapping: 0.5, toneCurveAmount: 0.5, look: .none),
            metadataText: TestConfiguration.secondMetadataText, dngPreview: .none, viewer: TestConfiguration.secondViewer,
            capture: TestConfiguration.secondCapture, timing: TestConfiguration.secondTiming,
            drive: TestConfiguration.secondDrive)
    }

    // MARK: - The empty snapshot and the built-in values

    /// The settings give an interface the configuration's outside details, and keep them on when
    /// the master switch is turned on.
    @Test func theSettingsKeepTheConfigurationsOutsideDetails() {
        var configuration = NopeConfiguration.test
        #expect(NopeSettings(store: InMemorySettingsStore(), configuration: configuration).itemsOutsideRemoveAll.isEmpty)
        configuration.itemsOutsideRemoveAll = [.lensCorrections]
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: configuration)
        #expect(settings.itemsOutsideRemoveAll == [.lensCorrections])
        settings.setMetadataItem(.lensCorrections, isIncluded: true)
        #expect(settings.metadata.removesAllOptionalDetails)
        settings.setRemovesAllOptionalDetails(false)
        settings.setRemovesAllOptionalDetails(true)
        #expect(settings.metadata.enabledItems == [.lensCorrections])
    }

    /// The configuration keeps the values it is given; the package adds none.
    @Test func theConfigurationKeepsTheValuesItIsGiven() {
        let configuration = NopeConfiguration(
            metadataPolicy: .documented, factorySettings: .empty, factoryCamera: .factory, itemsOnWhenCustomizing: [.location], itemsOutsideRemoveAll: [.lensCorrections],
            development: .neutral, metadataText: TestConfiguration.secondMetadataText, dngPreview: .none,
            viewer: TestConfiguration.secondViewer, capture: TestConfiguration.secondCapture,
            timing: TestConfiguration.secondTiming, drive: TestConfiguration.secondDrive)
        #expect(configuration.metadataPolicy == .documented)
        #expect(configuration.factorySettings == .empty)
        #expect(configuration.factoryCamera == .factory)
        #expect(configuration.itemsOnWhenCustomizing == [.location])
        #expect(configuration.itemsOutsideRemoveAll == [.lensCorrections])
        #expect(configuration.development == .neutral)
        #expect(configuration.metadataText == TestConfiguration.secondMetadataText)
        #expect(configuration.dngPreview == .none)
        #expect(configuration.viewer == TestConfiguration.secondViewer)
        #expect(configuration.capture == TestConfiguration.secondCapture)
        #expect(configuration.timing == TestConfiguration.secondTiming)
        #expect(configuration.drive == TestConfiguration.secondDrive)
        #expect(configuration != .test)
        var changed = configuration
        changed.metadataText = TestConfiguration.metadataText
        changed.dngPreview = TestConfiguration.dngPreview
        changed.viewer = TestConfiguration.viewer
        changed.capture = TestConfiguration.capture
        changed.timing = TestConfiguration.timing
        changed.drive = TestConfiguration.drive
        #expect(changed.metadataText.genericCameraModel == "Generic camera")
        #expect(changed.dngPreview == NopeConfiguration.test.dngPreview)
        #expect(changed.viewer == NopeConfiguration.test.viewer)
        #expect(changed.capture == .leastProcessing)
    }

    /// The empty snapshot holds no value, and it is what a fresh install has and Factory
    /// Defaults applies.
    @Test func theEmptySnapshotHoldsNoSetting() throws {
        let values = try #require(
            PropertyListSerialization.propertyList(from: NopeSettingsSnapshot.empty.values, format: nil) as? [String: Any])
        #expect(values.isEmpty)
        #expect(SettingsPreset.factorySettings == .empty)
        #expect(try NopeSettings(store: InMemorySettingsStore(), configuration: .test).makeSnapshot() == .empty)
    }

    /// Remove All Optional Details turns on exactly the items it is given, and none when on.
    @Test func theItemsOnWhenCustomizingAreTheOnesGiven() {
        var metadata = MetadataSettings()
        metadata.setRemovesAllOptionalDetails(false, customizing: TestConfiguration.itemsOnWhenCustomizing)
        #expect(metadata.enabledItems == TestConfiguration.itemsOnWhenCustomizing)
        metadata.setRemovesAllOptionalDetails(false, customizing: [.location])
        #expect(metadata.enabledItems == [.location])
        metadata.setRemovesAllOptionalDetails(true, customizing: [.location])
        #expect(metadata.enabledItems.isEmpty)
    }

    @Test func aConfigurationKeepsEveryValueItIsGiven() throws {
        let factorySettings = try Self.secondFactorySettings()
        let configuration = try Self.secondConfiguration(factorySettings: factorySettings)
        #expect(configuration != .test)
        #expect(configuration.factorySettings == factorySettings)
        #expect(configuration.factoryCamera.drive == CameraSetup.driveName(.burst))
        #expect(configuration.itemsOnWhenCustomizing == [.dateAndTime])
        #expect(!configuration.metadataPolicy.fields.contains(.software))
    }

    /// With the empty snapshot, a fresh store reads the package's built-in values: the ones
    /// 1.1.0 started with.
    @Test func theEmptySnapshotReadsAFreshStoreAsTheBuiltInValues() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        #expect(settings.configuration == .test)
        #expect(!settings.isNightModeOn)
        #expect(settings.formats == [.raw])
        #expect(settings.torchLevel == LightModel.defaultTorchLevel)
        #expect(settings.save == SaveSettings())
        #expect(!settings.showsManualControls)
    }

    // MARK: - A second factory snapshot

    @Test func firstLaunchReadsTheFactorySettings() throws {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: try Self.secondConfiguration())
        #expect(settings.isNightModeOn)
        #expect(settings.torchLevel == 0.25)
        #expect(settings.overlays.showsGrid)
        #expect(settings.formats == [.raw, .jpeg])
        // A setting the snapshot doesn't hold has the package's default.
        #expect(!settings.showsManualControls)
        // The factory values are read, never written.
        #expect(store.object(forKey: "NopeSettings.isNightModeOn") == nil)
        #expect(store.object(forKey: "Other.key") == nil)
        #expect(store.keys(withPrefix: "").isEmpty)
        // So a snapshot holds the person's changes only.
        let values = try #require(
            PropertyListSerialization.propertyList(from: settings.makeSnapshot().values, format: nil) as? [String: Any])
        #expect(values.isEmpty)
    }

    @Test func aStoredValueWinsOverTheFactoryValue() throws {
        let store = InMemorySettingsStore()
        let configuration = try Self.secondConfiguration()
        let settings = NopeSettings(store: store, configuration: configuration)
        settings.setNightMode(false)
        settings.setTorchLevel(0.75)
        var overlays = settings.overlays
        overlays.showsGrid = false
        settings.setOverlays(overlays)
        let reloaded = NopeSettings(store: store, configuration: configuration)
        #expect(!reloaded.isNightModeOn)
        #expect(reloaded.torchLevel == 0.75)
        #expect(!reloaded.overlays.showsGrid)
    }

    /// Fail closed: stored save settings that can't be read are the most private choice, never
    /// the factory's.
    @Test func unreadableStoredSaveSettingsFallBackToTheMostPrivateChoice() throws {
        let store = InMemorySettingsStore(values: ["NopeSettings.save": Data("damaged".utf8)])
        let settings = NopeSettings(store: store, configuration: try Self.secondConfiguration())
        #expect(settings.save == SaveSettings())
        #expect(settings.isNightModeOn, "the other factory values still apply")
    }

    @Test func anUnreadableFactorySnapshotGivesThePackagesDefaults() {
        var configuration = NopeConfiguration.test
        configuration.factorySettings = NopeSettingsSnapshot(values: Data("damaged".utf8))
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: configuration)
        #expect(!settings.isNightModeOn)
        #expect(settings.save == SaveSettings())
    }

    @Test func aFactorySnapshotWithoutSettingsKeysHasNoFactoryValues() throws {
        let values: [String: Any] = ["Other.key": true, "NopePresets.saved": Data([1])]
        let snapshot = NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0))
        #expect(SettingsReader(store: InMemorySettingsStore(), factorySettings: snapshot).factory == nil)
        #expect(SettingsReader(store: InMemorySettingsStore(), factorySettings: SettingsPreset.factorySettings).factory == nil)
        #expect(
            SettingsReader(store: InMemorySettingsStore(), factorySettings: try Self.secondFactorySettings()).factory != nil)
    }

    /// Every typed read of the reader takes the stored value first, then the factory value.
    @Test func theReaderReadsTheStoreThenTheFactorySettings() throws {
        let factoryValues: [String: Any] = [
            "NopeSettings.a": "factory", "NopeSettings.b": 2, "NopeSettings.c": ["x"], "NopeSettings.d": Data([1]),
            "NopeSettings.e": true, "NopeSettings.f": 0.5,
        ]
        let snapshot = NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(fromPropertyList: factoryValues, format: .binary, options: 0))
        let store = InMemorySettingsStore()
        let reader = SettingsReader(store: store, factorySettings: snapshot)
        #expect(reader.object(forKey: "NopeSettings.a") as? String == "factory")
        #expect(reader.string(forKey: "NopeSettings.a") == "factory")
        #expect(reader.integer(forKey: "NopeSettings.b") == 2)
        #expect(reader.stringArray(forKey: "NopeSettings.c") == ["x"])
        #expect(reader.data(forKey: "NopeSettings.d") == Data([1]))
        #expect(reader.bool(forKey: "NopeSettings.e"))
        #expect(reader.double(forKey: "NopeSettings.f") == 0.5)
        #expect(reader.object(forKey: "NopeSettings.missing") == nil)

        store.set("stored", forKey: "NopeSettings.a")
        store.set(3, forKey: "NopeSettings.b")
        store.set(["y"], forKey: "NopeSettings.c")
        store.set(Data([2]), forKey: "NopeSettings.d")
        store.set(false, forKey: "NopeSettings.e")
        store.set(0.75, forKey: "NopeSettings.f")
        #expect(reader.string(forKey: "NopeSettings.a") == "stored")
        #expect(reader.integer(forKey: "NopeSettings.b") == 3)
        #expect(reader.stringArray(forKey: "NopeSettings.c") == ["y"])
        #expect(reader.data(forKey: "NopeSettings.d") == Data([2]))
        #expect(!reader.bool(forKey: "NopeSettings.e"))
        #expect(reader.double(forKey: "NopeSettings.f") == 0.75)
    }

    /// Factory Defaults returns to the app's factory values, keeps its rules (saved presets stay,
    /// Assistant Access returns to off), and Undo puts the person's values back.
    @Test func factoryDefaultsReturnsToTheFactorySettingsAndUndoPutsThemBack() async throws {
        let configuration = try Self.secondConfiguration()
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: configuration)
        let presets = SettingsPresets(settings: settings)
        settings.setNightMode(false)
        settings.setTorchLevel(0.75)
        settings.setAssistantAccess(true)
        try presets.saveCurrent(named: "Mine", camera: nil)

        let result = await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(result.isApplied)
        #expect(settings.isNightModeOn)
        #expect(settings.torchLevel == 0.25)
        #expect(settings.formats == [.raw, .jpeg])
        #expect(!settings.assistantAccess, "Factory Defaults in the app turns Assistant Access off")
        #expect(presets.saved.map(\.name) == ["Mine"], "saved presets stay")

        #expect(await presets.undo(camera: nil, location: nil))
        #expect(!settings.isNightModeOn)
        #expect(settings.torchLevel == 0.75)
    }

    /// A preset saved on top of the factory settings holds the person's changes; applying it
    /// gives the factory value for every setting the person hadn't changed.
    @Test func aPresetOnTopOfTheFactorySettings() async throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: try Self.secondConfiguration())
        let presets = SettingsPresets(settings: settings)
        settings.setTorchLevel(0.75)
        let preset = try presets.saveCurrent(named: "Bright", camera: nil)
        settings.setNightMode(false)
        settings.setTorchLevel(0.5)

        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        #expect(settings.torchLevel == 0.75)
        #expect(settings.isNightModeOn, "unchanged when saved, so the factory value")
    }

    /// Factory Defaults sets the camera to the configuration's factory camera. Starting the
    /// camera alone doesn't; the app's launch does, through `restoreCamera(from:)`
    /// (`FactoryCameraLaunchTests`).
    @Test func factoryDefaultsSetsTheFactoryCamera() async throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: try Self.secondConfiguration())
        let model = await CameraSetupTests.makeModel()
        #expect(model.selectedLensID == "wide", "starting the camera alone doesn't apply the factory camera")
        let result = await SettingsPresets(settings: settings).apply(.factoryDefaults, camera: model, location: nil)
        #expect(result.isApplied)
        #expect(model.selectedLensID == "tele")
        #expect(model.drive.mode == .burst)
    }

    @Test func turningRemoveAllOptionalDetailsOffTurnsOnTheConfigurationsItems() throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: try Self.secondConfiguration())
        settings.setRemovesAllOptionalDetails(false)
        #expect(settings.metadata.enabledItems == [.dateAndTime])
        settings.setRemovesAllOptionalDetails(true)
        #expect(settings.metadata.enabledItems.isEmpty)

        let tested = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        tested.setRemovesAllOptionalDetails(false)
        #expect(tested.metadata.enabledItems == TestConfiguration.itemsOnWhenCustomizing)
    }

    /// Reload keeps the store and the configuration.
    @Test func reloadKeepsTheConfiguration() throws {
        let store = InMemorySettingsStore()
        let configuration = try Self.secondConfiguration()
        let settings = NopeSettings(store: store, configuration: configuration)
        store.set(false, forKey: "NopeSettings.isNightModeOn")
        _ = settings.reload()
        #expect(!settings.isNightModeOn)
        store.removeValue(forKey: "NopeSettings.isNightModeOn")
        _ = settings.reload()
        #expect(settings.isNightModeOn)
        #expect(settings.configuration == configuration)
    }
}
