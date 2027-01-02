import Foundation

/// A brightness band of the false-color map (issue #207; docs/design/release-1.1-final.md, 12.3).
///
/// Stability: stable since 1.2.
///
/// The bands are ranges of the live preview's brightness, 0 (black) to 255 (white), as the
/// histogram measures it (``LumaFrame``), so the two clipped bands are exactly the histogram's
/// clipped cells. Brightness outside every band has no band and is drawn in gray.
///
/// Each percentage of the design is turned into a brightness code by rounding half up (95% of
/// 255 is 242.25, so 242; 10% is 25.5, so 26). The classification compares one cell's value with
/// these bounds (``band(forLuma:)``); no table indexed by brightness is built or used.
public enum ExposureBand: String, CaseIterable, Sendable {
    /// 252 to 255: the histogram's clipped highlights (``Histogram/highlightThreshold``).
    case highlightsClipped

    /// 95% (242) to just under clipping (251).
    case nearClipping

    /// 78% (199) to just under 95% (241).
    case bright

    /// 42% (107) to 50% (128): around middle gray.
    case middleGray

    /// Just above clipped shadows (4) to 10% (26).
    case deepShadows

    /// 0 to 3: the histogram's clipped shadows (``Histogram/shadowThreshold``).
    case shadowsClipped

    /// The darkest brightness, 0 to 255, in the band.
    public var lowestLuma: UInt8 {
        switch self {
        case .highlightsClipped: Histogram.highlightThreshold
        case .nearClipping: 242
        case .bright: 199
        case .middleGray: 107
        case .deepShadows: Histogram.shadowThreshold + 1
        case .shadowsClipped: 0
        }
    }

    /// The brightest brightness, 0 to 255, in the band.
    public var highestLuma: UInt8 {
        switch self {
        case .highlightsClipped: 255
        case .nearClipping: Histogram.highlightThreshold - 1
        case .bright: ExposureBand.nearClipping.lowestLuma - 1
        case .middleGray: 128
        case .deepShadows: 26
        case .shadowsClipped: Histogram.shadowThreshold
        }
    }

    /// The band's range in what a live frame holds: the preview's brightness, or the Log signal.
    ///
    /// The Log ranges are the preview's, moved to where the same light is in Apple's log curve
    /// (``AppleLogCurve``; Apple Log and Apple Log 2 share it): a preview code is turned into light
    /// with the sRGB curve (IEC 61966-2-1) and the light into the Log signal, each bound rounded
    /// half up. An 18% gray card, 118 of 255 in sRGB, is 125 in Log, in the middle of
    /// ``middleGray`` both times. The two ends differ:
    ///
    /// - ``nearClipping`` starts one stop below the brightest light the curve holds, because its
    ///   preview range is Log's ordinary bright tones. The stop is this package's choice.
    /// - ``highlightsClipped`` keeps the histogram's threshold, the top of the signal. Whether a
    ///   camera's Log ever reaches it is a device check (docs/TESTING.md, "Live aids in Video on a
    ///   device").
    ///
    /// The camera's own preview isn't an exact sRGB rendering, so an interface calls the Log bands
    /// approximate.
    ///
    /// - Parameter signal: What the frame holds.
    /// - Returns: The darkest and the brightest value in the band, 0 to 255.
    ///
    /// Stability: stable since 1.3.
    public func lumaRange(in signal: HistogramSignal) -> ClosedRange<UInt8> {
        switch (signal, self) {
        case (.preview, _), (.log, .highlightsClipped): lowestLuma...highestLuma
        case (.log, .nearClipping): 233...(Histogram.highlightThreshold - 1)
        case (.log, .bright): 160...173
        case (.log, .middleGray): 119...130
        case (.log, .deepShadows): 41...54
        case (.log, .shadowsClipped): 0...40
        }
    }

    /// The band's place in the legend, brightest first: 0 for ``highlightsClipped`` to 5 for
    /// ``shadowsClipped``, the order of `allCases`.
    var legendPosition: Int {
        switch self {
        case .highlightsClipped: 0
        case .nearClipping: 1
        case .bright: 2
        case .middleGray: 3
        case .deepShadows: 4
        case .shadowsClipped: 5
        }
    }

    /// The band a brightness is in, found by comparing it with the bands' bounds, brightest
    /// first.
    ///
    /// - Parameter luma: One cell's brightness, 0 to 255.
    /// - Returns: The band, or `nil` for brightness outside every band (drawn in gray).
    public static func band(forLuma luma: UInt8) -> ExposureBand? {
        if luma >= ExposureBand.highlightsClipped.lowestLuma { return .highlightsClipped }
        if luma >= ExposureBand.nearClipping.lowestLuma { return .nearClipping }
        if luma >= ExposureBand.bright.lowestLuma { return .bright }
        if luma >= ExposureBand.middleGray.lowestLuma && luma <= ExposureBand.middleGray.highestLuma { return .middleGray }
        if luma <= ExposureBand.shadowsClipped.highestLuma { return .shadowsClipped }
        if luma <= ExposureBand.deepShadows.highestLuma { return .deepShadows }
        return nil
    }

    /// The band a value of a live frame is in, found by comparing it with the bands' ranges for
    /// what the frame holds (``lumaRange(in:)``), brightest first.
    ///
    /// - Parameters:
    ///   - luma: One cell's value, 0 to 255.
    ///   - signal: What the frame holds.
    /// - Returns: The band, or `nil` for a value outside every band (drawn in gray).
    ///
    /// Stability: stable since 1.3.
    public static func band(forLuma luma: UInt8, in signal: HistogramSignal) -> ExposureBand? {
        switch signal {
        case .preview: band(forLuma: luma)
        case .log: allCases.first { $0.lumaRange(in: .log).contains(luma) }
        }
    }
}

