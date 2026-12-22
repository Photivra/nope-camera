import SwiftUI
import Testing

@testable import NopeUI

/// The buttons a swipe on a list row uncovers: their icon stands out from their fill in every
/// look. How the system draws them on a swiped row needs the running app
/// (`testASwipedPresetShowsItsButtonsIcons`).
@MainActor
struct NopeSwipeButtonTests {
    @Test func theSystemColorsTheButtonsOutsideNightMode() {
        #expect(NopeSwipeButton.tint(isNightMode: false) == nil)
    }

    @Test func nightModeFillsTheButtonsWithADarkRed() throws {
        let fill = try #require(NopeSwipeButton.tint(isNightMode: true))
        #expect(fill == NopeColor.swipeFillNight)
        // WCAG 2.2, 1.4.3: 4.5:1 for the label, which is the icon's color.
        #expect(DesignTokensTests.contrast(NopeSwipeButton.ink, fill, multiply: NopeColor.night) >= 4.5)
    }

    /// A row whose drawn switch reaches into its inset is as tall as one with the system's switch,
    /// so the system keeps the words inside the buttons; other rows are as tall as their switch.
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
