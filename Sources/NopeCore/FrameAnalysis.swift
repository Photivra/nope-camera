import Foundation

/// A small grid sampled from one live preview frame: its brightness and its local sharpness.
///
/// Stability: stable since 1.2.
///
/// The capture adapter samples it from a reduced, preview-sized video frame at a low rate,
/// only while the histogram, the waveform, focus peaking, zebras or false color is shown (AGENTS.md, "Battery"). Privacy rule: the
/// grid stays in memory for one analysis and is never stored, logged or written to a photo
/// (issues #47 and #51).
public struct LumaFrame: Equatable, Sendable {
    /// The number of columns.
    public let width: Int

    /// The number of rows.
    public let height: Int

    /// The brightness (luma, 0 black to 255 white) of each cell, row by row from the top.
    public let luma: [UInt8]

    /// The local sharpness of each cell, 0 (flat) to 255: the brightness differences between the
    /// cell's pixel and its neighbors in the full frame, row by row from the top.
    public let edges: [UInt8]

    /// The color of each cell, or `nil` when it wasn't sampled: only the RGB waveform and the
    /// vectorscope need it (issue #417), so it is read only while one of them is shown.
    public let chroma: ChromaSamples?

    /// Creates a frame.
    ///
    /// - Parameters:
    ///   - width: The number of columns.
    ///   - height: The number of rows.
    ///   - luma: The brightness of each cell; `width` × `height` values.
    ///   - edges: The sharpness of each cell; `width` × `height` values.
    ///   - chroma: The color of each cell, or `nil` when it wasn't sampled. Defaults to `nil`.
    public init(width: Int, height: Int, luma: [UInt8], edges: [UInt8], chroma: ChromaSamples? = nil) {
        self.width = width
        self.height = height
        self.luma = luma
        self.edges = edges
        self.chroma = chroma
    }

    /// The frame turned and mirrored the way the viewfinder shows it.
    ///
    /// Video frames arrive in the sensor's orientation; the viewfinder turns them by its
    /// rotation angle and mirrors the front camera.
    ///
    /// - Parameters:
    ///   - quarterTurns: Clockwise quarter turns, as the viewfinder's rotation angle divided by
    ///     90 degrees.
    ///   - mirrored: Whether the viewfinder mirrors the picture left to right (the front
    ///     camera).
    /// - Returns: The turned frame.
    public func oriented(quarterTurns: Int, mirrored: Bool) -> LumaFrame {
        var frame = self
        for _ in 0..<(((quarterTurns % 4) + 4) % 4) {
            frame = frame.turnedClockwise()
        }
        return mirrored ? frame.mirrored() : frame
    }

    /// The frame turned a quarter turn clockwise.
    private func turnedClockwise() -> LumaFrame {
        // The new row r, column c comes from the old row (height - 1 - c), column r.
        let indices = (0..<width).flatMap { row in (0..<height).map { column in (height - 1 - column) * width + row } }
        return LumaFrame(
            width: height, height: width, luma: indices.map { luma[$0] }, edges: indices.map { edges[$0] },
            chroma: chroma?.reordered(indices))
    }

    /// The frame mirrored left to right.
    private func mirrored() -> LumaFrame {
        let indices = (0..<height).flatMap { row in (0..<width).map { column in row * width + (width - 1 - column) } }
        return LumaFrame(
            width: width, height: height, luma: indices.map { luma[$0] }, edges: indices.map { edges[$0] },
            chroma: chroma?.reordered(indices))
    }
}

/// Which highlights and shadows of the live preview are clipped.
///
/// Stability: stable since 1.2.
public struct ClippingState: Equatable, Sendable {
    /// Whether enough of the preview is at full white to count as clipped highlights.
    public let highlights: Bool

    /// Whether enough of the preview is at full black to count as clipped shadows.
    public let shadows: Bool

    /// Creates a clipping state.
    ///
    /// - Parameters:
    ///   - highlights: Whether the highlights are clipped.
    ///   - shadows: Whether the shadows are clipped.
    public init(highlights: Bool, shadows: Bool) {
        self.highlights = highlights
        self.shadows = shadows
    }
}

