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

    @Test(arguments: [(1, [.decrement]), (2, []), (9, [.increment])] as [(Int, Set<StepperSide>)])
    func aSideIsUnavailableAtTheEndOfTheRange(value: Int, sides: Set<StepperSide>) {
        #expect(StepperSide.unavailable(at: value, in: 1...9) == sides)
        #expect(StepperSide.unavailable(at: value, in: value...value) == Set(StepperSide.allCases), "one value only")
    }

    @Test func theSignsHaveTheirOwnSymbols() {
        #expect(StepperSide.allCases.map(\.symbolName) == ["minus", "plus"])
    }

    /// The system's own signs keep their size, so the drawn ones do too.
    @Test func theDrawnSignsKeepTheirSizeAtEveryTextSize() throws {
        let sizes: [DynamicTypeSize] = [.large, .accessibility5]
        let pictures = try sizes.map { size in
            let signs = UnavailableStepperSigns(sides: Set(StepperSide.allCases), color: .red)
                .frame(width: 100, height: 40)
                .dynamicTypeSize(size)
            return try #require(ImageRenderer(content: signs).uiImage?.pngData())
        }
        #expect(pictures[0] == pictures[1])
    }

    /// The disabled colors, whose contrast `DesignTokensTests` and `NopeThemeTests` measure. The
    /// system keeps its own drawing with Standard.
    @Test func anUnavailableSignTakesTheDisabledColors() throws {
        #expect(StepperColors.unavailableColors(isNightMode: false, theme: .standard, increaseContrast: false) == nil)
        for theme in NopeTheme.provided {
            let night = try #require(StepperColors.unavailableColors(isNightMode: true, theme: theme, increaseContrast: false))
            #expect(night.fill == NopeColor.nightDisabledFillUnderMultiply)
            #expect(night.label == NopeColor.nightDisabledLabelUnderMultiply)
        }
        for theme in NopeTheme.provided where !theme.isStandard {
            let palette = theme.palette
            for (isIncreased, label, minimum) in [
                (false, palette.disabledLabel, 3.0), (true, palette.disabledLabelHighContrast, 4.5),
            ] {
                let colors = try #require(
                    StepperColors.unavailableColors(isNightMode: false, theme: theme, increaseContrast: isIncreased))
                #expect(colors.fill == NopeColor.swatch(palette.disabledFill))
                #expect(colors.label == NopeColor.swatch(label))
                #expect(label.contrast(with: palette.disabledFill) >= minimum, "\(theme.identifier)")
            }
        }
    }
}
