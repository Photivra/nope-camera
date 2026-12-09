import Foundation
import Testing

/// The app icon's mark is centered on its canvas and the "n." balanced in its frame (issue 218;
/// `docs/design/release-1.1-final.md`, section 1; the owner's report of 2026-12-09 that it sat
/// high). Reads the committed layers of both icons, `App/NopeApp/AppIcon.icon` and
/// `App/NopeWatch/AppIcon.icon`, and measures each path's extent across and down, arcs included.
/// `scripts/test-build-icon.sh` checks that the layers are what `docs/design/icon.html` builds;
/// this test checks what they draw.
struct IconGeometryTests {
    /// The repository's root, three folders above this file.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// The icon folders whose layers are measured.
    static let iconFolders = ["App/NopeApp/AppIcon.icon", "App/NopeWatch/AppIcon.icon"]

    /// The path data (`d`) of the one `<path>` in a layer.
    static func pathData(folder: String, layer: String) throws -> String {
        let url = repositoryRoot.appending(path: "\(folder)/Assets/\(layer)")
        let text = try String(contentsOf: url, encoding: .utf8)
        let match = try #require(text.firstMatch(of: /<path\b[^>]*\bd="([^"]*)"/))
        return String(match.1)
    }

    /// The three layers' extents in one icon folder.
    static func extents(folder: String) throws -> (frame: SVGPathExtent, letter: SVGPathExtent, period: SVGPathExtent) {
        try (
            SVGPathExtent(pathData: pathData(folder: folder, layer: "frame.svg")),
            SVGPathExtent(pathData: pathData(folder: folder, layer: "n.svg")),
            SVGPathExtent(pathData: pathData(folder: folder, layer: "period.svg"))
        )
    }

    /// Whether two measures agree within a thousandth of a unit.
    static func near(_ value: Double, _ expected: Double) -> Bool { abs(value - expected) < 0.001 }

    /// The frame, the "n" and the period together are centered on the 1024-unit canvas, top margin
    /// equal to bottom and left equal to right (issue IC2: the frame itself was 4 grid units high).
    @Test(arguments: iconFolders)
    func theMarkIsCenteredOnTheCanvas(folder: String) throws {
        let (frame, letter, period) = try Self.extents(folder: folder)
        let minX = min(frame.minX, letter.minX, period.minX), maxX = max(frame.maxX, letter.maxX, period.maxX)
        let minY = min(frame.minY, letter.minY, period.minY), maxY = max(frame.maxY, letter.maxY, period.maxY)
        #expect(Self.near(minX, 96) && Self.near(maxX, 928))
        #expect(Self.near(minY, 224) && Self.near(maxY, 800))
        #expect(Self.near(minY, 1024 - maxY))
        #expect(Self.near(minX, 1024 - maxX))
        #expect(Self.near((minX + maxX) / 2, 512) && Self.near((minY + maxY) / 2, 512))
    }

    /// The "n" is centered top to bottom on the canvas and in the frame: 80 units to the frame's
    /// inner top (288) and inner bottom (736).
    @Test(arguments: iconFolders)
    func theNIsCenteredInTheFrame(folder: String) throws {
        let letter = try Self.extents(folder: folder).letter
        #expect(Self.near(letter.minX, 352) && Self.near(letter.maxX, 624))
        #expect(Self.near(letter.minY, 368) && Self.near(letter.maxY, 656))
        #expect(Self.near(letter.verticalCenter, 512))
        #expect(Self.near(letter.minY - 288, 80) && Self.near(736 - letter.maxY, 80))
    }