/// The brightness histogram of the live preview, with its clipping (issue #47).
///
/// Stability: stable since 1.2.
///
/// It is measured on the preview, which the device has already processed, not on the RAW: the
/// RAW may hold detail that the preview shows as clipped. Interfaces say so next to it.
public struct Histogram: Equatable, Sendable {
    /// The number of bins.
    public static let binCount = 64

    /// The lowest brightness, 0 to 255, counted as clipped highlights: the top few codes of the
    /// 8-bit preview. A tool setting, checked on a device.
    public static let highlightThreshold: UInt8 = 252

    /// The highest brightness, 0 to 255, counted as clipped shadows.
    public static let shadowThreshold: UInt8 = 3

    /// The share of the picture that must be clipped before it is flagged: 1%, so a few
    /// specular highlights don't flag the whole frame. A tool setting.
    public static let clippedShare = 0.01

    /// The share of the preview in each bin, from black to white; the shares add up to 1.
    public let bins: [Double]

    /// The share of the preview at or above ``highlightThreshold``.
    public let highlightShare: Double

    /// The share of the preview at or below ``shadowThreshold``.
    public let shadowShare: Double

    /// Creates a histogram.
    ///
    /// - Parameters:
    ///   - bins: The share in each bin, from black to white.
    ///   - highlightShare: The share at or above ``highlightThreshold``.
    ///   - shadowShare: The share at or below ``shadowThreshold``.
    public init(bins: [Double], highlightShare: Double, shadowShare: Double) {
        self.bins = bins
        self.highlightShare = highlightShare
        self.shadowShare = shadowShare
    }

    /// Measures the histogram of a frame's brightness.
    ///
    /// - Parameter luma: The brightness values, 0 to 255.
    /// - Returns: The histogram; all bins 0 for no values.
    public init(luma: [UInt8]) {
        var counts = [Int](repeating: 0, count: Self.binCount)
        var highlights = 0
        var shadows = 0
        for value in luma {
            counts[Int(value) * Self.binCount / 256] += 1
            if value >= Self.highlightThreshold { highlights += 1 }
            if value <= Self.shadowThreshold { shadows += 1 }
        }
        let total = Double(max(luma.count, 1))
        self.init(
            bins: counts.map { Double($0) / total }, highlightShare: Double(highlights) / total,
            shadowShare: Double(shadows) / total)
    }

    /// Which ends are clipped: more than ``clippedShare`` of the preview at either end.
    public var clipping: ClippingState {
        ClippingState(highlights: highlightShare > Self.clippedShare, shadows: shadowShare > Self.clippedShare)
    }
}

/// How readily focus peaking marks an edge: a higher strength marks softer edges, and more of them.
///
/// Stability: stable since 1.3.
///
/// The cells a strength marks are always among those of the next higher one, because each step up
/// halves the weakest edge and doubles the share of the picture that may be marked.
public enum FocusPeakingStrength: String, CaseIterable, Sendable {
    /// Marks only the sharpest edges.
    case low

    /// The usual strength, and the only one before 1.3.
    case medium

    /// Marks softer edges too, for a soft lens or a subject with little contrast.
    case high

    /// The weakest edge, 0 to 255, ever marked, so a scene with nothing in focus shows nothing
    /// rather than its least blurry part. Tool settings, chosen on fixed pictures
    /// (`FocusPeakingStrengthTests`) and to be checked on a device (docs/TESTING.md).
    public var minimumEdge: UInt8 {
        switch self {
        case .low: 80
        case .medium: 40
        case .high: 20
        }
    }

    /// The share of the sharpest cells marked when the scene has many sharp edges, so the marks show
    /// the plane of focus rather than every texture.
    public var sharpestShare: Double {
        switch self {
        case .low: 0.05
        case .medium: 0.1
        case .high: 0.2
        }
    }
}

/// Which parts of the live preview are in focus: the cells with the sharpest edges (issue #51,
/// "Focus peaking"). Interfaces highlight them over the viewfinder.
///
/// Stability: stable since 1.2.
public struct FocusPeakingMap: Equatable, Sendable {
    /// The weakest edge, 0 to 255, marked at the ``FocusPeakingStrength/medium`` strength.
    public static let minimumEdge = FocusPeakingStrength.medium.minimumEdge

    /// The share of the sharpest cells marked at the ``FocusPeakingStrength/medium`` strength: the
    /// top 10%.
    public static let sharpestShare = FocusPeakingStrength.medium.sharpestShare

