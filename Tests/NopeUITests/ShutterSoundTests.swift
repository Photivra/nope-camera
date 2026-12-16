import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The Shutter Sound row, its row on the Accessibility page, its Honesty entry and their search
/// entries (issue #128; docs/design/release-1.1.md, sections 2 and 6), with the words of issues
/// #232 and #233 (docs/design/release-1.1-final.md, 5A and 5B).
@MainActor
struct ShutterSoundTests {
    @Test func theRowIsInTheCameraGroupWithAStableIdentifier() {
        #expect(SettingsID.shutterSound.rawValue == "settings.shutterSound")
        #expect(SettingsID.shutterSound.group == .camera)
        #expect(SettingsID.shutterSound.page == nil)
        #expect(SettingsID.shutterSound.navigationPath.isEmpty)
        #expect(SettingsID.shutterSound.scrollTarget == .shutterSound)
        #expect(String(localized: SettingsText.title(of: .shutterSound)) == "Shutter Sound")
        #expect(SettingsSearch.place(of: .shutterSound) == String(localized: SettingsText.camera))
    }

    @Test func theRowComesAfterPinchAndEndsTheCameraGroup() throws {
        let order = SettingsID.allCases
        let shutterSound = try #require(order.firstIndex(of: .shutterSound))
        #expect(try #require(order.firstIndex(of: .pinch)) < shutterSound)
        #expect(order[shutterSound + 1].group != .camera, "the burst count row, after it in 1.0.0, is removed (issue #180)")
    }

    @Test(arguments: ["Shutter Sound", "sound", "shutter", "silent", "quiet", "mute", "click", "noise"])
    func searchFindsTheSwitch(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.shutterSound), "\(word)")
    }

    @Test(arguments: ["sound", "silent"])
    func searchFindsTheHonestyEntry(_ word: String) {
        let found = SettingsSearch.settings(matching: word, availability: .init())
        #expect(found.contains(.honestyShutterSound), "\(word)")
        #expect(!found.contains(.accessibilityShutterSound), "the Accessibility row isn't listed")
    }

    @Test func theHonestyEntryIsOnTheHonestyPage() {
        let entry = SettingsID.honestyShutterSound
        #expect(entry.rawValue == "settings.honesty.shutterSound")
        #expect(entry.page == .honesty)
        #expect(entry.group == .more)
        #expect(entry.navigationPath == [.honesty])
        #expect(entry.scrollTarget == entry)
        #expect(String(localized: SettingsText.title(of: entry)) == "The Shutter Sound")
        #expect(SettingsSearch.place(of: entry) == SettingsText.path(String(localized: SettingsText.more), String(localized: SettingsText.honesty)))
    }

    @Test func theAccessibilityRowOpensTheSwitch() {
        let row = SettingsID.accessibilityShutterSound
        #expect(row.rawValue == "settings.accessibility.shutterSound")
        #expect(row.page == .accessibility)
        #expect(row.group == .more)
        #expect(String(localized: SettingsText.title(of: row)) == "Shutter Sound")
        #expect(!SettingsSearch.searchable.contains(row))

        // Choosing it shows the Settings list scrolled to the switch, as a search result does.
        let navigation = SettingsNavigation()
        navigation.path = [.accessibility]
        navigation.searchText = "access"
        navigation.open(.shutterSound)
        #expect(navigation.path.isEmpty)
        #expect(navigation.searchText.isEmpty)
        #expect(navigation.scrollTarget == .shutterSound)
        #expect(navigation.focusTarget == nil)
    }

    @Test func everyEntryIsOfferedEverywhereIncludingTheLockScreenCamera() {
        let lockScreen = SettingsSearch.Availability(hasPresets: false, offersKeepScreenOn: false, offersAssistantAccessPage: false)
        for id in [SettingsID.shutterSound, .honestyShutterSound] {
            #expect(lockScreen.offers(id))
            #expect(SettingsSearch.Availability().offers(id))
        }
    }

    @Test func searchListsNoSwitchWhereTheSystemRequiresTheSound() {
        // Settings › Camera has no Shutter Sound row there (issue #233), so no result opens one;
        // the Honesty entry, which says why, is still listed.
        let required = SettingsSearch.Availability(offersShutterSoundRow: false)
        #expect(!required.offers(.shutterSound))
        #expect(required.offers(.honestyShutterSound))
        #expect(!SettingsSearch.settings(matching: "shutter sound", availability: required).contains(.shutterSound))
        #expect(SettingsSearch.settings(matching: "shutter sound", availability: SettingsSearch.Availability()).contains(.shutterSound))
    }

    /// The switch's explanation follows its state, so after Factory Defaults turns the sound on
    /// the row explains On (moved from the UI test
    /// `testPresetsDontChangeShutterSoundAndFactoryDefaultsTurnsItOn`, issue #273; the presets'
    /// part is `SettingsPresetsTests.factoryDefaultsTurnShutterSoundOnAndUndoPutsItBack`).
    @Test func theExplanationFollowsTheSwitch() {
        #expect(ShutterSoundText.explanation(isOn: true) == ShutterSoundText.onExplanation)
        #expect(ShutterSoundText.explanation(isOn: false) == ShutterSoundText.offExplanation)
        #expect(ShutterSoundText.onExplanation != ShutterSoundText.offExplanation)
    }

    @Test func theValuesReadAsDesigned() {
        #expect(String(localized: ShutterSoundText.value(.off)) == "Off")
        #expect(String(localized: ShutterSoundText.value(.on)) == "On")
        // Where the system requires the sound there is no row (issue #233); the value is On.
        #expect(String(localized: ShutterSoundText.value(.alwaysOn)) == "On")
        #expect(String(localized: ShutterSoundText.opensSetting) == "Opens Shutter Sound in Settings.")
        #expect(String(localized: ShutterSoundText.honestyTitle) == "The Shutter Sound")
    }

    @Test func theHonestyEntryNamesTheDevicesRule() {
        #expect(ShutterSoundText.honestyText(allowsSilentCapture: true) == ShutterSoundText.honestyText)
        #expect(ShutterSoundText.honestyText(allowsSilentCapture: false) == ShutterSoundText.honestyTextWhereRequired)
        #expect(ShutterSoundText.honestyText != ShutterSoundText.honestyTextWhereRequired)
    }

    @Test func onlyThePointerRowsStateIsHiddenWhereTheSoundIsRequired() {
        // The rows' bodies decide from these: no switch and no Accessibility row where the system
        // requires the sound (issue #233).
        #expect(ShutterSoundState(isOn: true, allowsSilentCapture: false) == .alwaysOn)
        #expect(ShutterSoundState(isOn: false, allowsSilentCapture: false) == .alwaysOn)
    }
}

