import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The waveform's and the vectorscope's words, and what the waveform shows (issue #417;
/// docs/design/waveform.md, section 7).
@MainActor
struct ScopeTextTests {
    @Test func theWaveformShowsTheStyleThatIsMeasured() {
        let frame = SimulatedCaptureBackend.placeholderFrame
        let all = FrameAnalysis(frame: frame, needs: [.waveform, .rgbParade])
        let waveform = Waveform(frame: frame)
        #expect(WaveformView.Content(needs: .waveform, analysis: all) == .brightness(waveform))
        #expect(WaveformView.Content(needs: .rgbParade, analysis: all) == all.rgbParade.map { WaveformView.Content.rgb($0) })
        #expect(all.rgbParade != nil)
        // Off, not measured yet, or color that can't be read: nothing to show.
        #expect(WaveformView.Content(needs: .histogram, analysis: all) == nil)
        #expect(WaveformView.Content(needs: .waveform, analysis: nil) == nil)
        #expect(WaveformView.Content(needs: .rgbParade, analysis: FrameAnalysis(frame: frame, needs: .waveform)) == nil)
        #expect(WaveformView.Content(needs: .waveform, analysis: FrameAnalysis(frame: frame, needs: .histogram)) == nil)
    }

    @Test func theBrightnessWaveformReadsItsThirdsAndItsClipping() {
        let thirds = [WaveformSpan(lowest: 4, highest: 52), WaveformSpan(lowest: 10, highest: 100), WaveformSpan(lowest: 31, highest: 100)]
        #expect(ScopeText.levels(ofThirds: thirds) == "Left: 4 to 52 percent. Middle: 10 to 100 percent. Right: 31 to 100 percent.")
        #expect(ScopeText.levels(ofThirds: []) == nil)
        #expect(ScopeText.clipping(ClippingState(highlights: true, shadows: true)) == "Highlights and shadows clipped")
        #expect(ScopeText.clipping(ClippingState(highlights: true, shadows: false)) == "Highlights clipped")
        #expect(ScopeText.clipping(ClippingState(highlights: false, shadows: true)) == "Shadows clipped")
        #expect(ScopeText.clipping(ClippingState(highlights: false, shadows: false)) == "No clipping")

        let top = Waveform.levelCount - 1
        let bright = ScopeMarksTests.waveform(rowCount: 1, [[top: 1], [top: 1], [top: 1]])
        #expect(ScopeText.value(of: .brightness(bright)) == "Left: 100 to 100 percent. Middle: 100 to 100 percent. Right: 100 to 100 percent. Highlights clipped")
        // Too small for thirds: only the clipping.
        #expect(ScopeText.value(of: .brightness(ScopeMarksTests.waveform(rowCount: 1, [[10: 1]]))) == "No clipping")
    }

    @Test func theRGBWaveformReadsEachColorsLevels() {
        let spans = [WaveformSpan(lowest: 4, highest: 100), WaveformSpan(lowest: 3, highest: 92), WaveformSpan(lowest: 0, highest: 71)]
        #expect(ScopeText.levels(ofChannels: spans) == "Red: 4 to 100 percent. Green: 3 to 92 percent. Blue: 0 to 71 percent.")
        #expect(ScopeText.levels(ofChannels: [spans[0], nil, spans[2]]) == nil)
        #expect(ScopeText.levels(ofChannels: [spans[0]]) == nil)
        #expect(ScopeText.channelLetters == ["R", "G", "B"])

        let top = Waveform.levelCount - 1
        let red = ScopeMarksTests.waveform(rowCount: 1, [[top: 1], [top: 1], [top: 1]])
        let dark = ScopeMarksTests.waveform(rowCount: 1, [[0: 1], [0: 1], [0: 1]])
        #expect(ScopeText.value(of: .rgb(RGBParade(red: red, green: dark, blue: dark))) == "Red: 100 to 100 percent. Green: 0 to 0 percent. Blue: 0 to 0 percent.")
        let small = ScopeMarksTests.waveform(rowCount: 1, [[0: 1]])
        #expect(ScopeText.value(of: .rgb(RGBParade(red: small, green: small, blue: small))) == "")
    }

    @Test func theVectorscopeReadsItsMostCommonColorAndItsStrongest() {
        #expect(ScopeText.value(of: VectorscopeSummary(strongestHue: .red, highestSaturation: 62)) == "Mostly red. Strongest color: 62 percent.")
        #expect(ScopeText.value(of: VectorscopeSummary(strongestHue: nil, highestSaturation: 8)) == "Little color. Strongest color: 8 percent.")
        let sentences = ScopeHue.allCases.map { ScopeText.mostly($0) }
        #expect(sentences == ["Mostly red.", "Mostly yellow.", "Mostly green.", "Mostly cyan.", "Mostly blue.", "Mostly magenta."])
        #expect(ScopeHue.allCases.map { ScopeText.letter(of: $0) } == ["R", "Yl", "G", "Cy", "B", "Mg"])
    }

    @Test func theNamesAreTheSwitchesNames() {
        #expect(String(localized: ScopeText.waveform) == "Waveform")
        #expect(String(localized: ScopeText.waveformStyle) == "Waveform Style")
        #expect(String(localized: ScopeText.vectorscope) == "Vectorscope")
        #expect(String(localized: ScopeText.highlightsClipped) == "Highlights clipped")
        #expect(String(localized: ScopeText.shadowsClipped) == "Shadows clipped")
        #expect(WaveformStyle.allCases.count == 2)
    }
}
