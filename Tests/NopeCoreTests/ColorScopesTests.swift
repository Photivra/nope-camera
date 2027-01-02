import Foundation
import Testing

@testable import NopeCore

/// The RGB waveform and the vectorscope (issue #417; docs/design/waveform.md): the frame's color,
/// its conversion to red, green and blue, the counts and the text equivalents.
struct ColorScopesTests {
    /// A frame of one brightness whose cells take their color differences from a list, row by row.
    ///
    /// - Parameters:
    ///   - width: The number of columns.
    ///   - colors: The blue and red difference of each cell; a multiple of `width` values.
    ///   - luma: The brightness of every cell.
    ///   - matrix: The standard the values follow.
    static func frame(width: Int, colors: [(cb: UInt8, cr: UInt8)], luma: UInt8 = 128, matrix: YCbCrMatrix = .bt709) -> LumaFrame {
        LumaFrame(
            width: width, height: colors.count / width, luma: [UInt8](repeating: luma, count: colors.count),
            edges: [UInt8](repeating: 0, count: colors.count),
            chroma: ChromaSamples(cb: colors.map(\.cb), cr: colors.map(\.cr), matrix: matrix))
    }

    /// The full-range values a standard gives a color, by its forward equations.
    static func encoded(red: Double, green: Double, blue: Double, matrix: YCbCrMatrix) -> (luma: UInt8, cb: UInt8, cr: UInt8) {
        let brightness = matrix.redWeight * red + matrix.greenWeight * green + matrix.blueWeight * blue
        let cb = (blue - brightness) / (2 * (1 - matrix.blueWeight)) + 128
        let cr = (red - brightness) / (2 * (1 - matrix.redWeight)) + 128
        return (UInt8(brightness.rounded()), UInt8(min(max(cb.rounded(), 0), 255)), UInt8(min(max(cr.rounded(), 0), 255)))
    }

    @Test func theStandardsWeightsAddUpToOne() {
        #expect(YCbCrMatrix.allCases.map(\.redWeight) == [0.299, 0.2126, 0.2627])
        #expect(YCbCrMatrix.allCases.map(\.blueWeight) == [0.114, 0.0722, 0.0593])
        #expect(abs(YCbCrMatrix.bt601.greenWeight - 0.587) < 0.000_001)
        #expect(abs(YCbCrMatrix.bt709.greenWeight - 0.7152) < 0.000_001)
        #expect(abs(YCbCrMatrix.bt2020.greenWeight - 0.678) < 0.000_001)
    }

    @Test(arguments: YCbCrMatrix.allCases)
    func colorsComeBackFromTheirEncoding(matrix: YCbCrMatrix) {
        let colors: [(Double, Double, Double)] = [
            (0, 0, 0), (255, 255, 255), (128, 128, 128), (200, 40, 40), (40, 200, 40), (40, 40, 200), (230, 210, 60), (20, 180, 190),
        ]
        for (red, green, blue) in colors {
            let stored = Self.encoded(red: red, green: green, blue: blue, matrix: matrix)
            let read = ChromaSamples.rgb(luma: stored.luma, cb: stored.cb, cr: stored.cr, matrix: matrix)
            // Rounding to whole values on the way in costs at most two on the way out.
            #expect(abs(Double(read.red) - red) <= 2 && abs(Double(read.green) - green) <= 2 && abs(Double(read.blue) - blue) <= 2)
        }
        // Without color differences, red, green and blue equal the brightness.
        let gray = ChromaSamples.rgb(luma: 77, cb: 128, cr: 128, matrix: matrix)
        #expect(gray.red == 77 && gray.green == 77 && gray.blue == 77)
        // Values outside what red, green and blue can hold stay at the ends.
        let over = ChromaSamples.rgb(luma: 250, cb: 255, cr: 255, matrix: matrix)
        #expect(over.red == 255 && over.blue == 255 && over.green < 250)
        let under = ChromaSamples.rgb(luma: 5, cb: 0, cr: 0, matrix: matrix)
        #expect(under.red == 0 && under.blue == 0 && under.green > 5)
    }

