import Foundation

/// How a video frame's brightness and color differences are made from red, green and blue: the
/// standard the frame names (`kCVImageBufferYCbCrMatrixKey`).
///
/// Stability: stable since 1.3.
///
/// Each standard gives the weights of red and blue in brightness; green's is the rest.
public enum YCbCrMatrix: String, CaseIterable, Sendable {
    /// ITU-R BT.601 (Recommendation BT.601-7, section 2.5.1): 0.299 and 0.114.
    case bt601

    /// ITU-R BT.709 (Recommendation BT.709-6, section 3.2): 0.2126 and 0.0722.
    case bt709

    /// ITU-R BT.2020 (Recommendation BT.2020-2, table 4): 0.2627 and 0.0593.
    case bt2020

    /// The weight of red in brightness.
    public var redWeight: Double {
        switch self {
        case .bt601: 0.299
        case .bt709: 0.2126
        case .bt2020: 0.2627
        }
    }

    /// The weight of blue in brightness.
    public var blueWeight: Double {
        switch self {
        case .bt601: 0.114
        case .bt709: 0.0722
        case .bt2020: 0.0593
        }
    }

    /// The weight of green in brightness: what red and blue leave.
    public var greenWeight: Double {
        1 - redWeight - blueWeight
    }
}

/// The color of each cell of a live frame's grid (``LumaFrame``), as the frame stores it: two
/// color differences beside the brightness.
///
/// Stability: stable since 1.3.
///
/// Privacy rule: as the grid's brightness, the samples stay in memory for one analysis and are
/// never stored, logged or written to a photo or video.
public struct ChromaSamples: Equatable, Sendable {
    /// The value that means no color difference: the middle of the range.
    public static let neutral: UInt8 = 128

    /// The blue difference (Cb) of each cell, full range, 0 to 255 with ``neutral`` for none, row
    /// by row from the top.
    public let cb: [UInt8]

    /// The red difference (Cr) of each cell, full range, 0 to 255 with ``neutral`` for none, row
    /// by row from the top.
    public let cr: [UInt8]

    /// The standard the frame's values follow.
    public let matrix: YCbCrMatrix

    /// Creates samples.
    ///
    /// - Parameters:
    ///   - cb: The blue difference of each cell; as many values as the grid has cells.
    ///   - cr: The red difference of each cell; as many values as the grid has cells.
    ///   - matrix: The standard the frame's values follow.
    public init(cb: [UInt8], cr: [UInt8], matrix: YCbCrMatrix) {
        self.cb = cb
        self.cr = cr
        self.matrix = matrix
    }

    /// The samples in another order, as a turned or mirrored grid needs them.
    ///
    /// - Parameter indices: For each new cell, the index of the old cell it comes from.
    /// - Returns: The reordered samples.
    func reordered(_ indices: [Int]) -> ChromaSamples {
        ChromaSamples(cb: indices.map { cb[$0] }, cr: indices.map { cr[$0] }, matrix: matrix)
    }

    /// The red, green and blue of one cell, each 0 to 255, as the frame encodes them (not linear
    /// light): the inverse of the standard's equations, full range.
    ///
    /// - Parameters:
    ///   - luma: The cell's brightness, 0 to 255.
    ///   - cb: The cell's blue difference, 0 to 255.
    ///   - cr: The cell's red difference, 0 to 255.
    ///   - matrix: The standard the values follow.
    /// - Returns: Red, green and blue, each kept within 0 to 255.
    public static func rgb(luma: UInt8, cb: UInt8, cr: UInt8, matrix: YCbCrMatrix) -> (red: UInt8, green: UInt8, blue: UInt8) {
        let brightness = Double(luma)
        // Cb = (B − Y) / (2 (1 − Kb)) and Cr = (R − Y) / (2 (1 − Kr)), each offset by `neutral`.
        let red = brightness + 2 * (1 - matrix.redWeight) * (Double(cr) - Double(neutral))
        let blue = brightness + 2 * (1 - matrix.blueWeight) * (Double(cb) - Double(neutral))
        let green = (brightness - matrix.redWeight * red - matrix.blueWeight * blue) / matrix.greenWeight
        return (byte(red), byte(green), byte(blue))
    }

