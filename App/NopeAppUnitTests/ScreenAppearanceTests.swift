import SwiftUI
import Testing

@testable import NopeUI

/// The appearance rule (the maintainer's decision of 2026-12-29): every screen is dark, whatever
/// the device's light or dark setting; a theme with dark text on a light background is light; and
/// night mode is dark in every theme.
struct ScreenAppearanceTests {
    @Test func standardIsDark() {
        #expect(ScreenAppearance.colorScheme(isNightMode: false, theme: .standard) == .dark)
    }

    @Test(arguments: NopeTheme.provided)
    func aThemeIsLightOnlyWithDarkTextOutsideNightMode(theme: NopeTheme) {
        #expect(
            ScreenAppearance.colorScheme(isNightMode: false, theme: theme) == (theme.prefersLightAppearance ? .light : .dark))
        #expect(ScreenAppearance.colorScheme(isNightMode: true, theme: theme) == .dark)
    }

    /// The window's action passes the scheme on as it is asked.
    @MainActor @Test func theWindowActionPassesTheSchemeOn() {
        var asked: [ColorScheme] = []
        let action = WindowAppearanceAction { asked.append($0) }
        action(.dark)
        action(.light)
        #expect(asked == [.dark, .light])
    }
}