    @Test func aFrameKeepsItsColorWhenTurnedAndMirrored() throws {
        let frame = Self.frame(width: 3, colors: [(0, 10), (1, 11), (2, 12), (3, 13), (4, 14), (5, 15)], matrix: .bt601)
        let turned = try #require(frame.oriented(quarterTurns: 1, mirrored: false).chroma)
        #expect(turned.cb == [3, 0, 4, 1, 5, 2] && turned.cr == [13, 10, 14, 11, 15, 12])
        #expect(turned.matrix == .bt601)
        let mirrored = try #require(frame.oriented(quarterTurns: 0, mirrored: true).chroma)
        #expect(mirrored.cb == [2, 1, 0, 5, 4, 3] && mirrored.cr == [12, 11, 10, 15, 14, 13])
        // A frame without color stays without.
        let plain = LumaFrame(width: 1, height: 1, luma: [0], edges: [0])
        #expect(plain.chroma == nil && plain.oriented(quarterTurns: 1, mirrored: true).chroma == nil)
    }

    @Test func theRGBWaveformHasOneGraphForEachColor() throws {
        // A red column, then a neutral gray column, two rows each.
        let red = Self.encoded(red: 200, green: 40, blue: 40, matrix: .bt709)
        let frame = LumaFrame(
            width: 2, height: 2, luma: [red.luma, 128, red.luma, 128], edges: [0, 0, 0, 0],
            chroma: ChromaSamples(cb: [red.cb, 128, red.cb, 128], cr: [red.cr, 128, red.cr, 128], matrix: .bt709))
        let parade = try #require(RGBParade(frame: frame))
        #expect(parade.channels == [parade.red, parade.green, parade.blue])
        for channel in parade.channels {
            #expect(channel.columnCount == 2 && channel.rowCount == 2)
            // The gray column is at the same level in all three.
            #expect(channel.count(column: 1, level: 32) == 2)
        }
        // The red column: red high, green and blue low and equal.
        let level = { (waveform: Waveform) in (0..<Waveform.levelCount).first { waveform.count(column: 0, level: $0) == 2 } }
        #expect(try #require(level(parade.red)) >= 49)
        #expect(try #require(level(parade.green)) <= 10)
        #expect(level(parade.green) == level(parade.blue))
        // No color sampled: no RGB waveform.
        #expect(RGBParade(frame: LumaFrame(width: 1, height: 1, luma: [0], edges: [0])) == nil)
    }

    @Test func theVectorscopeCountsEachCellAtItsColor() throws {
        let frame = Self.frame(width: 2, colors: [(128, 128), (128, 128), (0, 255), (131, 124)], matrix: .bt2020)
        let scope = try #require(Vectorscope(frame: frame))
        #expect(scope.cellCount == 4 && scope.matrix == .bt2020)
        #expect(scope.counts.count == Vectorscope.binCount * Vectorscope.binCount)
        #expect(scope.count(cb: 32, cr: 32) == 2)
        #expect(scope.count(cb: 0, cr: 63) == 1)
        #expect(scope.count(cb: 32, cr: 31) == 1)
        #expect(scope.counts.map(Int.init).reduce(0, +) == 4)
        #expect(Vectorscope(frame: LumaFrame(width: 1, height: 1, luma: [0], edges: [0])) == nil)
    }

    @Test func stepsHaveTheirPlaces() {
        let middle = Vectorscope.point(cb: 32, cr: 32)
        #expect(abs(middle.cb - 2.0 / 255) < 0.000_001 && middle.cb == middle.cr)
        #expect(middle.saturation == 2)
        let corner = Vectorscope.point(cb: 0, cr: 63)
        #expect(abs(corner.cb + 126.0 / 255) < 0.000_001 && abs(corner.cr - 126.0 / 255) < 0.000_001)
        #expect(corner.saturation == 100, "kept at 100 outside the circle")
        #expect(ScopePoint(cb: 0.25, cr: 0).saturation == 50)
        #expect(ScopePoint(cb: 0, cr: 0).saturation == 0)
    }

