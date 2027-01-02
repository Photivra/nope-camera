import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The camera's secondary text in night mode (issue #61). ``NightModeStyle`` keeps only the red
/// channel, so a gray darker than white falls below WCAG 2.2's 4.5:1 on black: the secondary gray
/// measured 2.85:1. Each view is drawn before the multiply, where the full night red is white.
@MainActor
struct NightSecondaryTextTests {
    /// The brightest pixel in the left part of a view, from 0 to 1. The part leaves out the
    /// marker and the number of the meter scale, which are white in both modes.
    ///
    /// - Parameters:
    ///   - view: The view.
    ///   - isNight: Whether night mode is on.
    ///   - width: The width of the part, in points.
    /// - Returns: The brightness.
    private func brightest(_ view: some View, isNight: Bool, width: Int) throws -> Double {
        let renderer = ImageRenderer(
            content: view.environment(\.isNightMode, isNight).environment(\.colorScheme, .dark))
        renderer.scale = 3
        let image = try #require(renderer.cgImage)
        let context = try #require(
            CGContext(
                data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let pixels = try #require(context.makeImage()?.dataProvider?.data as Data?)
        let columns = min(width * 3, image.width)
        let values = pixels.enumerated().filter { $0.offset % image.width < columns }.map(\.element)
        return Double(try #require(values.max())) / 255
    }

    /// The secondary gray under the night multiply is too dark for text; the full red isn't.
    @Test func theSecondaryGrayIsTooDarkUnderTheNightRed() {
        let gray = NopeRGB(clampingRed: 0.69, green: 0, blue: 0).contrast(with: .black)
        #expect(gray < 3, "\(gray)")
        #expect(NopeRGB(hex: 0xFF0000).contrast(with: .black) >= 4.5)
    }

    /// "−3", left of the marker, which stands at the right end: in the text color
    /// in both modes, which keeps 7:1 over the live picture (`OverlayContrastTests`).
    @Test func theMeterScalesTextIsInTheTextColorInBothModes() throws {
        let scale = MeterScale(offset: 3).frame(width: 360)
        #expect(try brightest(scale, isNight: true, width: 180) > 0.97)
        #expect(try brightest(scale, isNight: false, width: 180) > 0.97)
    }

    /// In night mode a fixed value and a control that steps back keep the full red: the secondary gray
    /// is too dark there. Outside it they take the secondary color.
    @Test(arguments: [ManualControlLook.fixed, .automatic, .held])
    func aControlThatStepsBackKeepsTheFullNightRed(look: ManualControlLook) throws {
        let text = ReadoutText(value: "888")
        let cell = ManualControlValue(look: look, label: "ISO", text: text, widest: text)
            .modifier(ManualControlTile(look: look, isOpen: false, isDimmed: true))
            .frame(width: 100)
        #expect(try brightest(cell, isNight: true, width: 100) > 0.97)
        #expect(try brightest(cell, isNight: false, width: 100) < 0.97)
    }

    /// The detail line of a mode card and the end labels of the focus bracket's track are in the text
    /// color in both modes. The title is empty and the track has no marks, so nothing else is white.
    @Test(arguments: [false, true]) func theModeCardsSmallTextIsInTheTextColor(isNight: Bool) throws {
        let lines = ModeCardLines(title: Text(verbatim: ""), detail: Text(verbatim: "WWWW"))
        #expect(try brightest(lines, isNight: isNight, width: 60) > 0.97)
        #expect(try brightest(FocusTrack(positions: []).frame(width: 300), isNight: isNight, width: 60) > 0.97)
    }

    /// The marks on the sound level meter's bars, with no sound: the bar and the peak line, white
    /// in both modes, are then not drawn.
    @Test func theSoundMetersMarksAreDrawnInTheFullNightRed() throws {
        let silent = SoundMeter(levels: SoundLevels(peaks: [-200], isClipping: false))
        #expect(try brightest(SoundMeterView(meter: silent) {}, isNight: true, width: 200) > 0.97)
        #expect(try brightest(SoundMeterView(meter: silent) {}, isNight: false, width: 200) < 0.85, "gray outside night mode")
    }
}
