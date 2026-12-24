import NopeCore
import SwiftUI
import Testing
import UIKit

@testable import NopeUI

/// The background of a row whose swipe buttons are uncovered (``SwipedRowBackground``).
@MainActor
struct SwipedRowBackgroundTests {
    @Test func onlyAnOpenRowIsRoundBesideItsButtons() {
        #expect(SwipedRowBackground.trailingRadius(isOpen: true) == SwipedRowBackground.radius)
        #expect(SwipedRowBackground.trailingRadius(isOpen: false) == 0)
    }

    @Test func anOpenRowTakesAnotherColorOutsideNightMode() {
        let themeRow = NopeColor.nightInk
        #expect(SwipedRowBackground.color(isOpen: true, isNightMode: false, themeRow: nil) == NopeColor.systemSwipedRow)
        #expect(SwipedRowBackground.color(isOpen: false, isNightMode: false, themeRow: nil) == NopeColor.systemGroupedRow)
        #expect(SwipedRowBackground.color(isOpen: true, isNightMode: false, themeRow: themeRow) == NopeColor.controlFill)
        #expect(SwipedRowBackground.color(isOpen: false, isNightMode: false, themeRow: themeRow) == themeRow)
    }

    @Test func anOpenRowInNightModeIsOutlinedInstead() {
        for isOpen in [false, true] {
            #expect(
                SwipedRowBackground.color(isOpen: isOpen, isNightMode: true, themeRow: nil)
                    == NopeColor.nightRowUnderMultiply)
            #expect(SwipedRowBackground.outlineOpacity(isOpen: isOpen, isNightMode: true) == (isOpen ? 1 : 0))
            #expect(SwipedRowBackground.outlineOpacity(isOpen: isOpen, isNightMode: false) == 0)
        }
    }

    /// With Standard an open row differs from the rows around it on a page and in a sheet, in both
    /// appearances and with Increase Contrast. In a dark sheet both were `#2C2C2E`.
    @Test(arguments: [UIUserInterfaceStyle.light, .dark], [UIUserInterfaceLevel.base, .elevated])
    func anOpenRowStandsApartWithStandard(style: UIUserInterfaceStyle, level: UIUserInterfaceLevel) throws {
        for contrast in [UIAccessibilityContrast.normal, .high] {
            let traits = UITraitCollection {
                $0.userInterfaceStyle = style
                $0.userInterfaceLevel = level
                $0.accessibilityContrast = contrast
            }
            let open = try Self.rgb(NopeColor.systemSwipedRow, traits)
            let atRest = try Self.rgb(NopeColor.systemGroupedRow, traits)
            #expect(open.contrast(with: atRest) >= Self.visibleStep, "\(open) on \(atRest)")
        }
    }

    /// The same in every other provided theme, whose text keeps 4.5:1 on the open row.
    @Test func anOpenRowStandsApartInEveryTheme() {
        for theme in NopeTheme.provided where !theme.isStandard {
            let palette = theme.palette
            #expect(palette.controlFill.contrast(with: palette.row) >= Self.visibleStep, "\(theme.identifier)")
            #expect(palette.labelSecondary.contrast(with: palette.controlFill) >= 4.5, "\(theme.identifier)")
        }
    }

    /// The least step between an open row and the others, just under Purple's 1.13:1; the
    /// palette's own least step is 1.12:1 (`NopeThemePalette.minimumStep`).
    static let visibleStep = NopeThemePalette.minimumStep

    /// A color's 8-bit sRGB value under a set of traits.
    static func rgb(_ color: Color, _ traits: UITraitCollection) throws -> NopeRGB {
        var (red, green, blue, alpha) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        try #require(UIColor(color).resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        return NopeRGB(clampingRed: Double(red), green: Double(green), blue: Double(blue))
    }

    @Test func theBackgroundAndARowWithButtonsDraw() {
        for isOpen in [false, true] {
            let background = SwipedRowBackground(isOpen: isOpen).frame(width: 100, height: 52)
            #expect(ImageRenderer(content: background).uiImage != nil)
        }
        let row = Text(verbatim: "Astro").modifier(NopeSwipeActions {
            NopeSwipeButton(Text(verbatim: "Delete"), systemImage: "trash", role: .destructive) {}
        })
        #expect(ImageRenderer(content: row).uiImage != nil)
    }
}
