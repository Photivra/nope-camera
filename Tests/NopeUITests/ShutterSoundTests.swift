import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The Shutter Sound row, its row on the Accessibility page, its Honesty entry and their search
/// entries (issue #128; docs/design/release-1.1.md, sections 2 and 6).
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

    @Test func theValuesReadAsDesigned() {
        #expect(String(localized: ShutterSoundText.value(.off)) == "Off")
        #expect(String(localized: ShutterSoundText.value(.on)) == "On")
        #expect(String(localized: ShutterSoundText.value(.alwaysOn)) == "Always On")
        #expect(String(localized: ShutterSoundText.alwaysOn) == "Always On")
        #expect(String(localized: ShutterSoundText.opensSetting) == "Opens Shutter Sound in Settings.")
        #expect(String(localized: ShutterSoundText.honestyTitle) == "The Shutter Sound")
    }
}