    /// The marks, against values worked out by hand from Recommendation BT.709's equations at 75%:
    /// red is Y 0.15945, Cb (0 − 0.15945) / 1.8556, Cr (0.75 − 0.15945) / 1.5748.
    @Test func theMarkedColorsFollowTheStandard() {
        let red = Vectorscope.target(for: .red, matrix: .bt709)
        #expect(abs(red.cb + 0.085_929) < 0.000_01 && abs(red.cr - 0.375) < 0.000_01)
        let blue = Vectorscope.target(for: .blue, matrix: .bt709)
        #expect(abs(blue.cb - 0.375) < 0.000_01 && abs(blue.cr + 0.034_385) < 0.000_01)
        for matrix in YCbCrMatrix.allCases {
            // Each color lies opposite the one made of the other two: red and cyan, and so on.
            for (hue, opposite) in [(ScopeHue.red, ScopeHue.cyan), (.green, .magenta), (.blue, .yellow)] {
                let point = Vectorscope.target(for: hue, matrix: matrix)
                let other = Vectorscope.target(for: opposite, matrix: matrix)
                #expect(abs(point.cb + other.cb) < 0.000_001 && abs(point.cr + other.cr) < 0.000_001)
            }
            // Every mark is inside the circle, and names itself.
            for hue in ScopeHue.allCases {
                let point = Vectorscope.target(for: hue, matrix: matrix)
                #expect(point.saturation > 50 && point.saturation < 100)
                #expect(Vectorscope.nearestHue(to: point, matrix: matrix) == hue)
            }
        }
        // The standards differ: the marks are not in the same place.
        #expect(Vectorscope.target(for: .green, matrix: .bt601) != Vectorscope.target(for: .green, matrix: .bt709))
    }

    @Test func theSummaryNamesTheStrongestColorAndTheHighestSaturation() throws {
        let red = Self.encoded(red: 200, green: 40, blue: 40, matrix: .bt709)
        let blue = Self.encoded(red: 40, green: 40, blue: 200, matrix: .bt709)
        let gray: (cb: UInt8, cr: UInt8) = (128, 128)
        // Ten cells: six gray, three red, one blue.
        let colors = [(cb: UInt8, cr: UInt8)](repeating: gray, count: 6) + [(red.cb, red.cr), (red.cb, red.cr), (red.cb, red.cr), (blue.cb, blue.cr)]
        let summary = try #require(Vectorscope(frame: Self.frame(width: 5, colors: colors))).summary
        #expect(summary.strongestHue == .red)
        #expect(summary.highestSaturation > 60 && summary.highestSaturation <= 100)

        // Equally common colors: the first in the order of the marks.
        let even = try #require(Vectorscope(frame: Self.frame(width: 2, colors: [(blue.cb, blue.cr), (red.cb, red.cr)]))).summary
        #expect(even.strongestHue == .red)
    }

    @Test func aPictureWithLittleColorNamesNone() throws {
        let neutral = try #require(Vectorscope(frame: Self.frame(width: 2, colors: [(128, 128), (130, 126), (127, 129), (128, 128)])))
        #expect(neutral.summary == VectorscopeSummary(strongestHue: nil, highestSaturation: 2))
        // One colored cell in a hundred is under the share that names a color.
        let red = Self.encoded(red: 200, green: 40, blue: 40, matrix: .bt709)
        let colors = [(cb: UInt8, cr: UInt8)](repeating: (128, 128), count: 99) + [(red.cb, red.cr)]
        let speck = try #require(Vectorscope(frame: Self.frame(width: 10, colors: colors))).summary
        #expect(speck.strongestHue == nil && speck.highestSaturation > 60)
        let empty = Vectorscope(cellCount: 0, counts: [UInt16](repeating: 0, count: Vectorscope.binCount * Vectorscope.binCount), matrix: .bt709)
        #expect(empty.summary == VectorscopeSummary(strongestHue: nil, highestSaturation: 0))
    }

