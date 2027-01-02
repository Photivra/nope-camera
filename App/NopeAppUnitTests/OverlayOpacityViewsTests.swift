import Foundation
import SwiftUI
import Testing

@testable import NopeCore
@testable import NopeUI

/// Overlay Opacity as the app draws it (issue #446): the scales of the backgrounds, the tiles, the
/// marks and the text's thin edge, the words of its page, and its place in Settings.
struct OverlayOpacityViewsTests {
    @Test func whatLiesUnderAndOverThePanelFadesBelowTheDefault() {
        #expect(NopeMaterial.strength(at: 1) == 1)
        #expect(NopeMaterial.strength(at: 0.9) == 1)
        #expect(abs(NopeMaterial.strength(at: 0.45) - 0.5) < 1e-9)
        #expect(NopeMaterial.tileFillOpacity(at: 0.9) == NopeMaterial.tileFillOpacity)
        #expect(abs(NopeMaterial.tileFillOpacity(at: 0.45) - 0.15) < 1e-9)
        #expect(NopeMaterial.tileOverlay(isSolid: false, opacity: 0.45) == NopeMaterial.tileGray.opacity(0.3 * 0.5))
    }

    /// No theme's text gets the edge at the default, and none ever gets it on a solid background.
    @Test(arguments: NopeTheme.Identifier.allCases)
    func theEdgeStartsBelowTheThemesPassingValue(theme: NopeTheme.Identifier) {
        let passing = NopeMaterial.passingDimming(for: theme)
        #expect(!NopeMaterial.showsEdge(opacity: NopeMaterial.defaultOverlayOpacity, isSolid: false, for: theme))
        #expect(!NopeMaterial.showsEdge(opacity: passing, isSolid: false, for: theme))
        #expect(NopeMaterial.showsEdge(opacity: passing - 0.01, isSolid: false, for: theme))
        #expect(!NopeMaterial.showsEdge(opacity: 0.1, isSolid: true, for: theme))
    }

    @Test func theEnvironmentStartsAtTheDefault() {
        #expect(EnvironmentValues().overlayOpacity == NopeMaterial.defaultOverlayOpacity)
        #expect(!EnvironmentValues().controlsLieOnPicture)
    }

    @Test(arguments: PictureMark.allCases)
    func aMarkIsAtItsPassingStrengthAtTheDefault(mark: PictureMark) {
        func strength(_ opacity: Double, isSolid: Bool = false) -> Double {
            NopeMaterial.markStrength(passing: mark.passingStrength, opacity: opacity, isSolid: isSolid)
        }
        #expect(abs(strength(0.9) - mark.passingStrength) < 1e-9)
        #expect(abs(strength(1) - 1) < 1e-9)
        #expect(abs(strength(0.95) - (1 + mark.passingStrength) / 2) < 1e-9)
        #expect(abs(strength(0.45) - mark.passingStrength / 2) < 1e-9)
        #expect(strength(0.1, isSolid: true) == 1)
    }

    @Test func thePageSaysTheValueAsAPercentage() {
        let english = Locale(identifier: "en_US")
        #expect(OverlayOpacityText.percent(OverlayOpacity(percent: 90), locale: english) == "90%")
        #expect(OverlayOpacityText.percent(.solid, locale: english) == "100%")
        // The slider's steps reach both ends and the default.
        let range = OverlayOpacity.percentRange
        #expect((range.upperBound - range.lowerBound).isMultiple(of: OverlayOpacitySettingsView.step))
        #expect((90 - range.lowerBound).isMultiple(of: OverlayOpacitySettingsView.step))
    }

    @Test func searchFindsThePage() {
        let id = SettingsID.overlayOpacity
        #expect(id.opensPage == .overlayOpacity)
        #expect(id.group == .screen)
        #expect(id.page == nil)
        for word in ["overlay opacity", "transparency", "see-through"] {
            #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(id), "\(word)")
        }
    }
}

/// Each mark's lowest passing strength, by calculation (issue #446).
struct PictureMarkTests {
    /// The least contrast of a mark over every gray: the best of the line against its edge, the
    /// line against the picture and the edge against the picture.
    ///
    /// - Parameters:
    ///   - line: The line's color.
    ///   - lineOpacity: The line's opacity at full strength.
    ///   - edgeOpacity: The black edge's opacity at full strength.
    ///   - strength: The mark's strength.
    static func leastContrast(line: NopeRGB, lineOpacity: Double, edgeOpacity: Double, strength: Double) -> Double {
        (0...255).map { gray in
            let scene = NopeRGB(hex: UInt32(gray) * 0x010101)
            let edge = scene.mixed(toward: .black, by: edgeOpacity * strength)
            let drawn = edge.mixed(toward: line, by: lineOpacity * strength)
            return max(drawn.contrast(with: edge), drawn.contrast(with: scene), edge.contrast(with: scene))
        }.min() ?? 0
    }

    /// Each value keeps 3:1 (WCAG 2.2, 1.4.11), and one hundredth less doesn't. The opacities are
    /// the ones `GridOverlay`, `LevelOverlay` (tilted, drawn at 80%), `FocusSquareLayer` and
    /// `FrameGuideOverlay` draw.
    @Test func eachValueIsTheLowestThatPasses() {
        let marks: [(PictureMark, NopeRGB, Double, Double)] = [
            (.grid, .white, 0.9, 0.6), (.level, .white, 0.8, 0.48), (.focusSquare, .white, 1, 0.7),
            (.frameGuide, NopeRGB(hex: 0x808080), 1, 0.6),
        ]
        for (mark, line, lineOpacity, edgeOpacity) in marks {
            func least(_ strength: Double) -> Double {
                Self.leastContrast(line: line, lineOpacity: lineOpacity, edgeOpacity: edgeOpacity, strength: strength)
            }
            #expect(least(mark.passingStrength) >= 3, "\(mark)")
            #expect(least(mark.passingStrength - 0.01) < 3, "\(mark)")
        }
        #expect(PictureMark.focusPeaking.passingStrength == 1)
    }
}
