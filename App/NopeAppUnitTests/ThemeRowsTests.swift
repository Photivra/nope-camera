import NopeCore
import Testing

@testable import NopeUI

/// The Appearance sheet's rows (`App/NopeUI/Logic/ThemeRows.swift`).
struct ThemeRowsTests {
    @Test func everyColorHasOneRowWithItsDarkVersionBesideIt() {
        let rows = ThemeRow.rows(isAccessibilitySize: false)
        #expect(rows.map(\.name) == [.standard, .white, .hotPink, .green, .red, .blue, .orange, .purpleAndYellow, .gray])
        // Every provided theme once, in the provided order; Custom has its own row in the sheet.
        #expect(rows.flatMap(\.themes) == NopeTheme.provided.map(\.identifier))
        for row in rows.dropFirst(2) {
            #expect(row.color == row.name)
            #expect(row.themes.count == 2)
            #expect(row.onlyTheme == nil)
        }
    }

    @Test func standardIsUnderDarkAndWhiteUnderColor() {
        let rows = ThemeRow.rows(isAccessibilitySize: false)
        #expect(rows[0] == ThemeRow(name: .standard, color: nil, dark: .standard))
        #expect(rows[0].onlyTheme == .standard)
        #expect(rows[1] == ThemeRow(name: .white, color: .white, dark: nil))
        #expect(rows[1].onlyTheme == .white)
    }

    @Test func atAccessibilitySizesEachThemeHasItsOwnRowAndName() {
        let rows = ThemeRow.rows(isAccessibilitySize: true)
        #expect(rows.map(\.name) == NopeTheme.provided.map(\.identifier))
        #expect(rows.map(\.onlyTheme) == rows.map(\.name))
    }

    @Test(arguments: NopeTheme.provided)
    func aProvidedThemesNamesAreInItsTextColor(_ theme: NopeTheme) {
        #expect(ThemeRow.nameInk(in: theme.palette) == theme.foreground)
    }

    @Test func namesStayReadableWhenTwoCustomColorsAreAlike() {
        let gray = NopeRGB(hex: 0x808080)
        let palette = NopeTheme.custom(background: gray, foreground: gray).palette
        let ink = ThemeRow.nameInk(in: palette)
        #expect(ink == palette.row.readableInk)
        #expect(ink.contrast(with: palette.row) >= 4.5)
    }
}