    /// A value rounded and kept within 0 to 255.
    ///
    /// - Parameter value: The value.
    /// - Returns: The byte.
    private static func byte(_ value: Double) -> UInt8 {
        UInt8(min(max(value.rounded(), 0), 255))
    }
}

/// The RGB waveform of the live preview (issue #417), often called an RGB parade: a ``Waveform``
/// each for red, green and blue, shown side by side. Equal traces mean a neutral picture; a
/// trace that sits higher than the others shows a color cast, and where in the picture it is.
///
/// Stability: stable since 1.3.
///
/// The values are the frame's own encoding of red, green and blue, worked out from its brightness
/// and color differences by the standard the frame names (``ChromaSamples/rgb(luma:cb:cr:matrix:)``).
/// As for the histogram, that is the processed preview, or the Log signal while the camera records
/// Log (``HistogramSignal``), never the RAW.
///
/// Privacy rule (AGENTS.md, "No network, no analytics"): on screen only; never stored, logged or
/// written to a photo or video.
public struct RGBParade: Equatable, Sendable {
    /// The waveform of red.
    public let red: Waveform

    /// The waveform of green.
    public let green: Waveform

    /// The waveform of blue.
    public let blue: Waveform

    /// Creates an RGB waveform.
    ///
    /// - Parameters:
    ///   - red: The waveform of red.
    ///   - green: The waveform of green.
    ///   - blue: The waveform of blue.
    public init(red: Waveform, green: Waveform, blue: Waveform) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Measures the RGB waveform of a frame.
    ///
    /// - Parameter frame: The frame, turned and mirrored as the viewfinder shows it.
    /// - Returns: `nil` when the frame's color wasn't sampled.
    public init?(frame: LumaFrame) {
        guard let chroma = frame.chroma else { return nil }
        var red: [UInt8] = []
        var green: [UInt8] = []
        var blue: [UInt8] = []
        red.reserveCapacity(frame.luma.count)
        green.reserveCapacity(frame.luma.count)
        blue.reserveCapacity(frame.luma.count)
        for index in frame.luma.indices {
            let color = ChromaSamples.rgb(luma: frame.luma[index], cb: chroma.cb[index], cr: chroma.cr[index], matrix: chroma.matrix)
            red.append(color.red)
            green.append(color.green)
            blue.append(color.blue)
        }
        self.init(
            red: Waveform(values: red, width: frame.width, height: frame.height),
            green: Waveform(values: green, width: frame.width, height: frame.height),
            blue: Waveform(values: blue, width: frame.width, height: frame.height))
    }

    /// The three waveforms in the order they are shown: red, green, blue.
    public var channels: [Waveform] {
        [red, green, blue]
    }
}

/// One of the six colors a vectorscope marks: the three primaries and the three made of two of
/// them.
///
/// Stability: stable since 1.3.
public enum ScopeHue: CaseIterable, Sendable {
    /// Red.
    case red
    /// Yellow: red and green.
    case yellow
    /// Green.
    case green
    /// Cyan: green and blue.
    case cyan
    /// Blue.
    case blue
    /// Magenta: red and blue.
    case magenta

    /// Whether the color holds red, green and blue.
    var parts: (red: Bool, green: Bool, blue: Bool) {
        switch self {
        case .red: (true, false, false)
        case .yellow: (true, true, false)
        case .green: (false, true, false)
        case .cyan: (false, true, true)
        case .blue: (false, false, true)
        case .magenta: (true, false, true)
        }
    }
}

/// A place on a vectorscope: the two color differences, each −0.5 to 0.5 with 0 for no color.
///
/// Stability: stable since 1.3.
public struct ScopePoint: Equatable, Sendable {
    /// The blue difference (Cb), −0.5 to 0.5: an interface draws it across, positive to the right.
    public let cb: Double

    /// The red difference (Cr), −0.5 to 0.5: an interface draws it upward, positive at the top.
    public let cr: Double

    /// Creates a point.
    ///
    /// - Parameters:
    ///   - cb: The blue difference, −0.5 to 0.5.
    ///   - cr: The red difference, −0.5 to 0.5.
    public init(cb: Double, cr: Double) {
        self.cb = cb
        self.cr = cr
    }

