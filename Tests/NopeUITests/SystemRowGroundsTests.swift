import SwiftUI
import Testing
import UIKit

@testable import NopeCore
@testable import NopeUI

/// The system's own settings rows (issue #142, option (a)): the colors iOS draws a grouped page
/// and its rows in are the grounds a disabled row's name is worked out on, in each appearance,
/// with and without Increase Contrast, in a page and in a sheet or popover.
@MainActor
struct SystemRowGroundsTests {
    /// A system color resolved for an appearance, contrast setting and level, as 8-bit sRGB.
    static func resolved(
        _ color: UIColor, isDark: Bool, increaseContrast: Bool, level: UIUserInterfaceLevel
    ) -> NopeRGB {
        let traits = UITraitCollection { mutable in
            mutable.userInterfaceStyle = isDark ? .dark : .light
            mutable.accessibilityContrast = increaseContrast ? .high : .normal
            mutable.userInterfaceLevel = level
        }
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        color.resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        func byte(_ value: CGFloat) -> UInt8 { UInt8((min(max(value, 0), 1) * 255).rounded()) }
        return NopeRGB(red: byte(red), green: byte(green), blue: byte(blue))
    }

    /// The system's page and row colors, at the base level (a page) and the elevated one (a
    /// sheet or popover), are among the grounds for that appearance and setting, and a disabled
    /// row's name keeps its floor on each of them. A system release that changes these colors
    /// fails here, before a disabled name falls under its floor.
    @Test(arguments: [false, true], [false, true])
    func theSystemsColorsAreTheGrounds(isDark: Bool, increaseContrast: Bool) {
        let grounds = NopeThemePalette.systemRowGrounds(isDark: isDark, increaseContrast: increaseContrast)
        let name = NopeThemePalette.systemRowDisabledLabel(isDark: isDark, increaseContrast: increaseContrast)
        let floor = increaseContrast ? NopeThemePalette.disabledHighContrastMinimum : NopeThemePalette.disabledMinimum
        for level in [UIUserInterfaceLevel.base, .elevated] {
            for color in [UIColor.systemGroupedBackground, .secondarySystemGroupedBackground] {
                let ground = Self.resolved(color, isDark: isDark, increaseContrast: increaseContrast, level: level)
                #expect(grounds.contains(ground), "\(ground) isn't a ground")
                #expect(name.contrast(with: ground) >= floor)
            }
        }
    }