    /// The number of columns.
    public let width: Int

    /// The number of rows.
    public let height: Int

    /// Whether each cell is in focus at the ``FocusPeakingStrength/medium`` strength, row by row
    /// from the top. ``cells(at:)`` gives the others.
    public let cells: [Bool]

    /// The cells at the strengths other than ``FocusPeakingStrength/medium``; empty for a map made
    /// from cells, which is the same at every strength.
    private let otherCells: [FocusPeakingStrength: [Bool]]

    /// Creates a map that is the same at every strength.
    ///
    /// - Parameters:
    ///   - width: The number of columns.
    ///   - height: The number of rows.
    ///   - cells: Whether each cell is in focus; `width` × `height` values.
    public init(width: Int, height: Int, cells: [Bool]) {
        self.width = width
        self.height = height
        self.cells = cells
        otherCells = [:]
    }

    /// Finds the in-focus cells of a frame at every strength: those at least as sharp as its
    /// ``FocusPeakingStrength/minimumEdge`` and among its ``FocusPeakingStrength/sharpestShare``.
    ///
    /// The map holds every strength, as ``ZebraMap`` holds what every level needs, so the marks
    /// follow a change of strength at once, without a new frame.
    ///
    /// - Parameter frame: The frame.
    public init(frame: LumaFrame) {
        var counts = [Int](repeating: 0, count: 256)
        for edge in frame.edges { counts[Int(edge)] += 1 }
        width = frame.width
        height = frame.height
        cells = Self.cells(of: frame, counts: counts, at: .medium)
        otherCells = [
            .low: Self.cells(of: frame, counts: counts, at: .low), .high: Self.cells(of: frame, counts: counts, at: .high),
        ]
    }

    /// The in-focus cells of a frame at one strength.
    ///
    /// - Parameters:
    ///   - frame: The frame.
    ///   - counts: How many cells have each edge, 0 to 255.
    ///   - strength: The strength.
    /// - Returns: Whether each cell is in focus.
    private static func cells(of frame: LumaFrame, counts: [Int], at strength: FocusPeakingStrength) -> [Bool] {
        // The edge at which the sharpest share begins.
        let allowed = Int(Double(frame.edges.count) * strength.sharpestShare)
        var seen = 0
        var threshold = 255
        while threshold > 0 && seen + counts[threshold] <= allowed {
            seen += counts[threshold]
            threshold -= 1
        }
        let cutoff = max(threshold + 1, Int(strength.minimumEdge))
        return frame.edges.map { Int($0) >= cutoff }
    }

    /// Whether each cell is in focus at a strength, row by row from the top.
    ///
    /// - Parameter strength: The strength.
    /// - Returns: One value per cell.
    public func cells(at strength: FocusPeakingStrength) -> [Bool] {
        otherCells[strength] ?? cells
    }

    /// Whether any cell is in focus at the ``FocusPeakingStrength/medium`` strength.
    public var hasFocus: Bool {
        cells.contains(true)
    }
}

/// What the live analysis is asked for. Nothing is analyzed while it is empty.
///
/// Stability: stable since 1.2.
public struct LiveAnalysisNeeds: OptionSet, Hashable, Sendable {
    /// The value's bits.
    public let rawValue: Int

    /// Creates a value from its bits.
    ///
    /// - Parameter rawValue: The bits.
    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// The histogram and clipping indicators.
    public static let histogram = LiveAnalysisNeeds(rawValue: 1 << 0)

    /// Focus peaking.
    public static let focusPeaking = LiveAnalysisNeeds(rawValue: 1 << 1)

    /// Zebra stripes (issue #207): the cells at or above the zebra level.
    public static let zebras = LiveAnalysisNeeds(rawValue: 1 << 2)

    /// The false-color map (issue #207): each cell's brightness band.
    public static let falseColor = LiveAnalysisNeeds(rawValue: 1 << 3)

    /// The waveform (issue #417): the brightness levels in each column of the picture.
    public static let waveform = LiveAnalysisNeeds(rawValue: 1 << 4)

    /// The RGB waveform (issue #417): the red, green and blue levels in each column of the picture.
    public static let rgbParade = LiveAnalysisNeeds(rawValue: 1 << 5)

    /// The vectorscope (issue #417): how much of the picture has each color.
    public static let vectorscope = LiveAnalysisNeeds(rawValue: 1 << 6)

