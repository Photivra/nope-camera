import CoreGraphics
import NopeCore
import Testing

@testable import NopeUI

/// Where the waveform and the vectorscope draw their marks (issue #417; docs/design/waveform.md).
struct ScopeMarksTests {
    /// A waveform with one column for each list of counts by level.
    static func waveform(rowCount: Int = 8, _ columns: [[Int: Int]]) -> Waveform {
        var counts = [UInt16](repeating: 0, count: columns.count * Waveform.levelCount)
        for (column, levels) in columns.enumerated() {
            for (level, count) in levels { counts[column * Waveform.levelCount + level] = UInt16(count) }
        }
        return Waveform(columnCount: columns.count, rowCount: rowCount, counts: counts)
    }

    @Test func theTraceHasFourStrengths() {
        #expect(ScopeMarks.strengthSteps.count == ScopeMarks.strengthOpacities.count)
        #expect(ScopeMarks.strengthOpacities == ScopeMarks.strengthOpacities.sorted())
        #expect(ScopeMarks.strengthOpacities.allSatisfy { $0 > ScopeMarks.scaleOpacity }, "weaker than no trace")
        #expect(ScopeMarks.strength(ofCount: 0) == nil)
        #expect(ScopeMarks.strength(ofCount: 1) == 0)
        #expect(ScopeMarks.strength(ofCount: 2) == 1)
        #expect(ScopeMarks.strength(ofCount: 3) == 1)
        #expect(ScopeMarks.strength(ofCount: 4) == 2)
        #expect(ScopeMarks.strength(ofCount: 7) == 2)
        #expect(ScopeMarks.strength(ofCount: 8) == 3)
        #expect(ScopeMarks.strength(ofCount: 120) == 3)
        #expect(ScopeMarks.Trace() == ScopeMarks.Trace(byStrength: [[], [], [], []], clipped: []))
    }

    /// A graph 64 points high has one point for each level; two columns share its width.
    @Test func theWaveformsTraceIsOneRectangleForEachLevelWithCells() {
        let top = Waveform.levelCount - 1
        let waveform = Self.waveform([[1: 1, 10: 4], [0: 2, top: 8, 20: 0]])
        let trace = ScopeMarks.trace(of: waveform, in: CGRect(x: 10, y: 0, width: 20, height: 64))
        #expect(trace.byStrength[0] == [CGRect(x: 10, y: 62, width: 10, height: 1)])
        #expect(trace.byStrength[1].isEmpty)
        #expect(trace.byStrength[2] == [CGRect(x: 10, y: 53, width: 10, height: 1)])
        #expect(trace.byStrength[3].isEmpty)
        // The bottom and the top level are the clipped ones, twice as thick, inside the graph.
        #expect(trace.clipped == [CGRect(x: 20, y: 62, width: 10, height: 2), CGRect(x: 20, y: 0, width: 10, height: 2)])
        #expect(ScopeMarks.trace(of: Waveform(columnCount: 0, rowCount: 0, counts: []), in: CGRect(x: 0, y: 0, width: 20, height: 64)) == ScopeMarks.Trace())
    }