    /// The rows of ``NopeForm`` and ``NopeList``: the night row in night mode, the theme's row in
    /// a theme, the system's own row color drawn opaque where a screen asks for it in the dark
    /// appearance (Settings over the camera), and otherwise the system's row background.
    @Test func theRowBackground() {
        let themeRow = NopeColor.swatch(NopeTheme.green.palette.row)
        #expect(
            NightModeRowBackground.rowBackground(isNightMode: true, themeRow: themeRow, drawsOpaqueSystemRows: true, isDark: true)
                == NopeColor.nightRowUnderMultiply)
        #expect(
            NightModeRowBackground.rowBackground(isNightMode: false, themeRow: themeRow, drawsOpaqueSystemRows: true, isDark: true)
                == themeRow)
        #expect(
            NightModeRowBackground.rowBackground(isNightMode: false, themeRow: nil, drawsOpaqueSystemRows: true, isDark: true)
                == NopeColor.systemGroupedRow)
        #expect(
            NightModeRowBackground.rowBackground(isNightMode: false, themeRow: nil, drawsOpaqueSystemRows: true, isDark: false)
                == nil)
        #expect(
            NightModeRowBackground.rowBackground(isNightMode: false, themeRow: nil, drawsOpaqueSystemRows: false, isDark: true)
                == nil)
        #expect(!EnvironmentValues().drawsOpaqueSystemRows)
    }

    /// A row's colors, which the rows are drawn again on (``NightModeRowBackground``): each
    /// theme's own row and separator, so a theme chosen with the rows on screen is a change, and
    /// Standard's and night mode's.
    @Test func theRowColorsChangeWithTheTheme() {
        func colors(_ theme: NopeTheme?, isNightMode: Bool = false) -> NightModeRowBackground.RowColors {
            NightModeRowBackground.rowColors(
                isNightMode: isNightMode, themeRow: theme.map { NopeColor.swatch($0.palette.row) },
                themeSeparator: theme.map { NopeColor.swatch($0.palette.separator) }, drawsOpaqueSystemRows: false,
                isDark: true)
        }
        let green = colors(.green), white = colors(.white)
        #expect(green.background == NopeColor.swatch(NopeTheme.green.palette.row))
        #expect(green.separator == NopeColor.swatch(NopeTheme.green.palette.separator))
        #expect(white.background == NopeColor.swatch(NopeTheme.white.palette.row))
        #expect(white.separator == NopeColor.swatch(NopeTheme.white.palette.separator))
        #expect(green != white)
        // Standard keeps the system's row and separator; night mode its night row and the
        // system's separator.
        #expect(colors(nil) == NightModeRowBackground.RowColors())
        #expect(colors(.green, isNightMode: true) == NightModeRowBackground.RowColors(background: NopeColor.nightRowUnderMultiply))
        // Every provided theme's rows differ from every other's.
        let provided = NopeTheme.Identifier.allCases.compactMap(NopeTheme.provided).filter { !$0.isStandard }
        for (index, theme) in provided.enumerated() {
            for other in provided.dropFirst(index + 1) {
                #expect(colors(theme) != colors(other), "\(theme.identifier) and \(other.identifier)")
            }
        }
    }

    /// The rows are drawn for one update with the system's colors only when their colors change
    /// with nothing else, a change of the drawn theme alone (``NightModeRowBackground``): not with
    /// a change of Night Mode, the appearance or the opaque rows, which the list applies itself.
    @Test func theRowsAreRedrawnOnlyForAThemeChangeAlone() {
        typealias Drawing = NightModeRowBackground.RowDrawing
        let green = NightModeRowBackground.RowColors(
            background: NopeColor.swatch(NopeTheme.green.palette.row), separator: NopeColor.swatch(NopeTheme.green.palette.separator))
        let white = NightModeRowBackground.RowColors(
            background: NopeColor.swatch(NopeTheme.white.palette.row), separator: NopeColor.swatch(NopeTheme.white.palette.separator))
        let night = NightModeRowBackground.RowColors(background: NopeColor.nightRowUnderMultiply)
        let underGreen = Drawing(colors: green, isNightMode: false, drawsOpaqueSystemRows: false, colorScheme: .dark)
        func redraws(_ new: Drawing) -> Bool { NightModeRowBackground.needsRedraw(from: underGreen, to: new) }
        // A theme chosen, Standard included.
        #expect(redraws(Drawing(colors: white, isNightMode: false, drawsOpaqueSystemRows: false, colorScheme: .dark)))
        #expect(redraws(Drawing(colors: .init(), isNightMode: false, drawsOpaqueSystemRows: false, colorScheme: .dark)))
        // Nothing changed.
        #expect(!redraws(underGreen))
        // Night Mode, the appearance or the opaque rows changed with the colors.
        #expect(!redraws(Drawing(colors: night, isNightMode: true, drawsOpaqueSystemRows: false, colorScheme: .dark)))
        #expect(!redraws(Drawing(colors: white, isNightMode: false, drawsOpaqueSystemRows: false, colorScheme: .light)))
        #expect(!redraws(Drawing(colors: white, isNightMode: false, drawsOpaqueSystemRows: true, colorScheme: .dark)))
    }

    /// The opaque row and the page under Settings are the system's grouped colors: in a sheet or
    /// popover in the dark appearance `#2C2C2E` on `#1C1C1E`, both among the grounds.
    @Test func theOpaqueRowAndPageAreTheSystems() {
        let row = Self.resolved(
            UIColor(NopeColor.systemGroupedRow), isDark: true, increaseContrast: false, level: .elevated)
        #expect(row == NopeRGB(hex: 0x2C2C2E))
        let page = Self.resolved(
            UIColor(NopeColor.systemGroupedPage), isDark: true, increaseContrast: false, level: .elevated)
        #expect(page == NopeRGB(hex: 0x1C1C1E))
    }
}
