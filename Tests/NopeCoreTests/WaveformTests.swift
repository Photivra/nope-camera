import Foundation
import Testing

@testable import NopeCore

/// The waveform (issue #417; docs/design/waveform.md): its counts, its agreement with the
/// histogram, and its text equivalent.
struct WaveformTests {
    /// A frame of columns, each one brightness from top to bottom.
    ///
    /// - Parameters:
    ///   - columns: The brightness of each column, from the left.
    ///   - height: The number of rows.
    static func frame(columns: [UInt8], height: Int = 4) -> LumaFrame {
        let luma = (0..<height).flatMap { _ in columns }
        return LumaFrame(width: columns.count, height: height, luma: luma, edges: [UInt8](repeating: 0, count: luma.count))
    }

    @Test func eachColumnCountsItsCellsByLevel() {
        // Two rows: the first column is black then white, the second mid gray twice, the third 3 then 4.
        let frame = LumaFrame(width: 3, height: 2, luma: [0, 128, 3, 255, 129, 4], edges: [UInt8](repeating: 0, count: 6))
        let waveform = Waveform(frame: frame)
        #expect(waveform.columnCount == 3 && waveform.rowCount == 2)
        #expect(waveform.counts.count == 3 * Waveform.levelCount)
        #expect(Waveform.levelCount == Histogram.binCount)
        #expect(waveform.count(column: 0, level: 0) == 1)
        #expect(waveform.count(column: 0, level: 63) == 1)
        #expect(waveform.count(column: 1, level: 32) == 2)
        #expect(waveform.count(column: 2, level: 0) == 1)
        #expect(waveform.count(column: 2, level: 1) == 1)
        // Every column holds every one of its cells once.
        for column in 0..<3 {
            #expect((0..<Waveform.levelCount).map { waveform.count(column: column, level: $0) }.reduce(0, +) == 2)
        }
    }

    @Test func theColumnsAddUpToTheHistogram() {
        let frame = SimulatedCaptureBackend.placeholderFrame
        let waveform = Waveform(frame: frame)
        let histogram = Histogram(luma: frame.luma)
        let cells = Double(frame.luma.count)
        for level in 0..<Waveform.levelCount {
            let count = (0..<waveform.columnCount).map { waveform.count(column: $0, level: level) }.reduce(0, +)
            #expect(abs(Double(count) / cells - histogram.bins[level]) < 0.000_001)
        }
        #expect(waveform.clipping == histogram.clipping)
        #expect(waveform.clipping == ClippingState(highlights: true, shadows: true))
    }

    /// The top and bottom levels hold exactly the values the histogram counts as clipped.
    @Test func theEndLevelsAreTheHistogramsClippingThresholds() {
        let top = Waveform(frame: Self.frame(columns: [Histogram.highlightThreshold, Histogram.highlightThreshold - 1, 255]))
        #expect(top.count(column: 0, level: Waveform.levelCount - 1) == 4)
        #expect(top.count(column: 1, level: Waveform.levelCount - 1) == 0)
        #expect(top.count(column: 2, level: Waveform.levelCount - 1) == 4)
        let bottom = Waveform(frame: Self.frame(columns: [Histogram.shadowThreshold, Histogram.shadowThreshold + 1, 0]))
        #expect(bottom.count(column: 0, level: 0) == 4)
        #expect(bottom.count(column: 1, level: 0) == 0)
        #expect(bottom.count(column: 2, level: 0) == 4)
    }

    @Test func clippingFollowsTheHistogramsShare() {
        // One clipped cell of 200 is under 1%; three are over.
        let few = LumaFrame(
            width: 200, height: 1, luma: [255, 0] + [UInt8](repeating: 128, count: 198), edges: [UInt8](repeating: 0, count: 200))
        #expect(Waveform(frame: few).clipping == ClippingState(highlights: false, shadows: false))
        let more = LumaFrame(
            width: 200, height: 1, luma: [255, 255, 255] + [UInt8](repeating: 128, count: 197),
            edges: [UInt8](repeating: 0, count: 200))
        #expect(Waveform(frame: more).clipping == ClippingState(highlights: true, shadows: false))
        let empty = Waveform(frame: LumaFrame(width: 0, height: 0, luma: [], edges: []))
        #expect(empty.counts.isEmpty)
        #expect(empty.clipping == ClippingState(highlights: false, shadows: false))
    }

    @Test func levelsReadAsPercent() {
        #expect(Waveform.percent(ofLevel: 0) == 0)
        #expect(Waveform.percent(ofLevel: Waveform.levelCount - 1) == 100)
        #expect(Waveform.percent(ofLevel: 32) == 51)
        #expect(Waveform.percent(ofLevel: 31) == 49)
        #expect((0..<Waveform.levelCount).map(Waveform.percent(ofLevel:)) == (0..<Waveform.levelCount).map(Waveform.percent(ofLevel:)).sorted())
    }

    @Test func theThirdsGiveTheLowestAndHighestLevelFromLeftToRight() {
        // Six columns: dark, darker; mid, mid; bright, white.
        let waveform = Waveform(frame: Self.frame(columns: [40, 0, 128, 132, 200, 255]))
        #expect(
            waveform.thirds == [
                WaveformSpan(lowest: 0, highest: 16), WaveformSpan(lowest: 51, highest: 52), WaveformSpan(lowest: 79, highest: 100),
            ])
        // Seven columns: two, two and three.
        let uneven = Waveform(frame: Self.frame(columns: [0, 0, 128, 128, 128, 128, 255]))
        #expect(uneven.thirds.map(\.highest) == [0, 51, 100])
        #expect(uneven.thirds.map(\.lowest) == [0, 51, 51])
    }

    @Test func aWaveformTooSmallForThirdsHasNone() {
        #expect(Waveform(frame: Self.frame(columns: [0, 255])).thirds.isEmpty)
        #expect(Waveform(frame: LumaFrame(width: 3, height: 0, luma: [], edges: [])).thirds.isEmpty)
        // Made by hand with no cells counted: it reads as 0 to 0.
        let blank = Waveform(columnCount: 3, rowCount: 1, counts: [UInt16](repeating: 0, count: 3 * Waveform.levelCount))
        #expect(blank.thirds == [WaveformSpan](repeating: WaveformSpan(lowest: 0, highest: 0), count: 3))
    }

    /// The waveform follows the picture as shown: a mirrored frame mirrors it.
    @Test func itFollowsTheFrameAsShown() {
        let frame = Self.frame(columns: [0, 128, 255])
        let mirrored = Waveform(frame: frame.oriented(quarterTurns: 0, mirrored: true))
        #expect(mirrored.count(column: 0, level: 63) == 4)
        #expect(mirrored.count(column: 2, level: 0) == 4)
        let turned = Waveform(frame: frame.oriented(quarterTurns: 1, mirrored: false))
        #expect(turned.columnCount == 4 && turned.rowCount == 3)
    }
}
