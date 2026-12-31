import Foundation
import Testing

@testable import NopeCore

/// Every setting written out (decision 211, question 7 (a)): ``FactorySettings`` has a field for
/// every setting ``NopeSettings`` reads, its snapshot reads back as exactly its values, and
/// 1.1.0's values written out are the package's built-in values.
@MainActor
struct FactorySettingsValuesTests {
    /// A store that records every key read from it.
    final class RecordingStore: SettingsStoring, @unchecked Sendable {
        /// The store read through.
        let base = InMemorySettingsStore()
        /// The keys read, in any order.
        private(set) var readKeys: Set<String> = []

        func object(forKey key: String) -> Any? {
            readKeys.insert(key)
            return base.object(forKey: key)
        }
        func set(_ value: Any?, forKey key: String) { base.set(value, forKey: key) }
        func removeValue(forKey key: String) { base.removeValue(forKey: key) }
        func keys(withPrefix prefix: String) -> [String] { base.keys(withPrefix: prefix) }
        func observeChanges(_ handler: @escaping @Sendable () -> Void) -> SettingsStoreObservation {
            base.observeChanges(handler)
        }
    }

    /// The keys a snapshot holds.
    static func keys(of snapshot: NopeSettingsSnapshot) throws -> Set<String> {
        let values = try #require(
            PropertyListSerialization.propertyList(from: snapshot.values, format: nil) as? [String: Any])
        return Set(values.keys)
    }

    /// A configuration with these factory values.
    static func configuration(_ values: FactorySettings) -> NopeConfiguration {
        var configuration = NopeConfiguration.test
        configuration.factorySettings = NopeSettingsSnapshot(factory: values)
        return configuration
    }

    /// Every value changed from 1.1.0's, an appearance included.
    nonisolated static var changed: FactorySettings {
        var values = TestConfiguration.values110
        var save = SaveSettings()
        save.setFormat(.jpeg, isSelected: true)
        save.metadata.setRemovesAllOptionalDetails(false)
        save.mirrorsFrontCamera = true
        values.save = save
        values.showsManualControls = true
        values.startsInCleanView = true
        values.lastPhotoOpens = .viewer
        values.overlays.showsGrid = true
        values.overlays.zebraLevel = ZebraLevel.allCases.first { $0 != .clipping } ?? .clipping
        values.overlayOpacity = OverlayOpacity(percent: 40)
        values.cleanViewTools = CleanViewTools(photo: .guides, video: .scopes)
        values.fastShutter = .freezeMotion
        values.flashMode = .auto
        values.torchLevel = 0.75
        values.isNightModeOn = true
        values.tintsViewfinderInNightMode = true
        values.keepsScreenOn = true
        values.dimAfter = .never
        values.keepsNightModeAfterAstro = true
        values.showsLiveActivity = true
        values.followsFaces = true
        values.smoothsPhotoFocus = true
        values.stabilizesLens = true
        values.captureControlItems = [.iso, .lens]
        values.offersControlsLock = true
        values.pinch = .off
        values.hiddenDriveModes = [.burst]
        values.hiddenManualControls = [.focus, .aperture]
        values.timerDelay = .tenSeconds
        values.burstSpeed = .slow
        values.startsOnTimer = true
        values.interval = IntervalSettings(interval: 30, count: 50, startDelay: .tenSeconds)
        values.showsSteadyHint = false
        values.showsCloseUpHint = false
        values.appearance = "hotPink"
        values.customColors = ThemeCustomColors(background: NopeRGB(hex: 0x123456), foreground: NopeRGB(hex: 0xABCDEF))
        values.shutterSound = false
        values.whenSharing = .askEachTime
        values.neutralFileNames = true
        values.showsProcessedMarker = false
        values.showsNoRAWOnLensButtons = false
        values.showsFocalLengths = true
        values.photoSizes = ["wide": PhotoDimensions(width: 8064, height: 6048)]
        values.assistantAccess = true
        values.assistantAsk = .never
        values.correctsDistortion = true
        values.meterMatch = MeterMatch(thirds: -4)
        values.video.format = .appleLogProRes422
        values.video.frameRate = 24
        values.cameraMode = .video
        values.cameraModeOffer = .videoOnly
        // `save` holds its own copy of these four; the factory writes the outer values
        // (`NopeSettingsSnapshot(factory:)`), and the settings read them back into both places.
        values.save.showsSteadyHint = values.showsSteadyHint
        values.save.showsCloseUpHint = values.showsCloseUpHint
        values.save.whenSharing = values.whenSharing
        values.save.neutralFileNames = values.neutralFileNames
        return values
    }

    /// The test that fails when a setting is added to ``NopeSettings`` without a field here: every
    /// settings key the settings read is in the snapshot of the values.
    @Test func everySettingTheSettingsReadIsAField() throws {
        let recorder = RecordingStore()
        _ = NopeSettings(store: recorder, configuration: .test)
        // The legacy "Manual controls" key is read only to migrate it once
        // (`NopeSettings.migrateManualControlsOption()`); it is a settings key for the shared store
        // but no setting of its own, so it has no field.
        let read = recorder.readKeys.filter(NopeSettings.isCopied).subtracting([NopeSettings.Key.legacyManualControls])
        #expect(!read.isEmpty)
        // `changed` holds an interval series: a nil one, as 1.1.0's, writes no key.
        let written = try Self.keys(of: NopeSettingsSnapshot(factory: TestConfiguration.values110))
            .union(Self.keys(of: NopeSettingsSnapshot(factory: Self.changed)))
        #expect(read.subtracting(written).isEmpty, "settings with no field: \(read.subtracting(written).sorted())")
        #expect(written.allSatisfy(NopeSettings.isCopied), "only settings keys are written")
    }

    /// A fresh store reads exactly the values written, whatever they are.
    @Test(arguments: [TestConfiguration.values110, changed])
    func theSnapshotReadsBackAsTheValues(_ values: FactorySettings) {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: Self.configuration(values))
        #expect(FactorySettings(settings) == values)
    }

    /// 1.1.0's values written out are what the package's built-in values give a fresh store, so
    /// an app that writes them out behaves as one that passes the empty snapshot.
    @Test func the110ValuesAreTheBuiltInValues() {
        let builtIn = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        var expected = TestConfiguration.values110
        expected.appearance = nil  // the empty snapshot holds no appearance
        #expect(FactorySettings(builtIn) == expected)
        let written = NopeSettings(store: InMemorySettingsStore(), configuration: Self.configuration(TestConfiguration.values110))
        #expect(written.save == builtIn.save)
        #expect(written.appearance == "standard")
    }

    /// An app written for 1.2 calls the initializer without the video values: it still compiles,
    /// keeps every value it passes and gets the package's built-in values for the twelve it doesn't.
    @Test func theInitializerOf12GivesTheBuiltInVideoValues() {
        let maker: any InitializerOf12.Type = DeprecatedInitializer.self
        var expected = Self.changed
        expected.overlayOpacity = .solid
        expected.cleanViewTools = .none
        expected.hiddenManualControls = []
        expected.smoothsPhotoFocus = false
        expected.stabilizesLens = false
        expected.captureControlItems = []
        expected.offersControlsLock = false
        expected.showsCloseUpHint = true
        expected.showsFocalLengths = false
        expected.video = .neutral
        expected.cameraMode = .photo
        expected.cameraModeOffer = .photoAndVideo
        #expect(expected != Self.changed)
        #expect(maker.values(from: Self.changed) == expected)
    }

    /// A nil appearance is not stored; a torch level is clamped; Single can't be hidden.
    @Test func theValuesAreStoredAsTheSettingsStoreThem() throws {
        var values = TestConfiguration.values110
        values.appearance = nil
        values.torchLevel = 2
        values.hiddenDriveModes = [.single, .timer]
        let snapshot = NopeSettingsSnapshot(factory: values)
        #expect(try !Self.keys(of: snapshot).contains(NopeSettings.Key.appearance))
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: Self.configuration(values))
        #expect(settings.appearance == nil)
        #expect(settings.torchLevel == LightModel.clampedTorchLevel(2))
        #expect(settings.hiddenDriveModes == [.timer])
    }

    /// The factory values are read, never written: a fresh store stays empty, so a snapshot of
    /// the person's settings holds only their changes.
    @Test func theFactoryValuesAreNotWritten() throws {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: Self.configuration(Self.changed))
        #expect(store.keys(withPrefix: "").isEmpty)
        #expect(try Self.keys(of: settings.makeSnapshot()).isEmpty)
    }
}