    /// The needs that read each cell's color as well as its brightness. A backend samples the
    /// color only while one of them is asked for (AGENTS.md, "Battery").
    public static let colorScopes: LiveAnalysisNeeds = [.rgbParade, .vectorscope]

    /// Whether any of these needs reads each cell's color (``colorScopes``).
    public var needsColor: Bool {
        !isDisjoint(with: Self.colorScopes)
    }

    /// What a camera screen needs whose guides always stay in clean view and whose scopes never do.
    /// An interface that gives the person the choice calls ``needed(for:showing:)`` instead.
    ///
    /// - Parameters:
    ///   - options: The overlay options.
    ///   - isCleanView: Whether clean view is on.
    /// - Returns: The needs; empty when no overlay that needs video is shown.
    public static func needed(for options: OverlayOptions, isCleanView: Bool) -> LiveAnalysisNeeds {
        needed(for: options, showing: isCleanView ? .guides : .all)
    }

    /// What the camera screen needs now: the histogram, the waveform in its style and the vectorscope
    /// while they are on and the scopes show, and focus peaking, zebras and false color while they are
    /// on and the guides show. While zebras and false color are both on, false color is drawn and
    /// zebras are not, so only false color is measured (design 12.5).
    ///
    /// Stability: stable since 1.3.
    ///
    /// - Parameters:
    ///   - options: The overlay options.
    ///   - groups: The groups of tools that show now (``CameraModel/shownTools(keeping:)``).
    /// - Returns: The needs; empty when no overlay that needs video is shown.
    public static func needed(for options: OverlayOptions, showing groups: CleanViewTools.Groups) -> LiveAnalysisNeeds {
        var needs: LiveAnalysisNeeds = []
        if groups.contains(.scopes) {
            if options.showsHistogram { needs.insert(.histogram) }
            if options.showsWaveform { needs.insert(options.waveformStyle == .rgb ? .rgbParade : .waveform) }
            if options.showsVectorscope { needs.insert(.vectorscope) }
        }
        guard groups.contains(.guides) else { return needs }
        if options.showsFocusPeaking { needs.insert(.focusPeaking) }
        if options.showsFalseColor {
            needs.insert(.falseColor)
        } else if options.showsZebras {
            needs.insert(.zebras)
        }
        return needs
    }
}

/// The result of analyzing one live frame.
///
/// Stability: stable since 1.2.
public struct FrameAnalysis: Equatable, Sendable {
    /// The histogram, or `nil` when it wasn't asked for.
    public let histogram: Histogram?

    /// The focus peaking map, or `nil` when it wasn't asked for.
    public let focusPeaking: FocusPeakingMap?

    /// The zebra cells, or `nil` when they weren't asked for.
    public let zebras: ZebraMap?

    /// The false-color map, or `nil` when it wasn't asked for.
    public let falseColor: FalseColorMap?

    /// The waveform, or `nil` when it wasn't asked for.
    public let waveform: Waveform?

    /// The RGB waveform, or `nil` when it wasn't asked for or the frame's color wasn't sampled.
    public let rgbParade: RGBParade?

    /// The vectorscope, or `nil` when it wasn't asked for or the frame's color wasn't sampled.
    public let vectorscope: Vectorscope?

    /// Creates an analysis.
    ///
    /// - Parameters:
    ///   - histogram: The histogram, or `nil`.
    ///   - focusPeaking: The focus peaking map, or `nil`.
    ///   - zebras: The zebra cells, or `nil`.
    ///   - falseColor: The false-color map, or `nil`.
    ///   - waveform: The waveform, or `nil`.
    ///   - rgbParade: The RGB waveform, or `nil`.
    ///   - vectorscope: The vectorscope, or `nil`.
    public init(
        histogram: Histogram?, focusPeaking: FocusPeakingMap?, zebras: ZebraMap? = nil, falseColor: FalseColorMap? = nil,
        waveform: Waveform? = nil, rgbParade: RGBParade? = nil, vectorscope: Vectorscope? = nil
    ) {
        self.histogram = histogram
        self.focusPeaking = focusPeaking
        self.zebras = zebras
        self.falseColor = falseColor
        self.waveform = waveform
        self.rgbParade = rgbParade
        self.vectorscope = vectorscope
    }

