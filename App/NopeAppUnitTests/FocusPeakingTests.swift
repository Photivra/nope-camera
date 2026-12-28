import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Focus peaking's color and strength: their words, and the color and the cells drawn. Which edges a
/// strength marks is the package's (`FocusPeakingStrengthTests`).
@MainActor
struct FocusPeakingTests {
    // MARK: - The words

    @Test func everyChoiceHasItsName() {
        #expect(FocusPeakingColor.allCases.map(FocusPeakingText.name(of:)) == ["Magenta", "Red", "Green", "Blue", "White"])
        #expect(FocusPeakingStrength.allCases.map(FocusPeakingText.name(of:)) == ["Low", "Medium", "High"])
        #expect(String(localized: FocusPeakingText.colorTitle) == "Peaking Color")
        #expect(String(localized: FocusPeakingText.strengthTitle) == "Peaking Strength")
        #expect(FocusPeakingText.strengthNote == "Low marks only the sharpest edges. High marks more.")
    }

    @Test func onlyNightModeHasANoteAboutTheColor() {
        #expect(FocusPeakingText.colorNote(isNightMode: true) == "In Night Mode, the marks are always red.")
        #expect(FocusPeakingText.colorNote(isNightMode: false) == nil)
    }

    // MARK: - What is drawn

    /// Night Mode keeps only the red of what is drawn, so every choice is drawn in a color with full
    /// red there.
    @Test(arguments: FocusPeakingColor.allCases)
    func nightModeDrawsAColorWithFullRed(color: FocusPeakingColor) {
        #expect(FocusPeakingText.drawn(color, isNightMode: false) == color)
        let night = NopeColor.peaking(FocusPeakingText.drawn(color, isNightMode: true)).resolve(in: EnvironmentValues())
        #expect(night.red == 1)
    }

    @Test func theShapeHasTheCellsOfItsStrength() {
        // One edge in each row of cells, from sharp to soft: Low marks one, Medium two, High three.
        var edges = [UInt8](repeating: 0, count: 100)
        (edges[0], edges[10], edges[20]) = (100, 50, 25)
        let map = FocusPeakingMap(frame: LumaFrame(width: 10, height: 10, luma: [UInt8](repeating: 0, count: 100), edges: edges))
        let area = CGRect(x: 5, y: 5, width: 100, height: 100)
        for (strength, rows) in [(FocusPeakingStrength.low, 1), (.medium, 2), (.high, 3)] {
            let drawn = PeakingShape(map: map, strength: strength).path(in: area).boundingRect
            #expect(drawn == CGRect(x: 5, y: 5, width: 10, height: 10 * CGFloat(rows)), "\(strength)")
        }
        let none = FocusPeakingMap(width: 0, height: 0, cells: [])
        #expect(PeakingShape(map: none, strength: .high).path(in: area).isEmpty)
    }

    /// The red, green and blue of a marked cell over black.
    private func pixel(_ color: FocusPeakingColor, isNightMode: Bool) throws -> [UInt8] {
        let map = FocusPeakingMap(width: 1, height: 1, cells: [true])
        let view = FocusPeakingOverlay(map: map, color: color, strength: .medium)
            .environment(\.isNightMode, isNightMode).frame(width: 4, height: 4).background(NopeColor.viewfinderPlaceholder)
        let image = try #require(ImageRenderer(content: view).cgImage)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 16, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 4, height: 4))
        let pixels = try #require(context.makeImage()?.dataProvider?.data as Data?)
        return Array(pixels.prefix(3))
    }

    @Test func aMarkIsDrawnInTheChosenColorExceptInNightMode() throws {
        let green = try pixel(.green, isNightMode: false)
        #expect(green[1] > 150 && green[0] < 60 && green[2] < 60, "\(green)")
        let blue = try pixel(.blue, isNightMode: false)
        #expect(blue[2] > 150 && blue[0] < 60, "\(blue)")
        #expect(try pixel(.green, isNightMode: true) == pixel(.magenta, isNightMode: false))
    }
}
