import NopeCore
import SwiftUI

/// Zebras or false color over the live picture, while the live analysis measures them (issue
/// #207; docs/design/release-1.1-final.md, section 12).
///
/// The camera puts it on the picture itself, under focus peaking and the focus magnifier's
/// enlargement (``FocusPeakingLayer``), so the stripes and the map stay on the cells they mark.
/// The live picture is not altered: it is covered on screen, and nothing here is written to a
/// photo. While both switches are on, false color is drawn and zebras are not
/// (`LiveAnalysisNeeds.needed(for:manualControlsShown:isCleanView:)`). When the analysis rests
/// (critical heat, the camera paused) the analysis is cleared, so the map is removed rather than
/// left stale.
struct ExposureAidsLayer: View {
    /// The camera model.
    let model: CameraModel

    /// Whether Night Mode is on: every band turns red under the night filter, so each band is
    /// told apart by its pattern.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Differentiate Without Color is on: the bands get their patterns too.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiatesWithoutColor

    /// Creates the layer.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The map, the stripes, or nothing.
    var body: some View {
        let live = model.live
        if live.needs.contains(.falseColor), let map = live.analysis?.falseColor {
            FalseColorOverlay(
                map: map, isNightMode: isNightMode,
                isPatterned: ExposurePattern.isShown(isNightMode: isNightMode, differentiatesWithoutColor: differentiatesWithoutColor))
                .allowsHitTesting(false)
        } else if live.needs.contains(.zebras), let map = live.analysis?.zebras {
            ZebraOverlay(map: map, level: live.zebraLevel)
                .allowsHitTesting(false)
        }
    }
}

/// Zebra stripes over the cells at or above the level (design 12.2): still diagonal stripes, a
/// light and a dark one each ``stripeWidth`` points wide, so they show on bright and on mid-tone
/// areas. They don't move: no timer runs, and nothing depends on Reduce Motion.
///
/// Drawn as shapes, so they add nothing to the accessibility tree; VoiceOver reads the level and
/// the share from the live aids panel's line (``ZebraLine``).
struct ZebraOverlay: View {
    /// The cells' brightness.
    let map: ZebraMap

    /// The level.
    let level: ZebraLevel

    /// The width of each light and each dark stripe, in points (design 12.2).
    nonisolated static let stripeWidth: CGFloat = 3

    /// Creates the stripes.
    ///
    /// - Parameters:
    ///   - map: The cells' brightness.
    ///   - level: The level.
    init(map: ZebraMap, level: ZebraLevel) {
        self.map = map
        self.level = level
    }

    /// The dark cells with light stripes over them, inside the striped cells only.
    var body: some View {
        let cells = CellsShape(width: map.width, height: map.height, cells: map.cells(at: level))
        cells.fill(NopeColor.zebraDark)
            .overlay {
                PatternShape(pattern: .zebra)
                    .fill(NopeColor.zebraLight)
                    .mask { cells }
            }
    }
}

/// The false-color map (design 12.3, decision 97 (a)): the picture covered by a small image of
/// the cells, gray at each cell's brightness outside the bands and the band's color inside one,
/// scaled to the picture with smoothing.
///
/// In Night Mode, and with Differentiate Without Color, each band also has its pattern
/// (``ExposurePattern``), drawn at screen resolution inside the band's cells. In Night Mode the
/// band cells are dark under their pattern and the cells outside the bands stay gray by
/// brightness, which the night filter shows as dark red.
struct FalseColorOverlay: View {
    /// The map.
    let map: FalseColorMap

    /// Whether Night Mode is on.
    let isNightMode: Bool

    /// Whether the bands' patterns are drawn.
    let isPatterned: Bool

    /// The environment, to resolve the band tokens to the image's pixel values.
    @Environment(\.self) private var environment

    /// The opacity of a pattern drawn over a band's color with Differentiate Without Color: dark
    /// enough to read on yellow, light enough that the band's color still shows.
    static let patternOverColorOpacity = 0.6

