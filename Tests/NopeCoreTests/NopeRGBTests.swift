import Foundation
import Testing

@testable import NopeCore

/// The 8-bit sRGB color the settings store for the person's custom colors (issue #138): its
/// makers, its text form, the WCAG formulas, the readable ink and mixing. The themes built on it
/// are the app's, tested in the app's unit tests (decision 209).
struct NopeRGBTests {
    @Test func theMakersAgree() {
        #expect(NopeRGB(hex: 0x40C8E0) == NopeRGB(red: 0x40, green: 0xC8, blue: 0xE0))
        #expect(NopeRGB(hex: 0xFF40C8E0) == NopeRGB(hex: 0x40C8E0), "higher bits are ignored")
        #expect(NopeRGB.black == NopeRGB(red: 0, green: 0, blue: 0))
        #expect(NopeRGB.white == NopeRGB(red: 255, green: 255, blue: 255))
    }

    @Test func pickedColorsAreClampedToSRGB() {
        #expect(NopeRGB(clampingRed: 1.2, green: -0.1, blue: 0.5) == NopeRGB(red: 255, green: 0, blue: 128))
        #expect(NopeRGB(clampingRed: .nan, green: .infinity, blue: -.infinity) == NopeRGB(red: 0, green: 255, blue: 0))
        #expect(NopeRGB(clampingRed: 0x40 / 255, green: 0xC8 / 255, blue: 0xE0 / 255) == NopeRGB(hex: 0x40C8E0))
    }

    @Test func theTextFormAndTheComponents() throws {
        let color = NopeRGB(hex: 0x0A_FF_80)
        #expect(color.description == "#0AFF80")
        #expect(color.components.red == 10.0 / 255)
        #expect(color.components.green == 1)
        #expect(color.components.blue == 128.0 / 255)
        let picked = NopeRGB(clampingRed: color.components.red, green: color.components.green, blue: color.components.blue)
        #expect(picked == color)
        #expect(try JSONDecoder().decode(NopeRGB.self, from: JSONEncoder().encode(color)) == color)
    }

    @Test func theWCAGFormulasFixedPoints() {
        #expect(abs(NopeRGB.white.contrast(with: .black) - 21) < 1e-9)
        #expect(abs(NopeRGB.black.contrast(with: .black) - 1) < 1e-9)
        #expect(abs(NopeRGB(hex: 0xFF0000).relativeLuminance - 0.2126) < 0.0001)
        #expect(abs(NopeRGB(hex: 0x0A0A0A).relativeLuminance - 0.0030) < 0.0001, "below the linear knee")
        #expect(NopeRGB(hex: 0x40C8E0).contrast(with: .black) > 10.5)
        #expect(NopeRGB.black.contrast(with: .white) == NopeRGB.white.contrast(with: .black))
    }

    @Test func readableInkIsBlackOrWhiteWhicheverHasMoreContrast() {
        #expect(NopeRGB.white.readableInk == .black)
        #expect(NopeRGB.black.readableInk == .white)
        #expect(NopeRGB(hex: 0x767676).readableInk == .black)  // 4.62:1 against white's 4.54:1
        #expect(NopeRGB(hex: 0x757575).readableInk == .white)  // 4.60:1 against black's 4.56:1
    }

    @Test func mixingMovesEachComponentAndClampsTheShare() {
        #expect(NopeRGB.black.mixed(toward: .white, by: 0.5) == NopeRGB(hex: 0x808080))
        #expect(NopeRGB.black.mixed(toward: .white, by: 2) == .white)
        #expect(NopeRGB.black.mixed(toward: .white, by: -1) == .black)
        #expect(NopeRGB(hex: 0x102030).mixed(toward: NopeRGB(hex: 0x302010), by: 0.5) == NopeRGB(hex: 0x202020))
    }
}
