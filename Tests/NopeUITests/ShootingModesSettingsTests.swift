import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The Shooting Modes row and page (issue #172) and the Show Steady Hint switch (issue #178) in
/// Settings, their search entries and their words (docs/design/release-1.1.md, sections 27 and
/// 29).
@MainActor
struct ShootingModesSettingsTests {
    // MARK: - Shooting Modes

    @Test func theRowIsInTheCameraGroupAfterFocusOnFacesAndOpensItsPage() throws {
        #expect(SettingsID.shootingModes.rawValue == "settings.shootingModes")
        #expect(SettingsID.shootingModes.group == .camera)
        #expect(SettingsID.shootingModes.opensPage == .shootingModes)
        #expect(SettingsID.shootingModes.navigationPath == [.shootingModes])
        #expect(String(localized: SettingsText.title(of: .shootingModes)) == "Shooting Modes")
        let order = SettingsID.allCases
        let row = try #require(order.firstIndex(of: .shootingModes))
        #expect(order[row - 1] == .focusOnFaces)
        #expect(SettingsSearch.Availability().offers(.shootingModes), "on every device, the Lock Screen camera too")
    }

    @Test(arguments: ["Shooting Modes", "modes", "hide", "drive", "Single", "Timer", "Burst", "Bracket", "Interval", "Astro"])
    func searchFindsTheRow(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.shootingModes), "\(word)")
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

    // MARK: - Show Steady Hint

    @Test func theSwitchIsInTheScreenGroupAfterShowProcessedMarker() throws {
        #expect(SettingsID.showSteadyHint.rawValue == "settings.showSteadyHint")
        #expect(SettingsID.showSteadyHint.group == .screen)
        #expect(SettingsID.showSteadyHint.page == nil)
        #expect(SettingsID.showSteadyHint.scrollTarget == .showSteadyHint)
        #expect(String(localized: SettingsText.title(of: .showSteadyHint)) == "Show Steady Hint")
        let order = SettingsID.allCases
        let row = try #require(order.firstIndex(of: .showSteadyHint))
        #expect(order[row - 1] == .showProcessedMarker)
        #expect(SettingsSearch.Availability().offers(.showSteadyHint))
    }

    @Test(arguments: ["Show Steady Hint", "tripod", "steady", "shake", "blur", "hint"])
    func searchFindsTheSwitch(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.showSteadyHint), "\(word)")
    }
}
