import Foundation
import NopeCore

/// Where the waveform and the vectorscope draw their marks (issue #417; docs/design/waveform.md,
/// section 4): plain geometry, so the views only fill what this works out.
///
/// The scopes are on screen only. Nothing here is written to a photo or a video, stored or
/// logged (AGENTS.md, "Honesty").
enum ScopeMarks {
    /// The fewest cells at each of the trace's four strengths: one cell still shows, and a point
    /// is at full strength from eight cells (docs/design/waveform.md, section 2).
    static let strengthSteps = [1, 2, 4, 8]

    /// How strong the trace is drawn at each step, as an opacity from 0 to 1. The weakest is
    /// still stronger than the scale's lines (``scaleOpacity``).
    static let strengthOpacities: [Double] = [0.45, 0.6, 0.8, 1]

    /// The opacity of the scale's lines and of the vectorscope's circle and cross.
    static let scaleOpacity = 0.3

    /// The levels the waveform's scale draws a line at, in percent.
    static let scaleLines = [0, 25, 50, 75, 100]

    /// The levels the waveform's scale numbers, in percent.
    static let scaleNumbers = [100, 50, 0]

    /// The gap between the RGB waveform's three graphs, in points.
    static let partGap: CGFloat = 4

    /// How many times a level's height the clipped trace is drawn at, so it differs from the
    /// rest by shape as well as by color.
    static let clippedThickness: CGFloat = 2

    /// The marks of one graph: rectangles to fill, by strength, and the clipped ones.
    struct Trace: Equatable {
        /// The rectangles at each strength, weakest first (``ScopeMarks/strengthOpacities``).
        var byStrength: [[CGRect]]

        /// The rectangles at the top and bottom level, drawn in the warning color.
        var clipped: [CGRect]

        /// Creates a trace.
        ///
        /// - Parameters:
        ///   - byStrength: The rectangles at each strength, weakest first.
        ///   - clipped: The rectangles at the top and bottom level.
        init(byStrength: [[CGRect]] = Array(repeating: [], count: ScopeMarks.strengthSteps.count), clipped: [CGRect] = []) {
            self.byStrength = byStrength
            self.clipped = clipped
        }
    }

    /// The strength a number of cells is drawn at.
    ///
    /// - Parameter count: The number of cells at a point.
    /// - Returns: An index into ``strengthOpacities``, or `nil` for no cells.
    static func strength(ofCount count: Int) -> Int? {
        strengthSteps.lastIndex { count >= $0 }
    }

    /// The marks of a waveform drawn in a frame: one rectangle for each level of each column
    /// that has cells. The top and the bottom level are the clipped ones.
    ///
    /// - Parameters:
    ///   - waveform: The waveform.
    ///   - frame: The graph's frame, in points.
    /// - Returns: The marks; none for a waveform with no columns.
    static func trace(of waveform: Waveform, in frame: CGRect) -> Trace {
        var trace = Trace()
        guard waveform.columnCount > 0 else { return trace }
        let width = frame.width / CGFloat(waveform.columnCount)
        let height = frame.height / CGFloat(Waveform.levelCount)
        let top = Waveform.levelCount - 1
        for column in 0..<waveform.columnCount {
            let x = frame.minX + CGFloat(column) * width
            for level in 0...top {
                guard let strength = strength(ofCount: waveform.count(column: column, level: level)) else { continue }
                if level == top {
                    trace.clipped.append(CGRect(x: x, y: frame.minY, width: width, height: height * clippedThickness))
                } else if level == 0 {
                    trace.clipped.append(
                        CGRect(x: x, y: frame.maxY - height * clippedThickness, width: width, height: height * clippedThickness))
                } else {
                    trace.byStrength[strength].append(
                        CGRect(x: x, y: frame.maxY - CGFloat(level + 1) * height, width: width, height: height))
                }
            }
        }
        return trace
    }

    /// The frames of graphs that stand side by side in a size, with ``partGap`` between them.
    ///
    /// - Parameters:
    ///   - count: The number of graphs.
    ///   - size: The size they share, in points.
    /// - Returns: The frames, leading first; none for no graphs.
    static func parts(_ count: Int, in size: CGSize) -> [CGRect] {
        guard count > 0 else { return [] }
        let width = max((size.width - partGap * CGFloat(count - 1)) / CGFloat(count), 0)
        return (0..<count).map { CGRect(x: CGFloat($0) * (width + partGap), y: 0, width: width, height: size.height) }
    }

    /// How far down a graph a level's line is.
    ///
    /// - Parameters:
    ///   - percent: The level, 0 to 100.
    ///   - height: The graph's height, in points.
    /// - Returns: The distance from the graph's top, in points.
    static func y(ofPercent percent: Int, height: CGFloat) -> CGFloat {
        height * CGFloat(100 - percent) / 100
    }

    /// The lowest and highest level of a whole waveform, for the RGB waveform's text equivalent.
    ///
    /// - Parameter waveform: The waveform.
    /// - Returns: The span, or `nil` for a waveform too small to have thirds.
    static func span(of waveform: Waveform) -> WaveformSpan? {
        let thirds = waveform.thirds
        guard let lowest = thirds.map(\.lowest).min(), let highest = thirds.map(\.highest).max() else { return nil }
        return WaveformSpan(lowest: lowest, highest: highest)
    }

    /// Where a color lies in a vectorscope's square: the middle is no color, the blue difference
    /// runs to the right and the red difference up, and the square's edge is
    /// `Vectorscope.fullSaturation`.
    ///
    /// - Parameters:
    ///   - point: The color.
    ///   - size: The graph's size, in points.
    /// - Returns: The place, in points from the graph's top left.
    static func place(of point: ScopePoint, in size: CGSize) -> CGPoint {
        let scale = 1 / (2 * Vectorscope.fullSaturation)
        return CGPoint(x: size.width * (0.5 + point.cb * scale), y: size.height * (0.5 - point.cr * scale))
    }

    /// The marks of a vectorscope drawn in a size: one square for each step of color that has
    /// cells, by strength.
    ///
    /// - Parameters:
    ///   - scope: The vectorscope.
    ///   - size: The graph's size, in points.
    /// - Returns: The squares at each strength, weakest first.
    static func trace(of scope: Vectorscope, in size: CGSize) -> [[CGRect]] {
        var marks = [[CGRect]](repeating: [], count: strengthSteps.count)
        let width = size.width / CGFloat(Vectorscope.binCount)
        let height = size.height / CGFloat(Vectorscope.binCount)
        for cr in 0..<Vectorscope.binCount {
            for cb in 0..<Vectorscope.binCount {
                guard let strength = strength(ofCount: scope.count(cb: cb, cr: cr)) else { continue }
                let middle = place(of: Vectorscope.point(cb: cb, cr: cr), in: size)
                marks[strength].append(CGRect(x: middle.x - width / 2, y: middle.y - height / 2, width: width, height: height))
            }
        }
        return marks
    }

    /// The frame of a marked color's box in a vectorscope.
    ///
    /// - Parameters:
    ///   - hue: The color.
    ///   - matrix: The standard the frame's colors follow.
    ///   - size: The graph's size, in points.
    ///   - side: The box's side, in points.
    /// - Returns: The box, centered where the color lies at `Vectorscope.targetStrength`.
    static func target(for hue: ScopeHue, matrix: YCbCrMatrix, in size: CGSize, side: CGFloat) -> CGRect {
        let middle = place(of: Vectorscope.target(for: hue, matrix: matrix), in: size)
        return CGRect(x: middle.x - side / 2, y: middle.y - side / 2, width: side, height: side)
    }
}