    /// The point's distance from no color as a percentage of ``Vectorscope/fullSaturation``, at
    /// most 100.
    public var saturation: Int {
        Int(min((cb * cb + cr * cr).squareRoot() / Vectorscope.fullSaturation * 100, 100).rounded())
    }

    /// The point's direction, in radians, counterclockwise from the positive blue difference.
    var angle: Double {
        atan2(cr, cb)
    }
}

/// What a vectorscope shows, in words: its text equivalent, which VoiceOver reads (issue #417).
///
/// Stability: stable since 1.3.
public struct VectorscopeSummary: Equatable, Sendable {
    /// The marked color most of the picture's colored cells are nearest to, or `nil` when too little
    /// of the picture has color (``Vectorscope/coloredShare``).
    public let strongestHue: ScopeHue?

    /// The highest saturation found, as a percentage, 0 to 100 (``ScopePoint/saturation``).
    public let highestSaturation: Int

    /// Creates a summary.
    ///
    /// - Parameters:
    ///   - strongestHue: The marked color most colored cells are nearest to, or `nil`.
    ///   - highestSaturation: The highest saturation found, in percent, 0 to 100.
    public init(strongestHue: ScopeHue?, highestSaturation: Int) {
        self.strongestHue = strongestHue
        self.highestSaturation = highestSaturation
    }
}

/// The vectorscope of the live preview (issue #417): how many of the picture's cells have each
/// color, whatever their brightness and wherever they are. A neutral picture sits at the center;
/// the further out, the more saturated, and the direction is the hue.
///
/// Stability: stable since 1.3.
///
/// It counts the frame's own color differences (``ChromaSamples``), so it needs no conversion.
/// Where the six marked colors lie depends on the standard the frame names (``target(for:matrix:)``).
/// As for the histogram, it measures the processed preview, or the Log signal while the camera
/// records Log (``HistogramSignal``), never the RAW; a Log signal is less saturated than the
/// scene, so its trace stays nearer the center.
///
/// Privacy rule (AGENTS.md, "No network, no analytics"): on screen only; never stored, logged or
/// written to a photo or video.
public struct Vectorscope: Equatable, Sendable {
    /// The number of steps along each color difference: 64, four of the 256 values to a step, as
    /// the histogram and the waveform have.
    public static let binCount = Histogram.binCount

    /// The distance from no color that counts as full saturation, and that an interface draws as
    /// the scope's circle: 0.5, the largest value a single color difference can take.
    public static let fullSaturation = 0.5

    /// The strength of the six marked colors: 75% of full, the strength of the color bars video
    /// scopes are marked for (SMPTE EG 1, 75% bars), so that ordinary scenes fall inside the marks.
    public static let targetStrength = 0.75

    /// The saturation, in percent, below which a cell counts as having no color. A tool setting:
    /// small enough for a pale wall to count as colored, large enough that sensor noise on a gray
    /// card doesn't.
    public static let neutralSaturation = 10

    /// The share of the picture that must have color before ``summary`` names a hue: 5%. A tool
    /// setting, so a small colored object doesn't name the whole picture.
    public static let coloredShare = 0.05

    /// The number of cells counted.
    public let cellCount: Int

    /// The number of cells at each color: ``binCount`` rows of red difference from its lowest
    /// value, each ``binCount`` steps of blue difference from its lowest value.
    public let counts: [UInt16]

    /// The standard the frame's values follow.
    public let matrix: YCbCrMatrix

    /// Creates a vectorscope.
    ///
    /// - Parameters:
    ///   - cellCount: The number of cells counted.
    ///   - counts: The number of cells at each color; ``binCount`` × ``binCount`` values, rows of
    ///     red difference, each of steps of blue difference.
    ///   - matrix: The standard the frame's values follow.
    public init(cellCount: Int, counts: [UInt16], matrix: YCbCrMatrix) {
        self.cellCount = cellCount
        self.counts = counts
        self.matrix = matrix
    }

