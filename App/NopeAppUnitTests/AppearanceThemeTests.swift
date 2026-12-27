import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// How Photivra Nope Camera reads the stored appearance as one of its themes
/// (`App/NopeUI/Logic/NopeTheme.swift`; decision 209): each theme's identifier is the string
/// 1.1.0 stored, an unknown or missing one is Standard, and Custom takes the person's colors.
@MainActor
struct AppearanceThemeTests {
    /// Settings over an empty in-memory store with this app's configuration.
    static func settings() -> NopeSettings {
        NopeSettings(store: InMemorySettingsStore(), configuration: .app)
    }

    @Test(arguments: NopeTheme.Identifier.allCases)
    func everyThemeIsStoredUnderIts110String(_ identifier: NopeTheme.Identifier) {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .app)
        settings.setTheme(identifier)
        #expect(store.string(forKey: "NopeSettings.appearance") == identifier.rawValue)
        #expect(settings.appearance == identifier.appearance)
        #expect(settings.themeIdentifier == identifier)
        #expect(settings.theme.identifier == identifier)
        #expect(NopeSettings(store: store, configuration: .app).themeIdentifier == identifier)
    }

    @Test func aFreshInstallIsStandard() {
        let settings = Self.settings()
        #expect(settings.themeIdentifier == .standard)
        #expect(settings.theme == .standard)
    }

    @Test func anUnknownOrMissingIdentifierIsStandard() {
        #expect(NopeTheme.Identifier.named(nil) == .standard)
        #expect(NopeTheme.Identifier.named("sepia") == .standard)
        #expect(NopeTheme.Identifier.named("hotPink") == .hotPink)
        let store = InMemorySettingsStore()
        store.set("sepia", forKey: "NopeSettings.appearance")
        #expect(NopeSettings(store: store, configuration: .app).theme == .standard)
    }

    /// Renaming Hot Pink and Purple and Yellow (issue #298) changes only their names: the
    /// strings 1.1.0 stored still read as those themes, with their 1.1.0 colors, so stored
    /// settings and presets need no migration. A dark theme stored by 1.2.0 is the identifier
    /// alone; 1.1.0, which doesn't know it, reads it as Standard and keeps every other setting
    /// (`NopeSettings` there reads the stored string with `init(rawValue:)`, falling back to
    /// Standard).
    @Test func the110IdentifiersStillNameTheirThemes() {
        for (stored, theme) in [("hotPink", NopeTheme.hotPink), ("purpleAndYellow", .purpleAndYellow)] {
            let store = InMemorySettingsStore()
            store.set(stored, forKey: "NopeSettings.appearance")
            #expect(NopeSettings(store: store, configuration: .app).theme == theme)
        }
        #expect(NopeTheme.hotPink.background == NopeRGB(hex: 0xFF69B4))
        #expect(NopeTheme.purpleAndYellow.background == NopeRGB(hex: 0x3F2378))
        #expect(NopeTheme.Identifier.darkPurpleAndYellow.appearance.rawValue == "darkPurpleAndYellow")
    }

    @Test func customTakesThePersonsColors() {
        let settings = Self.settings()
        let background = NopeRGB(hex: 0x12_34_56)
        settings.setCustomColor(background, for: .background)
        #expect(settings.themeIdentifier == .custom)
        #expect(settings.theme == .custom(background: background, foreground: .white))
        #expect(AppearanceIdentifier.custom == NopeTheme.Identifier.custom.appearance)
    }
}
