import Foundation
import Testing

@testable import NopeCore

/// The Appearance setting (issue #138; docs/design/release-1.1.md, 13.5 and 13.10): its default,
/// storage, custom colors, the Lock Screen camera's copy, and presets.
@MainActor
struct AppearanceTests {
    /// A custom background and text color away from Standard's.
    static let background = NopeRGB(hex: 0x12_34_56)
    static let foreground = NopeRGB(hex: 0xFE_DC_BA)

    @Test func aNewInstallAndAnUpdateFrom100AreStandard() {
        let scratch = ScratchDefaults()
        // As 1.0.0 left the store: other settings, no look.
        scratch.defaults.set(true, forKey: NopeSettings.Key.isNightModeOn)
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.appearance == .standard)
        #expect(settings.customColors == .standard)
        #expect(settings.customColors == ThemeCustomColors(background: .black, foreground: .white))
        #expect(settings.theme == .standard)
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.appearance) == nil, "loading writes nothing")
    }

    @Test func aChosenThemeIsStoredAndKeptAcrossLaunches() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setAppearance(.purpleAndYellow)
        #expect(settings.appearance == .purpleAndYellow)
        #expect(settings.theme == NopeTheme.provided(.purpleAndYellow))
        #expect(scratch.defaults.string(forKey: "NopeSettings.appearance") == "purpleAndYellow")
        #expect(NopeSettings(defaults: scratch.defaults).appearance == .purpleAndYellow)
        #expect(NopeSettings.isCopied(NopeSettings.Key.appearance), "in the Lock Screen camera's copy")
        #expect(NopeSettings.isCopied(NopeSettings.Key.customBackground))
        #expect(NopeSettings.isCopied(NopeSettings.Key.customForeground))
    }

    @Test(arguments: NopeTheme.Identifier.allCases)
    func everyThemeCanBeChosen(_ identifier: NopeTheme.Identifier) {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setAppearance(identifier)
        #expect(NopeSettings(defaults: scratch.defaults).appearance == identifier)
        #expect(settings.theme.identifier == identifier)
    }

    @Test func anUnknownThemeOrColorIsTheDefault() {
        let scratch = ScratchDefaults()
        scratch.defaults.set("sepia", forKey: NopeSettings.Key.appearance)
        scratch.defaults.set("#12345", forKey: NopeSettings.Key.customBackground)
        scratch.defaults.set(42, forKey: NopeSettings.Key.customForeground)
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.appearance == .standard)
        #expect(settings.customColors == .standard)
    }

    @Test func storedColorsAreReadOnlyAsSixHexDigits() {
        #expect(ThemeCustomColors.color(from: "#123456") == Self.background)
        #expect(ThemeCustomColors.color(from: "#fedcba") == Self.foreground)
        #expect(ThemeCustomColors.color(from: "#FEDCBA") == Self.foreground)
        #expect(ThemeCustomColors.color(from: "123456") == nil)
        #expect(ThemeCustomColors.color(from: "#1234567") == nil)
        #expect(ThemeCustomColors.color(from: "#12345G") == nil)
        #expect(ThemeCustomColors.color(from: "#+12345") == nil)
        #expect(ThemeCustomColors.color(from: "") == nil)
    }

    @Test func aCustomColorSelectsCustomAndKeepsTheOther() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setAppearance(.green)
        settings.setCustomColor(Self.background, for: .background)
        #expect(settings.appearance == .custom)
        #expect(settings.customColors == ThemeCustomColors(background: Self.background, foreground: .white))
        settings.setCustomColor(Self.foreground, for: .foreground)
        #expect(settings.customColors == ThemeCustomColors(background: Self.background, foreground: Self.foreground))
        #expect(settings.customColors.color(for: .background) == Self.background)
        #expect(settings.customColors.color(for: .foreground) == Self.foreground)
        #expect(settings.theme == .custom(background: Self.background, foreground: Self.foreground))
        #expect(scratch.defaults.string(forKey: "NopeSettings.customColors.background") == "#123456")
        #expect(scratch.defaults.string(forKey: "NopeSettings.customColors.foreground") == "#FEDCBA")
        let relaunched = NopeSettings(defaults: scratch.defaults)
        #expect(relaunched.appearance == .custom)
        #expect(relaunched.customColors == settings.customColors)
        // Another theme keeps the colors, so Custom can be returned to.
        settings.setAppearance(.blue)
        #expect(settings.customColors == relaunched.customColors)
        settings.setAppearance(.custom)
        #expect(settings.theme == .custom(background: Self.background, foreground: Self.foreground))
    }

    @Test func equalCustomColorsAreKept() {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setCustomColor(Self.background, for: .background)
        settings.setCustomColor(Self.background, for: .foreground)
        #expect(settings.theme.background == settings.theme.foreground, "not checked for contrast")
    }

    @Test func anotherProcesssChangeIsPickedUpByReload() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        scratch.defaults.set("white", forKey: NopeSettings.Key.appearance)
        scratch.defaults.set("#123456", forKey: NopeSettings.Key.customBackground)
        #expect(settings.reload())
        #expect(settings.appearance == .white)
        #expect(settings.customColors.background == Self.background)
        #expect(!settings.reload(), "nothing changed")
    }

    @Test func theLockScreenCopyHasTheSameLook() throws {
        let app = NopeSettings(defaults: ScratchDefaults().defaults)
        app.setCustomColor(Self.background, for: .background)
        app.setAppearance(.hotPink)
        let copy = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(copy.apply(try app.makeSnapshot()))
        #expect(copy.appearance == .hotPink)
        #expect(copy.customColors == app.customColors)
    }

    @Test func holdsLookReadsTheAppearanceKey() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(!NopeSettings.holdsLook(try settings.makePresetSnapshot()))
        settings.storeLook()
        #expect(NopeSettings.holdsLook(try settings.makePresetSnapshot()))
        #expect(!NopeSettings.holdsLook(NopeSettingsSnapshot(values: Data("not a list".utf8))))
    }

    // MARK: - Presets

    /// Stores a library of presets as the app does.
    static func storeLibrary(_ presets: [SettingsPreset], in defaults: UserDefaults) throws {
        defaults.set(try JSONEncoder().encode(SettingsPresets.Library(presets: presets)), forKey: SettingsPresets.storageKey)
    }

    @Test func aPresetSavedAtTheDefaultLookHoldsIt() async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let presets = SettingsPresets(settings: settings)
        let standard = try presets.saveCurrent(named: "Standard", camera: nil)
        #expect(NopeSettings.holdsLook(standard.settings))
        settings.setCustomColor(Self.background, for: .background)

        let result = await presets.apply(.saved(standard.id), camera: nil, location: nil)

        #expect(result.isApplied)
        #expect(settings.appearance == .standard)
        #expect(settings.customColors == .standard)
    }

    @Test func applyingAPresetAppliesItsLookAndUndoReturnsTheEarlierOne() async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let presets = SettingsPresets(settings: settings)
        settings.setCustomColor(Self.background, for: .background)
        settings.setCustomColor(Self.foreground, for: .foreground)
        let custom = try presets.saveCurrent(named: "Custom", camera: nil)
        settings.setCustomColor(.white, for: .background)
        settings.setAppearance(.orange)

        _ = await presets.apply(.saved(custom.id), camera: nil, location: nil)
        #expect(settings.appearance == .custom)
        #expect(settings.customColors == ThemeCustomColors(background: Self.background, foreground: Self.foreground))

        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.appearance == .orange)
        #expect(settings.customColors == ThemeCustomColors(background: .white, foreground: Self.foreground))
    }

    @Test func undoReturnsALookThatWasNeverStored() async throws {
        let scratch = ScratchDefaults()
        let writer = NopeSettings(defaults: scratch.defaults)
        writer.setAppearance(.gray)
        let saved = try SettingsPresets(settings: writer).saveCurrent(named: "Gray", camera: nil)
        let libraryStore = ScratchDefaults()
        try Self.storeLibrary([saved], in: libraryStore.defaults)
        let settings = NopeSettings(defaults: libraryStore.defaults)
        let presets = SettingsPresets(settings: settings)

        _ = await presets.apply(.saved(saved.id), camera: nil, location: nil)
        #expect(settings.appearance == .gray)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.appearance == .standard)
    }

    @Test func aPresetFromBefore110LeavesTheLook() async throws {
        let saved = try SettingsPresets(settings: NopeSettings(defaults: ScratchDefaults().defaults))
            .saveCurrent(named: "Old", camera: nil)
        // As 1.0.0 saved it: no look.
        var values = try #require(
            PropertyListSerialization.propertyList(from: saved.settings.values, format: nil) as? [String: Any])
        for key in [NopeSettings.Key.appearance, NopeSettings.Key.customBackground, NopeSettings.Key.customForeground] {
            values.removeValue(forKey: key)
        }
        let old = SettingsPreset(
            id: UUID(), name: "Old 1.0",
            settings: NopeSettingsSnapshot(
                values: try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)),
            camera: .factory)
        let scratch = ScratchDefaults()
        try Self.storeLibrary([old], in: scratch.defaults)
        let settings = NopeSettings(defaults: scratch.defaults)
        let presets = SettingsPresets(settings: settings)
        settings.setCustomColor(Self.background, for: .background)
        settings.setAppearance(.red)
        settings.setNightMode(true)

        let result = await presets.apply(.saved(old.id), camera: nil, location: nil)

        #expect(result.isApplied)
        #expect(!settings.isNightModeOn, "the rest applies")
        #expect(settings.appearance == .red)
        #expect(settings.customColors.background == Self.background)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.isNightModeOn)
        #expect(settings.appearance == .red)
    }

    @Test(arguments: [false, true])
    func factoryDefaultsReturnsToStandard(keepsPrivacySettings: Bool) async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let presets = SettingsPresets(settings: settings)
        settings.setCustomColor(Self.background, for: .background)
        settings.setCustomColor(Self.foreground, for: .foreground)

        _ = await presets.apply(.factoryDefaults, camera: nil, location: nil, keepsPrivacySettings: keepsPrivacySettings)

        #expect(settings.appearance == .standard)
        #expect(settings.customColors == .standard)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.appearance == .custom)
        #expect(settings.customColors == ThemeCustomColors(background: Self.background, foreground: Self.foreground))
    }

    @Test func anAssistantAppliesAPresetsLook() async throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let presets = SettingsPresets(settings: settings)
        settings.setAppearance(.white)
        let white = try presets.saveCurrent(named: "White", camera: nil)
        settings.setAppearance(.standard)

        _ = await presets.apply(.saved(white.id), camera: nil, location: nil, keepsPrivacySettings: true)

        #expect(settings.appearance == .white)
    }
}