    @Test func graphsSideBySideShareTheWidthWithGaps() {
        #expect(ScopeMarks.parts(1, in: CGSize(width: 160, height: 64)) == [CGRect(x: 0, y: 0, width: 160, height: 64)])
        #expect(ScopeMarks.parts(3, in: CGSize(width: 158, height: 64)) == [
            CGRect(x: 0, y: 0, width: 50, height: 64), CGRect(x: 54, y: 0, width: 50, height: 64),
            CGRect(x: 108, y: 0, width: 50, height: 64),
        ])
        #expect(ScopeMarks.parts(0, in: CGSize(width: 160, height: 64)).isEmpty)
        // Narrower than its gaps: no width, never a negative one.
        #expect(ScopeMarks.parts(3, in: CGSize(width: 4, height: 64)).allSatisfy { $0.width == 0 })
    }

    @Test func theScalesLinesRunFromTheBottomToTheTop() {
        #expect(ScopeMarks.scaleLines == [0, 25, 50, 75, 100])
        #expect(ScopeMarks.scaleNumbers == [100, 50, 0])
        #expect(ScopeMarks.y(ofPercent: 0, height: 64) == 64)
        #expect(ScopeMarks.y(ofPercent: 50, height: 64) == 32)
        #expect(ScopeMarks.y(ofPercent: 100, height: 64) == 0)
    }

    @Test func aWholeWaveformsSpanIsItsThirdsLowestAndHighest() {
        let top = Waveform.levelCount - 1
        let waveform = Self.waveform([[top: 1], [0: 1], [top: 1]])
        #expect(ScopeMarks.span(of: waveform) == WaveformSpan(lowest: 0, highest: 100))
        let flat = Self.waveform([[top: 1], [top: 1], [top: 1]])
        #expect(ScopeMarks.span(of: flat) == WaveformSpan(lowest: 100, highest: 100))
        // Too few columns for thirds: no span.
        #expect(ScopeMarks.span(of: Self.waveform([[0: 1]])) == nil)
    }

    @Test func theVectorscopesMiddleIsNoColorAndItsEdgeFullStrength() {
        let size = CGSize(width: 96, height: 96)
        #expect(ScopeMarks.place(of: ScopePoint(cb: 0, cr: 0), in: size) == CGPoint(x: 48, y: 48))
        // Blue difference to the right, red difference up.
        #expect(ScopeMarks.place(of: ScopePoint(cb: Vectorscope.fullSaturation, cr: 0), in: size) == CGPoint(x: 96, y: 48))
        #expect(ScopeMarks.place(of: ScopePoint(cb: 0, cr: Vectorscope.fullSaturation), in: size) == CGPoint(x: 48, y: 0))
        #expect(ScopeMarks.place(of: ScopePoint(cb: -Vectorscope.fullSaturation, cr: -Vectorscope.fullSaturation), in: size) == CGPoint(x: 0, y: 96))
    }

    @Test func theVectorscopesTraceIsOneSquareForEachColorWithCells() throws {
        var counts = [UInt16](repeating: 0, count: Vectorscope.binCount * Vectorscope.binCount)
        counts[32 * Vectorscope.binCount + 32] = 8
        counts[0] = 1
        let scope = Vectorscope(cellCount: 9, counts: counts, matrix: .bt709)
        let size = CGSize(width: 128, height: 128)
        let trace = ScopeMarks.trace(of: scope, in: size)
        #expect(trace.count == ScopeMarks.strengthSteps.count)
        #expect(trace[1].isEmpty && trace[2].isEmpty)
        let strong = try #require(trace[3].first)
        let weak = try #require(trace[0].first)
        #expect(trace[3].count == 1 && trace[0].count == 1)
        #expect(strong.width == 2 && strong.height == 2)
        // The step just past neutral is just right of and above the middle.
        let middle = ScopeMarks.place(of: Vectorscope.point(cb: 32, cr: 32), in: size)
        #expect(abs(strong.midX - middle.x) < 0.001 && abs(strong.midY - middle.y) < 0.001)
        #expect(strong.midX > 64 && strong.midX < 67 && strong.midY < 64 && strong.midY > 61)
        // The lowest blue and red difference is at the bottom left.
        #expect(weak.midX < 2 && weak.midY > 126)
    }

    @Test(arguments: ScopeHue.allCases)
    func aMarkedColorsBoxIsCenteredOnItsTarget(hue: ScopeHue) {
        let size = CGSize(width: 96, height: 96)
        let box = ScopeMarks.target(for: hue, matrix: .bt709, in: size, side: 8)
        let middle = ScopeMarks.place(of: Vectorscope.target(for: hue, matrix: .bt709), in: size)
        #expect(box.width == 8 && box.height == 8)
        #expect(abs(box.midX - middle.x) < 0.001 && abs(box.midY - middle.y) < 0.001)
        #expect(CGRect(origin: .zero, size: size).contains(box), "inside the graph")
    }
}