    /// Creates the map.
    ///
    /// - Parameters:
    ///   - map: The map.
    ///   - isNightMode: Whether Night Mode is on.
    ///   - isPatterned: Whether the bands' patterns are drawn.
    init(map: FalseColorMap, isNightMode: Bool, isPatterned: Bool) {
        self.map = map
        self.isNightMode = isNightMode
        self.isPatterned = isPatterned
    }

    /// The image, with the patterns over it when they are drawn.
    var body: some View {
        ZStack {
            if let image = FalseColorImage.image(
                of: map, colors: FalseColorImage.BandColors(environment: environment), bandsDark: isNightMode)
            {
                // Decorative: an image with no label adds nothing to the accessibility tree.
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.medium)
            }
            if isPatterned {
                ForEach(ExposureBand.allCases, id: \.self) { band in
                    if map.shares[band] != nil, let pattern = ExposurePattern.pattern(for: band, isNightMode: isNightMode) {
                        PatternShape(pattern: pattern)
                            .fill(patternInk)
                            .mask { CellsShape(width: map.width, height: map.height, cells: map.bands.map { $0 == band }) }
                    }
                }
            }
        }
    }

    /// The patterns' ink: white in Night Mode, shown as the night red over the dark band cells;
    /// otherwise the dark guide color over the bands' colors.
    private var patternInk: Color {
        isNightMode ? NopeColor.pictureGuide : NopeColor.pictureGuideEdge.opacity(Self.patternOverColorOpacity)
    }
}

/// Builds the false-color map's small image: one pixel per cell.
enum FalseColorImage {
    /// One pixel's 8-bit sRGB components.
    struct Pixel: Equatable {
        /// The red component.
        let red: UInt8
        /// The green component.
        let green: UInt8
        /// The blue component.
        let blue: UInt8

        /// The pixel of a resolved color.
        ///
        /// - Parameter color: The color, resolved in an environment.
        init(_ color: Color.Resolved) {
            red = Self.byte(color.red)
            green = Self.byte(color.green)
            blue = Self.byte(color.blue)
        }

        /// A gray pixel at a brightness.
        ///
        /// - Parameter brightness: The brightness, 0 to 255.
        init(gray brightness: UInt8) {
            red = brightness
            green = brightness
            blue = brightness
        }

        /// An sRGB component, 0 to 1, as a byte.
        ///
        /// - Parameter component: The component.
        static func byte(_ component: Float) -> UInt8 {
            UInt8((min(max(component, 0), 1) * 255).rounded())
        }
    }

    /// The pixel of each band, resolved once per image from the design tokens. Read with a
    /// switch on the band: a dictionary lookup per cell made the image about twice as slow to
    /// build (measured on a Mac, 160 × 120 cells; docs/POWER.md).
    struct BandColors {
        /// "Highlights clipped".
        let highlightsClipped: Pixel
        /// "Near clipping".
        let nearClipping: Pixel
        /// "Bright".
        let bright: Pixel
        /// "Middle gray".
        let middleGray: Pixel
        /// "Deep shadows".
        let deepShadows: Pixel
        /// "Shadows clipped".
        let shadowsClipped: Pixel

        /// Resolves the band tokens.
        ///
        /// - Parameter environment: The environment to resolve them in.
        init(environment: EnvironmentValues) {
            let pixel = { (band: ExposureBand) in Pixel(FalseColorLegend.color(of: band).resolve(in: environment)) }
            highlightsClipped = pixel(.highlightsClipped)
            nearClipping = pixel(.nearClipping)
            bright = pixel(.bright)
            middleGray = pixel(.middleGray)
            deepShadows = pixel(.deepShadows)
            shadowsClipped = pixel(.shadowsClipped)
        }

        /// A band's pixel.
        ///
        /// - Parameter band: The band.
        func pixel(for band: ExposureBand) -> Pixel {
            switch band {
            case .highlightsClipped: highlightsClipped
            case .nearClipping: nearClipping
            case .bright: bright
            case .middleGray: middleGray
            case .deepShadows: deepShadows
            case .shadowsClipped: shadowsClipped
            }
        }
    }

