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

    @Test func customTakesThePersonsColors() {
        let settings = Self.settings()
        let background = NopeRGB(hex: 0x12_34_56)
        settings.setCustomColor(background, for: .background)
        #expect(settings.themeIdentifier == .custom)
        #expect(settings.theme == .custom(background: background, foreground: .white))
        #expect(AppearanceIdentifier.custom == NopeTheme.Identifier.custom.appearance)
    }
}
