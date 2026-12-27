import Foundation

extension ColorLookupTable {
    /// The size of the three-dimensional table a one-dimensional table is expanded into: 33, the
    /// middle of the sizes look-making tools commonly export (17, 33 and 65; see ``sizeRange``).
    ///
    /// At its grid points the expanded table matches the curves exactly; between them it is
    /// linear, so a curve that bends sharply between two of the 33 samples is approximated.
    public static let expandedSize = 33

    /// Expands a one-dimensional table into a three-dimensional one, so a `.cube` file of three
    /// curves can be a picture style (plan decision PS17).
    ///
    /// Each output channel is its own curve applied to the same input channel: the entry at
    /// red, green and blue sample `(r, g, b)` is `(curveR(r), curveG(g), curveB(b))`. The
    /// expanded table keeps the curves' input domain and title.
    ///
    /// - Parameter table: A table read and checked by ``CubeFile/init(data:)``.
    public init(expanding table: OneDimensionalColorLookupTable) {
        let size = Self.expandedSize
        let last = Float(size - 1)
        let minimum = table.domainMinimum
        let maximum = table.domainMaximum
        func input(_ index: Int, _ low: Float, _ high: Float) -> Float {
            low + (high - low) * Float(index) / last
        }
        var entries: [Color] = []
        entries.reserveCapacity(size * size * size)
        for blue in 0..<size {
            let blueOut = table.curve(\.blue, at: input(blue, minimum.blue, maximum.blue))
            for green in 0..<size {
                let greenOut = table.curve(\.green, at: input(green, minimum.green, maximum.green))
                for red in 0..<size {
                    let redOut = table.curve(\.red, at: input(red, minimum.red, maximum.red))
                    entries.append(Color(red: redOut, green: greenOut, blue: blueOut))
                }
            }
        }
        self.size = size
        self.entries = entries
        self.domainMinimum = minimum
        self.domainMaximum = maximum
        self.title = table.title
    }
}

extension OneDimensionalColorLookupTable {
    /// One channel's curve at an input, interpolated linearly between the two samples around
    /// it (Cube LUT Specification 1.0, section 8). An input outside the domain is clamped to it,
    /// as ``ColorLookupTable/color(for:)`` does.
    ///
    /// - Parameters:
    ///   - channel: The channel of the entries and of the domain.
    ///   - value: The input, in the table's input encoding.
    /// - Returns: The curve's output. It lies between two of the curve's own samples, so it is
    ///   finite and within ``ColorLookupTable/valueLimit``.
    func curve(_ channel: KeyPath<ColorLookupTable.Color, Float>, at value: Float) -> Float {
        let position = ColorLookupTable.position(
            value, from: domainMinimum[keyPath: channel], to: domainMaximum[keyPath: channel], size: size)
        let low = entries[position.index][keyPath: channel]
        let high = entries[position.index + 1][keyPath: channel]
        return low + (high - low) * Float(position.fraction)
    }
}