    /// The period sits on the baseline of the "n", 32 units after it, with at least 128 units
    /// (and 18 percent of the frame's inner width) of clear space to the right bracket and 80
    /// above the bottom arm.
    @Test(arguments: iconFolders)
    func thePeriodSitsOnTheBaselineWithRoomToTheBracket(folder: String) throws {
        let (frame, letter, period) = try Self.extents(folder: folder)
        #expect(Self.near(period.maxY, letter.maxY))
        // The brackets' inner edges on the period's rows: the vertical edges of the frame that
        // span the period's center, nearest the canvas center on each side.
        let rows = (period.minY + period.maxY) / 2
        let edges = frame.verticalEdges.filter { min($0.y0, $0.y1) <= rows && rows <= max($0.y0, $0.y1) }
        let rightArm = try #require(edges.map(\.x).filter { $0 > 512 }.min())
        let leftInner = try #require(edges.map(\.x).filter { $0 < 512 }.max())
        #expect(Self.near(rightArm, 864) && Self.near(leftInner, 160))
        let clearSpace = rightArm - period.maxX
        #expect(clearSpace >= 128 - 0.001)
        #expect(clearSpace >= 0.18 * (rightArm - leftInner))
        #expect(736 - period.maxY >= 80 - 0.001)
        #expect(Self.near(period.minX - letter.maxX, 32))
    }

    @Test(arguments: ["frame.svg", "n.svg", "period.svg"])
    func theWatchDrawsTheSameLayersAsThePhone(layer: String) throws {
        #expect(try Self.pathData(folder: Self.iconFolders[0], layer: layer)
            == Self.pathData(folder: Self.iconFolders[1], layer: layer))
    }

    @Test func theExtentOfAnArchIncludesItsTop() throws {
        // A half circle of radius 10 around (50, 50), drawn clockwise from the left over the top.
        let arch = try SVGPathExtent(pathData: "M40 50A10 10 0 0 1 60 50Z")
        #expect(abs(arch.minY - 40) < 0.001)
        #expect(abs(arch.maxY - 50) < 0.001)
        // The same end points counterclockwise go under the center instead.
        let bowl = try SVGPathExtent(pathData: "M40 50A10 10 0 0 0 60 50Z")
        #expect(abs(bowl.minY - 50) < 0.001)
        #expect(abs(bowl.maxY - 60) < 0.001)
    }

    @Test func theExtentOfAnArchIncludesItsSides() throws {
        // A half circle of radius 10 around (50, 50), drawn clockwise from the top over the right.
        let right = try SVGPathExtent(pathData: "M50 40A10 10 0 0 1 50 60Z")
        #expect(abs(right.minX - 50) < 0.001)
        #expect(abs(right.maxX - 60) < 0.001)
        // The same end points counterclockwise go round the left instead.
        let left = try SVGPathExtent(pathData: "M50 40A10 10 0 0 0 50 60Z")
        #expect(abs(left.minX - 40) < 0.001)
        #expect(abs(left.maxX - 50) < 0.001)
        // A full circle in two halves reaches every side.
        let circle = try SVGPathExtent(pathData: "M60 50A10 10 0 1 1 40 50A10 10 0 1 1 60 50Z")
        #expect(abs(circle.minX - 40) < 0.001 && abs(circle.maxX - 60) < 0.001)
        #expect(abs(circle.minY - 40) < 0.001 && abs(circle.maxY - 60) < 0.001)
    }

    @Test(arguments: ["M0 0L10 10", "M0 0A1 2 0 0 1 2 0", "m0 0h10", "M0", ""])
    func pathsTheMeasureDoesNotKnowAreRefused(pathData: String) {
        #expect(throws: SVGPathExtent.Unsupported.self) { try SVGPathExtent(pathData: pathData) }
    }
}

/// The extent of an SVG path made of absolute `M`, `H`, `V`, circular `A` and `Z` commands, the
/// only ones the icon's layers use (`scripts/build-icon.sh`), across and down. An arc counts its
/// highest, lowest, leftmost and rightmost points, found from its center as the SVG
/// specification's implementation notes describe (SVG 1.1, appendix F.6.5, "Conversion from
/// endpoint to center parameterization").
struct SVGPathExtent {
    /// A path with a command or an arc the measure doesn't know.
    struct Unsupported: Error {}

    /// A straight vertical edge of the path, from a `V` command or a `Z` that closes straight down
    /// or up.
    struct VerticalEdge {
        /// The edge's x.
        var x: Double
        /// Where the edge starts.
        var y0: Double
        /// Where the edge ends.
        var y1: Double
    }

    /// The smallest x the path reaches.
    private(set) var minX = Double.infinity
    /// The largest x the path reaches.
    private(set) var maxX = -Double.infinity
    /// The path's straight vertical edges, in drawing order.
    private(set) var verticalEdges: [VerticalEdge] = []
    /// The smallest y the path reaches.
    private(set) var minY = Double.infinity
    /// The largest y the path reaches.
    private(set) var maxY = -Double.infinity
    /// Halfway between `minY` and `maxY`.
    var verticalCenter: Double { (minY + maxY) / 2 }

