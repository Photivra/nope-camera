import SwiftUI
import Testing

@testable import NopeUI

/// The buttons a swipe on a list row uncovers: their icon stands out from their fill in every
/// look. How the system draws them on a swiped row needs the running app
/// (`testASwipedPresetShowsItsButtonsIcons`).
@MainActor
struct NopeSwipeButtonTests {
    @Test func theSystemColorsDeleteAndTheDarkAppearancesRename() {
        for isLight in [false, true] {
            #expect(NopeSwipeButton.tint(isNightMode: false, isLight: isLight, role: .destructive, keepsRow: false) == nil)
        }
        for keepsRow in [false, true] {
            #expect(NopeSwipeButton.tint(isNightMode: false, isLight: false, role: nil, keepsRow: keepsRow) == nil)
        }
    }

    /// The system's light gray left Rename's white icon at 1.68:1.
    @Test func renameIsADarkerGrayInTheLightAppearance() throws {
        let fill = try #require(NopeSwipeButton.tint(isNightMode: false, isLight: true, role: nil, keepsRow: false))
        #expect(fill == NopeColor.swipeFillLight)
        // Over WCAG 2.2's 3:1 for icons (1.4.11): dark enough for text, should a label be drawn.
        #expect(DesignTokensTests.contrast(NopeSwipeButton.ink, fill) >= 4.5)
    }

    /// With the destructive role the system takes the row away itself: before a question is
    /// answered (`testDeletingASwipedPresetAsksFirst`), or over the text of a list left empty. A
    /// Delete that keeps its row has no role and its own red.
    @Test func aDeleteThatKeepsItsRowIsRedWithoutTheRole() {
        #expect(NopeSwipeButton.systemRole(.destructive, keepsRow: true) == nil)
        #expect(NopeSwipeButton.systemRole(.destructive, keepsRow: false) == .destructive)
        #expect(NopeSwipeButton.systemRole(nil, keepsRow: false) == nil)
        for isLight in [false, true] {
            #expect(
                NopeSwipeButton.tint(isNightMode: false, isLight: isLight, role: .destructive, keepsRow: true)
                    == NopeColor.swipeFillDelete)
        }
    }

    @Test func nightModeFillsTheButtonsWithADarkRed() throws {
        for keepsRow in [false, true] {
            for isLight in [false, true] {
                #expect(
                    NopeSwipeButton.tint(isNightMode: true, isLight: isLight, role: .destructive, keepsRow: keepsRow)
                        == NopeColor.swipeFillNight)
            }
        }
        let fill = try #require(NopeSwipeButton.tint(isNightMode: true, isLight: true, role: nil, keepsRow: false))
        #expect(fill == NopeColor.swipeFillNight)
        // Over WCAG 2.2's 3:1 for icons (1.4.11): dark enough for text, should a label be drawn.
        #expect(DesignTokensTests.contrast(NopeSwipeButton.ink, fill, multiply: NopeColor.night) >= 4.5)
    }

    /// A row whose drawn switch reaches into its inset is as tall as one with the system's switch,
    /// where the swipe buttons are round; other rows are as tall as their switch.
    @Test func aRowWithSwipeButtonsIsNoTallerThanWithTheSystemsSwitch() {
        let system = NopeSwitchRow.systemSwitchSize.height
        let drawn = NightModeSwitch.trackSize.height
        #expect(drawn > system)
        #expect(NopeSwitchRow.minHeight(switchHeight: drawn, reachesIntoInset: true) == system)
        #expect(NopeSwitchRow.minHeight(switchHeight: drawn, reachesIntoInset: false) == drawn)
        #expect(NopeSwitchRow.minHeight(switchHeight: system, reachesIntoInset: true) == system)
    }

    @Test func theButtonDrawsWithAndWithoutARole() {
        for role in [ButtonRole.destructive, nil] {
            for isNightMode in [false, true] {
                let button = NopeSwipeButton(Text(verbatim: "Delete"), systemImage: "trash", role: role) {}
                    .environment(\.isNightMode, isNightMode)
                #expect(ImageRenderer(content: button).uiImage != nil)
            }
        }
    }
}