    @Test func theAnalysisMeasuresTheColorScopesOnlyWhenAskedAndSampled() {
        let frame = Self.frame(width: 2, colors: [(128, 128), (100, 180), (128, 128), (100, 180)])
        let all = FrameAnalysis(frame: frame, needs: [.rgbParade, .vectorscope])
        #expect(all.rgbParade == RGBParade(frame: frame) && all.rgbParade != nil)
        #expect(all.vectorscope == Vectorscope(frame: frame) && all.vectorscope != nil)
        #expect(all.waveform == nil && all.histogram == nil)
        #expect(all.keeping(.rgbParade)?.vectorscope == nil)
        #expect(all.keeping(.vectorscope)?.rgbParade == nil)
        #expect(all.keeping(.vectorscope)?.vectorscope == all.vectorscope)
        #expect(all.keeping(.histogram) == nil)
        #expect(FrameAnalysis(frame: frame, needs: .histogram).vectorscope == nil)
        // A frame whose color wasn't sampled gives neither.
        let plain = FrameAnalysis(frame: LumaFrame(width: 1, height: 1, luma: [0], edges: [0]), needs: [.rgbParade, .vectorscope])
        #expect(plain.rgbParade == nil && plain.vectorscope == nil)
        // The simulated camera's frame has color, so its scopes show in tests and previews.
        let simulated = SimulatedCaptureBackend.placeholderAnalysis(for: [.rgbParade, .vectorscope])
        #expect(simulated.rgbParade != nil)
        #expect(simulated.vectorscope?.summary.strongestHue != nil)
    }

    @Test func onlyTheColorScopesNeedColor() {
        #expect(LiveAnalysisNeeds.rgbParade.needsColor && LiveAnalysisNeeds.vectorscope.needsColor)
        #expect(LiveAnalysisNeeds([.histogram, .vectorscope]).needsColor)
        #expect(!LiveAnalysisNeeds([.histogram, .waveform, .focusPeaking, .zebras, .falseColor]).needsColor)
        #expect(!LiveAnalysisNeeds([]).needsColor)
    }

    @Test func needsFollowTheWaveformsStyleAndTheVectorscopesSwitch() {
        var options = OverlayOptions()
        options.showsWaveform = true
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: false) == .waveform)
        options.waveformStyle = .rgb
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: false) == .rgbParade)
        options.showsVectorscope = true
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: false) == [.rgbParade, .vectorscope])
        // Both hide with the controls.
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: true).isEmpty)
        options.showsWaveform = false
        #expect(LiveAnalysisNeeds.needed(for: options, isCleanView: false) == .vectorscope)
    }

    @Test @MainActor func theStyleAndTheVectorscopeAreStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.overlays.waveformStyle == .brightness && !settings.overlays.showsVectorscope)
        settings.setWaveformStyle(.rgb)
        settings.setShowsVectorscope(true)
        #expect(settings.overlays.isAnyOn)
        let reloaded = NopeSettings(defaults: scratch.defaults).overlays
        #expect(reloaded.waveformStyle == .rgb && reloaded.showsVectorscope)
        // A style this version doesn't have reads as brightness.
        scratch.defaults.set("yuv", forKey: OverlayOptions.Key.waveformStyle)
        #expect(NopeSettings(defaults: scratch.defaults).overlays.waveformStyle == .brightness)
        #expect(WaveformStyle.allCases.map(\.rawValue) == ["luma", "rgb"])
        #expect(MovableOverlay.vectorscope.rawValue == "scope" && MovableOverlay.waveform.rawValue == "wave")
    }
}
