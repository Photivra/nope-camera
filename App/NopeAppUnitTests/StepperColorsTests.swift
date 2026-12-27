import SwiftUI
import Testing

@testable import NopeUI

/// − and + of a system stepper stay visible in night mode and in every theme
/// (``StepperColors``): Calibration's were red on the same red in night mode. This checks the
/// colors chosen. The signs as they are drawn are measured in the app, by
/// `testCalibrationsSignsAreSeenInNightModeAndInATheme`: `ImageRenderer` draws a plain block in
/// place of a system stepper, and these tests have no app whose window could be drawn.
@MainActor
struct StepperColorsTests {
    @Test func theSignsKeepTheirContrastInEveryTheme() {
        #expect(StepperColors.fill(isNightMode: false, theme: .standard) == nil, "the system's gray")
        for theme in NopeTheme.provided where !theme.isStandard {
            let palette = theme.palette
            #expect(StepperColors.fill(isNightMode: false, theme: theme) == NopeColor.swatch(palette.controlFill))
            #expect(palette.label.contrast(with: palette.controlFill) >= 4.5, "\(theme.identifier)")
        }
        for theme in NopeTheme.provided {
            #expect(StepperColors.fill(isNightMode: true, theme: theme) == NightStyle.trackTint, "\(theme.identifier)")
        }
    }
}