/// The brightness at or above which zebra stripes are drawn (issue #207; design 12.2): Clipping,
/// the default, or a share of the preview's full brightness.
///
/// Stability: stable since 1.2.
///
/// The raw values are stored in the settings and in presets; never rename them.
public enum ZebraLevel: String, CaseIterable, Sendable {
    /// The histogram's clipped highlights: 252 of 255 (``Histogram/highlightThreshold``), so the
    /// stripes cover exactly the cells the histogram counts as clipped.
    case clipping

    /// 95% of full brightness: 242.
    case percent95

    /// 90% of full brightness: 230.
    case percent90

    /// 80% of full brightness: 204.
    case percent80

    /// 70% of full brightness: 179.
    case percent70

    /// The darkest brightness, 0 to 255, that is striped.
    public var lowestLuma: UInt8 {
        switch self {
        case .clipping: Histogram.highlightThreshold
        case .percent95: 242
        case .percent90: 230
        case .percent80: 204
        case .percent70: 179
        }
    }

    /// The level as a share of full brightness, such as 0.9, for an interface to format as a
    /// percentage, or `nil` for ``clipping``, which is shown by name.
    public var share: Double? {
        switch self {
        case .clipping: nil
        case .percent95: 0.95
        case .percent90: 0.9
        case .percent80: 0.8
        case .percent70: 0.7
        }
    }

    /// Whether a cell is striped at this level: its brightness is at or above ``lowestLuma``.
    ///
    /// - Parameter luma: One cell's brightness, 0 to 255.
    /// - Returns: `true` when the cell is striped.
    public func includes(_ luma: UInt8) -> Bool {
        luma >= lowestLuma
    }
}

/// The cells of one live frame for zebra stripes (issue #207).
///
/// Stability: stable since 1.2.
///
/// It keeps the frame's brightness, so the stripes follow a change of ``ZebraLevel`` at once,
/// without waiting for the next frame. Privacy rule: like ``LumaFrame``, it stays in memory for
/// one update and is never stored, logged or written to a photo.
public struct ZebraMap: Equatable, Sendable {
    /// The number of columns.
    public let width: Int

    /// The number of rows.
    public let height: Int

    /// The brightness of each cell, 0 to 255, row by row from the top.
    public let luma: [UInt8]

    /// Takes the cells of a frame.
    ///
    /// - Parameter frame: The frame, as the viewfinder shows it.
    public init(frame: LumaFrame) {
        width = frame.width
        height = frame.height
        luma = frame.luma
    }

    /// Whether each cell is striped at a level, row by row from the top.
    ///
    /// - Parameter level: The zebra level.
    /// - Returns: `width` × `height` values.
    public func cells(at level: ZebraLevel) -> [Bool] {
        luma.map { level.includes($0) }
    }

    /// The share of the picture striped at a level, 0 to 1: the value VoiceOver reads.
    ///
    /// - Parameter level: The zebra level.
    /// - Returns: The share; 0 for an empty frame.
    public func share(at level: ZebraLevel) -> Double {
        guard !luma.isEmpty else { return 0 }
        return Double(luma.count { level.includes($0) }) / Double(luma.count)
    }
}

/// The false-color map of one live frame: each cell's brightness and band (issue #207; design
/// 12.3).
///
/// Stability: stable since 1.2.
///
/// Interfaces draw a cell in its band's color, or in gray at its brightness outside the bands.
/// Privacy rule: like ``LumaFrame``, it stays in memory for one update and is never stored,
/// logged or written to a photo.
public struct FalseColorMap: Equatable, Sendable {
    /// The number of columns.
    public let width: Int

    /// The number of rows.
    public let height: Int

    /// The brightness of each cell, 0 to 255, row by row from the top: the gray drawn outside
    /// the bands.
    public let luma: [UInt8]

    /// The band of each cell, or `nil` outside the bands, row by row from the top.
    public let bands: [ExposureBand?]

    /// The share of the picture in each band present, 0 to 1. A band with no cell is left out.
    public let shares: [ExposureBand: Double]

    /// Classifies the cells of a frame, one cell at a time (``ExposureBand/band(forLuma:in:)``).
    ///
    /// - Parameters:
    ///   - frame: The frame, as the viewfinder shows it.
    ///   - signal: What the frame holds: the preview, or the Log signal while the camera records
    ///     Log.
    public init(frame: LumaFrame, signal: HistogramSignal = .preview) {
        width = frame.width
        height = frame.height
        luma = frame.luma
        let bands = frame.luma.map { ExposureBand.band(forLuma: $0, in: signal) }
        self.bands = bands
        // One counter per band, in the legend's order: a dictionary update per cell made the map
        // about three times as slow (measured on a Mac, 160 × 120 cells; docs/POWER.md).
        var counts = [Int](repeating: 0, count: ExposureBand.allCases.count)
        for case let band? in bands { counts[band.legendPosition] += 1 }
        let total = Double(max(bands.count, 1))
        var shares: [ExposureBand: Double] = [:]
        for band in ExposureBand.allCases where counts[band.legendPosition] > 0 {
            shares[band] = Double(counts[band.legendPosition]) / total
        }
        self.shares = shares
    }

    /// The bands present, brightest first, each with its share: the order of the legend and of
    /// its spoken value.
    public var presentBands: [(band: ExposureBand, share: Double)] {
        ExposureBand.allCases.compactMap { band in shares[band].map { (band, $0) } }
    }
}