/// The way the tests call the deprecated initializer of 1.2: through a requirement that isn't
/// deprecated, so that the call gives no warning, which the package's build treats as an error.
private protocol InitializerOf12 {
    static func values(from values: FactorySettings) -> FactorySettings
}

private enum DeprecatedInitializer: InitializerOf12 {
    @available(*, deprecated)
    static func values(from values: FactorySettings) -> FactorySettings {
        FactorySettings(
            save: values.save, showsManualControls: values.showsManualControls,
            startsInCleanView: values.startsInCleanView, lastPhotoOpens: values.lastPhotoOpens,
            overlays: values.overlays, fastShutter: values.fastShutter, flashMode: values.flashMode,
            torchLevel: values.torchLevel, isNightModeOn: values.isNightModeOn,
            tintsViewfinderInNightMode: values.tintsViewfinderInNightMode, keepsScreenOn: values.keepsScreenOn,
            dimAfter: values.dimAfter, keepsNightModeAfterAstro: values.keepsNightModeAfterAstro,
            showsLiveActivity: values.showsLiveActivity, followsFaces: values.followsFaces, pinch: values.pinch,
            hiddenDriveModes: values.hiddenDriveModes, timerDelay: values.timerDelay, burstSpeed: values.burstSpeed,
            startsOnTimer: values.startsOnTimer, interval: values.interval, showsSteadyHint: values.showsSteadyHint,
            appearance: values.appearance, customColors: values.customColors, shutterSound: values.shutterSound,
            whenSharing: values.whenSharing, neutralFileNames: values.neutralFileNames,
            showsProcessedMarker: values.showsProcessedMarker,
            showsNoRAWOnLensButtons: values.showsNoRAWOnLensButtons, photoSizes: values.photoSizes,
            assistantAccess: values.assistantAccess, assistantAsk: values.assistantAsk,
            correctsDistortion: values.correctsDistortion, meterMatch: values.meterMatch)
    }
}
