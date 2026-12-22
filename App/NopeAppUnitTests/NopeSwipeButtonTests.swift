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

    @Test func nightModeFillsTheButtonsAsItsOtherControls() throws {
        let fill = try #require(NopeSwipeButton.tint(isNightMode: true))
        #expect(fill == NopeColor.controlFillNight)
        // WCAG 2.2, 1.4.3: 4.5:1 for the label, which is the icon's color.
        #expect(DesignTokensTests.contrast(NopeSwipeButton.ink, fill, multiply: NopeColor.night) >= 4.5)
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