/// The catalog entries of issues #232 and #233 (design strings 496 to 498): the On text and the
/// Honesty entry where the sound is required name the iPad on iPad, and 1.1.0's Always On value
/// and its sentence are gone. `Honesty.xcstrings` is a shared file, changed at integration, so
/// this runs once string 496 is in it.
struct ShutterSoundCatalogTests {
    /// String 496, the On text.
    static let onText = "On: iOS plays its shutter sound for each photo, except when your iPhone is in Silent Mode."

    /// String 497, the Honesty entry.
    static let honesty =
        "The shutter sound belongs to iOS. While Shutter Sound is on, iOS plays it for each photo unless Silent Mode is on. While it is off, Photivra Nope Camera asks for silence. In some countries and regions iOS always plays it."

    /// String 498, the Honesty entry where iOS always plays the sound.
    static let honestyWhereRequired =
        "The shutter sound belongs to iOS. On this iPhone, iOS always plays it for each photo, so Photivra Nope Camera has no Shutter Sound setting here."

    /// The Honesty catalog's entries.
    static func strings() throws -> [String: Any] {
        let data = try Data(contentsOf: FeedbackCatalogTests.resources.appending(path: "Honesty.xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try #require(catalog["strings"] as? [String: Any])
    }

    /// Whether the integrated catalog holds string 496.
    static var isIntegrated: Bool {
        (try? strings()[onText]) != nil
    }

    /// The English device variants of an entry.
    static func variants(_ key: String) throws -> [String: String] {
        let entry = try #require(try strings()[key] as? [String: Any], "\(key) is in Honesty")
        let english = (entry["localizations"] as? [String: Any])?["en"] as? [String: Any]
        let device = try #require((english?["variations"] as? [String: Any])?["device"] as? [String: Any], "\(key)")
        return device.compactMapValues { (($0 as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String }
    }

    @Test(.enabled(if: isIntegrated, "Honesty.xcstrings gains strings 496 to 498 at integration"))
    func theOnTextNamesTheIPadOnIPad() throws {
        let variants = try Self.variants(Self.onText)
        #expect(variants["ipad"] == Self.onText.replacingOccurrences(of: "your iPhone", with: "your iPad"))
        #expect(variants["iphone"] ?? Self.onText == Self.onText)
    }

    @Test(.enabled(if: isIntegrated, "Honesty.xcstrings gains strings 496 to 498 at integration"))
    func theEntryWhereTheSoundIsRequiredNamesTheIPadOnIPad() throws {
        let variants = try Self.variants(Self.honestyWhereRequired)
        #expect(variants["ipad"] == Self.honestyWhereRequired.replacingOccurrences(of: "this iPhone", with: "this iPad"))
        #expect(try Self.strings()[Self.honesty] != nil)
    }

    @Test(.enabled(if: isIntegrated, "Honesty.xcstrings gains strings 496 to 498 at integration"))
    func the110WordsAreGone() throws {
        let strings = try Self.strings()
        for removed in [
            "On: iOS plays its shutter sound for each photo.",
            "On this iPhone, iOS always plays the shutter sound. The app can't turn it off.",
            "The shutter sound belongs to iOS. Photivra Nope Camera asks for silence unless you turn on Shutter Sound, but in some countries and regions iOS always plays it.",
        ] {
            #expect(strings[removed] == nil, "\(removed)")
        }
    }
}