    /// Measures the vectorscope of a frame.
    ///
    /// - Parameter frame: The frame.
    /// - Returns: `nil` when the frame's color wasn't sampled.
    public init?(frame: LumaFrame) {
        guard let chroma = frame.chroma else { return nil }
        var counts = [Int](repeating: 0, count: Self.binCount * Self.binCount)
        for index in chroma.cb.indices {
            let column = Int(chroma.cb[index]) * Self.binCount / 256
            let row = Int(chroma.cr[index]) * Self.binCount / 256
            counts[row * Self.binCount + column] += 1
        }
        self.init(cellCount: chroma.cb.count, counts: counts.map { UInt16(clamping: $0) }, matrix: chroma.matrix)
    }

    /// The number of cells at a color.
    ///
    /// - Parameters:
    ///   - cb: The step of blue difference, 0 to ``binCount`` − 1.
    ///   - cr: The step of red difference, 0 to ``binCount`` − 1.
    /// - Returns: The number of cells.
    public func count(cb: Int, cr: Int) -> Int {
        Int(counts[cr * Self.binCount + cb])
    }

    /// The place of the middle of a step.
    ///
    /// - Parameters:
    ///   - cb: The step of blue difference, 0 to ``binCount`` − 1.
    ///   - cr: The step of red difference, 0 to ``binCount`` − 1.
    /// - Returns: The point.
    public static func point(cb: Int, cr: Int) -> ScopePoint {
        let step = 256 / Double(binCount)
        let middle = { (bin: Int) in ((Double(bin) + 0.5) * step - Double(ChromaSamples.neutral)) / 255 }
        return ScopePoint(cb: middle(cb), cr: middle(cr))
    }

    /// Where a marked color lies at ``targetStrength``, by a standard's equations: brightness is
    /// the weighted sum of red, green and blue, the blue difference is (blue − brightness) /
    /// (2 (1 − blue's weight)), and the red difference likewise.
    ///
    /// - Parameters:
    ///   - hue: The color.
    ///   - matrix: The standard.
    /// - Returns: The point an interface marks.
    public static func target(for hue: ScopeHue, matrix: YCbCrMatrix) -> ScopePoint {
        let parts = hue.parts
        let red = parts.red ? targetStrength : 0
        let green = parts.green ? targetStrength : 0
        let blue = parts.blue ? targetStrength : 0
        let brightness = matrix.redWeight * red + matrix.greenWeight * green + matrix.blueWeight * blue
        return ScopePoint(
            cb: (blue - brightness) / (2 * (1 - matrix.blueWeight)), cr: (red - brightness) / (2 * (1 - matrix.redWeight)))
    }

    /// The marked color whose direction is nearest to a point's.
    ///
    /// - Parameters:
    ///   - point: The point.
    ///   - matrix: The standard the point's values follow.
    /// - Returns: The nearest marked color.
    static func nearestHue(to point: ScopePoint, matrix: YCbCrMatrix) -> ScopeHue {
        var nearest = ScopeHue.red
        var smallest = Double.infinity
        for hue in ScopeHue.allCases {
            let difference = abs(remainder(point.angle - target(for: hue, matrix: matrix).angle, 2 * Double.pi))
            if difference < smallest {
                smallest = difference
                nearest = hue
            }
        }
        return nearest
    }

    /// The vectorscope in words: the marked color most colored cells are nearest to, and the
    /// highest saturation found.
    public var summary: VectorscopeSummary {
        var colored = 0
        var cellsByHue: [ScopeHue: Int] = [:]
        var highest = 0
        for row in 0..<Self.binCount {
            for column in 0..<Self.binCount {
                let cells = count(cb: column, cr: row)
                guard cells > 0 else { continue }
                let point = Self.point(cb: column, cr: row)
                highest = max(highest, point.saturation)
                guard point.saturation >= Self.neutralSaturation else { continue }
                colored += cells
                cellsByHue[Self.nearestHue(to: point, matrix: matrix), default: 0] += cells
            }
        }
        guard Double(colored) > Double(cellCount) * Self.coloredShare else {
            return VectorscopeSummary(strongestHue: nil, highestSaturation: highest)
        }
        // The first of equally common colors, in the order of `ScopeHue`.
        var strongest: ScopeHue?
        var most = 0
        for hue in ScopeHue.allCases {
            let cells = cellsByHue[hue, default: 0]
            guard cells > most else { continue }
            most = cells
            strongest = hue
        }
        return VectorscopeSummary(strongestHue: strongest, highestSaturation: highest)
    }
}