    /// Measures a path's `d` attribute.
    /// - Throws: `Unsupported` for a relative or curved command, an elliptical or rotated arc, a
    ///   command without its numbers, or a path that draws nothing.
    init(pathData: String) throws {
        let tokens = pathData.matches(of: /[A-Za-z]|-?\d+(?:\.\d+)?/).map { String($0.output) }
        var index = 0
        func numbers(_ count: Int) throws -> [Double] {
            guard index + count <= tokens.count else { throw Unsupported() }
            let values = try tokens[index ..< index + count].map { token in
                guard let value = Double(token) else { throw Unsupported() }
                return value
            }
            index += count
            return values
        }
        var point = (x: 0.0, y: 0.0)
        var subpathStart = point
        while index < tokens.count {
            let command = tokens[index]
            index += 1
            switch command {
            case "M":
                let values = try numbers(2)
                point = (values[0], values[1])
                subpathStart = point
            case "H":
                point.x = try numbers(1)[0]
            case "V":
                let y = try numbers(1)[0]
                verticalEdges.append(VerticalEdge(x: point.x, y0: point.y, y1: y))
                point.y = y
            case "A":
                let values = try numbers(7)
                guard values[0] == values[1], values[2] == 0 else { throw Unsupported() }
                let end = (x: values[5], y: values[6])
                include(arcFrom: point, to: end, radius: values[0], largeArc: values[3] != 0, sweep: values[4] != 0)
                point = end
            case "Z":
                if point.x == subpathStart.x, point.y != subpathStart.y {
                    verticalEdges.append(VerticalEdge(x: point.x, y0: point.y, y1: subpathStart.y))
                }
                point = subpathStart
                continue
            default:
                throw Unsupported()
            }
            include(point)
        }
        guard minY <= maxY else { throw Unsupported() }
    }

    private mutating func include(_ point: (x: Double, y: Double)) {
        minX = min(minX, point.x)
        maxX = max(maxX, point.x)
        minY = min(minY, point.y)
        maxY = max(maxY, point.y)
    }

    /// Adds the highest, lowest, leftmost and rightmost points of a circular arc that lie on it.
    private mutating func include(
        arcFrom start: (x: Double, y: Double), to end: (x: Double, y: Double), radius: Double, largeArc: Bool,
        sweep: Bool
    ) {
        let midX = (start.x - end.x) / 2, midY = (start.y - end.y) / 2
        let halfChord = (midX * midX + midY * midY).squareRoot()
        let radius = max(radius, halfChord)  // the specification scales a radius that is too small up
        let factor = (largeArc == sweep ? -1.0 : 1.0)
            * (max(0, radius * radius - halfChord * halfChord) / (halfChord * halfChord)).squareRoot()
        let center = (x: factor * midY + (start.x + end.x) / 2, y: -factor * midX + (start.y + end.y) / 2)
        let startAngle = atan2(start.y - center.y, start.x - center.x)
        var span = atan2(end.y - center.y, end.x - center.x) - startAngle
        // The sweep flag set means increasing angles (clockwise on screen, where y grows downward).
        if sweep, span < 0 { span += 2 * .pi }
        if !sweep, span > 0 { span -= 2 * .pi }
        let extremes = [
            (-Double.pi / 2, (x: center.x, y: center.y - radius)), (Double.pi / 2, (x: center.x, y: center.y + radius)),
            (0, (x: center.x + radius, y: center.y)), (Double.pi, (x: center.x - radius, y: center.y)),
        ]
        for (angle, extreme) in extremes {
            var offset = angle - startAngle
            if sweep {
                offset = offset.truncatingRemainder(dividingBy: 2 * .pi)
                if offset < 0 { offset += 2 * .pi }
                if offset <= span { include(extreme) }
            } else {
                offset = offset.truncatingRemainder(dividingBy: 2 * .pi)
                if offset > 0 { offset -= 2 * .pi }
                if offset >= span { include(extreme) }
            }
        }
    }
}
