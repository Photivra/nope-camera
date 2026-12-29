import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The Shooting Modes row and page (issue #172) and the Show Steady Hint switch (issue #178) in
/// Settings, their search entries and their words (docs/design/release-1.1.md, sections 27 and
/// 29).
@MainActor
struct ShootingModesSettingsTests {
    // MARK: - Shooting Modes

    @Test func theRowIsOnAllPhotoSettingsBeforeShutterSoundAndOpensItsPage() throws {
        #expect(SettingsID.shootingModes.rawValue == "settings.shootingModes")
        #expect(SettingsID.shootingModes.group == .photos)
        #expect(SettingsID.shootingModes.page == .allPhotoSettings)
        #expect(SettingsSearch.place(of: .shootingModes) == "Photos › All Photo Settings")
        #expect(SettingsID.shootingModes.opensPage == .shootingModes)
        #expect(SettingsID.shootingModes.navigationPath == [.allPhotoSettings, .shootingModes])
        #expect(String(localized: SettingsText.title(of: .shootingModes)) == "Shooting Modes")
        let rows = SettingsRootRows.allPhotoSettings
        let row = try #require(rows.firstIndex(of: .shootingModes))
        #expect(rows[row + 1] == .shutterSound)
        #expect(SettingsSearch.Availability().offers(.shootingModes), "on every device, the Lock Screen camera too")
    }

    @Test(arguments: ["Shooting Modes", "modes", "hide", "drive", "Single", "Timer", "Burst", "Bracket", "Interval", "Astro"])
    func searchFindsTheRow(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.shootingModes), "\(word)")
    }

    /// Camera Modes, a menu in Settings › Camera, only where the camera records video.
    @Test func cameraModesIsARowOfTheCameraGroupWhereThereIsVideo() {
        #expect(SettingsID.cameraModes.rawValue == "settings.cameraModes")
        #expect(SettingsID.cameraModes.group == .camera)
        #expect(SettingsID.cameraModes.page == nil)
        #expect(SettingsID.cameraModes.opensPage == nil, "a menu, not a page")
        #expect(SettingsID.cameraModes.navigationPath.isEmpty)
        #expect(SettingsID.cameraModes.scrollTarget == .cameraModes)
        #expect(String(localized: SettingsText.title(of: .cameraModes)) == "Camera Modes")
        let video = SettingsSearch.Availability(offersVideo: true)
        #expect(SettingsRootRows.rows(in: .camera, availability: video).contains(.cameraModes))
        #expect(!SettingsRootRows.rows(in: .camera, availability: .init()).contains(.cameraModes))
        for word in ["Camera Modes", "photo only", "video only"] {
            #expect(SettingsSearch.settings(matching: word, availability: video).contains(.cameraModes), "\(word)")
            #expect(!SettingsSearch.settings(matching: word, availability: .init()).contains(.cameraModes), "\(word)")
        }
    }

    @Test func eachModeHasAStableIdentifierAndTheStripsWord() {
        for mode in ShootingMode.allCases {
            #expect(ShootingModesSettingsView.identifier(of: mode) == "settings.shootingModes.\(mode.rawValue)")
            #expect(DriveWord(mode).shootingMode == mode)
        }
        #expect(DriveWord.allCases.map(\.shootingMode) == ShootingMode.allCases, "the page keeps the row's order")
    }

    @Test func theStripSelectsTheModeInUse() {
        #expect(DriveWord.selected(mode: .burst, isAstroOn: false) == .burst)
        #expect(DriveWord.selected(mode: .single, isAstroOn: false, isBracketOn: true) == .bracket)
        #expect(DriveWord.selected(mode: .interval, isAstroOn: true) == .interval)
    }

    @Test func theWordsReadAsDesigned() {
        #expect(String(localized: "Choose the modes in the camera's row.", bundle: .module) == "Choose the modes in the camera's row.")
        #expect(String(localized: "Shooting Modes: All", defaultValue: "All", bundle: .module) == "All")
        let format = String(localized: "Shooting Modes: %lld of %lld", defaultValue: "%1$lld of %2$lld", bundle: .module)
        #expect(String.localizedStringWithFormat(format, 4, 5) == "4 of 5")
        #expect(String(localized: "Always Shown", bundle: .module) == "Always Shown")
        #expect(
            String(localized: "Single is always shown, so the camera always has a mode.", bundle: .module)
                == "Single is always shown, so the camera always has a mode.")
        let hiding = String(
            localized: "A hidden mode leaves the camera's row only. Its settings are kept. Siri, Shortcuts and the watch work as before.",
            table: "Honesty", bundle: .module)
        #expect(hiding.hasPrefix("A hidden mode"))
    }

    /// A Shooting Modes choice stored before launch, here as a list with Single and an unknown
    /// "astro" in it: Single stays shown, Timer is hidden, Burst is shown, no mode named Astro
    /// is shown, and the row reads "4 of 5" (moved from the UI test
    /// `testShootingModesStoredChoiceAppliesAtLaunch`, issue #273).
    @Test func aStoredChoiceAppliesAtLaunch() {
        let store = MemoryDefaults(name: "ShootingModesSettingsTests.stored")
        store.set(["single", "timer", "astro"], forKey: "NopeSettings.hiddenDriveModes")
        let settings = NopeSettings(defaults: store)
        #expect(settings.hiddenDriveModes == [.timer])
        let offered = ShootingMode.allCases
        let shown = DriveModeVisibility.shown(offered: offered, hidden: settings.hiddenDriveModes, current: .single)
        #expect(shown == [.single, .burst, .bracket, .interval])
        #expect(!shown.contains(.timer))
        #expect(ShootingModesText.summary(offered: offered, hidden: settings.hiddenDriveModes) == Text(verbatim: "4 of 5"))
    }

    // MARK: - Show Steady Hint

    @Test func theSwitchIsOnAllPhotoSettings() throws {
        #expect(SettingsID.showSteadyHint.rawValue == "settings.showSteadyHint")
        #expect(SettingsID.showSteadyHint.group == .photos)
        #expect(SettingsID.showSteadyHint.page == .allPhotoSettings)
        #expect(SettingsID.showSteadyHint.scrollTarget == .showSteadyHint)
        #expect(String(localized: SettingsText.title(of: .showSteadyHint)) == "Show Steady Hint")
        let order = SettingsID.allCases
        let row = try #require(order.firstIndex(of: .showSteadyHint))
        #expect(order[row - 1] == .showNoRAWOnLensButtons)
        #expect(SettingsSearch.Availability().offers(.showSteadyHint))
    }

    @Test(arguments: ["Show Steady Hint", "tripod", "steady", "shake", "blur", "hint"])
    func searchFindsTheSwitch(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.showSteadyHint), "\(word)")
    }

    // MARK: - Too Close Hint

    /// The hint shows in Photo and in Video, so its switch is on the list, in Screen, and only
    /// where the ultra wide lens the hint suggests can autofocus.
    @Test func theTooCloseHintSwitchIsInScreen() {
        #expect(SettingsID.tooCloseHint.rawValue == "settings.tooCloseHint")
        #expect(SettingsID.tooCloseHint.group == .screen)
        #expect(SettingsID.tooCloseHint.page == nil)
        #expect(SettingsID.tooCloseHint.scrollTarget == .tooCloseHint)
        #expect(SettingsSearch.place(of: .tooCloseHint) == "Screen")
        #expect(String(localized: SettingsText.title(of: .tooCloseHint)) == "Too Close Hint")
        #expect(!SettingsSearch.Availability().offers(.tooCloseHint))
        #expect(SettingsSearch.Availability(offersTooCloseHint: true).offers(.tooCloseHint))
        #expect(SettingsSearch.offerToName(for: [.tooCloseHint], offer: .videoOnly) == nil)
    }

    @Test func theTooCloseHintNeedsAnUltraWideThatCanAutofocus() {
        let focusing = ManualCapabilities(
            supportsManualExposure: false, supportsShutterPriority: false, supportsISOPriority: false,
            supportsAperturePriority: false, exposureCompensationRange: nil, supportsExposureLock: false,
            supportsAutoFocus: true, supportsFocusLock: false, supportsManualFocus: false, supportsManualWhiteBalance: false,
            meteringModes: [])
        let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: "rgg4", manualControls: focusing)
        let fixed = Lens(id: "fixed", kind: .ultraWide, bayerRAWFormat: "rgg4", manualControls: .none)
        let ultraWide = Lens(id: "ultraWide", kind: .ultraWide, bayerRAWFormat: "rgg4", manualControls: focusing)
        #expect(!SettingsSearch.Availability.offersTooCloseHint(on: []))
        #expect(!SettingsSearch.Availability.offersTooCloseHint(on: [wide]))
        #expect(!SettingsSearch.Availability.offersTooCloseHint(on: [wide, fixed]))
        #expect(SettingsSearch.Availability.offersTooCloseHint(on: [wide, ultraWide]))
    }

    @Test(arguments: ["Too Close Hint", "macro", "close-up", "distance", "ultra wide", "notice"])
    func searchFindsTheTooCloseHint(_ word: String) {
        #expect(
            SettingsSearch.settings(matching: word, availability: .init(offersTooCloseHint: true)).contains(.tooCloseHint), "\(word)")
    }
}
