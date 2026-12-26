import Foundation

/// The lowest and highest brightness level in one part of the live preview, for the waveform's
/// text equivalent (issue #417; docs/design/waveform.md, section 7).
///
/// Stability: stable since 1.3.
public struct WaveformSpan: Equatable, Sendable {
    /// The lowest level found, as a percentage of the signal's range, 0 (black) to 100 (white).
    public let lowest: Int

    /// The highest level found, as a percentage of the signal's range, 0 to 100.
    public let highest: Int

    /// Creates a span.
    ///
    /// - Parameters:
    ///   - lowest: The lowest level, in percent, 0 to 100.
    ///   - highest: The highest level, in percent, 0 to 100.
    public init(lowest: Int, highest: Int) {
        self.lowest = lowest
        self.highest = highest
    }
}

/// The brightness waveform of the live preview (issue #417): for each column of the picture as
/// shown, from its left edge to its right edge, how many of the column's cells are at each
/// brightness level.
///
/// Stability: stable since 1.3.
///
/// A histogram says how much of the picture is at each level; the waveform also keeps where,
/// from left to right. It counts the same grid as the histogram, with the histogram's number of
/// levels, so the two agree by construction: the top level holds exactly the cells the histogram
/// counts as clipped highlights (``Histogram/highlightThreshold``), the bottom level those it
/// counts as clipped shadows (``Histogram/shadowThreshold``), and ``clipping`` equals the
/// histogram's.
///
/// Like the histogram it is measured on the preview, which the device has already processed, not
/// on the RAW, or on the Log signal while the camera records Log (``HistogramSignal``).
/// Interfaces say so next to it.
///
/// Privacy rule (AGENTS.md, "No network, no analytics"): the waveform is on screen only. It is
/// kept in memory until the next one replaces it, and is never stored, logged or written to a
/// photo or video.
public struct Waveform: Equatable, Sendable {
    /// The number of brightness levels: the histogram's bin count, so each level holds the same
    /// brightness values as one histogram bin. With about 120 cells in a column, more levels
    /// spread the cells too thinly to read (docs/design/waveform.md, section 3).
    public static let levelCount = Histogram.binCount

    /// The fewest columns ``thirds`` describes: one for each third.
    static let fewestColumnsForThirds = 3

    /// The number of columns, from the picture's left edge to its right edge as shown.
    public let columnCount: Int

    /// The number of cells measured in each column.
    public let rowCount: Int

    /// The number of cells at each level, column by column from the left, and within a column
    /// level by level from black to white; ``columnCount`` × ``levelCount`` values.
    public let counts: [UInt16]

    /// Creates a waveform.
    ///
    /// - Parameters:
    ///   - columnCount: The number of columns.
    ///   - rowCount: The number of cells measured in each column.
    ///   - counts: The number of cells at each level, column by column and within a column from
    ///     black to white; `columnCount` × ``levelCount`` values.
    public init(columnCount: Int, rowCount: Int, counts: [UInt16]) {
        self.columnCount = columnCount
        self.rowCount = rowCount
        self.counts = counts
    }

    /// Measures the waveform of a frame.
    ///
    /// - Parameter frame: The frame, turned and mirrored as the viewfinder shows it
    ///   (``LumaFrame/oriented(quarterTurns:mirrored:)``).
    public init(frame: LumaFrame) {
        self.init(values: frame.luma, width: frame.width, height: frame.height)
    }

    /// Measures the waveform of a grid of values: brightness, or one of red, green and blue
    /// (``RGBParade``).
    ///
    /// - Parameters:
    ///   - values: The value of each cell, 0 to 255, row by row from the top; `width` × `height`
    ///     values.
    ///   - width: The number of columns.
    ///   - height: The number of rows.
    init(values: [UInt8], width: Int, height: Int) {
        var counts = [Int](repeating: 0, count: width * Self.levelCount)
        for row in 0..<height {
            for column in 0..<width {
                let level = Int(values[row * width + column]) * Self.levelCount / 256
                counts[column * Self.levelCount + level] += 1
            }
        }
        self.init(columnCount: width, rowCount: height, counts: counts.map { UInt16(clamping: $0) })
    }

    /// The number of cells of a column at a level.
    ///
    /// - Parameters:
    ///   - column: The column, 0 (the picture's left edge) to ``columnCount`` − 1.
    ///   - level: The level, 0 (black) to ``levelCount`` − 1 (white).
    /// - Returns: The number of cells, 0 to ``rowCount``.
    public func count(column: Int, level: Int) -> Int {
        Int(counts[column * Self.levelCount + level])
    }

    /// A level as a percentage of the signal's range: 0 for the bottom level, 100 for the top.
    ///
    /// - Parameter level: The level, 0 to ``levelCount`` − 1.
    /// - Returns: The percentage, rounded to a whole number.
    public static func percent(ofLevel level: Int) -> Int {
        let top = levelCount - 1
        return (level * 100 + top / 2) / top
    }

    /// Which ends are clipped, by the histogram's rule: more than ``Histogram/clippedShare`` of
    /// the picture at the top level or at the bottom level.
    public var clipping: ClippingState {
        let total = Double(max(columnCount * rowCount, 1))
        var highlights = 0
        var shadows = 0
        for column in 0..<columnCount {
            highlights += count(column: column, level: Self.levelCount - 1)
            shadows += count(column: column, level: 0)
        }
        return ClippingState(
            highlights: Double(highlights) / total > Histogram.clippedShare,
            shadows: Double(shadows) / total > Histogram.clippedShare)
    }

    /// The lowest and highest level in the left, middle and right third of the picture, in that
    /// order: the waveform's text equivalent, which VoiceOver reads.
    ///
    /// Empty for a waveform with fewer than three columns or with no cells.
    public var thirds: [WaveformSpan] {
        guard columnCount >= Self.fewestColumnsForThirds, rowCount > 0 else { return [] }
        return (0..<Self.fewestColumnsForThirds).map { third in
            let columns = (third * columnCount / Self.fewestColumnsForThirds)..<((third + 1) * columnCount / Self.fewestColumnsForThirds)
            let levels = (0..<Self.levelCount).filter { level in columns.contains { count(column: $0, level: level) > 0 } }
            // A measured third always has cells; one made by hand with none reads as 0 to 0.
            return WaveformSpan(
                lowest: Self.percent(ofLevel: levels.first ?? 0), highest: Self.percent(ofLevel: levels.last ?? 0))
        }
    }
}
