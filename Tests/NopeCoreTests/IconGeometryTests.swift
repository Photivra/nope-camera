import Foundation
import Testing

/// The app icon's "n" sits in the middle of its frame (issue 218;
/// `docs/design/release-1.1-final.md`, section 1). Reads the committed layers of both icons,
/// `App/NopeApp/AppIcon.icon` and `App/NopeWatch/AppIcon.icon`, and measures each path's vertical
/// extent, arcs included. `scripts/test-build-icon.sh` checks that the layers are what
/// `docs/design/icon.html` builds; this test checks what they draw.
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

    @Test(arguments: iconFolders)
    func theNIsCenteredInTheFrame(folder: String) throws {
        let frame = try SVGPathExtent(pathData: Self.pathData(folder: folder, layer: "frame.svg"))
        let letter = try SVGPathExtent(pathData: Self.pathData(folder: folder, layer: "n.svg"))
        #expect(abs(letter.verticalCenter - frame.verticalCenter) < 0.001)
        // The figures of the design: the frame spans y 192 to 768, the "n" y 304 to 656.
        #expect(abs(frame.minY - 192) < 0.001 && abs(frame.maxY - 768) < 0.001)
        #expect(abs(letter.minY - 304) < 0.001 && abs(letter.maxY - 656) < 0.001)
    }

    @Test(arguments: iconFolders)
    func thePeriodsCenterIsAt592(folder: String) throws {
        let period = try SVGPathExtent(pathData: Self.pathData(folder: folder, layer: "period.svg"))
        #expect(abs(period.verticalCenter - 592) < 0.001)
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

    @Test(arguments: ["M0 0L10 10", "M0 0A1 2 0 0 1 2 0", "m0 0h10", "M0", ""])
    func pathsTheMeasureDoesNotKnowAreRefused(pathData: String) {
        #expect(throws: SVGPathExtent.Unsupported.self) { try SVGPathExtent(pathData: pathData) }
    }
}

/// The vertical extent of an SVG path made of absolute `M`, `H`, `V`, circular `A` and `Z`
/// commands, the only ones the icon's layers use (`scripts/build-icon.sh`). An arc counts its
/// highest and lowest points, found from its center as the SVG specification's implementation
/// notes describe (SVG 1.1, appendix F.6.5, "Conversion from endpoint to center
/// parameterization").
struct SVGPathExtent {
    /// A path with a command or an arc the measure doesn't know.
    struct Unsupported: Error {}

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
        while index < tokens.count {
            let command = tokens[index]
            index += 1
            switch command {
            case "M":
                let values = try numbers(2)
                point = (values[0], values[1])
            case "H":
                point.x = try numbers(1)[0]
            case "V":
                point.y = try numbers(1)[0]
            case "A":
                let values = try numbers(7)
                guard values[0] == values[1], values[2] == 0 else { throw Unsupported() }
                let end = (x: values[5], y: values[6])
                include(arcFrom: point, to: end, radius: values[0], largeArc: values[3] != 0, sweep: values[4] != 0)
                point = end
            case "Z":
                continue
            default:
                throw Unsupported()
            }
            include(point.y)
        }
        guard minY <= maxY else { throw Unsupported() }
    }

    private mutating func include(_ y: Double) {
        minY = min(minY, y)
        maxY = max(maxY, y)
    }

    /// Adds the highest and lowest points of a circular arc that lie on it.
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
        for (angle, y) in [(-Double.pi / 2, center.y - radius), (Double.pi / 2, center.y + radius)] {
            var offset = angle - startAngle
            if sweep {
                offset = offset.truncatingRemainder(dividingBy: 2 * .pi)
                if offset < 0 { offset += 2 * .pi }
                if offset <= span { include(y) }
            } else {
                offset = offset.truncatingRemainder(dividingBy: 2 * .pi)
                if offset > 0 { offset -= 2 * .pi }
                if offset >= span { include(y) }
            }
        }
    }
}
