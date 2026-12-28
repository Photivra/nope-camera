import Foundation
import NopeCore
import SwiftUI
import Testing
import UIKit

@testable import NopeUI

/// The Shutter Sound row, its row on the Accessibility page, its Honesty entry and their search
/// entries (issue #128; docs/design/release-1.1.md, sections 2 and 6), with the words of issues
/// #232 and #233 (docs/design/release-1.1-final.md, 5A and 5B).
@MainActor
struct ShutterSoundTests {
    @Test func theRowIsOnAllPhotoSettingsWithAStableIdentifier() {
        #expect(SettingsID.shutterSound.rawValue == "settings.shutterSound")
        // A photo setting: it changes nothing in a video (the maintainer's decision of 2026-12-28).
        #expect(SettingsID.shutterSound.group == .photos)
        #expect(SettingsID.shutterSound.page == .allPhotoSettings)
        #expect(SettingsID.shutterSound.navigationPath == [.allPhotoSettings])
        #expect(SettingsID.shutterSound.scrollTarget == .shutterSound)
        #expect(String(localized: SettingsText.title(of: .shutterSound)) == "Shutter Sound")
        #expect(SettingsSearch.place(of: .shutterSound) == "Photos › All Photo Settings")
    }

    @Test func theRowFollowsShootingModesInTheRowsOnHowAPhotoIsTaken() throws {
        let order = SettingsID.allCases
        let shutterSound = try #require(order.firstIndex(of: .shutterSound))
        #expect(order[shutterSound - 1] == .shootingModes)
        #expect(order[shutterSound + 1] == .opticalStabilization, "the burst count row, after it in 1.0.0, is removed (issue #180)")
        #expect(SettingsRootRows.allPhotoSettingsSections[1].prefix(2) == [.shootingModes, .shutterSound])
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

        // Choosing it shows All Photo Settings scrolled to the switch, as a search result does.
        let navigation = SettingsNavigation()
        navigation.path = [.accessibility]
        navigation.searchText = "access"
        navigation.open(.shutterSound)
        #expect(navigation.path == [.allPhotoSettings])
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
        // All Photo Settings has no Shutter Sound row there (issue #233), so no result opens one;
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

/// The catalog entries of issues #232 and #233 (design strings 496 to 498): the Honesty entry
/// where the sound is required names the iPad on iPad, the On text names no device, and 1.1.0's Always On value
/// and its sentence are gone. `Honesty.xcstrings` is a shared file, changed at integration, so
/// this runs once string 496 is in it.
struct ShutterSoundCatalogTests {
    /// String 496, the On text.
    static let onText = "On: iOS plays its shutter sound for each photo, except in Video and in Silent Mode."

    /// String 497, the Honesty entry.
    static let honesty =
        "The shutter sound belongs to iOS. While Shutter Sound is on, iOS plays it for each photo unless Silent Mode is on. While it is off, Photivra Nope Camera asks for silence. In Video it always asks for silence. In some countries and regions iOS always plays it."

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
    func theOnTextNamesNoDevice() throws {
        // The maintainer's wording of 2026-12-28 names Video and Silent Mode and no device, so
        // the entry has no device variants.
        let entry = try #require(try Self.strings()[Self.onText] as? [String: Any])
        #expect(entry["localizations"] == nil)
        #expect(!Self.onText.contains("iPhone") && Self.onText.contains("except in Video and in Silent Mode"))
        #expect(Self.honesty.contains("In Video it always asks for silence."))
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
            // 1.2.0's texts, from before a photo taken in Video always asked for silence.
            "On: iOS plays its shutter sound for each photo, except when your iPhone is in Silent Mode.",
            "The shutter sound belongs to iOS. While Shutter Sound is on, iOS plays it for each photo unless Silent Mode is on. While it is off, Photivra Nope Camera asks for silence. In some countries and regions iOS always plays it.",
            "On this iPhone, iOS always plays the shutter sound. The app can't turn it off.",
            "The shutter sound belongs to iOS. Photivra Nope Camera asks for silence unless you turn on Shutter Sound, but in some countries and regions iOS always plays it.",
        ] {
            #expect(strings[removed] == nil, "\(removed)")
        }
    }

    // MARK: - The Accessibility page's row grows at every text size (issue #331, S3)

    /// The text sizes the row is measured at, from Large (the default) to the largest
    /// accessibility size, in order: the nine sizes the UI test measured before issue #331.
    static let growingSizes: [DynamicTypeSize] = [
        .large, .xLarge, .xxLarge, .xxxLarge, .accessibility1, .accessibility2, .accessibility3, .accessibility4,
        .accessibility5,
    ]

    /// A view's size at a text size, laid out as SwiftUI lays it out in a hosting controller:
    /// its ideal size with no limit, or its size in a column of the given width.
    ///
    /// - Parameters:
    ///   - view: The view to lay out.
    ///   - size: The text size.
    ///   - width: The column's width in points, or `nil` for the view's ideal size.
    /// - Returns: The size in points.
    @MainActor static func laidOutSize(of view: some View, at size: DynamicTypeSize, width: CGFloat? = nil) -> CGSize {
        UIHostingController(rootView: view.environment(\.dynamicTypeSize, size))
            .sizeThatFits(in: CGSize(width: width ?? .greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
    }

    /// The Accessibility page's Shutter Sound row grows at every text size: the measurement behind
    /// the UI audit's exception `isMeasuredShutterSoundRowFinding` (docs/TESTING.md), made without
    /// the app (issue #331, S3; it took nine launches in the UI tests). The title and the value
    /// are each laid out in the row's own layout (``SettingsValueRow``, as
    /// ``ShutterSoundPointerRow`` builds it), alone, so each one's growth is seen; the whole row is
    /// laid out at its ideal size and in a 320-point column, the narrowest window. Each is larger
    /// at each size than at the size before. The area is compared, as the UI test did: a line that
    /// wraps gets narrower and taller.
    @Test @MainActor func theAccessibilityRowsTitleAndValueGrowAtEveryTextSize() {
        let parts: [(name: String, view: AnyView)] = [
            ("the title", AnyView(SettingsValueRow(title: Text(SettingsText.shutterSound), value: nil, mark: .chevron))),
            ("the value", AnyView(SettingsValueRow(title: Text(verbatim: ""), value: Text(ShutterSoundText.value(.on)), mark: .none))),
            ("the row", AnyView(ShutterSoundPointerRow(state: .on))),
        ]
        for part in parts {
            for width in [nil, CGFloat(320)] {
                var previous: CGFloat?
                for size in Self.growingSizes {
                    let laidOut = Self.laidOutSize(of: part.view, at: size, width: width)
                    let area = laidOut.width * laidOut.height
                    #expect(area.isFinite && area > 0, "\(part.name) at \(size)")
                    if let previous {
                        #expect(area > previous, "\(part.name) isn't larger at \(size) than at the size before (width \(String(describing: width)))")
                    }
                    previous = area
                }
            }
        }
    }

    /// Where iOS always plays the sound there is no row, so it takes no room at any text size.
    @Test @MainActor func theAccessibilityRowTakesNoRoomWhereTheSoundIsRequired() {
        for size in [DynamicTypeSize.large, .accessibility5] {
            #expect(Self.laidOutSize(of: ShutterSoundPointerRow(state: .alwaysOn), at: size, width: 320).height == 0)
        }
    }
}