    /// Analyzes a frame for what is needed. Every part reads the same frame, so the zebras at
    /// Clipping, the clipped bands and the waveform's top and bottom levels agree with the
    /// histogram by construction (design 12.1; docs/design/waveform.md, section 2).
    ///
    /// - Parameters:
    ///   - frame: The frame, as the viewfinder shows it.
    ///   - needs: What to measure.
    ///   - signal: What the frame holds, which false color's bands follow.
    public init(frame: LumaFrame, needs: LiveAnalysisNeeds, signal: HistogramSignal = .preview) {
        self.init(
            histogram: needs.contains(.histogram) ? Histogram(luma: frame.luma) : nil,
            focusPeaking: needs.contains(.focusPeaking) ? FocusPeakingMap(frame: frame) : nil,
            zebras: needs.contains(.zebras) ? ZebraMap(frame: frame) : nil,
            falseColor: needs.contains(.falseColor) ? FalseColorMap(frame: frame, signal: signal) : nil,
            waveform: needs.contains(.waveform) ? Waveform(frame: frame) : nil,
            rgbParade: needs.contains(.rgbParade) ? RGBParade(frame: frame) : nil,
            vectorscope: needs.contains(.vectorscope) ? Vectorscope(frame: frame) : nil)
    }

    /// The analysis without the parts that are no longer needed, or `nil` if nothing is left.
    ///
    /// - Parameter needs: What is needed now.
    public func keeping(_ needs: LiveAnalysisNeeds) -> FrameAnalysis? {
        let kept = FrameAnalysis(
            histogram: needs.contains(.histogram) ? histogram : nil,
            focusPeaking: needs.contains(.focusPeaking) ? focusPeaking : nil,
            zebras: needs.contains(.zebras) ? zebras : nil,
            falseColor: needs.contains(.falseColor) ? falseColor : nil,
            waveform: needs.contains(.waveform) ? waveform : nil,
            rgbParade: needs.contains(.rgbParade) ? rgbParade : nil,
            vectorscope: needs.contains(.vectorscope) ? vectorscope : nil)
        let isEmpty =
            kept.histogram == nil && kept.focusPeaking == nil && kept.zebras == nil && kept.falseColor == nil
            && kept.waveform == nil && kept.rgbParade == nil && kept.vectorscope == nil
        return isEmpty ? nil : kept
    }
}

/// How often live overlays update, following the battery rules (AGENTS.md, "Battery"): a few
/// times a second, half as often in Low Power Mode or when the device is hot, and not at all at
/// a critical heat level.
@_spi(NopeInternals) public enum LiveUpdateRate {
    /// The normal shortest time between two updates, in seconds: four a second, enough for a
    /// meter or a focus aid a person reads.
    public static let normalInterval = 0.25

    /// The shortest time between two updates in Low Power Mode or at a serious heat level, in
    /// seconds: two a second.
    public static let reducedInterval = 0.5

    /// The shortest time between two updates.
    ///
    /// - Parameters:
    ///   - isLowPowerMode: Whether Low Power Mode is on (`ProcessInfo.isLowPowerModeEnabled`).
    ///   - heat: The device's heat level.
    /// - Returns: The interval in seconds, or `nil` when nothing should update.
    public static func interval(isLowPowerMode: Bool, heat: HeatLevel) -> Double? {
        switch heat {
        case .critical: nil
        case .serious: reducedInterval
        case .nominal, .fair: isLowPowerMode ? reducedInterval : normalInterval
        }
    }
}

/// Lets through at most one event per interval.
@_spi(NopeInternals) public struct RateLimiter: Sendable {
    /// When the last event was let through, in seconds, or `nil` before the first.
    private var lastTime: Double?

    /// Creates a limiter that lets the first event through.
    public init() {}

    /// Whether an event at a time should be let through, and records it if so.
    ///
    /// - Parameters:
    ///   - time: The event's time, in seconds on any steady clock.
    ///   - interval: The shortest time between two events, in seconds, or `nil` to let nothing
    ///     through.
    /// - Returns: `true` for the first event and for each one at least `interval` after the
    ///   last one let through.
    public mutating func shouldPass(at time: Double, interval: Double?) -> Bool {
        guard let interval else { return false }
        if let lastTime, time - lastTime < interval { return false }
        lastTime = time
        return true
    }
}