    /// The image of a map: each cell in its band's color, or gray at its brightness outside the
    /// bands. The pixel is chosen from the cell's band (found by comparisons in
    /// `ExposureBand.band(forLuma:)`); no table indexed by brightness is used.
    ///
    /// - Parameters:
    ///   - map: The map.
    ///   - colors: The bands' pixels.
    ///   - bandsDark: Whether band cells are drawn black, under their patterns (Night Mode).
    /// - Returns: The image, or `nil` for an empty map.
    static func image(of map: FalseColorMap, colors: BandColors, bandsDark: Bool) -> CGImage? {
        guard map.width > 0, map.height > 0, map.bands.count == map.width * map.height,
            let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        let black = Pixel(gray: 0)
        // Written in place: appending four bytes per cell made the image about twice as slow to
        // build (measured on a Mac, 160 × 120 cells; docs/POWER.md).
        var bytes = [UInt8](repeating: 255, count: map.bands.count * 4)
        var offset = 0
        for (band, luma) in zip(map.bands, map.luma) {
            let pixel = band.map { bandsDark ? black : colors.pixel(for: $0) } ?? Pixel(gray: luma)
            bytes[offset] = pixel.red
            bytes[offset + 1] = pixel.green
            bytes[offset + 2] = pixel.blue
            offset += 4
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: map.width, height: map.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: map.width * 4,
            space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider,
            decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// The patterns that tell the bands apart without color (design 12.3), and the zebra stripes.
enum ExposurePattern: Equatable {
    /// Filled: "Highlights clipped".
    case solid
    /// Dense diagonal stripes: "Near clipping".
    case denseStripes
    /// Wide diagonal stripes: "Bright".
    case wideStripes
    /// Dots: "Middle gray".
    case dots
    /// Level lines: "Deep shadows".
    case levelLines
    /// Crosshatch: "Shadows clipped".
    case crosshatch
    /// The zebras' light stripes, the other diagonal from the bands' stripes.
    case zebra

    /// Whether the false color bands show their patterns over their colors: in Night Mode, where
    /// the bands are red, and with Differentiate Without Color, so no band is told apart by its
    /// color alone (AGENTS.md, "Vision settings"; issue #321).
    ///
    /// - Parameters:
    ///   - isNightMode: Whether Night Mode is on.
    ///   - differentiatesWithoutColor: Whether the system's Differentiate Without Color is on.
    /// - Returns: Whether the patterns are drawn.
    static func isShown(isNightMode: Bool, differentiatesWithoutColor: Bool) -> Bool {
        isNightMode || differentiatesWithoutColor
    }

    /// A band's pattern.
    ///
    /// - Parameters:
    ///   - band: The band.
    ///   - isNightMode: Whether Night Mode is on, where a solid band is filled with the pattern's
    ///     ink; over a band's own color a solid pattern draws nothing more.
    /// - Returns: The pattern, or `nil` when the band's color alone is drawn.
    static func pattern(for band: ExposureBand, isNightMode: Bool) -> ExposurePattern? {
        switch band {
        case .highlightsClipped: isNightMode ? .solid : nil
        case .nearClipping: .denseStripes
        case .bright: .wideStripes
        case .middleGray: .dots
        case .deepShadows: .levelLines
        case .shadowsClipped: .crosshatch
        }
    }
}

/// A pattern filling a rectangle, as a shape to fill (strokes are turned into outlines), so it
/// adds nothing to the accessibility tree.
struct PatternShape: Shape {
    /// The pattern.
    let pattern: ExposurePattern

    /// Creates the shape.
    ///
    /// - Parameter pattern: The pattern.
    init(pattern: ExposurePattern) {
        self.pattern = pattern
    }

    /// The pattern over a rectangle.
    ///
    /// - Parameter rect: The picture's rectangle.
    func path(in rect: CGRect) -> Path {
        switch pattern {
        case .solid:
            return Path(rect)
        case .denseStripes:
            return Self.diagonals(in: rect, spacing: 4, rising: true).strokedPath(StrokeStyle(lineWidth: 1.5))
        case .wideStripes:
            return Self.diagonals(in: rect, spacing: 10, rising: true).strokedPath(StrokeStyle(lineWidth: 3))
        case .dots:
            return Self.dots(in: rect, spacing: 6, radius: 1.5)
        case .levelLines:
            return Self.levelLines(in: rect, spacing: 5).strokedPath(StrokeStyle(lineWidth: 1.5))
        case .crosshatch:
            var path = Self.diagonals(in: rect, spacing: 6, rising: true)
            path.addPath(Self.diagonals(in: rect, spacing: 6, rising: false))
            return path.strokedPath(StrokeStyle(lineWidth: 1))
        case .zebra:
            // A light stripe 3 points wide every 6 points: light and dark stripes of equal width.
            return Self.diagonals(in: rect, spacing: 2 * ZebraOverlay.stripeWidth, rising: false)
                .strokedPath(StrokeStyle(lineWidth: ZebraOverlay.stripeWidth))
        }
    }

    /// Parallel lines at 45 degrees across a rectangle.
    ///
    /// - Parameters:
    ///   - rect: The rectangle.
    ///   - spacing: The distance between neighboring lines, measured across them, in points.
    ///   - rising: Whether the lines rise to the right; otherwise they fall to the right.
    static func diagonals(in rect: CGRect, spacing: CGFloat, rising: Bool) -> Path {
        var path = Path()
        // Along the x axis, lines at 45 degrees `spacing` apart are spacing × √2 apart.
        let step = spacing * 2.squareRoot()
        let reach = rect.width + rect.height
        var offset: CGFloat = 0
        while offset <= reach {
            if rising {
                path.move(to: CGPoint(x: rect.minX + offset - rect.height, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.minX + offset, y: rect.minY))
            } else {
                path.move(to: CGPoint(x: rect.minX + offset - rect.height, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.minX + offset, y: rect.maxY))
            }
            offset += step
        }
        return path
    }

    /// Horizontal lines across a rectangle.
    ///
    /// - Parameters:
    ///   - rect: The rectangle.
    ///   - spacing: The distance between lines, in points.
    static func levelLines(in rect: CGRect, spacing: CGFloat) -> Path {
        var path = Path()
        var y = rect.minY + spacing / 2
        while y < rect.maxY {
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
            y += spacing
        }
        return path
    }

    /// Dots on a square grid across a rectangle.
    ///
    /// - Parameters:
    ///   - rect: The rectangle.
    ///   - spacing: The distance between neighboring dots' centers, in points.
    ///   - radius: Each dot's radius, in points.
    static func dots(in rect: CGRect, spacing: CGFloat, radius: CGFloat) -> Path {
        var path = Path()
        var y = rect.minY + spacing / 2
        while y < rect.maxY {
            var x = rect.minX + spacing / 2
            while x < rect.maxX {
                path.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
                x += spacing
            }
            y += spacing
        }
        return path
    }
}

/// The marked cells of a grid as a shape: one rectangle per run of marked cells in a row, so a
/// large striped area is a few hundred rectangles rather than thousands.
struct CellsShape: Shape {
    /// The number of columns.
    let width: Int

    /// The number of rows.
    let height: Int

    /// Whether each cell is marked, row by row from the top.
    let cells: [Bool]

    /// Creates the shape.
    ///
    /// - Parameters:
    ///   - width: The number of columns.
    ///   - height: The number of rows.
    ///   - cells: Whether each cell is marked; `width` × `height` values.
    init(width: Int, height: Int, cells: [Bool]) {
        self.width = width
        self.height = height
        self.cells = cells
    }

    /// The marked cells in a rectangle.
    ///
    /// - Parameter rect: The picture's rectangle.
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard width > 0, height > 0, cells.count == width * height else { return path }
        let cellWidth = rect.width / CGFloat(width)
        let cellHeight = rect.height / CGFloat(height)
        for row in 0..<height {
            var column = 0
            while column < width {
                guard cells[row * width + column] else {
                    column += 1
                    continue
                }
                let start = column
                while column < width && cells[row * width + column] { column += 1 }
                path.addRect(CGRect(
                    x: rect.minX + CGFloat(start) * cellWidth, y: rect.minY + CGFloat(row) * cellHeight,
                    width: CGFloat(column - start) * cellWidth, height: cellHeight))
            }
        }
        return path
    }
}
